-- ============================================================
-- 23 · Motivos para sumarse a Wemi: se marcan, no se ordenan
-- Idempotente. Correr DESPUÉS de 22.
--
-- guardar_motivacion(p_orden): antes exigía ordenar los 4 motivos. Ahora recibe los que la persona marcó
-- (de 1 a 4, sin repetir). `posicion` queda solo como número de fila (1..n) y no significa importancia.
-- La app manda la lista de motivos marcados; la vista mi_perfil sigue devolviéndolos en ese orden.
-- ============================================================

create or replace function public.guardar_motivacion(p_orden text[]) returns integer
language plpgsql security definer set search_path = public, pg_temp
as $$
declare n int;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_orden is null or cardinality(p_orden) < 1 or cardinality(p_orden) > 4
     or (select count(distinct x) from unnest(p_orden) x) <> cardinality(p_orden) then
    raise exception 'Hay que marcar entre 1 y 4 motivos, sin repetir';
  end if;
  insert into public.perfil_motivacion (usuario_id, motivo, posicion)
  select auth.uid(), x::motivacion, i::smallint from unnest(p_orden) with ordinality as t(x, i);
  get diagnostics n = row_count;
  return n;
end $$;

revoke all on function public.guardar_motivacion(text[]) from public, anon;
grant execute on function public.guardar_motivacion(text[]) to authenticated;
