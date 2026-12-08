\i _ayuda.sql
-- FINALIZAR EVENTO, FEEDBACK Y CONECTAR ENTRE ASISTENTES
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  ev uuid; r record; f date := current_date + 3; cod_a text; v uuid;
begin
  perform pg_temp.como(A); perform pg_temp.intereses(array['cine']);
  ev := public.crear_evento('Peli', 'Cine', f, '22:00', null, 'Cine', array['cine'], null, null, null, null);
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);
  perform public.registrar_invitacion_evento(ev);
  perform public.responder_evento(ev, 'me_anoto');

  -- antes de finalizar no hay feedback
  perform pg_temp.como(A);
  perform pg_temp.falla(format($q$ select * from public.participantes_para_feedback('%s') $q$, ev), 'Primero tenés que dar por finalizado');
  perform pg_temp.como(C);
  perform pg_temp.falla(format($q$ select public.finalizar_evento('%s') $q$, ev), 'Solo quien creó');
  perform pg_temp.falla(format($q$ select public.guardar_feedback('%s', true, 5, null) $q$, ev), 'No podés dar feedback');

  -- finalizar
  perform pg_temp.como(A);
  perform public.finalizar_evento(ev);
  perform public.finalizar_evento(ev);
  perform pg_temp.ok((select finalizado from public.mis_eventos_pasados() where id = ev), 'Ana ve su evento como finalizado');
  perform pg_temp.falla(format($q$ select public.cancelar_evento('%s', null) $q$, ev), 'ya finalizó');

  -- Ana ve nombre y celular de quien se sumó, sin respuesta todavía
  select * into r from public.participantes_para_feedback(ev);
  perform pg_temp.ok(r.nombre = 'Cris' and r.celular is not null and r.respondio = false, 'Ana ve a Cris con celular, sin respuesta');

  -- el evento finalizado ya no se ve ni se cambia para los demás
  perform pg_temp.como(C);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'Cris ya no lo ve en su lista principal');
  perform pg_temp.falla(format($q$ select public.responder_evento('%s', 'pendiente') $q$, ev), 'ya finalizó');

  -- Cris contesta
  perform pg_temp.ok((select organizador from public.evento_para_feedback(ev)) = 'Ana', 'Cris ve quién organizó');
  perform pg_temp.falla(format($q$ select public.guardar_feedback('%s', true, null, null) $q$, ev), 'puntaje');
  perform pg_temp.falla(format($q$ select public.guardar_feedback('%s', true, 6, null) $q$, ev), 'puntaje');
  perform public.guardar_feedback(ev, true, 5, 'Excelente');
  perform pg_temp.ok((select puntaje from public.evento_para_feedback(ev)) = 5, 'queda guardada la respuesta');
  perform pg_temp.falla(format($q$ select public.guardar_feedback('%s', true, 1, 'Otra') $q$, ev), 'Ya diste tu devolución');
  perform pg_temp.ok((select puntaje from public.evento_para_feedback(ev)) = 5, 'el segundo intento no cambia nada');

  perform pg_temp.como(A);
  select * into r from public.participantes_para_feedback(ev);
  perform pg_temp.ok(r.respondio and r.asistio and r.puntaje = 5 and r.comentario = 'Excelente', 'Ana ve lo que contestó Cris');

  -- conectar: Cris fue; ve a Ana (organiza y está anotada), no a sí misma
  perform pg_temp.como(C);
  select * into r from public.asistentes_para_conectar(ev);
  perform pg_temp.ok(r.nombre = 'Ana' and r.es_organizador and r.celular is not null, 'Cris puede invitar a conectar a Ana');
  perform pg_temp.ok((select count(*) from public.asistentes_para_conectar(ev)) = 1, 'no figura Cris mismo');

  -- quien no contestó "Asistí" no ve a nadie
  perform pg_temp.como(A);
  perform pg_temp.ok((select count(*) from public.asistentes_para_conectar(ev)) = 0, 'Ana no se sumó ni contestó: no ve a nadie');

  -- si Cris y Ana ya tienen vínculo (aunque sea pendiente), no se ofrece de nuevo
  cod_a := public.obtener_codigo_invitacion();
  perform pg_temp.como(C); perform public.registrar_invitacion(cod_a);
  perform pg_temp.ok((select count(*) from public.asistentes_para_conectar(ev)) = 0, 'con vínculo existente no se ofrece');

  -- "No asistí" borra puntaje y comentario
  reset role; delete from public.evento_feedback where evento_id = ev and usuario_id = C; perform pg_temp.como(C);
  perform public.guardar_feedback(ev, false, 5, 'x');
  perform pg_temp.como(A);
  select * into r from public.participantes_para_feedback(ev);
  perform pg_temp.ok(r.respondio and r.asistio = false and r.puntaje is null and r.comentario is null, 'No asistí no guarda puntaje ni comentario');
  perform pg_temp.como(C);
  perform pg_temp.ok((select count(*) from public.asistentes_para_conectar(ev)) = 0, 'quien no asistió no ve a nadie');

  -- sin sesión no hay acceso
  perform pg_temp.como_visitante();
  perform pg_temp.falla(format($q$ select * from public.participantes_para_feedback('%s') $q$, ev), 'permission denied');
  perform pg_temp.falla(format($q$ select public.guardar_feedback('%s', true, 3, null) $q$, ev), 'permission denied');
end $$;
select 'OK 13_feedback' as resultado;
