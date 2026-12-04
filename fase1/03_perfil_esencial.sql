-- =====================================================================
-- Fase 1b: perfil esencial (contenido del Typeform + experiencia tipo Vinka)
-- Se corre DESPUÉS de 01_esquema.sql y 02_semilla_placeholders.sql.
-- Es re-ejecutable (idempotente). Las frases de la fase 1 quedan guardadas, sin uso.
-- Los textos que ve la persona viven en la app; acá solo van claves y opciones.
-- =====================================================================

-- ---------- 1. Rangos de edad nuevos ----------
-- Antes: 18-24, 25-44, 45-64, 65+. Ahora: 18-34, 35-44, 45-54, 55-64, 65-74, 75+.
-- La conversión de filas existentes es aproximada: solo sirve para datos de prueba.
do $$
begin
  if not exists (select 1 from pg_enum e join pg_type t on t.oid = e.enumtypid
                 where t.typname = 'rango_etario' and e.enumlabel = '75+') then
    drop function if exists public.crear_usuario(text, text, text, rango_etario);
    create type rango_etario_nuevo as enum ('18-34', '35-44', '45-54', '55-64', '65-74', '75+');
    alter table public.usuarios alter column rango_etario type rango_etario_nuevo
      using (case rango_etario::text
               when '18-24' then '18-34' when '25-44' then '18-34'
               when '45-64' then '45-54' when '65+'   then '65-74' end)::rango_etario_nuevo;
    drop type rango_etario;
    alter type rango_etario_nuevo rename to rango_etario;
  end if;
end $$;

-- ---------- 2. Ubicación y consentimiento en usuarios ----------
alter table public.usuarios add column if not exists pais      text check (pais in ('AR', 'ES'));
alter table public.usuarios add column if not exists provincia text;
alter table public.usuarios add column if not exists localidad text;
-- Momento en que la persona aceptó los términos del piloto (texto provisorio, pendiente de revisión legal).
alter table public.usuarios add column if not exists consentimiento_en timestamptz;

drop function if exists public.crear_usuario(text, text, text, rango_etario);
create or replace function public.crear_usuario(
  p_nombre text, p_apellido text, p_celular text, p_rango_etario rango_etario,
  p_pais text, p_provincia text, p_localidad text, p_acepta boolean
) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  if p_acepta is distinct from true then
    raise exception 'Hace falta aceptar los términos del piloto';
  end if;
  if p_pais is null or p_pais not in ('AR', 'ES') then
    raise exception 'País inválido';
  end if;
  if length(trim(coalesce(p_provincia, ''))) = 0 or length(trim(coalesce(p_localidad, ''))) = 0 then
    raise exception 'Faltan provincia o localidad';
  end if;
  insert into public.usuarios (id, nombre, apellido, celular, rango_etario, pais, provincia, localidad, consentimiento_en)
  values (auth.uid(), trim(p_nombre), trim(p_apellido), trim(p_celular), p_rango_etario,
          p_pais, trim(p_provincia), trim(p_localidad), now());
end $$;

-- Función común: las tablas del perfil son de solo agregar.
create or replace function public.tabla_solo_agregar()
returns trigger language plpgsql as $$
begin
  raise exception '% es de solo agregar', tg_table_name;
end $$;

-- ---------- 3. Motivación (las 4, ordenadas) ----------
do $$ begin
  create type motivacion as enum ('conocer_gente', 'reconectar', 'afianzar', 'probar_cosas');
exception when duplicate_object then null; end $$;

create table if not exists public.perfil_motivacion (
  id          bigint generated always as identity primary key,
  usuario_id  uuid not null references public.usuarios(id) on delete cascade,
  motivo      motivacion not null,
  posicion    smallint not null check (posicion between 1 and 4),   -- 1 = la más importante
  guardado_en timestamptz not null default now(),                   -- igual para todo un guardado
  unique (usuario_id, guardado_en, motivo),
  unique (usuario_id, guardado_en, posicion)
);
drop trigger if exists trg_motivacion_no_update on public.perfil_motivacion;
create trigger trg_motivacion_no_update before update on public.perfil_motivacion
  for each row execute function public.tabla_solo_agregar();

-- p_orden: las 4 motivaciones, de la más a la menos importante.
create or replace function public.guardar_motivacion(p_orden text[])
returns int
language plpgsql security definer set search_path = public, pg_temp
as $$
declare n int;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_orden is null or cardinality(p_orden) <> 4
     or (select count(distinct x) from unnest(p_orden) x) <> 4 then
    raise exception 'Hay que ordenar las 4 motivaciones, sin repetir';
  end if;
  insert into public.perfil_motivacion (usuario_id, motivo, posicion)
  select auth.uid(), x::motivacion, i::smallint from unnest(p_orden) with ordinality as t(x, i);
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------- 4. Intereses (catálogo + elección de la persona) ----------
create table if not exists public.intereses (
  clave   text primary key,
  nombre  text not null,
  grupo   text not null check (grupo in ('comer_beber', 'arte_cultura', 'aire_movimiento', 'hacer_compartir')),
  orden   smallint not null,
  activo  boolean not null default true
);

-- Las 19 categorías del Typeform en 4 grupos (asignación definida el 23/11).
insert into public.intereses (clave, nombre, grupo, orden) values
  ('gastronomia',      'Gastronomía',                    'comer_beber',     1),
  ('vino_cata',        'Vino, cata o coctelería',        'comer_beber',     2),
  ('cafe_charla',      'Café y charla',                  'comer_beber',     3),
  ('musica_vivo',      'Música en vivo',                 'arte_cultura',    1),
  ('bailar',           'Bailar',                         'arte_cultura',    2),
  ('cine',             'Cine',                           'arte_cultura',    3),
  ('teatro',           'Teatro',                         'arte_cultura',    4),
  ('lectura',          'Lectura y clubes de lectura',    'arte_cultura',    5),
  ('museos_arte',      'Museos y arte',                  'arte_cultura',    6),
  ('fotografia',       'Fotografía',                     'arte_cultura',    7),
  ('senderismo',       'Senderismo y naturaleza',        'aire_movimiento', 1),
  ('caminatas',        'Caminatas por la ciudad',        'aire_movimiento', 2),
  ('viajes',           'Viajes y excursiones',           'aire_movimiento', 3),
  ('actividad_suave',  'Actividad física suave',         'aire_movimiento', 4),
  ('jardineria',       'Jardinería',                     'aire_movimiento', 5),
  ('juegos_mesa',      'Juegos de mesa o cartas',        'hacer_compartir', 1),
  ('talleres',         'Talleres y manualidades',        'hacer_compartir', 2),
  ('cursos_charlas',   'Cursos y charlas',               'hacer_compartir', 3),
  ('voluntariado',     'Voluntariado',                   'hacer_compartir', 4)
on conflict (clave) do update set nombre = excluded.nombre, grupo = excluded.grupo, orden = excluded.orden;

create table if not exists public.perfil_intereses (
  id          bigint generated always as identity primary key,
  usuario_id  uuid not null references public.usuarios(id) on delete cascade,
  interes     text not null references public.intereses(clave),
  habitual    boolean not null,      -- "ya lo hago seguido" (estrella)
  favorito    boolean not null,      -- uno de los 3 para probar primero en grupo
  guardado_en timestamptz not null default now(),
  unique (usuario_id, guardado_en, interes)
);
create index if not exists idx_perfil_intereses_usuario on public.perfil_intereses(usuario_id);
drop trigger if exists trg_intereses_no_update on public.perfil_intereses;
create trigger trg_intereses_no_update before update on public.perfil_intereses
  for each row execute function public.tabla_solo_agregar();

-- Guarda de una vez lo elegido (mínimo 3), lo que ya hace seguido y los 3 favoritos.
create or replace function public.guardar_intereses(
  p_elegidos text[], p_habituales text[], p_favoritos text[]
) returns int
language plpgsql security definer set search_path = public, pg_temp
as $$
declare n int;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  p_habituales := coalesce(p_habituales, '{}');
  p_favoritos  := coalesce(p_favoritos, '{}');
  if p_elegidos is null or cardinality(p_elegidos) < 3
     or (select count(distinct x) from unnest(p_elegidos) x) <> cardinality(p_elegidos) then
    raise exception 'Hay que elegir al menos 3 intereses, sin repetir';
  end if;
  if exists (select 1 from unnest(p_elegidos) x
             where not exists (select 1 from public.intereses i where i.clave = x and i.activo)) then
    raise exception 'Algún interés no existe o no está activo';
  end if;
  if not (p_habituales <@ p_elegidos) then
    raise exception 'Los hábitos tienen que estar entre los intereses elegidos';
  end if;
  if cardinality(p_favoritos) <> 3 or (select count(distinct x) from unnest(p_favoritos) x) <> 3
     or not (p_favoritos <@ p_elegidos) then
    raise exception 'Hay que elegir 3 favoritos entre los intereses elegidos';
  end if;
  insert into public.perfil_intereses (usuario_id, interes, habitual, favorito)
  select auth.uid(), x, x = any (p_habituales), x = any (p_favoritos) from unnest(p_elegidos) x;
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------- 5. Preguntas generales (ambiente, estilo social, logística, restricciones) ----------
do $$ begin
  create type pregunta_tipo as enum ('pares', 'escala', 'una_opcion', 'varias', 'matriz', 'texto');
exception when duplicate_object then null; end $$;

create table if not exists public.preguntas (
  clave    text primary key,
  capa     smallint not null check (capa in (2, 3)),   -- 2 = perfil esencial, 3 = perfil completo
  tipo     pregunta_tipo not null,
  opciones jsonb,
  activa   boolean not null default true
);

-- Opciones provisorias: reemplazar con las del Typeform cuando se confirmen.
insert into public.preguntas (clave, capa, tipo, opciones) values
  ('ambiente_aforo',        2, 'pares',      '["multitudinario","intimo"]'),
  ('ambiente_energia',      2, 'pares',      '["animado","tranquilo"]'),
  ('ambiente_formalidad',   2, 'pares',      '["formal","informal"]'),
  ('ambiente_lugar',        2, 'pares',      '["aire_libre","bajo_techo"]'),
  ('ambiente_momento',      2, 'pares',      '["de_dia","de_noche"]'),
  ('ambiente_movimiento',   2, 'pares',      '["sentado","en_movimiento"]'),
  ('social_conocer_gente',  3, 'escala',     null),
  ('social_proponer',       3, 'escala',     null),
  ('social_tamano_grupo',   3, 'varias',     '["2_3","4_6","7_10","mas_10"]'),
  ('logistica_encuentros_mes', 3, 'una_opcion', '["1","2","3","4_o_mas"]'),
  ('logistica_rutina',      3, 'una_opcion', '["fijo","variable"]'),
  ('disponibilidad',        3, 'matriz',
     '{"dias":["lunes","martes","miercoles","jueves","viernes","sabado","domingo"],"franjas":["manana","tarde","noche"]}'),
  ('restricciones',         3, 'texto',      null)
on conflict (clave) do nothing;

create table if not exists public.perfil_respuestas (
  id          bigint generated always as identity primary key,
  usuario_id  uuid not null references public.usuarios(id) on delete cascade,
  pregunta    text not null references public.preguntas(clave),
  valor       jsonb,                       -- null = sin_respuesta (tocó "Continuar" sin contestar)
  guardado_en timestamptz not null default now()
);
create index if not exists idx_perfil_respuestas_usuario on public.perfil_respuestas(usuario_id, pregunta);
drop trigger if exists trg_respuestas_no_update on public.perfil_respuestas;
create trigger trg_respuestas_no_update before update on public.perfil_respuestas
  for each row execute function public.tabla_solo_agregar();

-- Verifica que el valor tenga la forma que pide el tipo de pregunta.
create or replace function public.valor_valido(p_tipo pregunta_tipo, p_opciones jsonb, p_valor jsonb)
returns boolean
language plpgsql immutable
as $$
begin
  if p_valor is null or jsonb_typeof(p_valor) = 'null' then
    return true;    -- sin respuesta
  end if;
  case p_tipo
    when 'escala' then
      return jsonb_typeof(p_valor) = 'number' and (p_valor #>> '{}') ~ '^[1-5]$';
    when 'una_opcion' then
      return jsonb_typeof(p_valor) = 'string' and p_opciones ? (p_valor #>> '{}');
    when 'pares', 'varias' then
      if jsonb_typeof(p_valor) <> 'array' or jsonb_array_length(p_valor) = 0 then return false; end if;
      return not exists (
               select 1 from jsonb_array_elements(p_valor) e
               where jsonb_typeof(e) <> 'string' or not (p_opciones ? (e #>> '{}')))
             and (select count(distinct e) from jsonb_array_elements(p_valor) e) = jsonb_array_length(p_valor);
    when 'matriz' then
      if jsonb_typeof(p_valor) <> 'array' or jsonb_array_length(p_valor) = 0
         or jsonb_array_length(p_valor) > 21 then return false; end if;
      return not exists (
               select 1 from jsonb_array_elements(p_valor) e
               where jsonb_typeof(e) <> 'object'
                  or not (e ? 'dia' and e ? 'franja')
                  or not ((p_opciones->'dias') ? (e->>'dia'))
                  or not ((p_opciones->'franjas') ? (e->>'franja')))
             and (select count(distinct e) from jsonb_array_elements(p_valor) e) = jsonb_array_length(p_valor);
    when 'texto' then
      return jsonb_typeof(p_valor) = 'string' and length(trim(p_valor #>> '{}')) > 0
             and length(p_valor #>> '{}') <= 1000;
  end case;
  return false;
end $$;

-- p_respuestas: [{"pregunta": "ambiente_aforo", "valor": ["intimo"] | null}, ...]
-- Guarda todas las preguntas de la pantalla al tocar "Continuar"; valor nulo = sin_respuesta.
create or replace function public.guardar_respuestas(p_respuestas jsonb)
returns int
language plpgsql security definer set search_path = public, pg_temp
as $$
declare n int; r jsonb; q public.preguntas;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if jsonb_typeof(p_respuestas) <> 'array' or jsonb_array_length(p_respuestas) = 0
     or jsonb_array_length(p_respuestas) > 20 then
    raise exception 'Formato de respuestas inválido';
  end if;
  if (select count(distinct x->>'pregunta') from jsonb_array_elements(p_respuestas) x)
     <> jsonb_array_length(p_respuestas) then
    raise exception 'Hay preguntas repetidas';
  end if;
  for r in select * from jsonb_array_elements(p_respuestas) loop
    select * into q from public.preguntas where clave = r->>'pregunta' and activa;
    if not found then
      raise exception 'La pregunta % no existe o no está activa', r->>'pregunta';
    end if;
    if not public.valor_valido(q.tipo, q.opciones, r->'valor') then
      raise exception 'Valor inválido para %', q.clave;
    end if;
  end loop;
  insert into public.perfil_respuestas (usuario_id, pregunta, valor)
  select auth.uid(), x->>'pregunta',
         case when jsonb_typeof(x->'valor') = 'null' then null else x->'valor' end
  from jsonb_array_elements(p_respuestas) x;
  get diagnostics n = row_count;
  return n;
end $$;

-- ---------- 6. Seguridad ----------
alter table public.perfil_motivacion enable row level security;
alter table public.intereses         enable row level security;
alter table public.perfil_intereses  enable row level security;
alter table public.preguntas         enable row level security;
alter table public.perfil_respuestas enable row level security;

revoke all on public.perfil_motivacion, public.intereses, public.perfil_intereses,
              public.preguntas, public.perfil_respuestas from anon, authenticated;

-- Cada persona lee solo lo suyo; el catálogo de intereses y preguntas no es sensible y se lee entero.
grant select on public.perfil_motivacion, public.perfil_intereses, public.perfil_respuestas,
                public.intereses, public.preguntas to authenticated;

drop policy if exists motivacion_lee_propia on public.perfil_motivacion;
create policy motivacion_lee_propia on public.perfil_motivacion
  for select to authenticated using (usuario_id = auth.uid());
drop policy if exists intereses_perfil_lee_propios on public.perfil_intereses;
create policy intereses_perfil_lee_propios on public.perfil_intereses
  for select to authenticated using (usuario_id = auth.uid());
drop policy if exists respuestas_lee_propias on public.perfil_respuestas;
create policy respuestas_lee_propias on public.perfil_respuestas
  for select to authenticated using (usuario_id = auth.uid());
drop policy if exists catalogo_intereses_lee on public.intereses;
create policy catalogo_intereses_lee on public.intereses
  for select to authenticated using (activo);
drop policy if exists catalogo_preguntas_lee on public.preguntas;
create policy catalogo_preguntas_lee on public.preguntas
  for select to authenticated using (activa);

revoke all on function public.crear_usuario(text, text, text, rango_etario, text, text, text, boolean) from public, anon;
revoke all on function public.guardar_motivacion(text[])                  from public, anon;
revoke all on function public.guardar_intereses(text[], text[], text[])   from public, anon;
revoke all on function public.guardar_respuestas(jsonb)                   from public, anon;
revoke all on function public.valor_valido(pregunta_tipo, jsonb, jsonb)   from public, anon, authenticated;
grant execute on function public.crear_usuario(text, text, text, rango_etario, text, text, text, boolean) to authenticated;
grant execute on function public.guardar_motivacion(text[])                to authenticated;
grant execute on function public.guardar_intereses(text[], text[], text[]) to authenticated;
grant execute on function public.guardar_respuestas(jsonb)                 to authenticated;

-- ---------- 7. Vista del perfil de la persona logueada ----------
-- Toma el último guardado de cada cosa. Corre con permisos del dueño y filtra por auth.uid().
drop view if exists public.mi_perfil;
create view public.mi_perfil as
select u.id as usuario_id,
  (select coalesce(jsonb_agg(m.motivo order by m.posicion), '[]'::jsonb)
     from public.perfil_motivacion m
    where m.usuario_id = u.id
      and m.guardado_en = (select max(guardado_en) from public.perfil_motivacion where usuario_id = u.id)) as motivacion,
  (select coalesce(jsonb_agg(jsonb_build_object('interes', i.interes, 'habitual', i.habitual, 'favorito', i.favorito)
                             order by i.interes), '[]'::jsonb)
     from public.perfil_intereses i
    where i.usuario_id = u.id
      and i.guardado_en = (select max(guardado_en) from public.perfil_intereses where usuario_id = u.id)) as intereses,
  (select coalesce(jsonb_object_agg(r.pregunta, r.valor), '{}'::jsonb)
     from (select distinct on (pregunta) pregunta, valor
             from public.perfil_respuestas
            where usuario_id = u.id
            order by pregunta, guardado_en desc, id desc) r) as respuestas
from public.usuarios u
where u.id = auth.uid();

revoke all on public.mi_perfil, public.perfil_actual from anon, authenticated;
grant select on public.mi_perfil, public.perfil_actual to authenticated;
