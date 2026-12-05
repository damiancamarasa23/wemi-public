-- ============================================================
-- 28 · Encuentros al mes: se pueden marcar varias opciones
-- Idempotente. Correr DESPUÉS de 27.
--
-- logistica_encuentros_mes pasa de "una opción" a "varias" (mismas opciones: 1, 2, 3_4, mas_4). Una respuesta vieja ya
-- guardada no se toca: la app la lee igual como una sola opción marcada.
-- ============================================================

update public.preguntas
   set tipo = 'varias', activa = true
 where clave = 'logistica_encuentros_mes';
