-- ============================================================
-- 31 · Eventos pasados consultables
-- Idempotente. Correr DESPUÉS de 30.
--
--  * mis_eventos() ya no devuelve los eventos finalizados (pasan a "Eventos pasados").
--  * mis_eventos_pasados(): eventos finalizados o con fecha ya vencida a los que la persona se sumó
--    (o que organizó), incluidos los cancelados. Solo lectura: sin celulares ni comentarios de otras personas.
--    Quien contestó "No asistí" no lo ve, ni quien quitó de su lista un evento que organizó y se canceló.
-- ============================================================

create or replace function public.mis_eventos()
returns table (id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text, finalizado boolean)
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
  inv as (
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  candidatos as (
    select r.evento_id from resp r where r.respuesta = 'me_anoto'
    union select inv.evento_id from inv
    union select ei.evento_id from public.evento_intereses ei
           join public.eventos ev on ev.id = ei.evento_id
          where ei.interes in (select interes from mios)
            and ev.creado_por is null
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

create or replace function public.mis_eventos_pasados()
returns table (id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, url text, organizador text, es_mio boolean, cancelado boolean, cancelado_motivo text, finalizado boolean, anotados integer, mi_puntaje smallint)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_hoy date := (now() at time zone 'America/Argentina/Buenos_Aires')::date;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  with resp as (
    select distinct on (er.evento_id) er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id = v_uid
     order by er.evento_id, er.guardado_en desc, er.id desc
  )
  select e.id, e.titulo, e.descripcion, e.fecha_inicio, e.fecha_fin, e.con_hora, e.lugar, e.direccion, e.barrio, e.url,
         o.nombre, (e.creado_por = v_uid), (e.cancelado_en is not null), e.cancelado_motivo, (e.finalizado_en is not null),
         (select count(*)::int from public.usuarios u where public.esta_anotada(e.id, u.id)),
         f.puntaje
    from public.eventos e
    join resp r on r.evento_id = e.id
    left join public.usuarios o on o.id = e.creado_por
    left join public.evento_feedback f on f.evento_id = e.id and f.usuario_id = v_uid
   where e.activo
     and (e.finalizado_en is not null or coalesce(e.fecha_fin, e.fecha_inicio)::date < v_hoy)
     and (r.respuesta = 'me_anoto' or (e.creado_por = v_uid and r.respuesta <> 'no_me_interesa'))
     and coalesce(f.asistio, true)
   order by coalesce(e.fecha_fin, e.fecha_inicio) desc nulls last, e.titulo
   limit 100;
end $$;

revoke all on function public.mis_eventos(), public.mis_eventos_pasados() from public, anon;
grant execute on function public.mis_eventos(), public.mis_eventos_pasados() to authenticated;
