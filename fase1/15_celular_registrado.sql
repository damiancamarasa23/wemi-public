-- ============================================================
-- 15 · Avisar si un celular ya tiene cuenta (para no crear cuentas duplicadas)
-- Idempotente. Correr DESPUÉS de 14.
--
-- Lo usa la pantalla "Creá tu cuenta": cuando alguien escribe un celular que ya está registrado,
-- se le ofrece ingresar en lugar de crear otra cuenta. Devuelve solo true/false.
-- Es lo mismo que ya se podía deducir intentando crear la cuenta; cuando sumemos verificación
-- del celular por SMS/WhatsApp, esto deja de ser necesario.
-- ============================================================

create or replace function public.celular_registrado(p_celular text)
returns boolean
language sql stable security definer set search_path = public, auth, pg_temp
as $$
  select exists (select 1 from public.usuarios u where u.celular = trim(p_celular))
      or exists (select 1 from auth.users a where a.phone = ltrim(trim(p_celular), '+'));
$$;

revoke all on function public.celular_registrado(text) from public;
grant execute on function public.celular_registrado(text) to anon, authenticated;
