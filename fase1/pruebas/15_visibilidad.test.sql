\i _ayuda.sql
-- VISIBILIDAD DE LOS EVENTOS PROPIOS
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  f date := current_date + 3; cod text; v uuid; e_inv uuid; e_cir uuid; e_cc uuid; e_todo uuid;
begin
  -- círculos: Ana–Cris y Cris–Beto (Beto NO está en el círculo de Ana)
  perform pg_temp.como(A); cod := public.obtener_codigo_invitacion();
  perform pg_temp.como(C); perform public.registrar_invitacion(cod);
  select vinculo_id into v from public.invitaciones_pendientes(); perform public.responder_invitacion(v, true);
  cod := public.obtener_codigo_invitacion();
  perform pg_temp.como(B); perform public.registrar_invitacion(cod);
  select vinculo_id into v from public.invitaciones_pendientes(); perform public.responder_invitacion(v, true);

  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);
  perform pg_temp.como(B); perform pg_temp.intereses(array['cine']);
  perform pg_temp.como(A); perform pg_temp.intereses(array['cine']);
  e_inv  := public.crear_evento('Solo invitados', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null);
  e_cir  := public.crear_evento('Mi círculo', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'circulo');
  e_cc   := public.crear_evento('Círculo de círculo', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'circulo_de_circulo');
  e_todo := public.crear_evento('Todo Wemi', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'todo_wemi');
  perform pg_temp.falla($q$ select public.crear_evento('Mal', 'x', current_date + 3, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'publico') $q$, 'Elegí quién');

  -- el valor por defecto es "solo invitados"
  perform pg_temp.admin();
  perform pg_temp.ok((select visibilidad from public.eventos where id = e_inv) = 'invitados', 'por defecto, solo invitados');

  -- Cris (en el círculo de Ana)
  perform pg_temp.como(C);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = e_inv), 'Cris no ve el de solo invitados');
  perform pg_temp.falla(format($q$ select public.responder_evento('%s', 'me_anoto') $q$, e_inv), 'no está abierto');
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = e_cir), 'Cris ve el de círculo');
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = e_cc), 'Cris ve el de círculo de círculo');
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = e_todo), 'Cris ve el de todo Wemi (comparte interés)');
  perform public.responder_evento(e_cir, 'me_anoto');

  -- Beto (ES, en el círculo de Cris pero no en el de Ana)
  perform pg_temp.admin();
  perform pg_temp.ok(not public.puede_ver_evento(e_cir, B), 'Beto no accede al de círculo de Ana');
  perform pg_temp.ok(public.puede_ver_evento(e_cc, B), 'Beto accede al de círculo de círculo');
  perform pg_temp.ok(not public.puede_ver_evento(e_todo, B), 'Beto (otro país) no accede al de todo Wemi');
  perform pg_temp.ok(not public.puede_ver_evento(e_inv, B), 'Beto no accede al de solo invitados');
  perform pg_temp.como(B);
  perform pg_temp.falla(format($q$ select public.responder_evento('%s', 'me_anoto') $q$, e_cir), 'no está abierto');

  -- invitar por link funciona siempre
  perform public.registrar_invitacion_evento(e_inv);
  perform pg_temp.admin();
  perform pg_temp.ok(public.puede_ver_evento(e_inv, B), 'con la invitación por link, Beto accede');

  -- cambiar la visibilidad desde la edición
  perform pg_temp.como(A);
  perform public.editar_evento(e_inv, 'Solo invitados', 'x', f, '20:00'::time, null::time, 'Cine', array['cine'], null::int, null::jsonb, null::text[], null::numeric, 'circulo');
  perform pg_temp.ok((public.evento_editable(e_inv)->>'visibilidad') = 'circulo', 'la edición cambia la visibilidad');
  perform public.editar_evento(e_inv, 'Solo invitados', 'x', f, '20:00'::time, null::time, 'Cine', array['cine'], null::int, null::jsonb, null::text[], null::numeric);
  perform pg_temp.ok((public.evento_editable(e_inv)->>'visibilidad') = 'circulo', 'sin indicarla, se mantiene');
  perform pg_temp.falla(format($q$ select public.editar_evento('%s', 'x', 'x', current_date + 3, '20:00'::time, null::time, 'Cine', array['cine'], null::int, null::jsonb, null::text[], null::numeric, 'otra') $q$, e_inv), 'Elegí quién');
  perform pg_temp.como(C);
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = e_inv), 'tras abrirlo al círculo, Cris lo ve');

  -- la organizadora y su círculo se ven entre sí
  perform pg_temp.ok((select count(*) from public.organizador_del_evento(e_cir)) = 1, 'Cris puede ver quién organiza');
end $$;

select pg_sleep(0.1);
-- Cambia los intereses de Cris (en otra transacción, para no chocar con la clave de guardado)
do $$
declare C uuid := 'cccccccc-0000-0000-0000-000000000003'; e_cir uuid; e_todo uuid;
begin
  perform pg_temp.admin();
  select id into e_cir from public.eventos where titulo = 'Mi círculo';
  select id into e_todo from public.eventos where titulo = 'Todo Wemi';
  perform pg_temp.como(C); perform pg_temp.intereses(array['teatro']);
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = e_cir), 'círculo: se ve aunque no coincidan los intereses');
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = e_todo), 'todo Wemi: sin interés en común no aparece');
end $$;
select 'OK 15_visibilidad' as resultado;
