-- ============================================================
-- 14 · Registro simplificado para quienes llegan por el link de un evento
-- Idempotente (se puede correr más de una vez). Correr DESPUÉS de 13.
--
-- Quien crea su cuenta desde el link de un evento entra directo a la app (solo la creación de cuenta)
-- y completa el resto del perfil después, cuando quiera. Mientras tanto no recibe eventos propuestos
-- por intereses, pero sí ve el evento al que lo invitaron.
--
-- El marcador solo lo puede poner el servidor, y solo si la persona todavía no empezó el registro
-- completo y tiene una invitación a un evento.
-- ============================================================

alter table public.usuarios add column if not exists registro_simple boolean not null default false;

create or replace function public.marcar_registro_simplificado()
returns boolean
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); n int;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if exists (select 1 from public.perfil_motivacion where usuario_id = v_uid) then return false; end if;   -- ya empezó el registro completo
  if not exists (select 1 from public.evento_invitaciones where usuario_id = v_uid) then return false; end if;  -- no llegó por un evento
  update public.usuarios set registro_simple = true where id = v_uid;
  get diagnostics n = row_count;
  return n > 0;
end $$;

revoke all on function public.marcar_registro_simplificado() from public, anon;
grant execute on function public.marcar_registro_simplificado() to authenticated;
