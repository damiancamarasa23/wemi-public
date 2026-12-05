\i _ayuda.sql
-- PLAN EXTRA: pregunta opcional de texto libre al final de los intereses
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$ begin
  perform pg_temp.ok(public.guardar_respuestas('[{"pregunta":"plan_extra","valor":"Un picnic en el parque"}]'::jsonb) = 1, 'se guarda el plan extra');
  perform pg_temp.ok((select respuestas->>'plan_extra' from public.mi_perfil) = 'Un picnic en el parque', 'vuelve en mi_perfil');
end $$;

select pg_sleep(0.01);
do $$ begin
  perform public.guardar_respuestas('[{"pregunta":"plan_extra","valor":null}]'::jsonb);
  perform pg_temp.ok((select respuestas->'plan_extra' from public.mi_perfil) = 'null'::jsonb, 'se puede borrar (queda sin respuesta)');
end $$;

do $$ begin
  perform pg_temp.falla($q$ select public.guardar_respuestas('[{"pregunta":"plan_extra","valor":"   "}]'::jsonb) $q$, 'Valor inválido');
  perform pg_temp.falla(format($q$ select public.guardar_respuestas('[{"pregunta":"plan_extra","valor":"%s"}]'::jsonb) $q$, repeat('a', 1001)), 'Valor inválido');
end $$;
select 'OK 09_plan_extra' as resultado;
