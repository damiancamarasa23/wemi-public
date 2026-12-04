-- ============================================================
-- 08 · Eventos de PRUEBA (opcional)
-- Tomados tal cual del mock del proyecto (mock_actividades_ba.json, 12/11/2026).
-- No se inventó ningún dato: lo que el mock no sabe queda en null.
-- El vínculo con los intereses del catálogo es una PROPUESTA de clasificación a revisar.
-- Se puede correr más de una vez (actualiza por fuente + fuente_id).
-- Nota: "La Noche de los Museos" (evento contenedor) no se carga; sí sus dos sedes hijas.
-- Muchas fechas del mock ya pasaron: esos eventos no se muestran en la app.
-- ============================================================
insert into public.eventos (titulo, descripcion, pais, fecha_inicio, fecha_fin, con_hora, lugar, direccion, barrio, precio_texto, url, origen, fuente, fuente_id) values
 ('Cité Tango Trío', 'Trío de piano, contrabajo y un tercer instrumento que mezcla tango y jazz con improvisación, con versiones de Piazzolla, Manzi, Gardel y hasta The Beatles.', 'AR', '2026-11-12 20:00', null, true, 'The Lift', 'Godoy Cruz 1967', 'Palermo', null, null, 'importado', 'mock_actividades_ba', '9247aa9c8d54'),
 ('Club Marfil', 'Noche de rock en el Teatro Lucille que combina canciones clásicas con música nueva.', 'AR', '2026-11-13', null, false, 'Teatro Lucille', 'Gorriti 5520', 'Palermo', 'Desde $15.000 ARS', 'https://indiehoy.com/agenda/club-marfil-en-lucille/', 'importado', 'mock_actividades_ba', '57c07564623e'),
 ('Trío Glava', null, 'AR', null, null, false, 'Usina del Arte', 'Caffarena 1, esq. Pedro de Mendoza', 'La Boca', null, null, 'importado', 'mock_actividades_ba', 'a2e3ed5366a2'),
 ('Assucena homenajea a Gal Costa', 'Tributo de la cantante Assucena a la cantante brasileña Gal Costa.', 'AR', null, null, false, null, null, null, null, null, 'importado', 'mock_actividades_ba', '8e6562ab413f'),
 ('Herzog-Kinski: enemigo mío', 'Ciclo con los cinco largometrajes de ficción de Werner Herzog protagonizados por Klaus Kinski, más el documental Mi mejor enemigo. El jueves 12 se proyecta Aguirre, la ira de Dios a las 21.', 'AR', '2026-11-12', '2026-11-25', false, 'Sala Leopoldo Lugones, Teatro San Martín', 'Av. Corrientes 1530', 'San Nicolás', null, null, 'importado', 'mock_actividades_ba', '7b819884adc8'),
 ('La poesía de lo cotidiano', 'Retrospectiva de Alicia D''Amico, referente de la fotografía argentina y latinoamericana, que recorre sus series icónicas y su mirada sobre lo cotidiano. Anunciada por la FotoGalería del Teatro San Martín para noviembre y diciembre de 2026.', 'AR', null, null, false, 'FotoGalería del Teatro San Martín', 'Av. Corrientes 1530', 'San Nicolás', null, null, 'importado', 'mock_actividades_ba', '5966c0110182'),
 ('The Jury Experience', 'Teatro inmersivo con formato de juicio: el público es el jurado, escucha testimonios y pruebas, responde preguntas en tiempo real y su voto decide el veredicto. Hay varios casos en cartel.', 'AR', '2026-08-16', '2027-02-28', false, 'Teatro Margarita Xirgu (Casal de Catalunya)', 'Chacabuco 875', 'San Telmo', 'Desde $28.000 ARS', 'https://feverup.com/en/buenos-aires/the-jury-experience', 'importado', 'mock_actividades_ba', '87719d50baa6'),
 ('Noche de los Museos: Teatro Colón', 'Visita gratuita de madrugada por los salones del Teatro Colón, de unos 15 minutos, con intervenciones artísticas. Sin reserva y por orden de llegada.', 'AR', '2026-11-14 23:45', '2026-11-15 04:00', true, 'Teatro Colón', 'Cerrito 628', 'San Nicolás', 'Gratis', null, 'importado', 'mock_actividades_ba', 'ccea1ab7618a'),
 ('Noche de los Museos: Planetario Galileo Galilei', 'Programación especial para explorar el universo a través de la música y la astronomía: concierto en vivo de la Banda Sinfónica de la Ciudad, radio abierta con el equipo de astronomía, mapping y un stand accesible. No se suspende por lluvia.', 'AR', '2026-11-14 19:00', '2026-11-15 02:00', true, 'Planetario Galileo Galilei', 'Av. Sarmiento s/n', 'Palermo', 'Gratis', null, 'importado', 'mock_actividades_ba', 'ceb95f819280'),
 ('Encuentro Mujertrova', 'Encuentro de cantautoras del colectivo Mujertrova, fundado en 2013 por Alejandra Rabinovich y Paula Ferré como punto de encuentro de cantautoras argentinas y latinoamericanas.', 'AR', null, null, false, null, null, null, null, null, 'importado', 'mock_actividades_ba', '50ea750c7b0d')
on conflict (fuente, fuente_id) where fuente is not null and fuente_id is not null
do update set titulo = excluded.titulo, descripcion = excluded.descripcion, pais = excluded.pais,
  fecha_inicio = excluded.fecha_inicio, fecha_fin = excluded.fecha_fin, con_hora = excluded.con_hora,
  lugar = excluded.lugar, direccion = excluded.direccion, barrio = excluded.barrio,
  precio_texto = excluded.precio_texto, url = excluded.url;

-- Clasificación propuesta (revisar):
insert into public.evento_intereses (evento_id, interes)
select e.id, m.interes
  from (values
    ('9247aa9c8d54', 'musica_vivo'), ('57c07564623e', 'musica_vivo'), ('a2e3ed5366a2', 'musica_vivo'),
    ('8e6562ab413f', 'musica_vivo'), ('50ea750c7b0d', 'musica_vivo'),
    ('7b819884adc8', 'cine'),
    ('5966c0110182', 'museos_arte'), ('5966c0110182', 'fotografia'),
    ('87719d50baa6', 'teatro'),
    ('ccea1ab7618a', 'museos_arte'),
    ('ceb95f819280', 'musica_vivo'), ('ceb95f819280', 'museos_arte')
  ) as m(fuente_id, interes)
  join public.eventos e on e.fuente = 'mock_actividades_ba' and e.fuente_id = m.fuente_id
on conflict do nothing;
