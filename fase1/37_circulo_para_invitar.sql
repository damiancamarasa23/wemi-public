-- ============================================================
-- 37 · Mi círculo con celular, para invitar a un evento directo por WhatsApp
-- Idempotente. Correr DESPUÉS de 36.
--
-- circulo_para_invitar(): las personas de mi círculo (vínculos aceptados) con su celular.
-- La app lo usa en "Invitar a Wemigos" para abrir WhatsApp con el mensaje listo hacia cada una.
-- ============================================================
create or replace function public.circulo_para_invitar()
returns table (usuario_id uuid, nombre text, apellido text, celular text)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
    select u.id, u.nombre, u.apellido, u.celular
      from public.circulo_vinculos v
      join public.usuarios u on u.id = case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
     order by u.nombre, u.apellido;
end $$;

revoke all on function public.circulo_para_invitar() from public, anon;
grant execute on function public.circulo_para_invitar() to authenticated;
