-- ============================================================
-- 38 · Mi círculo: intereses en común
-- Idempotente. Correr DESPUÉS de 37.
--
-- mi_circulo_con_intereses(): mi círculo (vínculos aceptados) y, de cada persona, los intereses que tenemos
-- en común (la última selección de intereses de cada una; no cuentan los marcados "no me interesa"), con el nombre ya listo y en el orden del catálogo.
-- Solo se muestran los intereses compartidos: nunca los que la otra persona tiene y yo no.
-- ============================================================
create or replace function public.mi_circulo_con_intereses()
returns table (usuario_id uuid, nombre text, apellido text, desde timestamptz, en_comun text[])
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  with mios as (
    select pi.interes from public.perfil_intereses pi
     where pi.usuario_id = v_uid and pi.nivel <> 'no_interesa'
       and pi.guardado_en = (select max(x.guardado_en) from public.perfil_intereses x where x.usuario_id = v_uid)
  ), gente as (
    select u.id as uid, u.nombre, u.apellido, v.respondido_en
      from public.circulo_vinculos v
      join public.usuarios u on u.id = case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
  )
  select g.uid, g.nombre, g.apellido, g.respondido_en,
         coalesce((
           select array_agg(i.nombre order by i.orden, i.nombre)
             from public.perfil_intereses pi
             join mios m on m.interes = pi.interes
             join public.intereses i on i.clave = pi.interes and i.activo
            where pi.usuario_id = g.uid and pi.nivel <> 'no_interesa'
              and pi.guardado_en = (select max(x.guardado_en) from public.perfil_intereses x where x.usuario_id = g.uid)
         ), '{}'::text[])
    from gente g
   order by g.nombre, g.apellido;
end $$;

revoke all on function public.mi_circulo_con_intereses() from public, anon;
grant execute on function public.mi_circulo_con_intereses() to authenticated;
