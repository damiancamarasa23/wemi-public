-- ============================================================
-- 29 · Rutina de los encuentros: se pueden marcar las dos opciones
-- Idempotente. Correr DESPUÉS de 28.
--
-- logistica_rutina pasa de "una opción" a "varias" (mismas opciones: fijo, variable). Marcar las dos significa que
-- cualquiera de las dos le sirve. Una respuesta vieja ya guardada no se toca: la app la lee como una sola opción marcada.
-- ============================================================

update public.preguntas
   set tipo = 'varias', activa = true
 where clave = 'logistica_rutina';
