\i _ayuda.sql
-- TIPO DE ENCUENTRO: se pueden marcar una, las dos o ninguna
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"social_tipo_encuentro","valor":["foco_comun"]}]'::jsonb) = 1, 'se puede marcar una');
end $$;
select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"social_tipo_encuentro","valor":["foco_comun","conversacion_libre"]}]'::jsonb) = 1, 'se pueden marcar las dos');
  perform pg_temp.ok((select respuestas->'social_tipo_encuentro' from public.mi_perfil) = '["foco_comun","conversacion_libre"]'::jsonb, 'vuelven las dos');
end $$;
select pg_sleep(0.01);
do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"social_tipo_encuentro","valor":null}]'::jsonb) = 1, 'se puede dejar sin responder');
end $$;
do $$ begin
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"social_tipo_encuentro","valor":["ambos"]}]'::jsonb) $q$, 'Valor inválido');
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"social_tipo_encuentro","valor":"foco_comun"}]'::jsonb) $q$, 'Valor inválido');
end $$;
select 'OK 10_tipo_encuentro' as resultado;
