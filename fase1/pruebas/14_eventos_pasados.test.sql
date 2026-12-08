\i _ayuda.sql
-- EVENTOS PASADOS
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  ev uuid; ev2 uuid; r record; f date := current_date + 3;
begin
  perform pg_temp.como(A); perform pg_temp.intereses(array['cine']);
  ev := public.crear_evento('Peli', 'Cine', f, '22:00', null, 'Cine', array['cine'], null, null, null, null);
  ev2 := public.crear_evento('Otra', 'Cine', f, '22:00', null, 'Cine', array['cine'], null, null, null, null);
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);
  perform public.registrar_invitacion_evento(ev); perform public.responder_evento(ev, 'me_anoto');
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos_pasados()), 'un evento futuro no es pasado');

  -- finalizado: sale de mis_eventos de Ana y entra en pasados de Ana y Cris
  perform pg_temp.como(A); perform public.finalizar_evento(ev);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'finalizado ya no está en mis_eventos');
  select * into r from public.mis_eventos_pasados() where id = ev;
  perform pg_temp.ok(r.es_mio and r.finalizado and r.organizador = 'Ana' and r.finalizado_en > now() - interval '1 minute', 'Ana lo ve en pasados, con la fecha de cierre');
  perform pg_temp.ok(r.feedback_pendientes = 1, 'a Ana le falta el feedback de Cris');
  perform pg_temp.como(C);
  select * into r from public.mis_eventos_pasados() where id = ev;
  perform pg_temp.ok(not r.es_mio and r.finalizado and r.anotados = 2 and r.feedback_pendientes is null, 'Cris lo ve en pasados');

  -- con "No asistí" desaparece; con "Asistí" muestra el puntaje
  perform public.guardar_feedback(ev, true, 4, 'ok');
  perform pg_temp.ok((select mi_puntaje from public.mis_eventos_pasados() where id = ev) = 4, 'muestra mi puntaje');
  perform pg_temp.como(A);
  perform pg_temp.ok((select feedback_pendientes from public.mis_eventos_pasados() where id = ev) = 0, 'cuando Cris contesta, a Ana no le falta nadie');
  perform pg_temp.como(C);
  perform pg_temp.admin(); delete from public.evento_feedback where evento_id = ev; perform pg_temp.como(C);
  perform public.guardar_feedback(ev, false, null, null);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos_pasados() where id = ev), 'No asistí lo saca');

  -- evento vencido sin finalizar y cancelado vencido
  perform pg_temp.admin();
  update public.eventos set fecha_inicio = current_date - 2, fecha_fin = null where id = ev2;
  perform pg_temp.como(A);
  perform pg_temp.ok((select count(*) from public.mis_eventos_pasados() where id = ev2) = 1, 'vencido sin finalizar entra en pasados');
  perform pg_temp.ok(exists (select 1 from public.mis_eventos() where id = ev2), 'pero el organizador aún puede finalizarlo');
  perform pg_temp.como_visitante();
  perform pg_temp.falla($q$ select * from public.mis_eventos_pasados() $q$, 'permission denied');
end $$;
select 'OK 14_eventos_pasados' as resultado;
