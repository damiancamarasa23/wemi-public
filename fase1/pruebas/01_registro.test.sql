\i _ayuda.sql
-- REGISTRO: crear usuario, celular repetido, visitante, registro simplificado
select pg_temp.usuarios();

do $$
declare A uuid := 'aaaaaaaa-0000-0000-0000-000000000001'; r record; n int;
begin
  -- cada usuario quedó guardado con su país
  perform pg_temp.admin();
  perform pg_temp.ok((select count(*) from public.usuarios) = 3, 'se crearon 3 usuarios');
  perform pg_temp.ok((select pais from public.usuarios where id = A) = 'AR', 'Ana es de AR');

  -- el celular no se puede repetir
  perform pg_temp.como('cccccccc-0000-0000-0000-000000000003');
  perform pg_temp.falla($q$ select public.crear_usuario('Otra','Persona','+5491100000001','35-44','AR','CABA','X',true) $q$, '');

  -- sin aceptar los términos no se crea
  perform pg_temp.admin();
  insert into auth.users (id, phone) values ('dddddddd-0000-0000-0000-000000000004', '5491100000004');
  perform pg_temp.como('dddddddd-0000-0000-0000-000000000004');
  perform pg_temp.falla($q$ select public.crear_usuario('Dani','D','+5491100000004','35-44','AR','CABA','X',false) $q$, '');

  -- una persona sin registro completo no puede crear eventos ni anotarse
  perform pg_temp.falla($q$ select public.crear_evento('X','d',current_date+3,null,null,'L',array[]::text[],null,null,null,null) $q$, 'sin registro');
  perform pg_temp.falla($q$ select * from public.mis_eventos() $q$, 'sin registro');

  -- visitante: sabe si un celular existe (para no duplicar cuentas), pero nada más
  perform pg_temp.como_visitante();
  perform pg_temp.ok(public.celular_registrado('+5491100000001'), 'celular registrado = true');
  perform pg_temp.ok(not public.celular_registrado('+5491100099999'), 'celular nuevo = false');
  perform pg_temp.falla($q$ select * from public.mis_eventos() $q$, 'permission denied');
  perform pg_temp.falla($q$ select * from public.usuarios $q$, 'permission denied');

  -- registro simplificado: solo si llegó por un evento y no empezó el registro completo
  perform pg_temp.como('cccccccc-0000-0000-0000-000000000003');
  perform pg_temp.ok(public.marcar_registro_simplificado() = false, 'sin invitación a evento no se marca');
end $$;
select 'OK 01_registro' as resultado;
