\i _ayuda.sql
-- CÍRCULO PARA INVITAR: mi círculo con celular
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  cod_a text; v uuid;
begin
  perform pg_temp.como(A); cod_a := public.obtener_codigo_invitacion();
  perform pg_temp.ok((select count(*) from public.circulo_para_invitar()) = 0, 'sin círculo, lista vacía');
  perform pg_temp.como(C); perform public.registrar_invitacion(cod_a);
  perform pg_temp.ok((select count(*) from public.circulo_para_invitar()) = 0, 'una invitación pendiente no cuenta');
  select vinculo_id into v from public.invitaciones_pendientes();
  perform public.responder_invitacion(v, true);
  perform pg_temp.ok((select count(*) from public.circulo_para_invitar()) = 1, 'Cris ve a Ana');
  perform pg_temp.como(A);
  perform pg_temp.ok((select nombre from public.circulo_para_invitar()) = 'Cris' and (select celular from public.circulo_para_invitar()) is not null, 'Ana ve a Cris con su celular');
  perform pg_temp.como(B);
  perform pg_temp.ok((select count(*) from public.circulo_para_invitar()) = 0, 'Beto, sin vínculos, no ve a nadie');
  perform pg_temp.como_visitante();
  perform pg_temp.falla($q$ select * from public.circulo_para_invitar() $q$, 'permission denied');
end $$;
select 'OK 17_circulo_para_invitar' as resultado;
