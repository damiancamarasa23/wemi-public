-- ============================================================
-- 09 · Contador de personas anotadas en cada evento
-- Idempotente. Reemplaza mis_eventos() agregando la columna "anotados":
-- cuántas personas tienen hoy como última respuesta "me_anoto" en ese evento.
-- Es solo un número: no se expone quiénes son.
-- (Hoy cuenta a todas las personas de la plataforma; más adelante puede limitarse al círculo.)
-- ============================================================
drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (
  id uuid, titulo text, descripcion text, fecha_inicio timestamp, fecha_fin timestamp, con_hora boolean,
  lugar text, direccion text, barrio text, precio_texto text, url text, origen text,
  estado text, intereses text[], anotados integer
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
  cuenta as (   -- personas cuya última respuesta a cada evento es "me_anoto"
    select t.evento_id, count(*)::int as n
      from (select distinct on (er.usuario_id, er.evento_id) er.usuario_id, er.evento_id, er.respuesta
              from public.evento_respuestas er
             order by er.usuario_id, er.evento_id, er.guardado_en desc, er.id desc) t
     where t.respuesta = 'me_anoto'
     group by t.evento_id
  ),
  base as (
    select e.*,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide,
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
         b.coincide, b.n_anotados
    from base b
   where b.resp_actual = 'me_anoto'
      or (b.resp_actual = 'pendiente' and cardinality(b.coincide) > 0)
   order by (b.resp_actual = 'me_anoto') desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

revoke all on function public.mis_eventos() from public, anon;
grant execute on function public.mis_eventos() to authenticated;
