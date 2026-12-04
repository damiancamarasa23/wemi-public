\i _ayuda.sql
-- INVITACIONES A UN EVENTO: link, visibilidad entre países, reinvitación, cancelado, registro simplificado
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  ev uuid; f date := current_date + 4; r record;
begin
  perform pg_temp.como(C);
  ev := public.crear_evento('Cumple de Cris', 'Torta', f, '21:00', null, 'Casa', array[]::text[], null, null, null, null);

  -- un visitante puede ver el título (para la pantalla de bienvenida), no más
  perform pg_temp.como_visitante();
  perform pg_temp.ok(public.evento_titulo_publico(ev) = 'Cumple de Cris', 'el visitante ve el título del evento');
  perform pg_temp.ok(public.evento_titulo_publico('00000000-0000-0000-0000-000000000000') is null, 'evento inexistente = nada');

  -- quien lo creó no se invita a sí mismo
  perform pg_temp.como(C);
  perform pg_temp.ok(public.registrar_invitacion_evento(ev) = 'propio', 'el creador queda como "propio"');
  perform pg_temp.ok(public.registrar_invitacion_evento('00000000-0000-0000-0000-000000000000') = 'invalido', 'evento inexistente = inválido');

  -- Ana (AR) llega por el link: sin intereses en común, igual lo ve "invitado"
  perform pg_temp.como(A);
  perform pg_temp.intereses(array['cine']);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'sin invitación no lo ve (no hay interés en común)');
  perform pg_temp.ok(public.registrar_invitacion_evento(ev) = 'ok', 'Ana se registra por el link');
  perform pg_temp.ok((select invitado and estado = 'pendiente' from public.mis_eventos() where id = ev), 'Ana lo ve como invitada, pendiente');
  perform pg_temp.ok(public.registrar_invitacion_evento(ev) = 'ok', 'abrir el link dos veces no rompe nada');

  -- Beto (ES) también lo ve, aunque el evento sea de otro país
  perform pg_temp.como(B);
  perform pg_temp.ok(public.registrar_invitacion_evento(ev) = 'ok', 'Beto se registra por el link');
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = ev and invitado), 'el invitado ve el evento aunque sea de otro país');

  -- si descartó el evento y vuelve a abrir el link, reaparece
  perform public.responder_evento(ev, 'no_me_interesa');
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'descartado desaparece');
  perform public.registrar_invitacion_evento(ev);
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = ev and estado = 'pendiente'), 'al reabrir el link vuelve a aparecer');

  -- un evento cancelado ya no recibe invitados
  perform pg_temp.como(C); perform public.cancelar_evento(ev);
  perform pg_temp.admin();
  insert into auth.users (id, phone) values ('dddddddd-0000-0000-0000-000000000004', '5491100000004');
  perform pg_temp.como('dddddddd-0000-0000-0000-000000000004');
  perform public.crear_usuario('Dani','D','+5491100000004','35-44','AR','CABA','X',true);
  perform pg_temp.ok(public.registrar_invitacion_evento(ev) = 'invalido', 'a un evento cancelado no se puede entrar por link');

  -- registro simplificado: Dani llegó por un evento y no hizo el registro completo
  perform pg_temp.como(C);
  ev := public.crear_evento('Otro', 'x', f, null, null, 'L', array[]::text[], null, null, null, null);
  perform pg_temp.como('dddddddd-0000-0000-0000-000000000004');
  perform public.registrar_invitacion_evento(ev);
  perform pg_temp.ok(public.marcar_registro_simplificado(), 'se marca el registro simplificado');
  perform pg_temp.ok((select registro_simple from public.usuarios where id = 'dddddddd-0000-0000-0000-000000000004'), 'queda marcado');
  -- ...pero no si ya empezó el registro completo
  perform pg_temp.como(A);
  perform public.guardar_motivacion(array['conocer_gente','reconectar','afianzar','probar_cosas']);
  perform public.registrar_invitacion_evento(ev);
  perform pg_temp.ok(public.marcar_registro_simplificado() = false, 'con registro completo empezado no se marca');
end $$;
select 'OK 03_invitaciones_evento' as resultado;
