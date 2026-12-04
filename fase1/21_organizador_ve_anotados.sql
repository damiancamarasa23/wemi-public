-- ============================================================
-- 21 · Quien organiza un evento ve quiénes van, y quien se suma sabe que será visible
-- Idempotente. Correr DESPUÉS de 20.
--
--  * anotados_de_mi_evento(evento): solo para quien creó el evento. Devuelve nombre y apellido de cada persona
--    anotada (sin celular ni foto) y si es de su círculo. No incluye a quien organiza.
--  * organizador_del_evento(evento): para quien está por sumarse. Devuelve el nombre de pila de quien organiza,
--    si esa persona ya está en su círculo y si el evento es suyo. Sin filas si el evento no tiene organizador
--    (eventos importados) o si la persona no puede ver ese evento. La app lo usa para mostrar el aviso antes de sumarse.
-- ============================================================

create or replace function public.anotados_de_mi_evento(p_evento uuid)
returns table (usuario_id uuid, nombre text, apellido text, del_circulo boolean)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = v_uid) then
    raise exception 'Solo quien organiza el evento puede ver quiénes van';
  end if;
  return query
  with ult as (
    select distinct on (er.usuario_id) er.usuario_id, er.respuesta
      from public.evento_respuestas er
     where er.evento_id = p_evento
     order by er.usuario_id, er.guardado_en desc, er.id desc
  ),
  mios as (
    select case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end as otro
      from public.circulo_vinculos v
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
  )
  select u.id, u.nombre, u.apellido, (u.id in (select otro from mios))
    from ult
    join public.usuarios u on u.id = ult.usuario_id
   where ult.respuesta = 'me_anoto' and u.id <> v_uid
   order by u.nombre, u.apellido;
end $$;

create or replace function public.organizador_del_evento(p_evento uuid)
returns table (nombre text, en_mi_circulo boolean, es_mio boolean)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_pais text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  return query
  select o.nombre,
         exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado'
                    and v.usuario_a = least(v_uid, o.id) and v.usuario_b = greatest(v_uid, o.id)),
         (o.id = v_uid)
    from public.eventos e
    join public.usuarios o on o.id = e.creado_por
   where e.id = p_evento and e.activo
     and (e.pais = v_pais
          or exists (select 1 from public.evento_invitaciones ei where ei.evento_id = e.id and ei.usuario_id = v_uid));
end $$;

revoke all on function public.anotados_de_mi_evento(uuid), public.organizador_del_evento(uuid) from public, anon;
grant execute on function public.anotados_de_mi_evento(uuid), public.organizador_del_evento(uuid) to authenticated;

notify pgrst, 'reload schema';
