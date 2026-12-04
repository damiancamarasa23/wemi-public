-- =====================================================================
-- Fase 1: registro + perfil inicial (Supabase / Postgres)
-- Ejecutar en el SQL Editor de Supabase. Es re-ejecutable (idempotente).
-- =====================================================================

-- ---------- Tipos ----------
do $$ begin
  create type rango_etario as enum ('18-24', '25-44', '45-64', '65+');
exception when duplicate_object then null; end $$;

do $$ begin
  create type respuesta_frase as enum ('me_gusta', 'no_es_lo_mio', 'depende', 'sin_respuesta');
exception when duplicate_object then null; end $$;

-- ---------- Tablas ----------
create table if not exists public.usuarios (
  id            uuid primary key references auth.users(id) on delete cascade,
  nombre        text not null check (length(trim(nombre)) > 0),
  apellido      text not null check (length(trim(apellido)) > 0),
  celular       text not null unique check (length(trim(celular)) > 0),
  rango_etario  rango_etario not null,
  creado_en     timestamptz not null default now()
);

-- Valida que "etiquetas" sea una lista de {dimension, valor, peso} con pesos 1.0 / 0.5 / 0.25
create or replace function public.etiquetas_validas(e jsonb)
returns boolean
language sql immutable
as $$
  select jsonb_typeof(e) = 'array'
     and jsonb_array_length(e) > 0
     and not exists (
       select 1
       from jsonb_array_elements(e) t
       where jsonb_typeof(t) <> 'object'
          or not (t ? 'dimension' and t ? 'valor' and t ? 'peso')
          or (t->>'dimension') not in ('tema','formato','ambiente','ritmo','participacion','social',
                                       'comida_bebida','costo','zona','cuando','duracion',
                                       'edad_minima','accesibilidad','exigencia')
          or length(trim(t->>'valor')) = 0
          or (t->>'peso')::numeric not in (1.0, 0.5, 0.25)
     );
$$;

create table if not exists public.catalogo_frases (
  id                uuid primary key default gen_random_uuid(),
  concepto_id       uuid not null,                       -- une la misma frase en distintos idiomas
  idioma            text not null,                       -- 'es-AR', 'es-ES', 'ca'
  texto             text not null,
  etiquetas         jsonb not null check (public.etiquetas_validas(etiquetas)),
  version_catalogo  int  not null default 0,             -- 0 = placeholders
  activa            boolean not null default true,
  creado_en         timestamptz not null default now(),
  unique (concepto_id, idioma)
);

-- Las frases publicadas no se editan: se crea una fila nueva y se desactiva la vieja.
create or replace function public.frase_inmutable()
returns trigger language plpgsql as $$
begin
  if new.texto is distinct from old.texto
     or new.etiquetas is distinct from old.etiquetas
     or new.idioma is distinct from old.idioma
     or new.concepto_id is distinct from old.concepto_id then
    raise exception 'Las frases no se editan: crear una fila nueva y desactivar la anterior';
  end if;
  return new;
end $$;

drop trigger if exists trg_frase_inmutable on public.catalogo_frases;
create trigger trg_frase_inmutable before update on public.catalogo_frases
  for each row execute function public.frase_inmutable();

create table if not exists public.perfil_senales (
  id          bigint generated always as identity primary key,
  usuario_id  uuid not null references public.usuarios(id) on delete cascade,
  frase_id    uuid not null references public.catalogo_frases(id),
  respuesta   respuesta_frase not null,
  creado_en   timestamptz not null default now()
);
create index if not exists idx_senales_usuario on public.perfil_senales(usuario_id);

-- Solo se agrega: nunca se modifica ni se borra una respuesta (salvo por borrado de la cuenta).
create or replace function public.senal_solo_agregar()
returns trigger language plpgsql as $$
begin
  raise exception 'perfil_senales es de solo agregar';
end $$;

drop trigger if exists trg_senal_no_update on public.perfil_senales;
create trigger trg_senal_no_update before update on public.perfil_senales
  for each row execute function public.senal_solo_agregar();

-- ---------- Seguridad ----------
alter table public.usuarios        enable row level security;
alter table public.catalogo_frases enable row level security;
alter table public.perfil_senales  enable row level security;

-- Supabase otorga permisos por defecto a anon/authenticated: se revocan y se da solo lo necesario.
revoke all on public.usuarios, public.catalogo_frases, public.perfil_senales from anon, authenticated;

-- La persona puede leer solo su propio registro y sus propias señales.
grant select on public.usuarios       to authenticated;
grant select on public.perfil_senales to authenticated;

drop policy if exists usuarios_lee_propio on public.usuarios;
create policy usuarios_lee_propio on public.usuarios
  for select to authenticated using (id = auth.uid());

drop policy if exists senales_lee_propias on public.perfil_senales;
create policy senales_lee_propias on public.perfil_senales
  for select to authenticated using (usuario_id = auth.uid());

-- catalogo_frases: sin políticas ni permisos. Solo se lee a través de las funciones.

-- ---------- Funciones (security definer, search_path fijo) ----------

-- Crea el perfil de registro de la persona recién autenticada.
create or replace function public.crear_usuario(
  p_nombre text, p_apellido text, p_celular text, p_rango_etario rango_etario
) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  insert into public.usuarios (id, nombre, apellido, celular, rango_etario)
  values (auth.uid(), trim(p_nombre), trim(p_apellido), trim(p_celular), p_rango_etario);
end $$;

-- Devuelve las frases de una pantalla: activas, con peso 1.0 en la dimensión protagonista,
-- que la persona todavía no vio. Selección aleatoria (estrategia reemplazable más adelante).
create or replace function public.siguiente_pantalla(
  p_dimension text, p_idioma text default 'es-AR', p_cantidad int default 4
) returns table (frase_id uuid, texto text)
language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  return query
    select f.id, f.texto
    from public.catalogo_frases f
    where f.activa
      and f.idioma = p_idioma
      and exists (
        select 1 from jsonb_array_elements(f.etiquetas) t
        where t->>'dimension' = p_dimension and (t->>'peso')::numeric = 1.0
      )
      and not exists (
        select 1 from public.perfil_senales s
        where s.usuario_id = auth.uid() and s.frase_id = f.id
      )
    order by random()
    limit greatest(least(p_cantidad, 10), 1);
end $$;

-- Guarda de una sola vez todas las frases de la pantalla al tocar "Continuar".
-- p_respuestas: [{"frase_id": "...", "respuesta": "me_gusta" | "no_es_lo_mio" | "depende" | null}, ...]
-- Una respuesta nula o ausente se guarda como sin_respuesta.
create or replace function public.guardar_pantalla(p_respuestas jsonb)
returns int
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  n int;
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  if jsonb_typeof(p_respuestas) <> 'array' or jsonb_array_length(p_respuestas) = 0
     or jsonb_array_length(p_respuestas) > 10 then
    raise exception 'Formato de respuestas inválido';
  end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;

  insert into public.perfil_senales (usuario_id, frase_id, respuesta)
  select auth.uid(),
         f.id,
         coalesce(nullif(r->>'respuesta', ''), 'sin_respuesta')::respuesta_frase
  from jsonb_array_elements(p_respuestas) r
  join public.catalogo_frases f on f.id = (r->>'frase_id')::uuid and f.activa;

  get diagnostics n = row_count;
  if n <> jsonb_array_length(p_respuestas) then
    raise exception 'Alguna frase no existe o no está activa';
  end if;
  return n;
end $$;

revoke all on function public.crear_usuario(text, text, text, rango_etario) from public, anon;
revoke all on function public.siguiente_pantalla(text, text, int)            from public, anon;
revoke all on function public.guardar_pantalla(jsonb)                        from public, anon;
grant execute on function public.crear_usuario(text, text, text, rango_etario) to authenticated;
grant execute on function public.siguiente_pantalla(text, text, int)            to authenticated;
grant execute on function public.guardar_pantalla(jsonb)                        to authenticated;

-- ---------- Perfil calculado ----------
-- afinidad: de -1 a +1 = Σ(±peso) / Σ(peso), contando solo me_gusta (+) y no_es_lo_mio (-).
-- evidencia: Σ peso de esas respuestas.
-- "depende" y "sin_respuesta" son señales aparte: no mueven la afinidad ni la evidencia.
--   peso_depende / peso_sin_respuesta: Σ peso de las etiquetas de las frases con esa respuesta.
--   Cómo se usan en el matching se decide más adelante, con datos reales.
-- La vista corre con permisos del dueño (necesita leer el catálogo) y filtra por la persona logueada.
drop view if exists public.perfil_actual;
create view public.perfil_actual as
select s.usuario_id,
       t->>'dimension' as dimension,
       t->>'valor'     as valor,
       round(sum(case s.respuesta when 'me_gusta' then (t->>'peso')::numeric
                                  when 'no_es_lo_mio' then -(t->>'peso')::numeric end)
             / nullif(sum((t->>'peso')::numeric) filter (where s.respuesta in ('me_gusta','no_es_lo_mio')), 0), 2) as afinidad,
       coalesce(sum((t->>'peso')::numeric) filter (where s.respuesta in ('me_gusta','no_es_lo_mio')), 0) as evidencia,
       coalesce(sum((t->>'peso')::numeric) filter (where s.respuesta = 'depende'), 0)       as peso_depende,
       coalesce(sum((t->>'peso')::numeric) filter (where s.respuesta = 'sin_respuesta'), 0) as peso_sin_respuesta
from public.perfil_senales s
join public.catalogo_frases f on f.id = s.frase_id
cross join lateral jsonb_array_elements(f.etiquetas) t
where s.usuario_id = auth.uid()
group by s.usuario_id, t->>'dimension', t->>'valor';

grant select on public.perfil_actual to authenticated;
