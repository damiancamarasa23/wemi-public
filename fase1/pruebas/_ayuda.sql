-- Ayudas para las pruebas (se cargan con \i al principio de cada archivo). Cualquier fallo corta la prueba.
\set ON_ERROR_STOP on
\set QUIET on

create or replace function pg_temp.como(u uuid) returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', u::text, false);
  execute 'set role authenticated';
end $$;

create or replace function pg_temp.como_visitante() returns void language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claim.sub', '', false);
  execute 'set role anon';
end $$;

create or replace function pg_temp.admin() returns void language plpgsql as $$
begin execute 'reset role'; end $$;

create or replace function pg_temp.ok(cond boolean, msg text) returns void language plpgsql as $$
begin if cond is not true then raise exception 'FALLÓ: %', msg; end if; end $$;

-- Ejecuta una sentencia que DEBE fallar con un mensaje que contenga "esperado".
create or replace function pg_temp.falla(sentencia text, esperado text) returns void language plpgsql as $$
declare v_msg text;
begin
  begin
    execute sentencia;
  exception when others then
    v_msg := sqlerrm;
  end;
  if v_msg is null then raise exception 'FALLÓ: tenía que fallar y no falló: %', sentencia; end if;
  if position(lower(esperado) in lower(v_msg)) = 0 then
    raise exception 'FALLÓ: se esperaba un error con "%", pero fue "%"', esperado, v_msg;
  end if;
end $$;

-- Usuarios de prueba: A y C de Argentina, B de España.
create or replace function pg_temp.usuarios() returns void language plpgsql as $$
begin
  perform pg_temp.admin();
  insert into auth.users (id, phone) values
    ('aaaaaaaa-0000-0000-0000-000000000001', '5491100000001'),
    ('bbbbbbbb-0000-0000-0000-000000000002', '34600000002'),
    ('cccccccc-0000-0000-0000-000000000003', '5491100000003')
  on conflict do nothing;
  perform pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');
  perform public.crear_usuario('Ana', 'García', '+5491100000001', '35-44', 'AR', 'CABA', 'Palermo', true);
  perform pg_temp.como('bbbbbbbb-0000-0000-0000-000000000002');
  perform public.crear_usuario('Beto', 'López', '+34600000002', '18-34', 'ES', 'Madrid', 'Madrid', true);
  perform pg_temp.como('cccccccc-0000-0000-0000-000000000003');
  perform public.crear_usuario('Cris', 'Díaz', '+5491100000003', '35-44', 'AR', 'CABA', 'Belgrano', true);
end $$;

-- Guarda los intereses de la persona logueada: "habituales" los que se indican, el resto "no me interesa".
create or replace function pg_temp.intereses(habituales text[]) returns void language plpgsql as $$
begin
  perform public.guardar_intereses((select jsonb_object_agg(clave, case when clave = any(habituales) then 'habitual' else 'no_interesa' end)
                                      from public.intereses where activo));
end $$;
