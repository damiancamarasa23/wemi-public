-- ============================================================
-- 22 · Los eventos que crea una persona se ven solo con invitación
-- Idempotente. Correr DESPUÉS de 21.
--
--  * mis_eventos(): un evento creado por una persona (creado_por no nulo) ya NO le aparece a otra por tener un interés
--    en común. Lo ven: quien lo creó, quien llegó por su link (evento_invitaciones) y quien ya se había anotado.
--    Los eventos importados (sin organizador) siguen apareciendo por intereses en común, como antes.
--  * organizador_del_evento() y circulo_en_eventos(): mismo criterio, para no revelar un evento privado.
--  Quien comparte el link de su evento es quien invita; el link es la invitación.
-- ============================================================

create or replace function public.mis_eventos()
returns table (id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text)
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
  inv as (   -- eventos a los que me invitaron por link
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  candidatos as (   -- los únicos eventos que pueden terminar en la lista (el detalle se calcula solo para ellos)
    select r.evento_id from resp r where r.respuesta = 'me_anoto'
    union select inv.evento_id from inv
    union select ei.evento_id from public.evento_intereses ei
           join public.eventos ev on ev.id = ei.evento_id
          where ei.interes in (select interes from mios)
            and ev.creado_por is null          -- los eventos de una persona se ven solo con invitación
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
           0 as n_anotados
      from public.eventos e
      join candidatos cand on cand.evento_id = e.id
      left join resp r on r.evento_id = e.id
     where e.activo
       and (e.pais = v_pais or exists (select 1 from inv where inv.evento_id = e.id))
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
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
         (b.cancelado_en is not null) as cancelado, b.cancelado_motivo
    from base b
   where (b.cancelado_en is null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado))))
      or (b.cancelado_en is not null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and b.fue_invitado)))
   order by (b.cancelado_en is not null) asc,
            (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

create or replace function public.organizador_del_evento(p_evento uuid)
returns table (nombre text, en_mi_circulo boolean, es_mio boolean)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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
     and (e.creado_por = v_uid
          or exists (select 1 from public.evento_invitaciones ei where ei.evento_id = e.id and ei.usuario_id = v_uid));
end $$;

create or replace function public.circulo_en_eventos()
returns table (evento_id uuid, usuario_id uuid, nombre text, apellido text)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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
     and (e.creado_por is null or e.creado_por = v_uid
          or exists (select 1 from public.evento_invitaciones ei where ei.evento_id = e.id and ei.usuario_id = v_uid))
   order by u.nombre, u.apellido;
end $$;

revoke all on function public.mis_eventos(), public.organizador_del_evento(uuid), public.circulo_en_eventos() from public, anon;
grant execute on function public.mis_eventos(), public.organizador_del_evento(uuid), public.circulo_en_eventos() to authenticated;
