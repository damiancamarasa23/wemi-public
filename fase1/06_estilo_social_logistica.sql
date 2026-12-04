-- 06: Preguntas de "Tu estilo social" y "Logística y recurrencia" (pantallas del registro, después de Ambiente).
-- Reemplaza las opciones provisorias por las del formulario. Se puede correr más de una vez.
--   Tu estilo social: social_sociable (escala 1-5), social_desconocidos (escala 1-5),
--                     social_tamano_grupo (varias), social_tipo_encuentro (una opción)
--   Logística:        logistica_encuentros_mes (una opción), logistica_rutina (una opción),
--                     disponibilidad (entre semana / fin de semana × mañana, tarde, noche; varias)

insert into public.preguntas (clave, capa, tipo, opciones, activa) values
  ('social_sociable',      3, 'escala',     null, true),
  ('social_desconocidos',  3, 'escala',     null, true),
  ('social_tamano_grupo',  3, 'varias',     '["2_3","4_5","6_8","9_12","mas_12"]', true),
  ('social_tipo_encuentro',3, 'una_opcion', '["foco_comun","conversacion_libre","ambos"]', true),
  ('logistica_encuentros_mes', 3, 'una_opcion', '["1","2","3_4","mas_4"]', true),
  ('logistica_rutina',     3, 'una_opcion', '["fijo","variable"]', true),
  ('disponibilidad',       3, 'matriz',
     '{"dias":["semana","fin_de_semana"],"franjas":["manana","tarde","noche"]}', true)
on conflict (clave) do update
  set capa = excluded.capa, tipo = excluded.tipo, opciones = excluded.opciones, activa = true;

-- Las dos preguntas provisorias de escala que ya no se usan quedan guardadas pero inactivas.
update public.preguntas set activa = false where clave in ('social_conocer_gente', 'social_proponer');
