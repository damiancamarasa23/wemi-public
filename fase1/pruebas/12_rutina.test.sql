\i _ayuda.sql
-- RUTINA DE LOS ENCUENTROS: se pueden marcar una, las dos o ninguna
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"logistica_rutina","valor":["fijo"]}]'::jsonb) = 1, 'se puede marcar una');
end $$;
select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"logistica_rutina","valor":["fijo","variable"]}]'::jsonb) = 1, 'se pueden marcar las dos');
  perform pg_temp.ok((select respuestas->'logistica_rutina' from public.mi_perfil) = '["fijo","variable"]'::jsonb, 'vuelven las dos');
end $$;
select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"logistica_rutina","valor":null}]'::jsonb) = 1, 'se puede dejar sin responder');
end $$;
do $$ begin
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"logistica_rutina","valor":["otro"]}]'::jsonb) $q$, 'Valor inválido');
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"logistica_rutina","valor":"fijo"}]'::jsonb) $q$, 'Valor inválido');
end $$;
select 'OK 12_rutina' as resultado;
