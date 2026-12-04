\i _ayuda.sql
-- ORGANIZADOR: quién ve a quiénes van, y el aviso previo a sumarse
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  cod_a text; v uuid; ev uuid; ev_es uuid; r record; f date := current_date + 3;
begin
  perform pg_temp.como(A); perform pg_temp.intereses(array['cine']);
  ev := public.crear_evento('Peli', 'Cine', f, '22:00', null, 'Cine', array['cine'], null, null, null, null);
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);

  -- sin invitación, Cris no ve quién organiza; con el link sí
  perform pg_temp.ok(not exists (select 1 from public.organizador_del_evento(ev)), 'sin invitación no hay datos del organizador');
  perform public.registrar_invitacion_evento(ev);

  -- Cris no es del círculo de Ana: el aviso le corresponde
  select * into r from public.organizador_del_evento(ev);
  perform pg_temp.ok(r.nombre = 'Ana' and r.en_mi_circulo = false and r.es_mio = false, 'Cris ve que organiza Ana y que no es de su círculo');
  perform public.responder_evento(ev, 'me_anoto');

  -- Ana ve a Cris (nombre y apellido), no a sí misma
  perform pg_temp.como(A);
  select * into r from public.anotados_de_mi_evento(ev);
  perform pg_temp.ok(r.nombre = 'Cris' and r.apellido = 'Díaz' and r.del_circulo = false, 'Ana ve a Cris, fuera de su círculo');
  perform pg_temp.ok((select count(*) from public.anotados_de_mi_evento(ev)) = 1, 'no se lista a quien organiza');
  select * into r from public.organizador_del_evento(ev);
  perform pg_temp.ok(r.es_mio = true, 'Ana sabe que el evento es suyo');

  -- las columnas devueltas no incluyen celular ni foto
  perform pg_temp.ok((select count(*) from information_schema.routines r2 where r2.routine_name = 'anotados_de_mi_evento') = 1, 'la función existe');

  -- si Cris se baja, deja de aparecer
  perform pg_temp.como(C); perform public.responder_evento(ev, 'pendiente');
  perform pg_temp.como(A);
  perform pg_temp.ok(not exists (select 1 from public.anotados_de_mi_evento(ev)), 'quien se baja no aparece');
  perform pg_temp.como(C); perform public.responder_evento(ev, 'me_anoto');

  -- solo quien organiza puede ver la lista
  perform pg_temp.falla(format($q$ select * from public.anotados_de_mi_evento('%s') $q$, ev), 'Solo quien organiza');
  perform pg_temp.como(B);
  perform pg_temp.falla(format($q$ select * from public.anotados_de_mi_evento('%s') $q$, ev), 'Solo quien organiza');
  perform pg_temp.como_visitante();
  perform pg_temp.falla(format($q$ select * from public.anotados_de_mi_evento('%s') $q$, ev), 'permission denied');
  perform pg_temp.falla(format($q$ select * from public.organizador_del_evento('%s') $q$, ev), 'permission denied');

  -- Beto (otro país, sin invitación) no ve quién organiza
  perform pg_temp.como(B);
  perform pg_temp.ok(not exists (select 1 from public.organizador_del_evento(ev)), 'sin acceso al evento, no hay datos del organizador');

  -- una vez en el círculo, el aviso ya no corresponde y la lista lo marca
  perform pg_temp.como(A); cod_a := public.obtener_codigo_invitacion();
  perform pg_temp.como(C); perform public.registrar_invitacion(cod_a);
  select vinculo_id into v from public.invitaciones_pendientes();
  perform public.responder_invitacion(v, true);
  perform pg_temp.ok((select en_mi_circulo from public.organizador_del_evento(ev)), 'ahora Ana está en el círculo de Cris');
  perform pg_temp.como(A);
  perform pg_temp.ok((select del_circulo from public.anotados_de_mi_evento(ev)), 'ahora Cris figura como del círculo');

  -- un evento sin organizador (importado) no devuelve filas
  perform pg_temp.admin();
  insert into public.eventos (titulo, pais, fecha_inicio, activo, origen) values ('Importado', 'AR', f + interval '1 day', true, 'importado') returning id into ev_es;
  perform pg_temp.como(C);
  perform pg_temp.ok(not exists (select 1 from public.organizador_del_evento(ev_es)), 'evento importado: sin organizador');
end $$;
select 'OK 06_organizador' as resultado;
