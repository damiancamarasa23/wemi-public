-- ============================================================
-- 25 · "¿Hay otro plan simple que te gustaría hacer en grupo y no está en la lista?"
-- Idempotente. Correr DESPUÉS de 24.
--
-- Pregunta opcional de texto libre al final de los intereses. Se guarda como una respuesta más del perfil
-- (guardar_respuestas, tipo 'texto', hasta 1000 caracteres; sin respuesta = null) y vuelve en mi_perfil.respuestas.
-- ============================================================

insert into public.preguntas (clave, capa, tipo, opciones, activa)
values ('plan_extra', 2, 'texto', null, true)
on conflict (clave) do update set tipo = 'texto', activa = true;
