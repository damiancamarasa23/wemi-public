-- ============================================================
-- 24 · Catálogo de intereses reducido a 12 actividades
-- Idempotente. Correr DESPUÉS de 23.
--
-- Quedan activas 12 actividades (con los nombres nuevos). Las otras 8 se desactivan en vez de borrarse, para no romper
-- lo que ya se hubiera guardado: dejan de verse en la app y de aceptarse al guardar intereses o crear eventos.
-- ============================================================

update public.intereses i
   set nombre = v.nombre, grupo = v.grupo, orden = v.orden, activo = true
  from (values
    ('gastronomia',     'Comer o cenar en un restaurante', 'comer_beber',     1),
    ('vino_cata',       'Cata de vino o coctelería',       'comer_beber',     2),
    ('cafe_charla',     'Café y charla',                   'comer_beber',     3),
    ('musica_vivo',     'Música en vivo',                  'arte_cultura',    1),
    ('cine',            'Cine',                            'arte_cultura',    2),
    ('teatro',          'Teatro',                          'arte_cultura',    3),
    ('lectura',         'Club de lectura',                 'arte_cultura',    4),
    ('museos_arte',     'Museos y exposiciones',           'arte_cultura',    5),
    ('caminatas',       'Caminatas por la ciudad',         'aire_movimiento', 1),
    ('actividad_suave', 'Actividad física suave',          'aire_movimiento', 2),
    ('juegos_mesa',     'Juegos de mesa o cartas',         'hacer_compartir', 1),
    ('juntada_amigos',  'Juntada o reunión con amigos',    'hacer_compartir', 2)
  ) as v(clave, nombre, grupo, orden)
 where i.clave = v.clave;

update public.intereses
   set activo = false
 where clave in ('senderismo', 'talleres', 'bailar', 'cursos_charlas', 'viajes', 'voluntariado', 'jardineria', 'fotografia');
