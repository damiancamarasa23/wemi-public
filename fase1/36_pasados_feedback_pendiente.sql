-- ============================================================
-- 36 · Eventos pasados: cuántas personas faltan por dar feedback
-- Idempotente. Correr DESPUÉS de 35.
--
-- mis_eventos_pasados() suma la columna feedback_pendientes: para quien organiza, la cantidad de personas anotadas
-- (sin contar a quien organiza) que todavía no dieron su devolución. Para el resto de las personas es null.
-- La app usa esa cantidad para dejar de mostrar el evento en "Pedí feedback de tus eventos recientes" cuando ya no falta nadie.
-- ============================================================
drop function if exists public.mis_eventos_pasados();
create function public.mis_eventos_pasados()
returns table (id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, url text, organizador text, es_mio boolean, cancelado boolean, cancelado_motivo text, finalizado boolean, finalizado_en timestamptz, anotados integer, mi_puntaje smallint, feedback_pendientes integer)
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
         o.nombre, (e.creado_por = v_uid), (e.cancelado_en is not null), e.cancelado_motivo, (e.finalizado_en is not null), e.finalizado_en,
         (select count(*)::int from public.usuarios u where public.esta_anotada(e.id, u.id)),
         f.puntaje,
         case when e.creado_por = v_uid then
           (select count(*)::int from public.usuarios u
             where u.id <> e.creado_por and public.esta_anotada(e.id, u.id)
               and not exists (select 1 from public.evento_feedback ff where ff.evento_id = e.id and ff.usuario_id = u.id))
         end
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

revoke all on function public.mis_eventos_pasados() from public, anon;
grant execute on function public.mis_eventos_pasados() to authenticated;
