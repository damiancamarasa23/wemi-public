-- ============================================================
-- 35 · El feedback de un evento se da una sola vez
-- Idempotente. Correr DESPUÉS de 34.
--
-- guardar_feedback ya no permite corregir: si la persona ya dio su devolución sobre ese evento,
-- rechaza el segundo intento ("Ya diste tu devolución sobre este evento").
-- La app muestra un agradecimiento cuando se vuelve a abrir el link de pedido de feedback.
-- ============================================================
create or replace function public.guardar_feedback(p_evento uuid, p_asistio boolean, p_puntaje integer default null, p_comentario text default null) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_coment text := nullif(btrim(coalesce(p_comentario, '')), '');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if p_asistio is null then raise exception 'Contanos si fuiste al evento'; end if;
  if not exists (select 1 from public.eventos e
                  where e.id = p_evento and e.activo and e.finalizado_en is not null and e.creado_por <> v_uid)
     or not public.esta_anotada(p_evento, v_uid) then
    raise exception 'No podés dar feedback sobre este evento';
  end if;
  if exists (select 1 from public.evento_feedback f where f.evento_id = p_evento and f.usuario_id = v_uid) then
    raise exception 'Ya diste tu devolución sobre este evento';
  end if;
  if p_asistio then
    if p_puntaje is null or p_puntaje not between 1 and 5 then raise exception 'Elegí un puntaje del 1 al 5'; end if;
    if v_coment is not null and char_length(v_coment) > 1000 then raise exception 'El comentario es demasiado largo (máximo 1000 letras)'; end if;
  else
    p_puntaje := null; v_coment := null;
  end if;
  insert into public.evento_feedback (evento_id, usuario_id, asistio, puntaje, comentario)
  values (p_evento, v_uid, p_asistio, p_puntaje::smallint, v_coment);
end $$;

revoke all on function public.guardar_feedback(uuid, boolean, integer, text) from public, anon;
grant execute on function public.guardar_feedback(uuid, boolean, integer, text) to authenticated;
