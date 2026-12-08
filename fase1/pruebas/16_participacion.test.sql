\i _ayuda.sql
-- QUIÉN PUEDE VER QUE VOY A UN EVENTO
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  D uuid := 'dddddddd-0000-0000-0000-000000000004';
  f date := current_date + 3; cod text; v uuid; e_todo uuid; e_cir uuid; r record;
begin
  -- círculos: Ana–Cris y Cris–Beto. Dani no está en ningún círculo.
  perform pg_temp.como(A); cod := public.obtener_codigo_invitacion();
  perform pg_temp.como(C); perform public.registrar_invitacion(cod);
  select vinculo_id into v from public.invitaciones_pendientes(); perform public.responder_invitacion(v, true);
  cod := public.obtener_codigo_invitacion();
  perform pg_temp.como(B); perform public.registrar_invitacion(cod);
  select vinculo_id into v from public.invitaciones_pendientes(); perform public.responder_invitacion(v, true);
  perform pg_temp.admin();
  insert into auth.users (id, phone) values (D, '5491100000004') on conflict do nothing;
  perform pg_temp.como(D); perform public.crear_usuario('Dani', 'Ruiz', '+5491100000004', '35-44', 'AR', 'CABA', 'Flores', true);
  perform pg_temp.intereses(array['cine']);
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);
  perform pg_temp.como(A); perform pg_temp.intereses(array['cine']);

  e_todo := public.crear_evento('Abierto', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'todo_wemi');
  e_cir  := public.crear_evento('De círculo', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'circulo');

  -- Cris comparte con todos; Dani solo con su círculo (que está vacío)
  perform pg_temp.como(C); perform public.responder_evento(e_todo, 'me_anoto', 'todos');
  perform pg_temp.como(D); perform public.responder_evento(e_todo, 'me_anoto', 'circulo');

  perform pg_temp.como(D);
  perform pg_temp.ok((select count(*) from public.participantes_visibles(e_todo)) = 2, 'Dani ve a Ana (organiza) y a Cris (todos)');
  perform pg_temp.como(C);
  perform pg_temp.ok(not exists (select 1 from public.participantes_visibles(e_todo) where nombre = 'Dani'), 'Cris no ve a Dani: solo su círculo');
  perform pg_temp.ok(exists (select 1 from public.participantes_visibles(e_todo) where es_organizador), 'Cris ve a quien organiza');
  perform pg_temp.como(A);
  perform pg_temp.ok((select count(*) from public.participantes_visibles(e_todo)) = 2, 'quien organiza ve a todas las personas anotadas');

  -- no puede ser más amplio que el evento
  perform pg_temp.como(C);
  perform pg_temp.falla(format($q$ select public.responder_evento('%s', 'me_anoto', 'todos') $q$, e_cir), 'más amplia');
  perform pg_temp.falla(format($q$ select public.responder_evento('%s', 'me_anoto', 'amigos') $q$, e_cir), 'Elegí quién');
  perform public.responder_evento(e_cir, 'me_anoto', 'circulo');

  -- sin indicar el nivel se conserva el anterior; la persona puede cambiarlo y la lista se actualiza
  perform pg_temp.como(C); perform public.responder_evento(e_todo, 'me_anoto');
  perform pg_temp.ok((select mi_participacion from public.mis_eventos() where id = e_todo) = 'todos', 'se conserva el nivel anterior');
  perform public.responder_evento(e_todo, 'me_anoto', 'creador');
  perform pg_temp.como(D);
  perform pg_temp.ok(not exists (select 1 from public.participantes_visibles(e_todo) where nombre = 'Cris'), 'con "solo quien organiza", Dani ya no ve a Cris');
  perform pg_temp.como(A);
  perform pg_temp.ok(exists (select 1 from public.participantes_visibles(e_todo) where nombre = 'Cris'), 'quien organiza sigue viéndola');

  -- el círculo no ve a quien eligió "solo quien organiza"... salvo que organice
  perform pg_temp.ok((select count(*) from public.circulo_en_eventos() where evento_id = e_todo) >= 1, 'la organizadora ve a Cris en circulo_en_eventos');
end $$;

select pg_sleep(0.1);
do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  D uuid := 'dddddddd-0000-0000-0000-000000000004'; e_cc uuid; f date := current_date + 3;
begin
  perform pg_temp.como(A);
  e_cc := public.crear_evento('Círculo de círculo', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'circulo_de_circulo');
  -- Cris (en el círculo de Ana) se suma compartiendo con círculo de círculo
  perform pg_temp.como(C); perform public.responder_evento(e_cc, 'me_anoto', 'circulo_de_circulo');
  -- Beto es del círculo de Cris: con acceso por el link, la ve
  perform pg_temp.como(B); perform public.registrar_invitacion_evento(e_cc);
  perform pg_temp.ok(exists (select 1 from public.participantes_visibles(e_cc) where nombre = 'Cris'), 'Beto (círculo de Cris) ve a Cris');
  -- Dani entra por el link: no es del círculo de Cris ni de sus wemigos
  perform pg_temp.como(D); perform public.registrar_invitacion_evento(e_cc);
  perform pg_temp.ok(not exists (select 1 from public.participantes_visibles(e_cc) where nombre = 'Cris'), 'Dani no ve a Cris');
  -- sin acceso al evento no se ve a nadie
  perform pg_temp.admin(); update public.eventos set visibilidad = 'invitados' where id = e_cc; delete from public.evento_invitaciones where usuario_id = D;
  perform pg_temp.como(D);
  perform pg_temp.ok((select count(*) from public.participantes_visibles(e_cc)) = 0, 'sin acceso al evento no se ve a nadie');
  perform pg_temp.como_visitante();
  perform pg_temp.falla(format($q$ select * from public.participantes_visibles('%s') $q$, e_cc), 'permission denied');
end $$;
select 'OK 16_participacion' as resultado;
