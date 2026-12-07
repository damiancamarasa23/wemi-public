\i _ayuda.sql
-- EVENTOS: crear (validaciones y precio), visibilidad, aforo, editar, cancelar
select pg_temp.usuarios();

do $$
declare
  A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; B uuid := 'bbbbbbbb-0000-0000-0000-000000000002'; C uuid := 'cccccccc-0000-0000-0000-000000000003';
  ev uuid; ev2 uuid; ev3 uuid; r record; f date := current_date + 5;
begin
  -- intereses: Ana y Cris (AR) quieren "juntada con amigos"; Beto (ES) también
  perform pg_temp.como(A); perform pg_temp.intereses(array['juntada_amigos']);
  perform pg_temp.como(B); perform pg_temp.intereses(array['juntada_amigos']);
  perform pg_temp.como(C); perform pg_temp.intereses(array['cine']);

  -- ----- validaciones al crear -----
  perform pg_temp.como(C);
  perform pg_temp.falla(format($q$ select public.crear_evento('','d','%s',null,null,'L',array[]::text[],null,null,null,null) $q$, f), 'título');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','','%s',null,null,'L',array[]::text[],null,null,null,null) $q$, f), 'descripción');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','d','%s',null,null,'',array[]::text[],null,null,null,null) $q$, f), 'lugar');
  perform pg_temp.falla($q$ select public.crear_evento('T','d',current_date-1,null,null,'L',array[]::text[],null,null,null,null) $q$, 'anterior a hoy');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','d','%s','21:00','20:00','L',array[]::text[],null,null,null,null) $q$, f), 'posterior');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','d','%s',null,null,'L',array[]::text[],1,null,null,null) $q$, f), 'aforo');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','d','%s',null,null,'L',array[]::text[],null,null,null,-5) $q$, f), 'precio');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','d','%s',null,null,'L',array['no_existe'],null,null,null,null) $q$, f), 'categoría');
  perform pg_temp.falla(format($q$ select public.crear_evento('T','d','%s',null,null,'L',array[]::text[],null,null,array['alas'],null) $q$, f), 'cosas a saber');

  -- ----- crear bien: quien lo crea queda anotado, precio con formato del país -----
  ev := public.crear_evento('Juntada de Cris', 'Vengan', f, '20:00', '23:00', 'Casa de Cris', array['juntada_amigos'], 3, null, array['pets_friendly'], 12500);
  select * into r from public.mis_eventos() where id = ev;
  perform pg_temp.ok(r.estado = 'me_anoto' and r.es_mio and r.anotados = 1, 'el creador queda anotado');
  perform pg_temp.ok(r.precio_texto = '$12.500 ARS', 'precio AR con formato: ' || coalesce(r.precio_texto, 'null'));
  perform pg_temp.ok(r.aforo = 3 and r.cosas_a_saber = array['pets_friendly'], 'aforo y cosas a saber guardados');

  -- ----- visibilidad -----
  perform pg_temp.como(A);   -- misma ciudad e interés en común: igual NO lo ve (los eventos de una persona son solo por invitación)
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'Ana no ve el evento de Cris solo por tener un interés en común');
  perform pg_temp.ok(public.registrar_invitacion_evento(ev) = 'ok', 'Ana entra por el link');
  select * into r from public.mis_eventos() where id = ev;
  perform pg_temp.ok(r.id is not null and r.estado = 'pendiente' and r.invitado, 'con el link lo ve como invitada');
  perform pg_temp.como(B);   -- otro país: no lo ve
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'Beto (ES) no ve un evento de AR');

  -- ----- anotarse, descartar, aforo -----
  perform pg_temp.como(A); perform public.responder_evento(ev, 'me_anoto');
  perform pg_temp.como(C); perform pg_temp.ok((select anotados from public.mis_eventos() where id = ev) = 2, 'son 2 anotados');
  perform pg_temp.admin();
  insert into auth.users (id, phone) values ('dddddddd-0000-0000-0000-000000000004', '5491100000004'), ('eeeeeeee-0000-0000-0000-000000000005', '5491100000005');
  perform pg_temp.como('dddddddd-0000-0000-0000-000000000004'); perform public.crear_usuario('Dani','D','+5491100000004','35-44','AR','CABA','X',true);
  perform pg_temp.intereses(array['juntada_amigos']); perform public.registrar_invitacion_evento(ev); perform public.responder_evento(ev, 'me_anoto');      -- 3 de 3
  perform pg_temp.como('eeeeeeee-0000-0000-0000-000000000005'); perform public.crear_usuario('Eva','E','+5491100000005','35-44','AR','CABA','X',true);
  perform pg_temp.intereses(array['juntada_amigos']); perform public.registrar_invitacion_evento(ev);
  perform pg_temp.falla(format($q$ select public.responder_evento('%s','me_anoto') $q$, ev), 'completo');
  perform public.responder_evento(ev, 'no_me_interesa');
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'un evento descartado desaparece');

  -- ----- editar -----
  perform pg_temp.como(A);
  perform pg_temp.falla(format($q$ select public.editar_evento('%s','Hackeado','d','%s',null,null,'L',array[]::text[],null,null,null,null) $q$, ev, f), 'solo quien creó');
  perform pg_temp.como(C);
  perform pg_temp.falla(format($q$ select public.editar_evento('%s','T','d','%s',null,null,'L',array[]::text[],2,null,null,null) $q$, ev, f), 'anotadas');   -- 3 anotados, aforo 2
  perform public.editar_evento(ev, 'Juntada (cambió)', 'Nueva descripción', f + 1, '19:00', null, 'Otro lugar', array['juntada_amigos','cine'], 10, '{"ambiente_aforo":["intimo"]}'::jsonb, array['kids_friendly'], 0);
  select * into r from public.mis_eventos() where id = ev;
  perform pg_temp.ok(r.titulo = 'Juntada (cambió)' and r.lugar = 'Otro lugar' and r.aforo = 10 and r.precio_texto = 'Gratis', 'los cambios se guardaron');
  perform pg_temp.ok(r.cosas_a_saber = array['kids_friendly'] and r.ambiente = '{"ambiente_aforo":["intimo"]}'::jsonb, 'cosas y ambiente cambiaron');
  perform pg_temp.ok((select count(*) from public.mis_eventos() where id = ev) = 1 and r.anotados = 3, 'los anotados se mantienen al editar');
  perform pg_temp.falla(format($q$ select public.editar_evento('%s','T','d',current_date-1,null,null,'L',array[]::text[],null,null,null,null) $q$, ev), 'anterior a hoy');
  perform pg_temp.ok((public.evento_editable(ev)->>'titulo') = 'Juntada (cambió)', 'evento_editable devuelve los datos');

  -- ----- cancelar -----
  perform pg_temp.como(A);
  perform pg_temp.falla(format($q$ select public.cancelar_evento('%s') $q$, ev), 'solo quien creó');
  perform pg_temp.como(C);
  perform public.cancelar_evento(ev, 'Se suspende por lluvia');
  select * into r from public.mis_eventos() where id = ev;
  perform pg_temp.ok(r.estado = 'cancelado' and r.cancelado and r.cancelado_motivo = 'Se suspende por lluvia', 'queda cancelado con motivo');
  perform pg_temp.falla(format($q$ select public.editar_evento('%s','T','d','%s',null,null,'L',array[]::text[],null,null,null,null) $q$, ev, f), 'cancelado');
  perform pg_temp.como(A);   -- Ana estaba anotada: lo sigue viendo, cancelado
  perform pg_temp.ok((select estado from public.mis_eventos() where id = ev) = 'cancelado', 'quien estaba anotado lo ve cancelado');
  perform pg_temp.falla(format($q$ select public.responder_evento('%s','me_anoto') $q$, ev), 'cancelado');
  perform public.responder_evento(ev, 'no_me_interesa');
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'puede quitar el cancelado de su lista');
  perform pg_temp.como('eeeeeeee-0000-0000-0000-000000000005');   -- no estaba anotada: no lo ve
  perform pg_temp.ok(not exists (select 1 from public.mis_eventos() where id = ev), 'quien no estaba anotado no ve el cancelado');

  -- ----- precio en España -----
  perform pg_temp.como(B);
  ev2 := public.crear_evento('Tapas', 'Ricas', f, null, null, 'Bar', array['gastronomia'], null, null, null, 12.5);
  perform pg_temp.ok((select precio_texto from public.mis_eventos() where id = ev2) = '12,50 €', 'precio ES con formato');
  ev3 := public.crear_evento('Tapas 2', 'Ricas', f, null, null, 'Bar', array[]::text[], null, null, null, null);
  perform pg_temp.ok((select precio_texto from public.mis_eventos() where id = ev3) is null, 'sin precio queda vacío');
end $$;
select 'OK 02_eventos' as resultado;
