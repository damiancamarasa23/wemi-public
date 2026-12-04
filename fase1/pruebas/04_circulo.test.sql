\i _ayuda.sql
-- CÍRCULO: códigos, invitaciones, aceptar/rechazar, listado y "quiénes de mi círculo van"
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  cod_a text; cod_c text; v uuid; ev uuid; r record; f date := current_date + 3;
begin
  perform pg_temp.como(A); cod_a := public.obtener_codigo_invitacion();
  perform pg_temp.ok(cod_a is not null and length(cod_a) >= 6, 'Ana tiene código');
  perform pg_temp.ok(public.obtener_codigo_invitacion() = cod_a, 'el código no cambia');
  perform pg_temp.como_visitante();
  perform pg_temp.ok(public.nombre_de_quien_invita(cod_a) = 'Ana', 'el visitante ve solo el nombre de pila de quien invita');
  perform pg_temp.ok(public.nombre_de_quien_invita('codigo-que-no-existe') is null, 'código inexistente = nada');

  -- Cris entra con el código de Ana
  perform pg_temp.como(A);
  perform pg_temp.ok(public.registrar_invitacion(cod_a) = 'propio', 'no podés invitarte a vos mismo');
  perform pg_temp.como(C);
  perform pg_temp.ok(public.registrar_invitacion('xxxxxxxxxxxx') = 'invalido', 'código inválido');
  perform pg_temp.ok(public.registrar_invitacion(cod_a) = 'ok', 'Cris usa el código de Ana');
  perform pg_temp.ok(public.registrar_invitacion(cod_a) = 'ya_existe', 'repetirlo no duplica');
  perform pg_temp.ok((select count(*) from public.invitaciones_pendientes()) = 1, 'Cris tiene una invitación pendiente');
  select vinculo_id into v from public.invitaciones_pendientes();   -- (la hace "invitado_por" = Ana, así que Ana no la ve)
  perform pg_temp.como(A);
  perform pg_temp.ok((select count(*) from public.invitaciones_pendientes()) = 0, 'quien invitó no la ve como pendiente');
  perform pg_temp.falla(format($q$ select public.responder_invitacion('%s', true) $q$, v), 'no existe o ya fue respondida');

  -- antes de aceptar, no se ven en eventos
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);
  ev := public.crear_evento('Peli', 'Cine', f, '22:00', null, 'Cine', array['cine'], null, null, null, null);   -- Cris se anota sola
  perform pg_temp.como(A); perform pg_temp.intereses(array['cine']);
  perform pg_temp.ok(not exists (select 1 from public.circulo_en_eventos()), 'sin vínculo aceptado, nadie del círculo');

  -- Cris acepta: ahora Ana ve que Cris va
  perform pg_temp.como(C); perform public.responder_invitacion(v, true);
  perform pg_temp.falla(format($q$ select public.responder_invitacion('%s', false) $q$, v), 'ya fue respondida');
  perform pg_temp.ok((select count(*) from public.mi_circulo()) = 1 and (select nombre from public.mi_circulo()) = 'Ana', 'Cris ve a Ana en su círculo');
  perform pg_temp.como(A);
  perform pg_temp.ok((select nombre from public.mi_circulo()) = 'Cris', 'Ana ve a Cris en su círculo (es recíproco)');
  perform pg_temp.ok(not exists (select 1 from public.circulo_en_eventos() where evento_id = ev), 'sin invitación al evento, Ana no ve quién va');
  perform public.registrar_invitacion_evento(ev);
  select * into r from public.circulo_en_eventos() where evento_id = ev;
  perform pg_temp.ok(r.nombre = 'Cris' and r.apellido = 'Díaz', 'Ana ve que Cris va a la peli');

  -- Beto no es del círculo: no ve nada
  perform pg_temp.como(B);
  perform pg_temp.ok(not exists (select 1 from public.circulo_en_eventos()), 'quien no es del círculo no ve a nadie');

  -- si Cris cancela, ya no aparece
  perform pg_temp.como(C); perform public.cancelar_evento(ev);
  perform pg_temp.como(A);
  perform pg_temp.ok(not exists (select 1 from public.circulo_en_eventos() where evento_id = ev), 'un evento cancelado no muestra gente');

  -- rechazar: decide quien usó el link; queda en silencio y es definitivo
  perform pg_temp.como(B); cod_c := public.obtener_codigo_invitacion();
  perform pg_temp.como(A); perform pg_temp.ok(public.registrar_invitacion(cod_c) = 'ok', 'Ana usa el código de Beto');
  select vinculo_id into v from public.invitaciones_pendientes();
  perform public.responder_invitacion(v, false);
  perform pg_temp.ok((select count(*) from public.mi_circulo()) = 1, 'Ana sigue solo con Cris');
  perform pg_temp.como(B);
  perform pg_temp.ok((select count(*) from public.mi_circulo()) = 0, 'rechazado: Beto no entra al círculo');
  perform pg_temp.ok((select count(*) from public.invitaciones_pendientes()) = 0, 'y no le queda nada pendiente');
  perform pg_temp.como(A);
  perform pg_temp.ok(public.registrar_invitacion(cod_c) = 'ya_existe', 'un rechazo es definitivo (no se puede reinvitar)');
end $$;
select 'OK 04_circulo' as resultado;
