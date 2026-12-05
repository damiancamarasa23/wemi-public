\i _ayuda.sql
-- CATÁLOGO DE INTERESES: 12 actividades activas, el resto desactivado
select pg_temp.usuarios();
select pg_temp.como('aaaaaaaa-0000-0000-0000-000000000001');

do $$
declare activas text[];
begin
  perform pg_temp.ok((select count(*) from public.intereses where activo) = 12, 'hay 12 actividades activas');
  perform pg_temp.ok((select count(*) from public.intereses) >= 12, 'las desactivadas siguen existiendo');
  perform pg_temp.ok((select count(*) from public.intereses where clave in ('gastronomia','vino_cata','cafe_charla','musica_vivo','cine','teatro','lectura','museos_arte','caminatas','actividad_suave','juegos_mesa','juntada_amigos') and activo) = 12, 'son las 12 esperadas');
  -- la app solo ve las activas
  perform pg_temp.ok((select count(*) from public.intereses) = 12, 'la persona ve solo las 12 activas');
  -- una actividad desactivada no se acepta
  perform pg_temp.falla($q$ select public.guardar_intereses('{"senderismo":"interesa"}'::jsonb) $q$, 'no existe o no está activa');
  -- hay que contestar las 12
  perform pg_temp.falla($q$ select public.guardar_intereses('{"cine":"interesa"}'::jsonb) $q$, 'Falta contestar');
end $$;
select 'OK 08_catalogo_intereses' as resultado;
