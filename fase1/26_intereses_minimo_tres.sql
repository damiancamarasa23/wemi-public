-- ============================================================
-- 26 · Intereses: alcanza con contestar al menos 3 actividades
-- Idempotente. Correr DESPUÉS de 25.
--
-- guardar_intereses(p_niveles): antes exigía contestar todas las actividades activas. Ahora exige contestar al menos 3
-- (cualquier nivel cuenta, también "No me interesa"); las que no se contestan simplemente no se guardan.
-- Siguen sin aceptarse actividades inexistentes o desactivadas.
-- ============================================================

create or replace function public.guardar_intereses(p_niveles jsonb) returns integer
language plpgsql security definer set search_path = public, pg_temp
as $$
declare n int; ahora timestamptz := now();
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_niveles is null or jsonb_typeof(p_niveles) <> 'object' then
    raise exception 'Formato inválido';
  end if;
  if exists (select 1 from jsonb_each(p_niveles) e
             where e.value is null or jsonb_typeof(e.value) <> 'string'
                or e.value #>> '{}' not in ('habitual', 'interesa', 'no_interesa')) then
    raise exception 'Opción inválida';
  end if;
  if exists (select 1 from jsonb_object_keys(p_niveles) k
             where not exists (select 1 from public.intereses i where i.clave = k and i.activo)) then
    raise exception 'Alguna actividad no existe o no está activa';
  end if;
  if (select count(*) from jsonb_object_keys(p_niveles)) < 3 then
    raise exception 'Contestá sobre al menos 3 actividades';
  end if;
  insert into public.perfil_intereses (usuario_id, interes, nivel, habitual, favorito, guardado_en)
  select auth.uid(), e.key, e.value #>> '{}', (e.value #>> '{}') = 'habitual', false, ahora
    from jsonb_each(p_niveles) e;
  get diagnostics n = row_count;
  return n;
end $$;

revoke all on function public.guardar_intereses(jsonb) from public, anon;
grant execute on function public.guardar_intereses(jsonb) to authenticated;
