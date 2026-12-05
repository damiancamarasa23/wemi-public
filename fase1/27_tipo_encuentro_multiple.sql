-- ============================================================
-- 27 · Tipo de encuentro: se pueden marcar las dos opciones
-- Idempotente. Correr DESPUÉS de 26.
--
-- social_tipo_encuentro pasa de "una opción" (foco_comun / conversacion_libre / ambos) a "varias" con dos opciones:
-- foco_comun y conversacion_libre. Marcar las dos equivale al viejo "ambos". Una respuesta vieja ya guardada no se
-- toca: la app la lee igual ("ambos" = las dos).
-- ============================================================

update public.preguntas
   set tipo = 'varias', opciones = '["foco_comun","conversacion_libre"]'::jsonb, activa = true
 where clave = 'social_tipo_encuentro';
