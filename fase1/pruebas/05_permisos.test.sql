\i _ayuda.sql
-- PERMISOS: nadie toca las tablas directamente; solo lo previsto es público
select pg_temp.usuarios();

do $$
declare t text; f record; n int;
begin
  -- todas las tablas con seguridad por filas
  perform pg_temp.admin();
  perform pg_temp.ok(not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
                                  where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity), 'todas las tablas tienen seguridad por filas');
  -- toda función con privilegios elevados fija su search_path
  perform pg_temp.ok(not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                                  where n.nspname = 'public' and p.prosecdef and coalesce(p.proconfig::text, '') not ilike '%search_path%'),
                     'toda función security definer fija su search_path');

  -- una persona logueada no lee ni escribe las tablas sensibles directamente
  perform pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');
  foreach t in array array['eventos','evento_respuestas','evento_invitaciones','evento_intereses','circulo_vinculos','invitacion_codigos'] loop
    perform pg_temp.falla(format('select * from public.%I', t), 'permission denied');
    perform pg_temp.falla(format('delete from public.%I', t), 'permission denied');
  end loop;
  perform pg_temp.falla($q$ update public.usuarios set pais = 'ES' $q$, 'permission denied');
  -- solo ve su propia fila de usuarios
  perform pg_temp.ok((select count(*) from public.usuarios) = 1, 'solo ve su propio usuario');

  -- las funciones internas no se pueden llamar desde la app
  perform pg_temp.falla($q$ select * from public.validar_datos_evento('AR','T','d',current_date+1,null,null,'L',array[]::text[],null,null,null,null) $q$, 'permission denied');

  -- un visitante (sin sesión) solo puede ejecutar las tres funciones públicas
  perform pg_temp.como_visitante();
  for f in select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.prosecdef order by 1 loop
    if f.proname in ('celular_registrado', 'evento_titulo_publico', 'nombre_de_quien_invita') then
      perform pg_temp.ok(has_function_privilege('anon', (select p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = f.proname limit 1), 'execute'),
                         f.proname || ' es pública');
    else
      perform pg_temp.ok(not has_function_privilege('anon', (select p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.proname = f.proname limit 1), 'execute'),
                         f.proname || ' NO debe ser pública');
    end if;
  end loop;
end $$;
select 'OK 05_permisos' as resultado;
