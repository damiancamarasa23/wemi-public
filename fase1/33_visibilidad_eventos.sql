-- ============================================================
-- 33 · Visibilidad de los eventos propios
-- Idempotente. Correr DESPUÉS de 32.
--
-- Quien crea un evento define quién puede verlo y sumarse (eventos.visibilidad):
--   todo_wemi           cualquier persona del mismo país; le aparece a quienes comparten intereses con el evento
--   circulo_de_circulo  el círculo de quien organiza y el círculo de cada una de esas personas
--   circulo             el círculo de quien organiza
--   invitados           solo quienes reciban la invitación (link). Es el valor por defecto.
-- Invitar por link a quien está fuera del círculo funciona siempre, en cualquier nivel.
-- Los eventos importados no cambian. Los eventos propios existentes quedan en "invitados".
--
--  en_circulo(a, b)                     ¿hay un vínculo aceptado entre las dos personas? (interna)
--  puede_ver_evento(evento, persona)    la regla de acceso, en un solo lugar (interna)
--  crear_evento / editar_evento         reciben p_visibilidad
--  responder_evento                     no deja sumarse a quien no tiene acceso
--  mis_eventos / circulo_en_eventos / organizador_del_evento / evento_editable   usan la regla
-- ============================================================

alter table public.eventos add column if not exists visibilidad text not null default 'invitados'
  check (visibilidad in ('todo_wemi', 'circulo_de_circulo', 'circulo', 'invitados'));

create or replace function public.en_circulo(p_a uuid, p_b uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp
as $$
  select exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado' and v.usuario_a = least(p_a, p_b) and v.usuario_b = greatest(p_a, p_b));
$$;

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
            or (e.visibilidad = 'circulo_de_circulo'
                and exists (select 1 from public.circulo_vinculos v
                             where v.estado = 'aceptado' and e.creado_por in (v.usuario_a, v.usuario_b)
                               and public.en_circulo(case when v.usuario_a = e.creado_por then v.usuario_b else v.usuario_a end, p_usuario)))));
$$;
revoke all on function public.en_circulo(uuid, uuid), public.puede_ver_evento(uuid, uuid) from public, anon, authenticated;

drop function if exists public.crear_evento(text, text, date, time without time zone, time without time zone, text, text[], integer, jsonb, text[], numeric);
create function public.crear_evento(p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text DEFAULT 'invitados') RETURNS uuid
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_pais text; v_id uuid; d record; v_vis text := coalesce(p_visibilidad, 'invitados');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  if v_pais is null then raise exception 'Usuario sin registro completo'; end if;

  if v_vis not in ('todo_wemi', 'circulo_de_circulo', 'circulo', 'invitados') then raise exception 'Elegí quién puede ver el evento'; end if;

  select * into d from public.validar_datos_evento(v_pais, p_titulo, p_descripcion, p_fecha, p_hora_inicio, p_hora_fin,
                                                   p_lugar, p_categorias, p_aforo, p_ambiente, p_cosas, p_precio);

  insert into public.eventos (titulo, descripcion, pais, fecha_inicio, fecha_fin, con_hora, lugar, precio_texto, precio,
                              aforo, ambiente, cosas_a_saber, origen, creado_por, visibilidad)
  values (d.titulo, d.descripcion, v_pais, d.inicio, d.fin, p_hora_inicio is not null, d.lugar, d.precio_texto, p_precio,
          p_aforo, d.ambiente, d.cosas, 'propio', v_uid, v_vis)
  returning id into v_id;

  insert into public.evento_intereses (evento_id, interes) select v_id, c from unnest(d.categorias) c;
  -- Quien lo crea queda anotado.
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, v_id, 'me_anoto');
  return v_id;
end $$;

drop function if exists public.editar_evento(uuid, text, text, date, time without time zone, time without time zone, text, text[], integer, jsonb, text[], numeric);
create function public.editar_evento(p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text DEFAULT NULL) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_ev public.eventos%rowtype; v_n integer; d record; v_vis text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into v_ev from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if v_ev.creado_por is distinct from v_uid or v_ev.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  if v_ev.cancelado_en is not null then raise exception 'El evento está cancelado'; end if;
  if v_ev.finalizado_en is not null then raise exception 'El evento ya finalizó'; end if;

  v_vis := coalesce(p_visibilidad, v_ev.visibilidad);
  if v_vis not in ('todo_wemi', 'circulo_de_circulo', 'circulo', 'invitados') then raise exception 'Elegí quién puede ver el evento'; end if;

  select * into d from public.validar_datos_evento(v_ev.pais, p_titulo, p_descripcion, p_fecha, p_hora_inicio, p_hora_fin,
                                                   p_lugar, p_categorias, p_aforo, p_ambiente, p_cosas, p_precio);

  select count(*) into v_n from (
    select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
     where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
   where t.respuesta = 'me_anoto';
  if p_aforo is not null and p_aforo < v_n then
    raise exception 'Ya hay % personas anotadas: el aforo no puede ser menor', v_n;
  end if;

  update public.eventos set titulo = d.titulo, descripcion = d.descripcion, fecha_inicio = d.inicio, fecha_fin = d.fin,
         con_hora = p_hora_inicio is not null, lugar = d.lugar, precio_texto = d.precio_texto, precio = p_precio,
         visibilidad = v_vis, aforo = p_aforo, ambiente = d.ambiente, cosas_a_saber = d.cosas
   where id = p_evento;
  delete from public.evento_intereses where evento_id = p_evento;
  insert into public.evento_intereses (evento_id, interes) select p_evento, c from unnest(d.categorias) c;
end $$;

create or replace function public.responder_evento(p_evento uuid, p_respuesta text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_aforo integer; v_cancelado boolean; v_finalizado boolean; v_actual text; v_n integer;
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
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, p_evento, p_respuesta);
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
   order by u.nombre, u.apellido;
end $$;

create or replace function public.organizador_del_evento(p_evento uuid) RETURNS TABLE(nombre text, en_mi_circulo boolean, es_mio boolean)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  select o.nombre,
         exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado'
                    and v.usuario_a = least(v_uid, o.id) and v.usuario_b = greatest(v_uid, o.id)),
         (o.id = v_uid)
    from public.eventos e
    join public.usuarios o on o.id = e.creado_por
   where e.id = p_evento and e.activo
     and public.puede_ver_evento(e.id, v_uid);
end $$;

create or replace function public.evento_editable(p_evento uuid) RETURNS jsonb
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); e public.eventos%rowtype; v_n integer;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into e from public.eventos x where x.id = p_evento and x.activo;
  if not found or e.creado_por is distinct from v_uid or e.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  select count(*) into v_n from (
    select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
     where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
   where t.respuesta = 'me_anoto';
  return jsonb_build_object(
    'titulo', e.titulo, 'descripcion', e.descripcion, 'lugar', e.lugar,
    'fecha', to_char(e.fecha_inicio, 'YYYY-MM-DD'),
    'hora_inicio', case when e.con_hora then to_char(e.fecha_inicio, 'HH24:MI') end,
    'hora_fin', case when e.fecha_fin is not null then to_char(e.fecha_fin, 'HH24:MI') end,
    'categorias', coalesce((select jsonb_agg(ei.interes) from public.evento_intereses ei where ei.evento_id = e.id), '[]'::jsonb),
    'aforo', e.aforo, 'ambiente', e.ambiente, 'cosas', to_jsonb(e.cosas_a_saber), 'precio', e.precio, 'anotados', v_n, 'visibilidad', e.visibilidad);
end $$;

create or replace function public.mis_eventos() RETURNS TABLE(id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text, finalizado boolean)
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
         false as finalizado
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

revoke all on function
  public.crear_evento(text, text, date, time without time zone, time without time zone, text, text[], integer, jsonb, text[], numeric, text),
  public.editar_evento(uuid, text, text, date, time without time zone, time without time zone, text, text[], integer, jsonb, text[], numeric, text),
  public.responder_evento(uuid, text), public.circulo_en_eventos(), public.organizador_del_evento(uuid),
  public.evento_editable(uuid), public.mis_eventos()
  from public, anon;
grant execute on function
  public.crear_evento(text, text, date, time without time zone, time without time zone, text, text[], integer, jsonb, text[], numeric, text),
  public.editar_evento(uuid, text, text, date, time without time zone, time without time zone, text, text[], integer, jsonb, text[], numeric, text),
  public.responder_evento(uuid, text), public.circulo_en_eventos(), public.organizador_del_evento(uuid),
  public.evento_editable(uuid), public.mis_eventos()
  to authenticated;
