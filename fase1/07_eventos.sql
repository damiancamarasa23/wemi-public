-- ============================================================
-- 07 · Eventos y "Mis eventos"
-- Idempotente (se puede correr más de una vez).
--
-- Qué agrega:
--  * eventos: los arma el equipo (origen 'propio') o llegan de un proveedor (origen 'importado').
--  * evento_intereses: con qué intereses del catálogo se vincula cada evento.
--  * evento_respuestas: lo que decide cada persona ('me_anoto', 'no_me_interesa' o 'pendiente').
--    Solo se agrega; vale la última respuesta.
--  * mis_eventos(): los eventos que le corresponden a la persona logueada.
--  * responder_evento(): para anotarse, descartar o volver a "sin decidir".
--
-- Regla de coincidencia de esta etapa (simple, provisoria):
--  un evento se propone si comparte al menos un interés que la persona marcó como
--  "Lo hago habitualmente" o "Me interesa pero no lo hago", es del mismo país y no pasó.
--  El motor completo (14 dimensiones, ambiente, estilo social) viene después.
-- ============================================================

create table if not exists public.eventos (
  id           uuid primary key default gen_random_uuid(),
  titulo       text not null check (char_length(btrim(titulo)) between 1 and 200),
  descripcion  text check (descripcion is null or char_length(descripcion) <= 2000),
  pais         text not null check (pais in ('AR', 'ES')),
  fecha_inicio timestamp,                 -- hora local del lugar, sin zona
  fecha_fin    timestamp,
  con_hora     boolean not null default false,
  lugar        text,
  direccion    text,
  barrio       text,
  precio_texto text,                      -- "Gratis", "Desde $15.000 ARS"; null = no se sabe
  url          text check (url is null or url ~ '^https?://'),
  origen       text not null check (origen in ('propio', 'importado')),
  fuente       text,                      -- de qué proveedor o mock vino
  fuente_id    text,                      -- identificador en esa fuente (evita duplicar al reimportar)
  activo       boolean not null default true,
  creado_en    timestamptz not null default now(),
  check (fecha_fin is null or fecha_inicio is null or fecha_fin >= fecha_inicio)
);
create unique index if not exists uq_eventos_fuente on public.eventos (fuente, fuente_id) where fuente is not null and fuente_id is not null;

create table if not exists public.evento_intereses (
  evento_id uuid not null references public.eventos(id) on delete cascade,
  interes   text not null references public.intereses(clave),
  primary key (evento_id, interes)
);

create table if not exists public.evento_respuestas (
  id          bigint generated always as identity primary key,
  usuario_id  uuid not null references public.usuarios(id) on delete cascade,
  evento_id   uuid not null references public.eventos(id) on delete cascade,
  respuesta   text not null check (respuesta in ('me_anoto', 'no_me_interesa', 'pendiente')),
  guardado_en timestamptz not null default now()
);
create index if not exists idx_evento_respuestas on public.evento_respuestas (usuario_id, evento_id, guardado_en desc, id desc);
drop trigger if exists trg_evento_respuestas_no_update on public.evento_respuestas;
create trigger trg_evento_respuestas_no_update before update on public.evento_respuestas
  for each row execute function public.tabla_solo_agregar();

-- Seguridad: nadie toca las tablas directamente; la app usa solo las funciones.
alter table public.eventos           enable row level security;
alter table public.evento_intereses  enable row level security;
alter table public.evento_respuestas enable row level security;
revoke all on public.eventos, public.evento_intereses, public.evento_respuestas from anon, authenticated;

-- Eventos que le corresponden a la persona logueada.
drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (
  id uuid, titulo text, descripcion text, fecha_inicio timestamp, fecha_fin timestamp, con_hora boolean,
  lugar text, direccion text, barrio text, precio_texto text, url text, origen text,
  estado text, intereses text[]
)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_pais text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  if v_pais is null then raise exception 'Usuario sin registro completo'; end if;

  return query
  with ult as (
    select max(pi.guardado_en) as t from public.perfil_intereses pi where pi.usuario_id = v_uid
  ),
  mios as (   -- intereses que la persona marcó como "habitual" o "interesa" en su último guardado
    select pi.interes from public.perfil_intereses pi, ult
     where pi.usuario_id = v_uid and pi.guardado_en = ult.t and pi.nivel in ('habitual', 'interesa')
  ),
  resp as (   -- última respuesta de la persona a cada evento
    select distinct on (er.evento_id) er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id = v_uid
     order by er.evento_id, er.guardado_en desc, er.id desc
  ),
  base as (
    select e.*,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide
      from public.eventos e
      left join resp r on r.evento_id = e.id
     where e.activo and e.pais = v_pais
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide
    from base b
   where b.resp_actual = 'me_anoto'
      or (b.resp_actual = 'pendiente' and cardinality(b.coincide) > 0)
   order by (b.resp_actual = 'me_anoto') desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

-- Anotarse, descartar o volver a "sin decidir".
drop function if exists public.responder_evento(uuid, text);
create function public.responder_evento(p_evento uuid, p_respuesta text)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_respuesta is null or p_respuesta not in ('me_anoto', 'no_me_interesa', 'pendiente') then
    raise exception 'Respuesta inválida';
  end if;
  if not exists (select 1 from public.eventos where id = p_evento and activo) then
    raise exception 'El evento no existe';
  end if;
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, p_evento, p_respuesta);
end $$;

revoke all on function public.mis_eventos()                from public, anon;
revoke all on function public.responder_evento(uuid, text) from public, anon;
grant execute on function public.mis_eventos()                to authenticated;
grant execute on function public.responder_evento(uuid, text) to authenticated;
