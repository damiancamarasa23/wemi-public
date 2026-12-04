-- >>>>>>>>>> 13_invitar_evento.sql <<<<<<<<<<
-- ============================================================
-- 13 · Invitar a un evento por link
-- Idempotente (se puede correr más de una vez). Correr DESPUÉS de 11 y 12.
--
-- Cómo funciona:
--  * Quien crea un evento lo comparte por WhatsApp con un link: /?evento=ID&inv=CODIGO
--  * Quien lo abre (con o sin cuenta) queda con ese evento "invitado": aparece en su "Mis eventos"
--    aunque no coincida con sus intereses, y puede anotarse o descartarlo.
--  * Anotarse sigue siendo decisión de cada persona: abrir el link no la anota.
--  * Antes de tener cuenta, solo se ve el TÍTULO del evento (hace falta el link con su ID, que no se puede adivinar).
-- ============================================================

create table if not exists public.evento_invitaciones (
  usuario_id uuid not null references public.usuarios(id) on delete cascade,
  evento_id  uuid not null references public.eventos(id) on delete cascade,
  creado_en  timestamptz not null default now(),
  primary key (usuario_id, evento_id)
);
alter table public.evento_invitaciones enable row level security;
revoke all on public.evento_invitaciones from anon, authenticated;

-- Solo el título del evento, para mostrarlo antes de crear la cuenta.
create or replace function public.evento_titulo_publico(p_evento uuid)
returns text
language sql stable security definer set search_path = public, pg_temp
as $$ select e.titulo from public.eventos e where e.id = p_evento and e.activo; $$;

-- La persona logueada llegó por el link de este evento. Devuelve: ok | propio | invalido
create or replace function public.registrar_invitacion_evento(p_evento uuid)
returns text
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_creador uuid;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then raise exception 'Usuario sin registro completo'; end if;
  if p_evento is null or not exists (select 1 from public.eventos e where e.id = p_evento and e.activo) then return 'invalido'; end if;
  select e.creado_por into v_creador from public.eventos e where e.id = p_evento;
  if v_creador = v_uid then return 'propio'; end if;
  insert into public.evento_invitaciones (usuario_id, evento_id) values (v_uid, p_evento) on conflict do nothing;
  return 'ok';
end $$;

revoke all on function public.evento_titulo_publico(uuid), public.registrar_invitacion_evento(uuid) from public, anon;
grant execute on function public.evento_titulo_publico(uuid) to anon, authenticated;
grant execute on function public.registrar_invitacion_evento(uuid) to authenticated;

-- ---------- Mis eventos: ahora también los eventos a los que me invitaron ----------
drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (
  id uuid, titulo text, descripcion text, fecha_inicio timestamp, fecha_fin timestamp, con_hora boolean,
  lugar text, direccion text, barrio text, precio_texto text, url text, origen text,
  estado text, intereses text[], anotados integer,
  aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean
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
  mios as (
    select pi.interes from public.perfil_intereses pi, ult
     where pi.usuario_id = v_uid and pi.guardado_en = ult.t and pi.nivel in ('habitual', 'interesa')
  ),
  resp as (
    select distinct on (er.evento_id) er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id = v_uid
     order by er.evento_id, er.guardado_en desc, er.id desc
  ),
  cuenta as (
    select t.evento_id, count(*)::int as n
      from (select distinct on (er.usuario_id, er.evento_id) er.usuario_id, er.evento_id, er.respuesta
              from public.evento_respuestas er
             order by er.usuario_id, er.evento_id, er.guardado_en desc, er.id desc) t
     where t.respuesta = 'me_anoto'
     group by t.evento_id
  ),
  inv as (   -- eventos a los que me invitaron por link
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  base as (
    select e.*,
           exists (select 1 from inv where inv.evento_id = e.id) as fue_invitado,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id), '{}'::text[]) as cats,
           coalesce(c.n, 0) as n_anotados
      from public.eventos e
      left join resp r on r.evento_id = e.id
      left join cuenta c on c.evento_id = e.id
     where e.activo and e.pais = v_pais
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide, b.n_anotados,
         b.aforo, b.ambiente, b.cosas_a_saber, b.cats, (b.creado_por = v_uid) as es_mio, b.fue_invitado
    from base b
   where b.resp_actual = 'me_anoto'
      or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado))
   order by (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

revoke all on function public.mis_eventos() from public, anon;
grant execute on function public.mis_eventos() to authenticated;

-- >>>>>>>>>> 14_registro_simplificado.sql <<<<<<<<<<
-- ============================================================
-- 14 · Registro simplificado para quienes llegan por el link de un evento
-- Idempotente (se puede correr más de una vez). Correr DESPUÉS de 13.
--
-- Quien crea su cuenta desde el link de un evento entra directo a la app (solo la creación de cuenta)
-- y completa el resto del perfil después, cuando quiera. Mientras tanto no recibe eventos propuestos
-- por intereses, pero sí ve el evento al que lo invitaron.
--
-- El marcador solo lo puede poner el servidor, y solo si la persona todavía no empezó el registro
-- completo y tiene una invitación a un evento.
-- ============================================================

alter table public.usuarios add column if not exists registro_simple boolean not null default false;

create or replace function public.marcar_registro_simplificado()
returns boolean
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); n int;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if exists (select 1 from public.perfil_motivacion where usuario_id = v_uid) then return false; end if;   -- ya empezó el registro completo
  if not exists (select 1 from public.evento_invitaciones where usuario_id = v_uid) then return false; end if;  -- no llegó por un evento
  update public.usuarios set registro_simple = true where id = v_uid;
  get diagnostics n = row_count;
  return n > 0;
end $$;

revoke all on function public.marcar_registro_simplificado() from public, anon;
grant execute on function public.marcar_registro_simplificado() to authenticated;

-- >>>>>>>>>> 15_celular_registrado.sql <<<<<<<<<<
-- ============================================================
-- 15 · Avisar si un celular ya tiene cuenta (para no crear cuentas duplicadas)
-- Idempotente. Correr DESPUÉS de 14.
--
-- Lo usa la pantalla "Creá tu cuenta": cuando alguien escribe un celular que ya está registrado,
-- se le ofrece ingresar en lugar de crear otra cuenta. Devuelve solo true/false.
-- Es lo mismo que ya se podía deducir intentando crear la cuenta; cuando sumemos verificación
-- del celular por SMS/WhatsApp, esto deja de ser necesario.
-- ============================================================

create or replace function public.celular_registrado(p_celular text)
returns boolean
language sql stable security definer set search_path = public, auth, pg_temp
as $$
  select exists (select 1 from public.usuarios u where u.celular = trim(p_celular))
      or exists (select 1 from auth.users a where a.phone = ltrim(trim(p_celular), '+'));
$$;

revoke all on function public.celular_registrado(text) from public;
grant execute on function public.celular_registrado(text) to anon, authenticated;

-- >>>>>>>>>> 16_invitaciones_siempre_visibles.sql <<<<<<<<<<
-- ============================================================
-- 16 · Las invitaciones por link siempre se ven
-- Idempotente. Correr DESPUÉS de 15.
--
-- Cambios:
--  * Un evento al que te invitaron por link aparece en "Mis eventos" aunque sea de otro país.
--  * Si volvés a abrir el link de un evento que habías descartado ("No me interesa"), vuelve a aparecer
--    como pendiente para que puedas decidir de nuevo.
-- ============================================================

create or replace function public.registrar_invitacion_evento(p_evento uuid)
returns text
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_creador uuid; v_ult text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then raise exception 'Usuario sin registro completo'; end if;
  if p_evento is null or not exists (select 1 from public.eventos e where e.id = p_evento and e.activo) then return 'invalido'; end if;
  select e.creado_por into v_creador from public.eventos e where e.id = p_evento;
  if v_creador = v_uid then return 'propio'; end if;
  insert into public.evento_invitaciones (usuario_id, evento_id) values (v_uid, p_evento) on conflict do nothing;
  select er.respuesta into v_ult from public.evento_respuestas er
   where er.usuario_id = v_uid and er.evento_id = p_evento order by er.guardado_en desc, er.id desc limit 1;
  if v_ult = 'no_me_interesa' then
    insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, p_evento, 'pendiente');
  end if;
  return 'ok';
end $$;

revoke all on function public.registrar_invitacion_evento(uuid) from public, anon;
grant execute on function public.registrar_invitacion_evento(uuid) to authenticated;

drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (
  id uuid, titulo text, descripcion text, fecha_inicio timestamp, fecha_fin timestamp, con_hora boolean,
  lugar text, direccion text, barrio text, precio_texto text, url text, origen text,
  estado text, intereses text[], anotados integer,
  aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean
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
  mios as (
    select pi.interes from public.perfil_intereses pi, ult
     where pi.usuario_id = v_uid and pi.guardado_en = ult.t and pi.nivel in ('habitual', 'interesa')
  ),
  resp as (
    select distinct on (er.evento_id) er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id = v_uid
     order by er.evento_id, er.guardado_en desc, er.id desc
  ),
  cuenta as (
    select t.evento_id, count(*)::int as n
      from (select distinct on (er.usuario_id, er.evento_id) er.usuario_id, er.evento_id, er.respuesta
              from public.evento_respuestas er
             order by er.usuario_id, er.evento_id, er.guardado_en desc, er.id desc) t
     where t.respuesta = 'me_anoto'
     group by t.evento_id
  ),
  inv as (   -- eventos a los que me invitaron por link
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  base as (
    select e.*,
           exists (select 1 from inv where inv.evento_id = e.id) as fue_invitado,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id), '{}'::text[]) as cats,
           coalesce(c.n, 0) as n_anotados
      from public.eventos e
      left join resp r on r.evento_id = e.id
      left join cuenta c on c.evento_id = e.id
     where e.activo
       and (e.pais = v_pais or exists (select 1 from inv where inv.evento_id = e.id))
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide, b.n_anotados,
         b.aforo, b.ambiente, b.cosas_a_saber, b.cats, (b.creado_por = v_uid) as es_mio, b.fue_invitado
    from base b
   where b.resp_actual = 'me_anoto'
      or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado))
   order by (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

revoke all on function public.mis_eventos() from public, anon;
grant execute on function public.mis_eventos() to authenticated;

notify pgrst, 'reload schema';
