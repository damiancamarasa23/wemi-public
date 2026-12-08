-- ============================================================
-- 34 · Quién puede ver que voy a un evento
-- Idempotente. Correr DESPUÉS de 33.
--
-- Al sumarse a un evento, cada persona elige quién puede ver que va (evento_respuestas.visibilidad_participacion):
--   todos               todas las personas con acceso al evento
--   circulo_de_circulo  su círculo y el círculo de cada una de esas personas
--   circulo             su círculo
--   creador             solo quien organiza
-- No puede ser más amplio que el alcance del evento: en un evento "tus wemigos" no existe "todos";
-- en uno "wemigos de wemigos" no existe "todos". Quien organiza siempre ve a todas las personas anotadas.
-- Quien se sumó antes de este script queda en "circulo" (lo que ya veía su círculo).
-- Quien va nunca depende de esto para ver el evento: solo cambia quién ve su nombre en la lista de asistentes.
--
--  a_dos_pasos(a, b)                         misma persona, mismo círculo o círculo de círculo (interna)
--  nivel_participacion(evento, persona)      el nivel vigente de esa persona (interna)
--  puede_ver_participacion(evento, quien va, quien mira)   la regla, en un solo lugar (interna)
--  responder_evento(evento, respuesta, participacion)
--  participantes_visibles(evento)            quiénes van, según lo que cada uno permite
--  mis_eventos()                             devuelve además `visibilidad` y `mi_participacion`
--  circulo_en_eventos / asistentes_para_conectar   respetan lo que cada persona permite
-- ============================================================

alter table public.evento_respuestas add column if not exists visibilidad_participacion text
  check (visibilidad_participacion in ('todos', 'circulo_de_circulo', 'circulo', 'creador'));

create or replace function public.a_dos_pasos(p_a uuid, p_b uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp
as $$
  select p_a = p_b or public.en_circulo(p_a, p_b)
      or exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado' and p_a in (v.usuario_a, v.usuario_b)
                    and public.en_circulo(case when v.usuario_a = p_a then v.usuario_b else v.usuario_a end, p_b));
$$;

create or replace function public.nivel_participacion(p_evento uuid, p_usuario uuid) returns text
language sql stable security definer set search_path = public, pg_temp
as $$
  select coalesce((select er.visibilidad_participacion from public.evento_respuestas er
                    where er.evento_id = p_evento and er.usuario_id = p_usuario and er.respuesta = 'me_anoto'
                    order by er.guardado_en desc, er.id desc limit 1), 'circulo');
$$;

create or replace function public.puede_ver_participacion(p_evento uuid, p_asistente uuid, p_mira uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp
as $$
  select p_mira = p_asistente
      or exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = p_mira)
      or (public.puede_ver_evento(p_evento, p_mira)
          and (exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = p_asistente)
               or case public.nivel_participacion(p_evento, p_asistente)
                    when 'todos' then true
                    when 'circulo_de_circulo' then public.a_dos_pasos(p_asistente, p_mira)
                    when 'circulo' then public.en_circulo(p_asistente, p_mira)
                    else false end));
$$;
revoke all on function public.a_dos_pasos(uuid, uuid), public.nivel_participacion(uuid, uuid), public.puede_ver_participacion(uuid, uuid, uuid) from public, anon, authenticated;

-- puede_ver_evento usa a_dos_pasos para "wemigos de wemigos"
create or replace function public.puede_ver_evento(p_evento uuid, p_usuario uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.eventos e
     where e.id = p_evento and e.activo
       and (e.creado_por is null
            or e.creado_por = p_usuario
            or exists (select 1 from public.evento_invitaciones ei where ei.evento_id = e.id and ei.usuario_id = p_usuario)
            or (e.visibilidad = 'todo_wemi' and e.pais = (select u.pais from public.usuarios u where u.id = p_usuario))
            or (e.visibilidad in ('circulo', 'circulo_de_circulo') and public.en_circulo(e.creado_por, p_usuario))
            or (e.visibilidad = 'circulo_de_circulo' and public.a_dos_pasos(e.creado_por, p_usuario))));
$$;
revoke all on function public.puede_ver_evento(uuid, uuid) from public, anon, authenticated;

drop function if exists public.responder_evento(uuid, text);
create function public.responder_evento(p_evento uuid, p_respuesta text, p_participacion text DEFAULT NULL) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_aforo integer; v_cancelado boolean; v_finalizado boolean; v_actual text; v_n integer; v_vis text; v_creador uuid; v_part text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_respuesta is null or p_respuesta not in ('me_anoto', 'no_me_interesa', 'pendiente') then
    raise exception 'Respuesta inválida';
  end if;
  select e.aforo, e.cancelado_en is not null, e.finalizado_en is not null into v_aforo, v_cancelado, v_finalizado from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if p_respuesta = 'me_anoto' and not public.puede_ver_evento(p_evento, v_uid) then raise exception 'Este evento no está abierto para vos'; end if;
  if p_respuesta = 'me_anoto' then
    select e.visibilidad, e.creado_por into v_vis, v_creador from public.eventos e where e.id = p_evento;
    v_part := coalesce(p_participacion, public.nivel_participacion(p_evento, v_uid));
    if v_part not in ('todos', 'circulo_de_circulo', 'circulo', 'creador') then raise exception 'Elegí quién puede ver que vas a participar'; end if;
    if v_creador is distinct from v_uid
       and ((v_part = 'todos' and v_vis in ('circulo_de_circulo', 'circulo')) or (v_part = 'circulo_de_circulo' and v_vis = 'circulo')) then
      raise exception 'Esa opción es más amplia que el alcance del evento';
    end if;
  end if;
  if v_cancelado and p_respuesta = 'me_anoto' then raise exception 'El evento fue cancelado'; end if;
  if v_finalizado and p_respuesta in ('me_anoto', 'pendiente') then raise exception 'El evento ya finalizó'; end if;

  if p_respuesta = 'me_anoto' and v_aforo is not null then
    select er.respuesta into v_actual from public.evento_respuestas er
     where er.usuario_id = v_uid and er.evento_id = p_evento order by er.guardado_en desc, er.id desc limit 1;
    if v_actual is distinct from 'me_anoto' then
      select count(*) into v_n from (
        select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
         where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
       where t.respuesta = 'me_anoto';
      if v_n >= v_aforo then raise exception 'El evento ya está completo'; end if;
    end if;
  end if;
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta, visibilidad_participacion)
  values (v_uid, p_evento, p_respuesta, case when p_respuesta = 'me_anoto' then v_part end);
end $$;

create or replace function public.circulo_en_eventos() RETURNS TABLE(evento_id uuid, usuario_id uuid, nombre text, apellido text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  with mios as (
    select case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end as otro
      from public.circulo_vinculos v
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
  ),
  ult as (
    select distinct on (er.usuario_id, er.evento_id) er.usuario_id, er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id in (select otro from mios)
     order by er.usuario_id, er.evento_id, er.guardado_en desc, er.id desc
  )
  select ult.evento_id, u.id, u.nombre, u.apellido
    from ult
    join public.usuarios u on u.id = ult.usuario_id
    join public.eventos e on e.id = ult.evento_id
   where ult.respuesta = 'me_anoto'
     and e.activo and e.cancelado_en is null
     and (e.fecha_inicio is null and e.fecha_fin is null
          or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
     and public.puede_ver_evento(e.id, v_uid)
     and public.puede_ver_participacion(ult.evento_id, ult.usuario_id, v_uid)
   order by u.nombre, u.apellido;
end $$;

create or replace function public.asistentes_para_conectar(p_evento uuid) RETURNS TABLE(usuario_id uuid, nombre text, apellido text, celular text, es_organizador boolean)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.evento_feedback f
                  join public.eventos e on e.id = f.evento_id
                 where f.evento_id = p_evento and f.usuario_id = v_uid and f.asistio and e.finalizado_en is not null)
     or not public.esta_anotada(p_evento, v_uid) then
    return;   -- solo quien se sumó y contestó "Asistí"
  end if;
  return query
  select u.id, u.nombre, u.apellido, u.celular, (u.id = e.creado_por)
    from public.eventos e
    join public.usuarios u on public.esta_anotada(e.id, u.id)
   where e.id = p_evento and u.id <> v_uid
     and public.puede_ver_participacion(e.id, u.id, v_uid)
     and not exists (select 1 from public.circulo_vinculos v
                      where v.usuario_a = least(v_uid, u.id) and v.usuario_b = greatest(v_uid, u.id))   -- ya en el círculo o con invitación hecha
     and not exists (select 1 from public.evento_feedback f2
                      where f2.evento_id = e.id and f2.usuario_id = u.id and not f2.asistio)         -- dijo que no fue
   order by (u.id = e.creado_por) desc, u.nombre, u.apellido;
end $$;

drop function if exists public.mis_eventos();
create function public.mis_eventos() RETURNS TABLE(id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text, finalizado boolean, visibilidad text, mi_participacion text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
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
  inv as (
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  candidatos as (
    select r.evento_id from resp r where r.respuesta = 'me_anoto'
    union select inv.evento_id from inv
    union select ei.evento_id from public.evento_intereses ei
           join public.eventos ev on ev.id = ei.evento_id
          where ei.interes in (select interes from mios)
            and (ev.creado_por is null or (ev.visibilidad = 'todo_wemi' and ev.pais = v_pais))
    union select ev.id from public.eventos ev
           where ev.creado_por is not null and ev.activo and ev.finalizado_en is null and ev.pais = v_pais
             and ev.visibilidad in ('circulo', 'circulo_de_circulo') and public.puede_ver_evento(ev.id, v_uid)
  ),
  base as (
    select e.*,
           exists (select 1 from inv where inv.evento_id = e.id) as fue_invitado,
           (e.creado_por is not null and e.visibilidad in ('circulo', 'circulo_de_circulo')) as por_circulo,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id), '{}'::text[]) as cats
      from public.eventos e
      join candidatos cand on cand.evento_id = e.id
      left join resp r on r.evento_id = e.id
     where e.activo and e.finalizado_en is null
       and (e.pais = v_pais or exists (select 1 from inv where inv.evento_id = e.id))
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date
            or (e.creado_por = v_uid and e.cancelado_en is null))   -- quien organiza sigue viendo su evento ya pasado, para darlo por finalizado
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.cancelado_en is not null then 'cancelado' when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide,
         (select count(*)::int from (
            select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
             where er.evento_id = b.id
             order by er.usuario_id, er.guardado_en desc, er.id desc) t
           where t.respuesta = 'me_anoto') as anotados,
         b.aforo, b.ambiente, b.cosas_a_saber, b.cats, (b.creado_por = v_uid) as es_mio, b.fue_invitado,
         (b.cancelado_en is not null) as cancelado, b.cancelado_motivo,
         false as finalizado, b.visibilidad, public.nivel_participacion(b.id, v_uid)
    from base b
   where (b.cancelado_en is null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado or b.por_circulo))))
      or (b.cancelado_en is not null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and b.fue_invitado)))
   order by (b.cancelado_en is not null) asc,
            (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

create or replace function public.participantes_visibles(p_evento uuid)
returns table (usuario_id uuid, nombre text, apellido text, es_organizador boolean, del_circulo boolean)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  select u.id, u.nombre, u.apellido, (u.id = e.creado_por), public.en_circulo(v_uid, u.id)
    from public.eventos e
    join public.usuarios u on public.esta_anotada(e.id, u.id)
   where e.id = p_evento and e.activo and u.id <> v_uid
     and public.puede_ver_evento(e.id, v_uid)
     and public.puede_ver_participacion(e.id, u.id, v_uid)
   order by (u.id = e.creado_por) desc, public.en_circulo(v_uid, u.id) desc, u.nombre, u.apellido;
end $$;

revoke all on function public.responder_evento(uuid, text, text), public.mis_eventos(), public.participantes_visibles(uuid),
  public.circulo_en_eventos(), public.asistentes_para_conectar(uuid) from public, anon;
grant execute on function public.responder_evento(uuid, text, text), public.mis_eventos(), public.participantes_visibles(uuid),
  public.circulo_en_eventos(), public.asistentes_para_conectar(uuid) to authenticated;
