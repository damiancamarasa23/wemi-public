\i _ayuda.sql
-- ENCUENTROS AL MES: se pueden marcar una, varias o ninguna
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"logistica_encuentros_mes","valor":["2"]}]'::jsonb) = 1, 'se puede marcar una');
end $$;
select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"logistica_encuentros_mes","valor":["2","3_4"]}]'::jsonb) = 1, 'se pueden marcar varias');
  perform pg_temp.ok((select respuestas->'logistica_encuentros_mes' from public.mi_perfil) = '["2","3_4"]'::jsonb, 'vuelven las marcadas');
end $$;
select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"logistica_encuentros_mes","valor":null}]'::jsonb) = 1, 'se puede dejar sin responder');
end $$;
do $$ begin
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"logistica_encuentros_mes","valor":["7"]}]'::jsonb) $q$, 'Valor inválido');
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"logistica_encuentros_mes","valor":"2"}]'::jsonb) $q$, 'Valor inválido');
end $$;
select 'OK 11_encuentros_mes' as resultado;
