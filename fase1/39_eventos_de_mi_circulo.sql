-- ============================================================
-- 39 · Eventos a los que van mis wemigos
-- Idempotente. Correr DESPUÉS de 38.
--
-- mis_eventos(p_incluir_circulo boolean default false): con true, además de lo de siempre trae los eventos futuros a los que
-- se anotó alguien de mi círculo y que yo puedo ver (puede_ver_evento) y cuya participación esa persona me deja ver,
-- aunque no coincidan con mis intereses. Sin argumentos se comporta igual que antes.
-- ============================================================
drop function if exists public.mis_eventos();
create function public.mis_eventos(p_incluir_circulo boolean default false) RETURNS TABLE(id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text, finalizado boolean, visibilidad text, mi_participacion text)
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
  del_circulo as (   -- eventos a los que van personas de mi círculo (solo si se pide)
    select distinct c.evento_id from public.circulo_en_eventos() c where p_incluir_circulo
  ),
  candidatos as (
    select r.evento_id from resp r where r.respuesta = 'me_anoto'
    union select inv.evento_id from inv
    union select dc.evento_id from del_circulo dc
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
           exists (select 1 from del_circulo dc where dc.evento_id = e.id) as va_circulo,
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
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado or b.por_circulo or b.va_circulo))))
      or (b.cancelado_en is not null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and b.fue_invitado)))
   order by (b.cancelado_en is not null) asc,
            (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

revoke all on function public.mis_eventos(boolean) from public, anon;
grant execute on function public.mis_eventos(boolean) to authenticated;
