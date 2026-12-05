\i _ayuda.sql
-- CATÁLOGO DE INTERESES: 12 actividades activas, el resto desactivado; alcanza con contestar 3
-- Cada guardado va en su propio bloque (una llamada = una transacción, como en la app).
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$ begin
  perform pg_temp.ok((select count(*) from public.intereses) = 12, 'la persona ve solo las 12 activas');
  perform pg_temp.admin();
  perform pg_temp.ok((select count(*) from public.intereses where activo) = 12, 'hay 12 actividades activas');
  perform pg_temp.ok((select count(*) from public.intereses) >= 12, 'las desactivadas siguen existiendo');
  perform pg_temp.ok((select count(*) from public.intereses where clave in ('gastronomia','vino_cata','cafe_charla','musica_vivo','cine','teatro','lectura','museos_arte','caminatas','actividad_suave','juegos_mesa','juntada_amigos') and activo) = 12, 'son las 12 esperadas');
  perform pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');
  -- una actividad desactivada no se acepta
  perform pg_temp.falla($q$ select public.guardar_intereses('{"senderismo":"interesa","cine":"interesa","teatro":"interesa"}'::jsonb) $q$, 'no existe o no está activa');
  -- con menos de 3 no alcanza
  perform pg_temp.falla($q$ select public.guardar_intereses('{"cine":"interesa"}'::jsonb) $q$, 'al menos 3');
  perform pg_temp.falla($q$ select public.guardar_intereses('{"cine":"interesa","teatro":"habitual"}'::jsonb) $q$, 'al menos 3');
  perform pg_temp.falla($q$ select public.guardar_intereses('{}'::jsonb) $q$, 'al menos 3');
end $$;

do $$ begin
  -- con 3 alcanza (cualquier nivel cuenta) y las otras quedan sin contestar
  perform pg_temp.ok(public.guardar_intereses('{"cine":"interesa","teatro":"habitual","lectura":"no_interesa"}'::jsonb) = 3, 'con 3 actividades alcanza');
  perform pg_temp.ok((select jsonb_array_length(intereses) from public.mi_perfil) = 3, 'el perfil devuelve solo las 3 contestadas');
end $$;
select 'OK 08_catalogo_intereses' as resultado;
