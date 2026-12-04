-- ============================================================
-- 18 · Ver quiénes de mi círculo van a un evento
-- Idempotente. Correr DESPUÉS de 17.
--
-- Devuelve, para cada evento vigente (no cancelado y no pasado), las personas de MI círculo
-- (vínculo aceptado) que están anotadas. Quien acepta sumarse a un círculo ya sabe que las otras personas
-- del círculo ven a qué planes se anota. Nadie fuera del círculo ve estos datos.
-- ============================================================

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
   order by u.nombre, u.apellido;
end $$;

revoke all on function public.circulo_en_eventos() from public, anon;
grant execute on function public.circulo_en_eventos() to authenticated;

notify pgrst, 'reload schema';
