-- ============================================================
-- 10 · Eventos de PRUEBA de Madrid (opcional)
-- Datos tomados de agendas públicas consultadas el 30/11/2026
-- (esmadrid.com, laganzua.net, taquilla.com, timeout.es, museo del Prado, guías de mercadillos).
-- No se inventó ningún dato: lo que la fuente no dice queda en null.
-- Son datos de PRUEBA para mostrar la app: las fechas pueden cambiar; confirmar en cada web.
-- El vínculo con los intereses del catálogo es una PROPUESTA de clasificación a revisar.
-- Se puede correr más de una vez (actualiza por fuente + fuente_id).
-- ============================================================
insert into public.eventos (titulo, descripcion, pais, fecha_inicio, fecha_fin, con_hora, lugar, direccion, barrio, precio_texto, url, origen, fuente, fuente_id) values
 ('Mercado de Navidad de la Plaza Mayor', 'Mercadillo navideño clásico de Madrid, con casetas de belén y adornos. La fecha exacta de apertura (finales de noviembre) estaba por confirmar.', 'ES', null, '2026-12-31', false, 'Plaza Mayor', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'mercado-plaza-mayor'),
 ('Feria Mercado de Artesanía de la Comunidad de Madrid', 'XXXIX edición de la feria de artesanía en el paseo de Recoletos. Cierra el 25 de diciembre.', 'ES', '2026-12-01', '2026-12-30', false, 'Paseo de Recoletos', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'feria-artesania-recoletos'),
 ('Mercadillo del Gato', 'Mercadillo pop-up de moda sostenible, artesanía, joyería, decoración y diseñadores locales.', 'ES', '2026-12-12', '2027-01-06', false, 'Gran Vía, 13', 'Gran Vía, 13', null, null, null, 'importado', 'agenda_madrid_prueba', 'mercadillo-del-gato'),
 ('Mariana de Austria', 'Exposición temporal del Museo del Prado sobre la reina Mariana de Austria, dentro de su programación sobre el papel de la mujer en el mundo del arte.', 'ES', '2026-12-01', '2027-03-28', false, 'Museo del Prado', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'prado-mariana-de-austria'),
 ('La Casa de Bernarda Alba', 'Obra de teatro en cartel en el Teatro Serrano.', 'ES', '2026-11-13', '2026-12-18', false, 'Teatro Serrano', null, null, 'Desde 15,00 €', null, 'importado', 'agenda_madrid_prueba', 'bernarda-alba-serrano'),
 ('Moonshine Wagon', 'Concierto de bluegrass y rock americano.', 'ES', '2026-12-04', null, false, 'Sala Clamores', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'moonshine-wagon-clamores'),
 ('Miguel Ríos', 'Concierto de rock y blues.', 'ES', '2026-12-08', null, false, 'Movistar Arena', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'miguel-rios-movistar'),
 ('Miguel Poveda', 'Concierto de flamenco.', 'ES', '2026-12-18', null, false, null, null, null, null, null, 'importado', 'agenda_madrid_prueba', 'miguel-poveda'),
 ('Raphael: gira Raphaelísimo', 'Actuación de Raphael en Madrid como parte de su gira Raphaelísimo.', 'ES', '2026-12-19', null, false, 'Movistar Arena', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'raphael-movistar'),
 ('Amaral: cierre de la gira Dolce Vita Tour', 'Eva Amaral y Juan Aguirre cierran su gira Dolce Vita Tour en Madrid.', 'ES', '2026-12-28', null, false, 'Movistar Arena', null, null, null, null, 'importado', 'agenda_madrid_prueba', 'amaral-movistar')
on conflict (fuente, fuente_id) where fuente is not null and fuente_id is not null
do update set titulo = excluded.titulo, descripcion = excluded.descripcion, pais = excluded.pais,
  fecha_inicio = excluded.fecha_inicio, fecha_fin = excluded.fecha_fin, con_hora = excluded.con_hora,
  lugar = excluded.lugar, direccion = excluded.direccion, barrio = excluded.barrio,
  precio_texto = excluded.precio_texto, url = excluded.url;

-- Clasificación propuesta (revisar):
insert into public.evento_intereses (evento_id, interes)
select e.id, m.interes
  from (values
    ('mercado-plaza-mayor', 'caminatas'),
    ('feria-artesania-recoletos', 'caminatas'), ('feria-artesania-recoletos', 'talleres'),
    ('mercadillo-del-gato', 'caminatas'),
    ('prado-mariana-de-austria', 'museos_arte'),
    ('bernarda-alba-serrano', 'teatro'),
    ('moonshine-wagon-clamores', 'musica_vivo'), ('miguel-rios-movistar', 'musica_vivo'),
    ('miguel-poveda', 'musica_vivo'), ('raphael-movistar', 'musica_vivo'), ('amaral-movistar', 'musica_vivo')
  ) as m(fuente_id, interes)
  join public.eventos e on e.fuente = 'agenda_madrid_prueba' and e.fuente_id = m.fuente_id
on conflict do nothing;
