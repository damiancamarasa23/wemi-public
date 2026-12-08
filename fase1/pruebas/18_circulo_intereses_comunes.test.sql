\i _ayuda.sql
-- MI CÍRCULO: intereses en común
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  cod_a text; v uuid; r record;
begin
  perform pg_temp.como(A); cod_a := public.obtener_codigo_invitacion();
  perform pg_temp.intereses(array['cine', 'senderismo', 'juegos_mesa']);
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine', 'juegos_mesa']);
  perform public.registrar_invitacion(cod_a);
  perform pg_temp.ok((select count(*) from public.mi_circulo_con_intereses()) = 0, 'pendiente: no figura en el círculo');
  select vinculo_id into v from public.invitaciones_pendientes();
  perform public.responder_invitacion(v, true);

  select * into r from public.mi_circulo_con_intereses();
  perform pg_temp.ok(r.nombre = 'Ana' and cardinality(r.en_comun) = 2, 'Cris y Ana comparten 2 intereses');
  perform pg_temp.ok('Cine' = any(r.en_comun) and 'Juegos de mesa o cartas' = any(r.en_comun), 'nombres legibles');
  perform pg_temp.ok(not ('Senderismo y naturaleza' = any(r.en_comun)), 'no aparecen los que solo tiene una');

  -- Ana cambia: ya no le interesa el cine → queda solo uno en común (cuenta la última selección)
  perform pg_temp.admin();
  insert into public.perfil_intereses (usuario_id, interes, nivel, habitual, favorito, guardado_en)
  select A, i.clave, case when i.clave in ('senderismo', 'juegos_mesa') then 'habitual' else 'no_interesa' end,
         i.clave in ('senderismo', 'juegos_mesa'), false, now() + interval '1 minute'
    from public.intereses i where i.activo;
  perform pg_temp.como(C);
  select * into r from public.mi_circulo_con_intereses();
  perform pg_temp.ok(cardinality(r.en_comun) = 1 and r.en_comun[1] = 'Juegos de mesa o cartas', 'cuenta la última selección y no los "no me interesa"');

  perform pg_temp.como_visitante();
  perform pg_temp.falla($q$ select * from public.mi_circulo_con_intereses() $q$, 'permission denied');
end $$;
select 'OK 18_circulo_intereses_comunes' as resultado;
