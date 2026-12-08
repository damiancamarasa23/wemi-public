\i _ayuda.sql
-- EVENTOS A LOS QUE VAN MIS WEMIGOS
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; C uuid := 'cccccccc-0000-0000-0000-000000000003'; D uuid := 'dddddddd-0000-0000-0000-000000000004';
  f date := current_date + 3; cod text; v uuid; ev uuid;
begin
  -- Ana y Cris son wemigas. Dani organiza un evento abierto de cine; a Ana no le interesa el cine.
  perform pg_temp.como(A); cod := public.obtener_codigo_invitacion();
  perform pg_temp.intereses(array['senderismo']);
  perform pg_temp.como(C); perform public.registrar_invitacion(cod);
  select vinculo_id into v from public.invitaciones_pendientes(); perform public.responder_invitacion(v, true);
  perform pg_temp.intereses(array['cine']);
  perform pg_temp.admin();
  insert into auth.users (id, phone) values (D, '5491100000004') on conflict do nothing;
  perform pg_temp.como(D); perform public.crear_usuario('Dani', 'Ruiz', '+5491100000004', '35-44', 'AR', 'CABA', 'Flores', true);
  perform pg_temp.intereses(array['cine']);
  ev := public.crear_evento('Peli abierta', 'x', f, '20:00', null, 'Cine', array['cine'], null, null, null, null, 'todo_wemi');

  perform pg_temp.como(A);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'sin pedirlo, Ana no ve el evento (no coincide con sus intereses)');
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos(true) where id = ev), 'nadie de su círculo va todavía');

  perform pg_temp.como(C); perform public.responder_evento(ev, 'me_anoto', 'circulo');
  perform pg_temp.como(A);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'mis_eventos() sigue igual');
  perform pg_temp.ok((select estado from public.mis_eventos(true) where id = ev) = 'pendiente', 'con el círculo, Ana ve el evento al que va Cris');

  -- si Cris lo deja solo para quien organiza, Ana no se entera
  perform pg_temp.admin();
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta, visibilidad_participacion, guardado_en)
  values (C, ev, 'me_anoto', 'creador', now() + interval '1 minute');
  perform pg_temp.como(A);
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos(true) where id = ev), 'si Cris no comparte su participación, no aparece');
end $$;
select 'OK 19_eventos_de_mi_circulo' as resultado;
