\i _ayuda.sql
-- MOTIVOS PARA SUMARSE: se marcan (1 a 4), sin orden.
-- Cada guardado va en su propio bloque: así se comporta la app (una llamada = una transacción).
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$ begin
  perform pg_temp.ok(public.guardar_motivacion(array['reconectar']) = 1, 'se puede marcar un solo motivo');
  perform pg_temp.ok((select jsonb_array_length(motivacion) from public.mi_perfil) = 1, 'el perfil devuelve ese motivo');
end $$;

select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_motivacion(array['probar_cosas','conocer_gente']) = 2, 'se pueden marcar varios');
  perform pg_temp.ok((select motivacion from public.mi_perfil) = '["probar_cosas","conocer_gente"]'::jsonb, 'el perfil devuelve solo lo último que marcó');
end $$;

select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_motivacion(array['conocer_gente','reconectar','afianzar','probar_cosas']) = 4, 'se pueden marcar los 4');
end $$;

do $$ begin
  perform pg_temp.falla($q$ select public.guardar_motivacion(array[]::text[]) $q$, 'entre 1 y 4');
  perform pg_temp.falla($q$ select public.guardar_motivacion(array['reconectar','reconectar']) $q$, 'sin repetir');
  perform pg_temp.falla($q$ select public.guardar_motivacion(array['inventado']) $q$, 'invalid input');
  perform pg_temp.como_visitante();
  perform pg_temp.falla($q$ select public.guardar_motivacion(array['reconectar']) $q$, 'permission denied');
end $$;
select 'OK 07_motivos' as resultado;
