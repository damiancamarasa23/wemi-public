-- ============================================================
-- ESQUEMA COMPLETO DE WEMI (estado actual: scripts 01 a 39 ya aplicados)
--
-- SOLO PARA UN PROYECTO NUEVO Y VACÍO DE SUPABASE (por ejemplo, el de producción).
--   * Pegarlo entero en el SQL Editor y ejecutarlo UNA vez. No es re-ejecutable.
--   * Para un proyecto que ya tiene datos NO se usa: ahí se siguen corriendo los scripts sueltos (el siguiente al 39).
--   * Incluye: tablas, funciones, permisos, seguridad por filas, catálogo de intereses y preguntas, y el espacio
--     privado de fotos. No incluye eventos de prueba (08 y 10), que son opcionales.
--   * Después: Authentication > Providers > Phone: activar, y apagar "Enable phone confirmations".
-- Generado con generar_esquema_completo.sh y verificado con pruebas/correr_pruebas.sh.
-- ============================================================

--
-- PostgreSQL database dump
--

-- Dumped from database version 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1)
-- Dumped by pg_dump version 16.15 (Ubuntu 16.15-0ubuntu0.24.04.1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

CREATE TYPE public.motivacion AS ENUM (
    'conocer_gente',
    'reconectar',
    'afianzar',
    'probar_cosas'
);

CREATE TYPE public.pregunta_tipo AS ENUM (
    'pares',
    'escala',
    'una_opcion',
    'varias',
    'matriz',
    'texto'
);

CREATE TYPE public.rango_etario AS ENUM (
    '18-34',
    '35-44',
    '45-54',
    '55-64',
    '65-74',
    '75+'
);

CREATE TYPE public.respuesta_frase AS ENUM (
    'me_gusta',
    'no_es_lo_mio',
    'depende',
    'sin_respuesta'
);

CREATE FUNCTION public.a_dos_pasos(p_a uuid, p_b uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select p_a = p_b or public.en_circulo(p_a, p_b)
      or exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado' and p_a in (v.usuario_a, v.usuario_b)
                    and public.en_circulo(case when v.usuario_a = p_a then v.usuario_b else v.usuario_a end, p_b));
$$;

CREATE FUNCTION public.anotados_de_mi_evento(p_evento uuid) RETURNS TABLE(usuario_id uuid, nombre text, apellido text, del_circulo boolean)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = v_uid) then
    raise exception 'Solo quien organiza el evento puede ver quiénes van';
  end if;
  return query
  with ult as (
    select distinct on (er.usuario_id) er.usuario_id, er.respuesta
      from public.evento_respuestas er
     where er.evento_id = p_evento
     order by er.usuario_id, er.guardado_en desc, er.id desc
  ),
  mios as (
    select case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end as otro
      from public.circulo_vinculos v
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
  )
  select u.id, u.nombre, u.apellido, (u.id in (select otro from mios))
    from ult
    join public.usuarios u on u.id = ult.usuario_id
   where ult.respuesta = 'me_anoto' and u.id <> v_uid
   order by u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.asistentes_para_conectar(p_evento uuid) RETURNS TABLE(usuario_id uuid, nombre text, apellido text, celular text, es_organizador boolean)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.evento_feedback f
                  join public.eventos e on e.id = f.evento_id
                 where f.evento_id = p_evento and f.usuario_id = v_uid and f.asistio and e.finalizado_en is not null)
     or not public.esta_anotada(p_evento, v_uid) then
    return;   -- solo quien se sumó y contestó "Asistí"
  end if;
  return query
  select u.id, u.nombre, u.apellido, u.celular, (u.id = e.creado_por)
    from public.eventos e
    join public.usuarios u on public.esta_anotada(e.id, u.id)
   where e.id = p_evento and u.id <> v_uid
     and public.puede_ver_participacion(e.id, u.id, v_uid)
     and not exists (select 1 from public.circulo_vinculos v
                      where v.usuario_a = least(v_uid, u.id) and v.usuario_b = greatest(v_uid, u.id))   -- ya en el círculo o con invitación hecha
     and not exists (select 1 from public.evento_feedback f2
                      where f2.evento_id = e.id and f2.usuario_id = u.id and not f2.asistio)         -- dijo que no fue
   order by (u.id = e.creado_por) desc, u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.cancelar_evento(p_evento uuid, p_motivo text DEFAULT NULL::text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); e public.eventos%rowtype; v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into e from public.eventos x where x.id = p_evento and x.activo;
  if not found or e.creado_por is distinct from v_uid or e.origen <> 'propio' then raise exception 'Solo quien creó el evento puede cancelarlo'; end if;
  if e.cancelado_en is not null then return; end if;
  if e.finalizado_en is not null then raise exception 'El evento ya finalizó'; end if;
  if v_motivo is not null and char_length(v_motivo) > 300 then raise exception 'El motivo es demasiado largo (máximo 300 letras)'; end if;
  update public.eventos set cancelado_en = now(), cancelado_motivo = v_motivo where id = p_evento;
end $$;

CREATE FUNCTION public.celular_registrado(p_celular text) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'auth', 'pg_temp'
    AS $$
  select exists (select 1 from public.usuarios u where u.celular = trim(p_celular))
      or exists (select 1 from auth.users a where a.phone = ltrim(trim(p_celular), '+'));
$$;

CREATE FUNCTION public.circulo_en_eventos() RETURNS TABLE(evento_id uuid, usuario_id uuid, nombre text, apellido text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  with mios as (
    select case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end as otro
      from public.circulo_vinculos v
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
  ),
  ult as (
    select distinct on (er.usuario_id, er.evento_id) er.usuario_id, er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id in (select otro from mios)
     order by er.usuario_id, er.evento_id, er.guardado_en desc, er.id desc
  )
  select ult.evento_id, u.id, u.nombre, u.apellido
    from ult
    join public.usuarios u on u.id = ult.usuario_id
    join public.eventos e on e.id = ult.evento_id
   where ult.respuesta = 'me_anoto'
     and e.activo and e.cancelado_en is null
     and (e.fecha_inicio is null and e.fecha_fin is null
          or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
     and public.puede_ver_evento(e.id, v_uid)
     and public.puede_ver_participacion(ult.evento_id, ult.usuario_id, v_uid)
   order by u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.circulo_para_invitar() RETURNS TABLE(usuario_id uuid, nombre text, apellido text, celular text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
    select u.id, u.nombre, u.apellido, u.celular
      from public.circulo_vinculos v
      join public.usuarios u on u.id = case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
     order by u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.crear_evento(p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text DEFAULT 'invitados'::text) RETURNS uuid
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_pais text; v_id uuid; d record; v_vis text := coalesce(p_visibilidad, 'invitados');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  if v_pais is null then raise exception 'Usuario sin registro completo'; end if;

  if v_vis not in ('todo_wemi', 'circulo_de_circulo', 'circulo', 'invitados') then raise exception 'Elegí quién puede ver el evento'; end if;

  select * into d from public.validar_datos_evento(v_pais, p_titulo, p_descripcion, p_fecha, p_hora_inicio, p_hora_fin,
                                                   p_lugar, p_categorias, p_aforo, p_ambiente, p_cosas, p_precio);

  insert into public.eventos (titulo, descripcion, pais, fecha_inicio, fecha_fin, con_hora, lugar, precio_texto, precio,
                              aforo, ambiente, cosas_a_saber, origen, creado_por, visibilidad)
  values (d.titulo, d.descripcion, v_pais, d.inicio, d.fin, p_hora_inicio is not null, d.lugar, d.precio_texto, p_precio,
          p_aforo, d.ambiente, d.cosas, 'propio', v_uid, v_vis)
  returning id into v_id;

  insert into public.evento_intereses (evento_id, interes) select v_id, c from unnest(d.categorias) c;
  -- Quien lo crea queda anotado.
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, v_id, 'me_anoto');
  return v_id;
end $$;

CREATE FUNCTION public.crear_usuario(p_nombre text, p_apellido text, p_celular text, p_rango_etario public.rango_etario, p_pais text, p_provincia text, p_localidad text, p_acepta boolean) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  if p_acepta is distinct from true then
    raise exception 'Hace falta aceptar los términos del piloto';
  end if;
  if p_pais is null or p_pais not in ('AR', 'ES') then
    raise exception 'País inválido';
  end if;
  if length(trim(coalesce(p_provincia, ''))) = 0 or length(trim(coalesce(p_localidad, ''))) = 0 then
    raise exception 'Faltan provincia o localidad';
  end if;
  insert into public.usuarios (id, nombre, apellido, celular, rango_etario, pais, provincia, localidad, consentimiento_en)
  values (auth.uid(), trim(p_nombre), trim(p_apellido), trim(p_celular), p_rango_etario,
          p_pais, trim(p_provincia), trim(p_localidad), now());
end $$;

CREATE FUNCTION public.editar_evento(p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text DEFAULT NULL::text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_ev public.eventos%rowtype; v_n integer; d record; v_vis text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into v_ev from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if v_ev.creado_por is distinct from v_uid or v_ev.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  if v_ev.cancelado_en is not null then raise exception 'El evento está cancelado'; end if;
  if v_ev.finalizado_en is not null then raise exception 'El evento ya finalizó'; end if;

  v_vis := coalesce(p_visibilidad, v_ev.visibilidad);
  if v_vis not in ('todo_wemi', 'circulo_de_circulo', 'circulo', 'invitados') then raise exception 'Elegí quién puede ver el evento'; end if;

  select * into d from public.validar_datos_evento(v_ev.pais, p_titulo, p_descripcion, p_fecha, p_hora_inicio, p_hora_fin,
                                                   p_lugar, p_categorias, p_aforo, p_ambiente, p_cosas, p_precio);

  select count(*) into v_n from (
    select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
     where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
   where t.respuesta = 'me_anoto';
  if p_aforo is not null and p_aforo < v_n then
    raise exception 'Ya hay % personas anotadas: el aforo no puede ser menor', v_n;
  end if;

  update public.eventos set titulo = d.titulo, descripcion = d.descripcion, fecha_inicio = d.inicio, fecha_fin = d.fin,
         con_hora = p_hora_inicio is not null, lugar = d.lugar, precio_texto = d.precio_texto, precio = p_precio,
         visibilidad = v_vis, aforo = p_aforo, ambiente = d.ambiente, cosas_a_saber = d.cosas
   where id = p_evento;
  delete from public.evento_intereses where evento_id = p_evento;
  insert into public.evento_intereses (evento_id, interes) select p_evento, c from unnest(d.categorias) c;
end $$;

CREATE FUNCTION public.en_circulo(p_a uuid, p_b uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado' and v.usuario_a = least(p_a, p_b) and v.usuario_b = greatest(p_a, p_b));
$$;

CREATE FUNCTION public.esta_anotada(p_evento uuid, p_usuario uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select coalesce((select er.respuesta = 'me_anoto' from public.evento_respuestas er
                    where er.evento_id = p_evento and er.usuario_id = p_usuario
                    order by er.guardado_en desc, er.id desc limit 1), false);
$$;

CREATE FUNCTION public.etiquetas_validas(e jsonb) RETURNS boolean
    LANGUAGE sql IMMUTABLE
    AS $$
  select jsonb_typeof(e) = 'array'
     and jsonb_array_length(e) > 0
     and not exists (
       select 1
       from jsonb_array_elements(e) t
       where jsonb_typeof(t) <> 'object'
          or not (t ? 'dimension' and t ? 'valor' and t ? 'peso')
          or (t->>'dimension') not in ('tema','formato','ambiente','ritmo','participacion','social',
                                       'comida_bebida','costo','zona','cuando','duracion',
                                       'edad_minima','accesibilidad','exigencia')
          or length(trim(t->>'valor')) = 0
          or (t->>'peso')::numeric not in (1.0, 0.5, 0.25)
     );
$$;

CREATE FUNCTION public.evento_editable(p_evento uuid) RETURNS jsonb
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); e public.eventos%rowtype; v_n integer;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into e from public.eventos x where x.id = p_evento and x.activo;
  if not found or e.creado_por is distinct from v_uid or e.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  select count(*) into v_n from (
    select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
     where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
   where t.respuesta = 'me_anoto';
  return jsonb_build_object(
    'titulo', e.titulo, 'descripcion', e.descripcion, 'lugar', e.lugar,
    'fecha', to_char(e.fecha_inicio, 'YYYY-MM-DD'),
    'hora_inicio', case when e.con_hora then to_char(e.fecha_inicio, 'HH24:MI') end,
    'hora_fin', case when e.fecha_fin is not null then to_char(e.fecha_fin, 'HH24:MI') end,
    'categorias', coalesce((select jsonb_agg(ei.interes) from public.evento_intereses ei where ei.evento_id = e.id), '[]'::jsonb),
    'aforo', e.aforo, 'ambiente', e.ambiente, 'cosas', to_jsonb(e.cosas_a_saber), 'precio', e.precio, 'anotados', v_n, 'visibilidad', e.visibilidad);
end $$;

CREATE FUNCTION public.evento_para_feedback(p_evento uuid) RETURNS TABLE(titulo text, organizador text, asistio boolean, puntaje smallint, comentario text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  select e.titulo, o.nombre, f.asistio, f.puntaje, f.comentario
    from public.eventos e
    join public.usuarios o on o.id = e.creado_por
    left join public.evento_feedback f on f.evento_id = e.id and f.usuario_id = v_uid
   where e.id = p_evento and e.activo and e.finalizado_en is not null
     and e.creado_por <> v_uid and public.esta_anotada(e.id, v_uid);
end $$;

CREATE FUNCTION public.evento_titulo_publico(p_evento uuid) RETURNS text
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$ select e.titulo from public.eventos e where e.id = p_evento and e.activo; $$;

CREATE FUNCTION public.finalizar_evento(p_evento uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); e public.eventos%rowtype;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into e from public.eventos x where x.id = p_evento and x.activo;
  if not found or e.creado_por is distinct from v_uid or e.origen <> 'propio' then
    raise exception 'Solo quien creó el evento puede darlo por finalizado';
  end if;
  if e.cancelado_en is not null then raise exception 'El evento está cancelado'; end if;
  if e.finalizado_en is not null then return; end if;
  update public.eventos set finalizado_en = now() where id = p_evento;
end $$;

CREATE FUNCTION public.frase_inmutable() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  if new.texto is distinct from old.texto
     or new.etiquetas is distinct from old.etiquetas
     or new.idioma is distinct from old.idioma
     or new.concepto_id is distinct from old.concepto_id then
    raise exception 'Las frases no se editan: crear una fila nueva y desactivar la anterior';
  end if;
  return new;
end $$;

CREATE FUNCTION public.guardar_feedback(p_evento uuid, p_asistio boolean, p_puntaje integer DEFAULT NULL::integer, p_comentario text DEFAULT NULL::text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_coment text := nullif(btrim(coalesce(p_comentario, '')), '');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if p_asistio is null then raise exception 'Contanos si fuiste al evento'; end if;
  if not exists (select 1 from public.eventos e
                  where e.id = p_evento and e.activo and e.finalizado_en is not null and e.creado_por <> v_uid)
     or not public.esta_anotada(p_evento, v_uid) then
    raise exception 'No podés dar feedback sobre este evento';
  end if;
  if exists (select 1 from public.evento_feedback f where f.evento_id = p_evento and f.usuario_id = v_uid) then
    raise exception 'Ya diste tu devolución sobre este evento';
  end if;
  if p_asistio then
    if p_puntaje is null or p_puntaje not between 1 and 5 then raise exception 'Elegí un puntaje del 1 al 5'; end if;
    if v_coment is not null and char_length(v_coment) > 1000 then raise exception 'El comentario es demasiado largo (máximo 1000 letras)'; end if;
  else
    p_puntaje := null; v_coment := null;
  end if;
  insert into public.evento_feedback (evento_id, usuario_id, asistio, puntaje, comentario)
  values (p_evento, v_uid, p_asistio, p_puntaje::smallint, v_coment);
end $$;

CREATE FUNCTION public.guardar_intereses(p_niveles jsonb) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare n int; ahora timestamptz := now();
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_niveles is null or jsonb_typeof(p_niveles) <> 'object' then
    raise exception 'Formato inválido';
  end if;
  if exists (select 1 from jsonb_each(p_niveles) e
             where e.value is null or jsonb_typeof(e.value) <> 'string'
                or e.value #>> '{}' not in ('habitual', 'interesa', 'no_interesa')) then
    raise exception 'Opción inválida';
  end if;
  if exists (select 1 from jsonb_object_keys(p_niveles) k
             where not exists (select 1 from public.intereses i where i.clave = k and i.activo)) then
    raise exception 'Alguna actividad no existe o no está activa';
  end if;
  if (select count(*) from jsonb_object_keys(p_niveles)) < 3 then
    raise exception 'Contestá sobre al menos 3 actividades';
  end if;
  insert into public.perfil_intereses (usuario_id, interes, nivel, habitual, favorito, guardado_en)
  select auth.uid(), e.key, e.value #>> '{}', (e.value #>> '{}') = 'habitual', false, ahora
    from jsonb_each(p_niveles) e;
  get diagnostics n = row_count;
  return n;
end $$;

CREATE FUNCTION public.guardar_motivacion(p_orden text[]) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare n int;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_orden is null or cardinality(p_orden) < 1 or cardinality(p_orden) > 4
     or (select count(distinct x) from unnest(p_orden) x) <> cardinality(p_orden) then
    raise exception 'Hay que marcar entre 1 y 4 motivos, sin repetir';
  end if;
  insert into public.perfil_motivacion (usuario_id, motivo, posicion)
  select auth.uid(), x::motivacion, i::smallint from unnest(p_orden) with ordinality as t(x, i);
  get diagnostics n = row_count;
  return n;
end $$;

CREATE FUNCTION public.guardar_pantalla(p_respuestas jsonb) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare
  n int;
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  if jsonb_typeof(p_respuestas) <> 'array' or jsonb_array_length(p_respuestas) = 0
     or jsonb_array_length(p_respuestas) > 10 then
    raise exception 'Formato de respuestas inválido';
  end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;

  insert into public.perfil_senales (usuario_id, frase_id, respuesta)
  select auth.uid(),
         f.id,
         coalesce(nullif(r->>'respuesta', ''), 'sin_respuesta')::respuesta_frase
  from jsonb_array_elements(p_respuestas) r
  join public.catalogo_frases f on f.id = (r->>'frase_id')::uuid and f.activa;

  get diagnostics n = row_count;
  if n <> jsonb_array_length(p_respuestas) then
    raise exception 'Alguna frase no existe o no está activa';
  end if;
  return n;
end $$;

CREATE FUNCTION public.guardar_respuestas(p_respuestas jsonb) RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare n int; r jsonb; q public.preguntas;
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if jsonb_typeof(p_respuestas) <> 'array' or jsonb_array_length(p_respuestas) = 0
     or jsonb_array_length(p_respuestas) > 20 then
    raise exception 'Formato de respuestas inválido';
  end if;
  if (select count(distinct x->>'pregunta') from jsonb_array_elements(p_respuestas) x)
     <> jsonb_array_length(p_respuestas) then
    raise exception 'Hay preguntas repetidas';
  end if;
  for r in select * from jsonb_array_elements(p_respuestas) loop
    select * into q from public.preguntas where clave = r->>'pregunta' and activa;
    if not found then
      raise exception 'La pregunta % no existe o no está activa', r->>'pregunta';
    end if;
    if not public.valor_valido(q.tipo, q.opciones, r->'valor') then
      raise exception 'Valor inválido para %', q.clave;
    end if;
  end loop;
  insert into public.perfil_respuestas (usuario_id, pregunta, valor)
  select auth.uid(), x->>'pregunta',
         case when jsonb_typeof(x->'valor') = 'null' then null else x->'valor' end
  from jsonb_array_elements(p_respuestas) x;
  get diagnostics n = row_count;
  return n;
end $$;

CREATE FUNCTION public.invitaciones_pendientes() RETURNS TABLE(vinculo_id uuid, nombre text, apellido text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
    select v.id, u.nombre, u.apellido
      from public.circulo_vinculos v
      join public.usuarios u on u.id = v.invitado_por
     where v.estado = 'pendiente' and v.invitado_por <> v_uid and v_uid in (v.usuario_a, v.usuario_b)
     order by v.creado_en;
end $$;

CREATE FUNCTION public.marcar_registro_simplificado() RETURNS boolean
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); n int;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if exists (select 1 from public.perfil_motivacion where usuario_id = v_uid) then return false; end if;   -- ya empezó el registro completo
  if not exists (select 1 from public.evento_invitaciones where usuario_id = v_uid) then return false; end if;  -- no llegó por un evento
  update public.usuarios set registro_simple = true where id = v_uid;
  get diagnostics n = row_count;
  return n > 0;
end $$;

CREATE FUNCTION public.mi_circulo() RETURNS TABLE(usuario_id uuid, nombre text, apellido text, desde timestamp with time zone)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
    select u.id, u.nombre, u.apellido, v.respondido_en
      from public.circulo_vinculos v
      join public.usuarios u on u.id = case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
     order by u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.mi_circulo_con_intereses() RETURNS TABLE(usuario_id uuid, nombre text, apellido text, desde timestamp with time zone, en_comun text[])
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  with mios as (
    select pi.interes from public.perfil_intereses pi
     where pi.usuario_id = v_uid and pi.nivel <> 'no_interesa'
       and pi.guardado_en = (select max(x.guardado_en) from public.perfil_intereses x where x.usuario_id = v_uid)
  ), gente as (
    select u.id as uid, u.nombre, u.apellido, v.respondido_en
      from public.circulo_vinculos v
      join public.usuarios u on u.id = case when v.usuario_a = v_uid then v.usuario_b else v.usuario_a end
     where v.estado = 'aceptado' and v_uid in (v.usuario_a, v.usuario_b)
  )
  select g.uid, g.nombre, g.apellido, g.respondido_en,
         coalesce((
           select array_agg(i.nombre order by i.orden, i.nombre)
             from public.perfil_intereses pi
             join mios m on m.interes = pi.interes
             join public.intereses i on i.clave = pi.interes and i.activo
            where pi.usuario_id = g.uid and pi.nivel <> 'no_interesa'
              and pi.guardado_en = (select max(x.guardado_en) from public.perfil_intereses x where x.usuario_id = g.uid)
         ), '{}'::text[])
    from gente g
   order by g.nombre, g.apellido;
end $$;

CREATE FUNCTION public.mis_eventos(p_incluir_circulo boolean DEFAULT false) RETURNS TABLE(id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text, finalizado boolean, visibilidad text, mi_participacion text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_pais text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  if v_pais is null then raise exception 'Usuario sin registro completo'; end if;

  return query
  with ult as (
    select max(pi.guardado_en) as t from public.perfil_intereses pi where pi.usuario_id = v_uid
  ),
  mios as (
    select pi.interes from public.perfil_intereses pi, ult
     where pi.usuario_id = v_uid and pi.guardado_en = ult.t and pi.nivel in ('habitual', 'interesa')
  ),
  resp as (
    select distinct on (er.evento_id) er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id = v_uid
     order by er.evento_id, er.guardado_en desc, er.id desc
  ),
  inv as (
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  del_circulo as (   -- eventos a los que van personas de mi círculo (solo si se pide)
    select distinct c.evento_id from public.circulo_en_eventos() c where p_incluir_circulo
  ),
  candidatos as (
    select r.evento_id from resp r where r.respuesta = 'me_anoto'
    union select inv.evento_id from inv
    union select dc.evento_id from del_circulo dc
    union select ei.evento_id from public.evento_intereses ei
           join public.eventos ev on ev.id = ei.evento_id
          where ei.interes in (select interes from mios)
            and (ev.creado_por is null or (ev.visibilidad = 'todo_wemi' and ev.pais = v_pais))
    union select ev.id from public.eventos ev
           where ev.creado_por is not null and ev.activo and ev.finalizado_en is null and ev.pais = v_pais
             and ev.visibilidad in ('circulo', 'circulo_de_circulo') and public.puede_ver_evento(ev.id, v_uid)
  ),
  base as (
    select e.*,
           exists (select 1 from inv where inv.evento_id = e.id) as fue_invitado,
           (e.creado_por is not null and e.visibilidad in ('circulo', 'circulo_de_circulo')) as por_circulo,
           exists (select 1 from del_circulo dc where dc.evento_id = e.id) as va_circulo,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id), '{}'::text[]) as cats
      from public.eventos e
      join candidatos cand on cand.evento_id = e.id
      left join resp r on r.evento_id = e.id
     where e.activo and e.finalizado_en is null
       and (e.pais = v_pais or exists (select 1 from inv where inv.evento_id = e.id))
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date
            or (e.creado_por = v_uid and e.cancelado_en is null))   -- quien organiza sigue viendo su evento ya pasado, para darlo por finalizado
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.cancelado_en is not null then 'cancelado' when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide,
         (select count(*)::int from (
            select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
             where er.evento_id = b.id
             order by er.usuario_id, er.guardado_en desc, er.id desc) t
           where t.respuesta = 'me_anoto') as anotados,
         b.aforo, b.ambiente, b.cosas_a_saber, b.cats, (b.creado_por = v_uid) as es_mio, b.fue_invitado,
         (b.cancelado_en is not null) as cancelado, b.cancelado_motivo,
         false as finalizado, b.visibilidad, public.nivel_participacion(b.id, v_uid)
    from base b
   where (b.cancelado_en is null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado or b.por_circulo or b.va_circulo))))
      or (b.cancelado_en is not null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and b.fue_invitado)))
   order by (b.cancelado_en is not null) asc,
            (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

CREATE FUNCTION public.mis_eventos_pasados() RETURNS TABLE(id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, url text, organizador text, es_mio boolean, cancelado boolean, cancelado_motivo text, finalizado boolean, finalizado_en timestamp with time zone, anotados integer, mi_puntaje smallint, feedback_pendientes integer)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_hoy date := (now() at time zone 'America/Argentina/Buenos_Aires')::date;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  with resp as (
    select distinct on (er.evento_id) er.evento_id, er.respuesta
      from public.evento_respuestas er
     where er.usuario_id = v_uid
     order by er.evento_id, er.guardado_en desc, er.id desc
  )
  select e.id, e.titulo, e.descripcion, e.fecha_inicio, e.fecha_fin, e.con_hora, e.lugar, e.direccion, e.barrio, e.url,
         o.nombre, (e.creado_por = v_uid), (e.cancelado_en is not null), e.cancelado_motivo, (e.finalizado_en is not null), e.finalizado_en,
         (select count(*)::int from public.usuarios u where public.esta_anotada(e.id, u.id)),
         f.puntaje,
         case when e.creado_por = v_uid then
           (select count(*)::int from public.usuarios u
             where u.id <> e.creado_por and public.esta_anotada(e.id, u.id)
               and not exists (select 1 from public.evento_feedback ff where ff.evento_id = e.id and ff.usuario_id = u.id))
         end
    from public.eventos e
    join resp r on r.evento_id = e.id
    left join public.usuarios o on o.id = e.creado_por
    left join public.evento_feedback f on f.evento_id = e.id and f.usuario_id = v_uid
   where e.activo
     and (e.finalizado_en is not null or coalesce(e.fecha_fin, e.fecha_inicio)::date < v_hoy)
     and (r.respuesta = 'me_anoto' or (e.creado_por = v_uid and r.respuesta <> 'no_me_interesa'))
     and coalesce(f.asistio, true)
   order by coalesce(e.fecha_fin, e.fecha_inicio) desc nulls last, e.titulo
   limit 100;
end $$;

CREATE FUNCTION public.nivel_participacion(p_evento uuid, p_usuario uuid) RETURNS text
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select coalesce((select er.visibilidad_participacion from public.evento_respuestas er
                    where er.evento_id = p_evento and er.usuario_id = p_usuario and er.respuesta = 'me_anoto'
                    order by er.guardado_en desc, er.id desc limit 1), 'circulo');
$$;

CREATE FUNCTION public.nombre_de_quien_invita(p_codigo text) RETURNS text
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select split_part(btrim(u.nombre), ' ', 1)
    from public.invitacion_codigos c join public.usuarios u on u.id = c.usuario_id
   where c.codigo = p_codigo and char_length(coalesce(p_codigo, '')) between 6 and 40;
$$;

CREATE FUNCTION public.obtener_codigo_invitacion() RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_cod text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then raise exception 'Usuario sin registro completo'; end if;
  select codigo into v_cod from public.invitacion_codigos where usuario_id = v_uid;
  if v_cod is null then
    insert into public.invitacion_codigos (usuario_id, codigo)
    values (v_uid, substr(replace(gen_random_uuid()::text, '-', ''), 1, 12))
    on conflict (usuario_id) do nothing;
    select codigo into v_cod from public.invitacion_codigos where usuario_id = v_uid;
  end if;
  return v_cod;
end $$;

CREATE FUNCTION public.organizador_del_evento(p_evento uuid) RETURNS TABLE(nombre text, en_mi_circulo boolean, es_mio boolean)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  select o.nombre,
         exists (select 1 from public.circulo_vinculos v
                  where v.estado = 'aceptado'
                    and v.usuario_a = least(v_uid, o.id) and v.usuario_b = greatest(v_uid, o.id)),
         (o.id = v_uid)
    from public.eventos e
    join public.usuarios o on o.id = e.creado_por
   where e.id = p_evento and e.activo
     and public.puede_ver_evento(e.id, v_uid);
end $$;

CREATE FUNCTION public.participantes_para_feedback(p_evento uuid) RETURNS TABLE(usuario_id uuid, nombre text, apellido text, celular text, respondio boolean, asistio boolean, puntaje smallint, comentario text)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = v_uid and e.activo) then
    raise exception 'Solo quien organiza el evento puede ver esto';
  end if;
  if not exists (select 1 from public.eventos e where e.id = p_evento and e.finalizado_en is not null) then
    raise exception 'Primero tenés que dar por finalizado el evento';
  end if;
  return query
  select u.id, u.nombre, u.apellido, u.celular, (f.usuario_id is not null), f.asistio, f.puntaje, f.comentario
    from public.usuarios u
    left join public.evento_feedback f on f.evento_id = p_evento and f.usuario_id = u.id
   where u.id <> v_uid and public.esta_anotada(p_evento, u.id)
   order by u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.participantes_visibles(p_evento uuid) RETURNS TABLE(usuario_id uuid, nombre text, apellido text, es_organizador boolean, del_circulo boolean)
    LANGUAGE plpgsql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  return query
  select u.id, u.nombre, u.apellido, (u.id = e.creado_por), public.en_circulo(v_uid, u.id)
    from public.eventos e
    join public.usuarios u on public.esta_anotada(e.id, u.id)
   where e.id = p_evento and e.activo and u.id <> v_uid
     and public.puede_ver_evento(e.id, v_uid)
     and public.puede_ver_participacion(e.id, u.id, v_uid)
   order by (u.id = e.creado_por) desc, public.en_circulo(v_uid, u.id) desc, u.nombre, u.apellido;
end $$;

CREATE FUNCTION public.puede_ver_evento(p_evento uuid, p_usuario uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select exists (
    select 1 from public.eventos e
     where e.id = p_evento and e.activo
       and (e.creado_por is null
            or e.creado_por = p_usuario
            or exists (select 1 from public.evento_invitaciones ei where ei.evento_id = e.id and ei.usuario_id = p_usuario)
            or (e.visibilidad = 'todo_wemi' and e.pais = (select u.pais from public.usuarios u where u.id = p_usuario))
            or (e.visibilidad in ('circulo', 'circulo_de_circulo') and public.en_circulo(e.creado_por, p_usuario))
            or (e.visibilidad = 'circulo_de_circulo' and public.a_dos_pasos(e.creado_por, p_usuario))));
$$;

CREATE FUNCTION public.puede_ver_participacion(p_evento uuid, p_asistente uuid, p_mira uuid) RETURNS boolean
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
  select p_mira = p_asistente
      or exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = p_mira)
      or (public.puede_ver_evento(p_evento, p_mira)
          and (exists (select 1 from public.eventos e where e.id = p_evento and e.creado_por = p_asistente)
               or case public.nivel_participacion(p_evento, p_asistente)
                    when 'todos' then true
                    when 'circulo_de_circulo' then public.a_dos_pasos(p_asistente, p_mira)
                    when 'circulo' then public.en_circulo(p_asistente, p_mira)
                    else false end));
$$;

CREATE FUNCTION public.registrar_invitacion(p_codigo text) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_inv uuid; v_a uuid; v_b uuid;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then raise exception 'Usuario sin registro completo'; end if;
  if p_codigo is null or char_length(p_codigo) not between 6 and 40 then return 'invalido'; end if;
  select usuario_id into v_inv from public.invitacion_codigos where codigo = p_codigo;
  if v_inv is null then return 'invalido'; end if;
  if v_inv = v_uid then return 'propio'; end if;
  v_a := least(v_uid, v_inv); v_b := greatest(v_uid, v_inv);
  insert into public.circulo_vinculos (usuario_a, usuario_b, invitado_por) values (v_a, v_b, v_inv)
  on conflict (usuario_a, usuario_b) do nothing;
  if not found then return 'ya_existe'; end if;
  return 'ok';
end $$;

CREATE FUNCTION public.registrar_invitacion_evento(p_evento uuid) RETURNS text
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_creador uuid; v_ult text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then raise exception 'Usuario sin registro completo'; end if;
  if p_evento is null or not exists (select 1 from public.eventos e where e.id = p_evento and e.activo and e.cancelado_en is null and e.finalizado_en is null) then return 'invalido'; end if;
  select e.creado_por into v_creador from public.eventos e where e.id = p_evento;
  if v_creador = v_uid then return 'propio'; end if;
  insert into public.evento_invitaciones (usuario_id, evento_id) values (v_uid, p_evento) on conflict do nothing;
  select er.respuesta into v_ult from public.evento_respuestas er
   where er.usuario_id = v_uid and er.evento_id = p_evento order by er.guardado_en desc, er.id desc limit 1;
  if v_ult = 'no_me_interesa' then
    insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, p_evento, 'pendiente');
  end if;
  return 'ok';
end $$;

CREATE FUNCTION public.responder_evento(p_evento uuid, p_respuesta text, p_participacion text DEFAULT NULL::text) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); v_aforo integer; v_cancelado boolean; v_finalizado boolean; v_actual text; v_n integer; v_vis text; v_creador uuid; v_part text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_respuesta is null or p_respuesta not in ('me_anoto', 'no_me_interesa', 'pendiente') then
    raise exception 'Respuesta inválida';
  end if;
  select e.aforo, e.cancelado_en is not null, e.finalizado_en is not null into v_aforo, v_cancelado, v_finalizado from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if p_respuesta = 'me_anoto' and not public.puede_ver_evento(p_evento, v_uid) then raise exception 'Este evento no está abierto para vos'; end if;
  if p_respuesta = 'me_anoto' then
    select e.visibilidad, e.creado_por into v_vis, v_creador from public.eventos e where e.id = p_evento;
    v_part := coalesce(p_participacion, public.nivel_participacion(p_evento, v_uid));
    if v_part not in ('todos', 'circulo_de_circulo', 'circulo', 'creador') then raise exception 'Elegí quién puede ver que vas a participar'; end if;
    if v_creador is distinct from v_uid
       and ((v_part = 'todos' and v_vis in ('circulo_de_circulo', 'circulo')) or (v_part = 'circulo_de_circulo' and v_vis = 'circulo')) then
      raise exception 'Esa opción es más amplia que el alcance del evento';
    end if;
  end if;
  if v_cancelado and p_respuesta = 'me_anoto' then raise exception 'El evento fue cancelado'; end if;
  if v_finalizado and p_respuesta in ('me_anoto', 'pendiente') then raise exception 'El evento ya finalizó'; end if;

  if p_respuesta = 'me_anoto' and v_aforo is not null then
    select er.respuesta into v_actual from public.evento_respuestas er
     where er.usuario_id = v_uid and er.evento_id = p_evento order by er.guardado_en desc, er.id desc limit 1;
    if v_actual is distinct from 'me_anoto' then
      select count(*) into v_n from (
        select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
         where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
       where t.respuesta = 'me_anoto';
      if v_n >= v_aforo then raise exception 'El evento ya está completo'; end if;
    end if;
  end if;
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta, visibilidad_participacion)
  values (v_uid, p_evento, p_respuesta, case when p_respuesta = 'me_anoto' then v_part end);
end $$;

CREATE FUNCTION public.responder_invitacion(p_vinculo uuid, p_acepta boolean) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
declare v_uid uuid := auth.uid(); n int;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if p_acepta is null then raise exception 'Respuesta inválida'; end if;
  update public.circulo_vinculos
     set estado = case when p_acepta then 'aceptado' else 'rechazado' end, respondido_en = now()
   where id = p_vinculo and estado = 'pendiente' and invitado_por <> v_uid and v_uid in (usuario_a, usuario_b);
  get diagnostics n = row_count;
  if n = 0 then raise exception 'La invitación no existe o ya fue respondida'; end if;
end $$;

CREATE FUNCTION public.senal_solo_agregar() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  raise exception 'perfil_senales es de solo agregar';
end $$;

CREATE FUNCTION public.siguiente_pantalla(p_dimension text, p_idioma text DEFAULT 'es-AR'::text, p_cantidad integer DEFAULT 4) RETURNS TABLE(frase_id uuid, texto text)
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  return query
    select f.id, f.texto
    from public.catalogo_frases f
    where f.activa
      and f.idioma = p_idioma
      and exists (
        select 1 from jsonb_array_elements(f.etiquetas) t
        where t->>'dimension' = p_dimension and (t->>'peso')::numeric = 1.0
      )
      and not exists (
        select 1 from public.perfil_senales s
        where s.usuario_id = auth.uid() and s.frase_id = f.id
      )
    order by random()
    limit greatest(least(p_cantidad, 10), 1);
end $$;

CREATE FUNCTION public.tabla_solo_agregar() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
  raise exception '% es de solo agregar', tg_table_name;
end $$;

CREATE FUNCTION public.validar_datos_evento(p_pais text, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric) RETURNS TABLE(titulo text, descripcion text, lugar text, inicio timestamp without time zone, fin timestamp without time zone, categorias text[], ambiente jsonb, cosas text[], precio_texto text)
    LANGUAGE plpgsql STABLE
    SET search_path TO 'public', 'pg_temp'
    AS $_$
declare
  v_pais text := p_pais;
  v_titulo text := btrim(coalesce(p_titulo, ''));
  v_desc text := btrim(coalesce(p_descripcion, ''));
  v_lugar text := btrim(coalesce(p_lugar, ''));
  v_ini timestamp;
  v_fin timestamp;
  v_cosas text[] := coalesce(p_cosas, '{}');
  v_amb jsonb := null;
  v_hoy date := (now() at time zone 'America/Argentina/Buenos_Aires')::date;
  v_texto text;
  v_cats text[];
begin
  if char_length(v_titulo) = 0 then raise exception 'Falta el título'; end if;
  if char_length(v_titulo) > 200 then raise exception 'El título es demasiado largo (máximo 200 letras)'; end if;
  if char_length(v_desc) = 0 then raise exception 'Falta la descripción'; end if;
  if char_length(v_desc) > 2000 then raise exception 'La descripción es demasiado larga (máximo 2000 letras)'; end if;
  if char_length(v_lugar) = 0 then raise exception 'Falta el lugar'; end if;
  if char_length(v_lugar) > 200 then raise exception 'El lugar es demasiado largo (máximo 200 letras)'; end if;
  if p_fecha is null then raise exception 'Falta la fecha'; end if;
  if p_fecha < v_hoy then raise exception 'La fecha no puede ser anterior a hoy'; end if;
  if p_hora_fin is not null and p_hora_inicio is null then raise exception 'Si ponés hora de fin, poné también la de inicio'; end if;
  if p_hora_fin is not null and p_hora_fin <= p_hora_inicio then raise exception 'La hora de fin tiene que ser posterior a la de inicio'; end if;

  v_ini := p_fecha + coalesce(p_hora_inicio, time '00:00');
  v_fin := case when p_hora_fin is not null then p_fecha + p_hora_fin else null end;

  v_cats := coalesce((select array_agg(distinct c) from unnest(coalesce(p_categorias, '{}'::text[])) c), '{}'::text[]);
  if exists (select 1 from unnest(v_cats) c where not exists (select 1 from public.intereses i where i.clave = c and i.activo)) then
    raise exception 'Alguna categoría no existe';
  end if;
  if p_aforo is not null and (p_aforo < 2 or p_aforo > 100000) then raise exception 'El aforo tiene que ser de al menos 2 personas'; end if;
  if p_precio is not null and (p_precio < 0 or p_precio > 100000000) then raise exception 'El precio no es válido'; end if;
  if not (v_cosas <@ array['movilidad_reducida', 'kids_friendly', 'pets_friendly']) then raise exception 'Alguna opción de "cosas a saber" no es válida'; end if;

  -- Ambiente: igual que en el registro. Cada pregunta puede tener una, las dos o ninguna opción.
  if p_ambiente is not null and p_ambiente <> '{}'::jsonb then
    if jsonb_typeof(p_ambiente) <> 'object' then raise exception 'Formato de ambiente inválido'; end if;
    if exists (
      select 1 from jsonb_each(p_ambiente) e
       where e.key not in ('ambiente_aforo','ambiente_energia','ambiente_formalidad','ambiente_lugar','ambiente_momento','ambiente_movimiento')
          or jsonb_typeof(e.value) <> 'array'
          or exists (select 1 from jsonb_array_elements(e.value) x
                      where jsonb_typeof(x) <> 'string'
                         or (x #>> '{}') not in ('multitudinario','intimo','animado','tranquilo','formal','informal',
                                                 'aire_libre','bajo_techo','de_dia','de_noche','sentado','en_movimiento'))
    ) then raise exception 'Respuestas de ambiente inválidas'; end if;
    v_amb := p_ambiente;
  end if;

  -- Texto del precio, en el formato de cada país: AR "$15.000 ARS", ES "12,50 €".
  if p_precio is not null then
    v_texto := regexp_replace(trunc(p_precio)::bigint::text, '(\d)(?=(\d{3})+$)', '\1.', 'g');
    if p_precio <> trunc(p_precio) then v_texto := v_texto || ',' || lpad(((p_precio - trunc(p_precio)) * 100)::int::text, 2, '0'); end if;
    v_texto := case when p_precio = 0 then 'Gratis'
                    when v_pais = 'AR' then '$' || v_texto || ' ARS'
                    else v_texto || ' €' end;
  end if;

  return query select v_titulo, v_desc, v_lugar, v_ini, v_fin, v_cats, v_amb, v_cosas, v_texto;
end $_$;

CREATE FUNCTION public.valor_valido(p_tipo public.pregunta_tipo, p_opciones jsonb, p_valor jsonb) RETURNS boolean
    LANGUAGE plpgsql IMMUTABLE
    AS $_$
begin
  if p_valor is null or jsonb_typeof(p_valor) = 'null' then
    return true;    -- sin respuesta
  end if;
  case p_tipo
    when 'escala' then
      return jsonb_typeof(p_valor) = 'number' and (p_valor #>> '{}') ~ '^[1-5]$';
    when 'una_opcion' then
      return jsonb_typeof(p_valor) = 'string' and p_opciones ? (p_valor #>> '{}');
    when 'pares', 'varias' then
      if jsonb_typeof(p_valor) <> 'array' or jsonb_array_length(p_valor) = 0 then return false; end if;
      return not exists (
               select 1 from jsonb_array_elements(p_valor) e
               where jsonb_typeof(e) <> 'string' or not (p_opciones ? (e #>> '{}')))
             and (select count(distinct e) from jsonb_array_elements(p_valor) e) = jsonb_array_length(p_valor);
    when 'matriz' then
      if jsonb_typeof(p_valor) <> 'array' or jsonb_array_length(p_valor) = 0
         or jsonb_array_length(p_valor) > 21 then return false; end if;
      return not exists (
               select 1 from jsonb_array_elements(p_valor) e
               where jsonb_typeof(e) <> 'object'
                  or not (e ? 'dia' and e ? 'franja')
                  or not ((p_opciones->'dias') ? (e->>'dia'))
                  or not ((p_opciones->'franjas') ? (e->>'franja')))
             and (select count(distinct e) from jsonb_array_elements(p_valor) e) = jsonb_array_length(p_valor);
    when 'texto' then
      return jsonb_typeof(p_valor) = 'string' and length(trim(p_valor #>> '{}')) > 0
             and length(p_valor #>> '{}') <= 1000;
  end case;
  return false;
end $_$;

SET default_tablespace = '';

SET default_table_access_method = heap;

CREATE TABLE public.catalogo_frases (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    concepto_id uuid NOT NULL,
    idioma text NOT NULL,
    texto text NOT NULL,
    etiquetas jsonb NOT NULL,
    version_catalogo integer DEFAULT 0 NOT NULL,
    activa boolean DEFAULT true NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT catalogo_frases_etiquetas_check CHECK (public.etiquetas_validas(etiquetas))
);

CREATE TABLE public.circulo_vinculos (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    usuario_a uuid NOT NULL,
    usuario_b uuid NOT NULL,
    invitado_por uuid NOT NULL,
    estado text DEFAULT 'pendiente'::text NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    respondido_en timestamp with time zone,
    CONSTRAINT circulo_vinculos_check CHECK ((usuario_a < usuario_b)),
    CONSTRAINT circulo_vinculos_check1 CHECK (((invitado_por = usuario_a) OR (invitado_por = usuario_b))),
    CONSTRAINT circulo_vinculos_estado_check CHECK ((estado = ANY (ARRAY['pendiente'::text, 'aceptado'::text, 'rechazado'::text])))
);

CREATE TABLE public.evento_feedback (
    evento_id uuid NOT NULL,
    usuario_id uuid NOT NULL,
    asistio boolean NOT NULL,
    puntaje smallint,
    comentario text,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    actualizado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT evento_feedback_check CHECK ((asistio OR ((puntaje IS NULL) AND (comentario IS NULL)))),
    CONSTRAINT evento_feedback_comentario_check CHECK ((char_length(comentario) <= 1000)),
    CONSTRAINT evento_feedback_puntaje_check CHECK (((puntaje >= 1) AND (puntaje <= 5)))
);

CREATE TABLE public.evento_intereses (
    evento_id uuid NOT NULL,
    interes text NOT NULL
);

CREATE TABLE public.evento_invitaciones (
    usuario_id uuid NOT NULL,
    evento_id uuid NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.evento_respuestas (
    id bigint NOT NULL,
    usuario_id uuid NOT NULL,
    evento_id uuid NOT NULL,
    respuesta text NOT NULL,
    guardado_en timestamp with time zone DEFAULT now() NOT NULL,
    visibilidad_participacion text,
    CONSTRAINT evento_respuestas_respuesta_check CHECK ((respuesta = ANY (ARRAY['me_anoto'::text, 'no_me_interesa'::text, 'pendiente'::text]))),
    CONSTRAINT evento_respuestas_visibilidad_participacion_check CHECK ((visibilidad_participacion = ANY (ARRAY['todos'::text, 'circulo_de_circulo'::text, 'circulo'::text, 'creador'::text])))
);

ALTER TABLE public.evento_respuestas ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.evento_respuestas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.eventos (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    titulo text NOT NULL,
    descripcion text,
    pais text NOT NULL,
    fecha_inicio timestamp without time zone,
    fecha_fin timestamp without time zone,
    con_hora boolean DEFAULT false NOT NULL,
    lugar text,
    direccion text,
    barrio text,
    precio_texto text,
    url text,
    origen text NOT NULL,
    fuente text,
    fuente_id text,
    activo boolean DEFAULT true NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    aforo integer,
    ambiente jsonb,
    cosas_a_saber text[] DEFAULT '{}'::text[] NOT NULL,
    precio numeric(12,2),
    creado_por uuid,
    cancelado_en timestamp with time zone,
    cancelado_motivo text,
    finalizado_en timestamp with time zone,
    visibilidad text DEFAULT 'invitados'::text NOT NULL,
    CONSTRAINT eventos_aforo_check CHECK (((aforo IS NULL) OR ((aforo >= 2) AND (aforo <= 100000)))),
    CONSTRAINT eventos_cancelado_motivo_check CHECK (((cancelado_motivo IS NULL) OR (char_length(cancelado_motivo) <= 300))),
    CONSTRAINT eventos_check CHECK (((fecha_fin IS NULL) OR (fecha_inicio IS NULL) OR (fecha_fin >= fecha_inicio))),
    CONSTRAINT eventos_cosas_validas CHECK ((cosas_a_saber <@ ARRAY['movilidad_reducida'::text, 'kids_friendly'::text, 'pets_friendly'::text])),
    CONSTRAINT eventos_descripcion_check CHECK (((descripcion IS NULL) OR (char_length(descripcion) <= 2000))),
    CONSTRAINT eventos_origen_check CHECK ((origen = ANY (ARRAY['propio'::text, 'importado'::text]))),
    CONSTRAINT eventos_pais_check CHECK ((pais = ANY (ARRAY['AR'::text, 'ES'::text]))),
    CONSTRAINT eventos_precio_check CHECK (((precio IS NULL) OR (precio >= (0)::numeric))),
    CONSTRAINT eventos_titulo_check CHECK (((char_length(btrim(titulo)) >= 1) AND (char_length(btrim(titulo)) <= 200))),
    CONSTRAINT eventos_url_check CHECK (((url IS NULL) OR (url ~ '^https?://'::text))),
    CONSTRAINT eventos_visibilidad_check CHECK ((visibilidad = ANY (ARRAY['todo_wemi'::text, 'circulo_de_circulo'::text, 'circulo'::text, 'invitados'::text])))
);

CREATE TABLE public.intereses (
    clave text NOT NULL,
    nombre text NOT NULL,
    grupo text NOT NULL,
    orden smallint NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    CONSTRAINT intereses_grupo_check CHECK ((grupo = ANY (ARRAY['comer_beber'::text, 'arte_cultura'::text, 'aire_movimiento'::text, 'hacer_compartir'::text])))
);

CREATE TABLE public.invitacion_codigos (
    usuario_id uuid NOT NULL,
    codigo text NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.perfil_intereses (
    id bigint NOT NULL,
    usuario_id uuid NOT NULL,
    interes text NOT NULL,
    habitual boolean,
    favorito boolean DEFAULT false,
    guardado_en timestamp with time zone DEFAULT now() NOT NULL,
    nivel text,
    CONSTRAINT perfil_intereses_nivel_check CHECK ((nivel = ANY (ARRAY['habitual'::text, 'interesa'::text, 'no_interesa'::text])))
);

CREATE TABLE public.perfil_motivacion (
    id bigint NOT NULL,
    usuario_id uuid NOT NULL,
    motivo public.motivacion NOT NULL,
    posicion smallint NOT NULL,
    guardado_en timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT perfil_motivacion_posicion_check CHECK (((posicion >= 1) AND (posicion <= 4)))
);

CREATE TABLE public.perfil_respuestas (
    id bigint NOT NULL,
    usuario_id uuid NOT NULL,
    pregunta text NOT NULL,
    valor jsonb,
    guardado_en timestamp with time zone DEFAULT now() NOT NULL
);

CREATE TABLE public.usuarios (
    id uuid NOT NULL,
    nombre text NOT NULL,
    apellido text NOT NULL,
    celular text NOT NULL,
    rango_etario public.rango_etario NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL,
    pais text,
    provincia text,
    localidad text,
    consentimiento_en timestamp with time zone,
    registro_simple boolean DEFAULT false NOT NULL,
    CONSTRAINT usuarios_apellido_check CHECK ((length(TRIM(BOTH FROM apellido)) > 0)),
    CONSTRAINT usuarios_celular_check CHECK ((length(TRIM(BOTH FROM celular)) > 0)),
    CONSTRAINT usuarios_nombre_check CHECK ((length(TRIM(BOTH FROM nombre)) > 0)),
    CONSTRAINT usuarios_pais_check CHECK ((pais = ANY (ARRAY['AR'::text, 'ES'::text])))
);

CREATE VIEW public.mi_perfil AS
 SELECT id AS usuario_id,
    ( SELECT COALESCE(jsonb_agg(m.motivo ORDER BY m.posicion), '[]'::jsonb) AS "coalesce"
           FROM public.perfil_motivacion m
          WHERE ((m.usuario_id = u.id) AND (m.guardado_en = ( SELECT max(perfil_motivacion.guardado_en) AS max
                   FROM public.perfil_motivacion
                  WHERE (perfil_motivacion.usuario_id = u.id))))) AS motivacion,
    ( SELECT COALESCE(jsonb_agg(jsonb_build_object('interes', i.interes, 'nivel', i.nivel) ORDER BY i.interes), '[]'::jsonb) AS "coalesce"
           FROM public.perfil_intereses i
          WHERE ((i.usuario_id = u.id) AND (i.guardado_en = ( SELECT max(perfil_intereses.guardado_en) AS max
                   FROM public.perfil_intereses
                  WHERE (perfil_intereses.usuario_id = u.id))))) AS intereses,
    ( SELECT COALESCE(jsonb_object_agg(r.pregunta, r.valor), '{}'::jsonb) AS "coalesce"
           FROM ( SELECT DISTINCT ON (perfil_respuestas.pregunta) perfil_respuestas.pregunta,
                    perfil_respuestas.valor
                   FROM public.perfil_respuestas
                  WHERE (perfil_respuestas.usuario_id = u.id)
                  ORDER BY perfil_respuestas.pregunta, perfil_respuestas.guardado_en DESC, perfil_respuestas.id DESC) r) AS respuestas
   FROM public.usuarios u
  WHERE (id = auth.uid());

CREATE TABLE public.perfil_senales (
    id bigint NOT NULL,
    usuario_id uuid NOT NULL,
    frase_id uuid NOT NULL,
    respuesta public.respuesta_frase NOT NULL,
    creado_en timestamp with time zone DEFAULT now() NOT NULL
);

CREATE VIEW public.perfil_actual AS
 SELECT s.usuario_id,
    (t.value ->> 'dimension'::text) AS dimension,
    (t.value ->> 'valor'::text) AS valor,
    round((sum(
        CASE s.respuesta
            WHEN 'me_gusta'::public.respuesta_frase THEN ((t.value ->> 'peso'::text))::numeric
            WHEN 'no_es_lo_mio'::public.respuesta_frase THEN (- ((t.value ->> 'peso'::text))::numeric)
            ELSE NULL::numeric
        END) / NULLIF(sum(((t.value ->> 'peso'::text))::numeric) FILTER (WHERE (s.respuesta = ANY (ARRAY['me_gusta'::public.respuesta_frase, 'no_es_lo_mio'::public.respuesta_frase]))), (0)::numeric)), 2) AS afinidad,
    COALESCE(sum(((t.value ->> 'peso'::text))::numeric) FILTER (WHERE (s.respuesta = ANY (ARRAY['me_gusta'::public.respuesta_frase, 'no_es_lo_mio'::public.respuesta_frase]))), (0)::numeric) AS evidencia,
    COALESCE(sum(((t.value ->> 'peso'::text))::numeric) FILTER (WHERE (s.respuesta = 'depende'::public.respuesta_frase)), (0)::numeric) AS peso_depende,
    COALESCE(sum(((t.value ->> 'peso'::text))::numeric) FILTER (WHERE (s.respuesta = 'sin_respuesta'::public.respuesta_frase)), (0)::numeric) AS peso_sin_respuesta
   FROM ((public.perfil_senales s
     JOIN public.catalogo_frases f ON ((f.id = s.frase_id)))
     CROSS JOIN LATERAL jsonb_array_elements(f.etiquetas) t(value))
  WHERE (s.usuario_id = auth.uid())
  GROUP BY s.usuario_id, (t.value ->> 'dimension'::text), (t.value ->> 'valor'::text);

ALTER TABLE public.perfil_intereses ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.perfil_intereses_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE public.perfil_motivacion ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.perfil_motivacion_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE public.perfil_respuestas ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.perfil_respuestas_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE public.perfil_senales ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.perfil_senales_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.preguntas (
    clave text NOT NULL,
    capa smallint NOT NULL,
    tipo public.pregunta_tipo NOT NULL,
    opciones jsonb,
    activa boolean DEFAULT true NOT NULL,
    CONSTRAINT preguntas_capa_check CHECK ((capa = ANY (ARRAY[2, 3])))
);

ALTER TABLE ONLY public.catalogo_frases
    ADD CONSTRAINT catalogo_frases_concepto_id_idioma_key UNIQUE (concepto_id, idioma);

ALTER TABLE ONLY public.catalogo_frases
    ADD CONSTRAINT catalogo_frases_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.circulo_vinculos
    ADD CONSTRAINT circulo_vinculos_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.circulo_vinculos
    ADD CONSTRAINT circulo_vinculos_usuario_a_usuario_b_key UNIQUE (usuario_a, usuario_b);

ALTER TABLE ONLY public.evento_feedback
    ADD CONSTRAINT evento_feedback_pkey PRIMARY KEY (evento_id, usuario_id);

ALTER TABLE ONLY public.evento_intereses
    ADD CONSTRAINT evento_intereses_pkey PRIMARY KEY (evento_id, interes);

ALTER TABLE ONLY public.evento_invitaciones
    ADD CONSTRAINT evento_invitaciones_pkey PRIMARY KEY (usuario_id, evento_id);

ALTER TABLE ONLY public.evento_respuestas
    ADD CONSTRAINT evento_respuestas_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.eventos
    ADD CONSTRAINT eventos_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.intereses
    ADD CONSTRAINT intereses_pkey PRIMARY KEY (clave);

ALTER TABLE ONLY public.invitacion_codigos
    ADD CONSTRAINT invitacion_codigos_codigo_key UNIQUE (codigo);

ALTER TABLE ONLY public.invitacion_codigos
    ADD CONSTRAINT invitacion_codigos_pkey PRIMARY KEY (usuario_id);

ALTER TABLE ONLY public.perfil_intereses
    ADD CONSTRAINT perfil_intereses_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.perfil_intereses
    ADD CONSTRAINT perfil_intereses_usuario_id_guardado_en_interes_key UNIQUE (usuario_id, guardado_en, interes);

ALTER TABLE ONLY public.perfil_motivacion
    ADD CONSTRAINT perfil_motivacion_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.perfil_motivacion
    ADD CONSTRAINT perfil_motivacion_usuario_id_guardado_en_motivo_key UNIQUE (usuario_id, guardado_en, motivo);

ALTER TABLE ONLY public.perfil_motivacion
    ADD CONSTRAINT perfil_motivacion_usuario_id_guardado_en_posicion_key UNIQUE (usuario_id, guardado_en, posicion);

ALTER TABLE ONLY public.perfil_respuestas
    ADD CONSTRAINT perfil_respuestas_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.perfil_senales
    ADD CONSTRAINT perfil_senales_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.preguntas
    ADD CONSTRAINT preguntas_pkey PRIMARY KEY (clave);

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_celular_key UNIQUE (celular);

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_pkey PRIMARY KEY (id);

CREATE INDEX idx_circulo_a ON public.circulo_vinculos USING btree (usuario_a, estado);

CREATE INDEX idx_circulo_b ON public.circulo_vinculos USING btree (usuario_b, estado);

CREATE INDEX idx_evento_intereses_interes ON public.evento_intereses USING btree (interes, evento_id);

CREATE INDEX idx_evento_respuestas ON public.evento_respuestas USING btree (usuario_id, evento_id, guardado_en DESC, id DESC);

CREATE INDEX idx_evento_respuestas_evento ON public.evento_respuestas USING btree (evento_id, usuario_id, guardado_en DESC, id DESC);

CREATE INDEX idx_perfil_intereses_usuario ON public.perfil_intereses USING btree (usuario_id);

CREATE INDEX idx_perfil_respuestas_usuario ON public.perfil_respuestas USING btree (usuario_id, pregunta);

CREATE INDEX idx_senales_usuario ON public.perfil_senales USING btree (usuario_id);

CREATE UNIQUE INDEX uq_eventos_fuente ON public.eventos USING btree (fuente, fuente_id) WHERE ((fuente IS NOT NULL) AND (fuente_id IS NOT NULL));

CREATE TRIGGER trg_evento_respuestas_no_update BEFORE UPDATE ON public.evento_respuestas FOR EACH ROW EXECUTE FUNCTION public.tabla_solo_agregar();

CREATE TRIGGER trg_frase_inmutable BEFORE UPDATE ON public.catalogo_frases FOR EACH ROW EXECUTE FUNCTION public.frase_inmutable();

CREATE TRIGGER trg_intereses_no_update BEFORE UPDATE ON public.perfil_intereses FOR EACH ROW EXECUTE FUNCTION public.tabla_solo_agregar();

CREATE TRIGGER trg_motivacion_no_update BEFORE UPDATE ON public.perfil_motivacion FOR EACH ROW EXECUTE FUNCTION public.tabla_solo_agregar();

CREATE TRIGGER trg_respuestas_no_update BEFORE UPDATE ON public.perfil_respuestas FOR EACH ROW EXECUTE FUNCTION public.tabla_solo_agregar();

CREATE TRIGGER trg_senal_no_update BEFORE UPDATE ON public.perfil_senales FOR EACH ROW EXECUTE FUNCTION public.senal_solo_agregar();

ALTER TABLE ONLY public.circulo_vinculos
    ADD CONSTRAINT circulo_vinculos_invitado_por_fkey FOREIGN KEY (invitado_por) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.circulo_vinculos
    ADD CONSTRAINT circulo_vinculos_usuario_a_fkey FOREIGN KEY (usuario_a) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.circulo_vinculos
    ADD CONSTRAINT circulo_vinculos_usuario_b_fkey FOREIGN KEY (usuario_b) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_feedback
    ADD CONSTRAINT evento_feedback_evento_id_fkey FOREIGN KEY (evento_id) REFERENCES public.eventos(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_feedback
    ADD CONSTRAINT evento_feedback_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_intereses
    ADD CONSTRAINT evento_intereses_evento_id_fkey FOREIGN KEY (evento_id) REFERENCES public.eventos(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_intereses
    ADD CONSTRAINT evento_intereses_interes_fkey FOREIGN KEY (interes) REFERENCES public.intereses(clave);

ALTER TABLE ONLY public.evento_invitaciones
    ADD CONSTRAINT evento_invitaciones_evento_id_fkey FOREIGN KEY (evento_id) REFERENCES public.eventos(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_invitaciones
    ADD CONSTRAINT evento_invitaciones_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_respuestas
    ADD CONSTRAINT evento_respuestas_evento_id_fkey FOREIGN KEY (evento_id) REFERENCES public.eventos(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.evento_respuestas
    ADD CONSTRAINT evento_respuestas_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.eventos
    ADD CONSTRAINT eventos_creado_por_fkey FOREIGN KEY (creado_por) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.invitacion_codigos
    ADD CONSTRAINT invitacion_codigos_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.perfil_intereses
    ADD CONSTRAINT perfil_intereses_interes_fkey FOREIGN KEY (interes) REFERENCES public.intereses(clave);

ALTER TABLE ONLY public.perfil_intereses
    ADD CONSTRAINT perfil_intereses_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.perfil_motivacion
    ADD CONSTRAINT perfil_motivacion_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.perfil_respuestas
    ADD CONSTRAINT perfil_respuestas_pregunta_fkey FOREIGN KEY (pregunta) REFERENCES public.preguntas(clave);

ALTER TABLE ONLY public.perfil_respuestas
    ADD CONSTRAINT perfil_respuestas_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.perfil_senales
    ADD CONSTRAINT perfil_senales_frase_id_fkey FOREIGN KEY (frase_id) REFERENCES public.catalogo_frases(id);

ALTER TABLE ONLY public.perfil_senales
    ADD CONSTRAINT perfil_senales_usuario_id_fkey FOREIGN KEY (usuario_id) REFERENCES public.usuarios(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.usuarios
    ADD CONSTRAINT usuarios_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE public.catalogo_frases ENABLE ROW LEVEL SECURITY;

CREATE POLICY catalogo_intereses_lee ON public.intereses FOR SELECT TO authenticated USING (activo);

CREATE POLICY catalogo_preguntas_lee ON public.preguntas FOR SELECT TO authenticated USING (activa);

ALTER TABLE public.circulo_vinculos ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.evento_feedback ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.evento_intereses ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.evento_invitaciones ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.evento_respuestas ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.eventos ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.intereses ENABLE ROW LEVEL SECURITY;

CREATE POLICY intereses_perfil_lee_propios ON public.perfil_intereses FOR SELECT TO authenticated USING ((usuario_id = auth.uid()));

ALTER TABLE public.invitacion_codigos ENABLE ROW LEVEL SECURITY;

CREATE POLICY motivacion_lee_propia ON public.perfil_motivacion FOR SELECT TO authenticated USING ((usuario_id = auth.uid()));

ALTER TABLE public.perfil_intereses ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.perfil_motivacion ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.perfil_respuestas ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.perfil_senales ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.preguntas ENABLE ROW LEVEL SECURITY;

CREATE POLICY respuestas_lee_propias ON public.perfil_respuestas FOR SELECT TO authenticated USING ((usuario_id = auth.uid()));

CREATE POLICY senales_lee_propias ON public.perfil_senales FOR SELECT TO authenticated USING ((usuario_id = auth.uid()));

ALTER TABLE public.usuarios ENABLE ROW LEVEL SECURITY;

CREATE POLICY usuarios_lee_propio ON public.usuarios FOR SELECT TO authenticated USING ((id = auth.uid()));

--
-- PostgreSQL database dump complete
--



-- ---------- Permisos: nadie toca las tablas directamente, solo las funciones ----------
set search_path = public, pg_temp;
revoke all on table public.catalogo_frases from public, anon, authenticated;
revoke all on table public.circulo_vinculos from public, anon, authenticated;
revoke all on table public.evento_feedback from public, anon, authenticated;
revoke all on table public.evento_intereses from public, anon, authenticated;
revoke all on table public.evento_invitaciones from public, anon, authenticated;
revoke all on table public.evento_respuestas from public, anon, authenticated;
revoke all on table public.eventos from public, anon, authenticated;
revoke all on table public.intereses from public, anon, authenticated;
revoke all on table public.invitacion_codigos from public, anon, authenticated;
revoke all on table public.perfil_intereses from public, anon, authenticated;
revoke all on table public.perfil_motivacion from public, anon, authenticated;
revoke all on table public.perfil_respuestas from public, anon, authenticated;
revoke all on table public.perfil_senales from public, anon, authenticated;
revoke all on table public.preguntas from public, anon, authenticated;
revoke all on table public.usuarios from public, anon, authenticated;
grant SELECT on table public.intereses to authenticated;
grant SELECT on table public.perfil_intereses to authenticated;
grant SELECT on table public.perfil_motivacion to authenticated;
grant SELECT on table public.perfil_respuestas to authenticated;
grant SELECT on table public.perfil_senales to authenticated;
grant SELECT on table public.preguntas to authenticated;
grant SELECT on table public.usuarios to authenticated;
revoke all on function public.a_dos_pasos(p_a uuid, p_b uuid) from public, anon, authenticated;
revoke all on function public.anotados_de_mi_evento(p_evento uuid) from public, anon, authenticated;
revoke all on function public.asistentes_para_conectar(p_evento uuid) from public, anon, authenticated;
revoke all on function public.cancelar_evento(p_evento uuid, p_motivo text) from public, anon, authenticated;
revoke all on function public.celular_registrado(p_celular text) from public, anon, authenticated;
revoke all on function public.circulo_en_eventos() from public, anon, authenticated;
revoke all on function public.circulo_para_invitar() from public, anon, authenticated;
revoke all on function public.crear_evento(p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text) from public, anon, authenticated;
revoke all on function public.crear_usuario(p_nombre text, p_apellido text, p_celular text, p_rango_etario rango_etario, p_pais text, p_provincia text, p_localidad text, p_acepta boolean) from public, anon, authenticated;
revoke all on function public.editar_evento(p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text) from public, anon, authenticated;
revoke all on function public.en_circulo(p_a uuid, p_b uuid) from public, anon, authenticated;
revoke all on function public.esta_anotada(p_evento uuid, p_usuario uuid) from public, anon, authenticated;
revoke all on function public.evento_editable(p_evento uuid) from public, anon, authenticated;
revoke all on function public.evento_para_feedback(p_evento uuid) from public, anon, authenticated;
revoke all on function public.evento_titulo_publico(p_evento uuid) from public, anon, authenticated;
revoke all on function public.finalizar_evento(p_evento uuid) from public, anon, authenticated;
revoke all on function public.guardar_feedback(p_evento uuid, p_asistio boolean, p_puntaje integer, p_comentario text) from public, anon, authenticated;
revoke all on function public.guardar_intereses(p_niveles jsonb) from public, anon, authenticated;
revoke all on function public.guardar_motivacion(p_orden text[]) from public, anon, authenticated;
revoke all on function public.guardar_pantalla(p_respuestas jsonb) from public, anon, authenticated;
revoke all on function public.guardar_respuestas(p_respuestas jsonb) from public, anon, authenticated;
revoke all on function public.invitaciones_pendientes() from public, anon, authenticated;
revoke all on function public.marcar_registro_simplificado() from public, anon, authenticated;
revoke all on function public.mi_circulo() from public, anon, authenticated;
revoke all on function public.mi_circulo_con_intereses() from public, anon, authenticated;
revoke all on function public.mis_eventos(p_incluir_circulo boolean) from public, anon, authenticated;
revoke all on function public.mis_eventos_pasados() from public, anon, authenticated;
revoke all on function public.nivel_participacion(p_evento uuid, p_usuario uuid) from public, anon, authenticated;
revoke all on function public.nombre_de_quien_invita(p_codigo text) from public, anon, authenticated;
revoke all on function public.obtener_codigo_invitacion() from public, anon, authenticated;
revoke all on function public.organizador_del_evento(p_evento uuid) from public, anon, authenticated;
revoke all on function public.participantes_para_feedback(p_evento uuid) from public, anon, authenticated;
revoke all on function public.participantes_visibles(p_evento uuid) from public, anon, authenticated;
revoke all on function public.puede_ver_evento(p_evento uuid, p_usuario uuid) from public, anon, authenticated;
revoke all on function public.puede_ver_participacion(p_evento uuid, p_asistente uuid, p_mira uuid) from public, anon, authenticated;
revoke all on function public.registrar_invitacion(p_codigo text) from public, anon, authenticated;
revoke all on function public.registrar_invitacion_evento(p_evento uuid) from public, anon, authenticated;
revoke all on function public.responder_evento(p_evento uuid, p_respuesta text, p_participacion text) from public, anon, authenticated;
revoke all on function public.responder_invitacion(p_vinculo uuid, p_acepta boolean) from public, anon, authenticated;
revoke all on function public.siguiente_pantalla(p_dimension text, p_idioma text, p_cantidad integer) from public, anon, authenticated;
revoke all on function public.validar_datos_evento(p_pais text, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric) from public, anon, authenticated;
revoke all on function public.valor_valido(p_tipo pregunta_tipo, p_opciones jsonb, p_valor jsonb) from public, anon, authenticated;
grant execute on function public.anotados_de_mi_evento(p_evento uuid) to authenticated;
grant execute on function public.asistentes_para_conectar(p_evento uuid) to authenticated;
grant execute on function public.cancelar_evento(p_evento uuid, p_motivo text) to authenticated;
grant execute on function public.celular_registrado(p_celular text) to anon, authenticated;
grant execute on function public.circulo_en_eventos() to authenticated;
grant execute on function public.circulo_para_invitar() to authenticated;
grant execute on function public.crear_evento(p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text) to authenticated;
grant execute on function public.crear_usuario(p_nombre text, p_apellido text, p_celular text, p_rango_etario rango_etario, p_pais text, p_provincia text, p_localidad text, p_acepta boolean) to authenticated;
grant execute on function public.editar_evento(p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric, p_visibilidad text) to authenticated;
grant execute on function public.etiquetas_validas(e jsonb) to anon, authenticated;
grant execute on function public.evento_editable(p_evento uuid) to authenticated;
grant execute on function public.evento_para_feedback(p_evento uuid) to authenticated;
grant execute on function public.evento_titulo_publico(p_evento uuid) to anon, authenticated;
grant execute on function public.finalizar_evento(p_evento uuid) to authenticated;
grant execute on function public.frase_inmutable() to anon, authenticated;
grant execute on function public.guardar_feedback(p_evento uuid, p_asistio boolean, p_puntaje integer, p_comentario text) to authenticated;
grant execute on function public.guardar_intereses(p_niveles jsonb) to authenticated;
grant execute on function public.guardar_motivacion(p_orden text[]) to authenticated;
grant execute on function public.guardar_pantalla(p_respuestas jsonb) to authenticated;
grant execute on function public.guardar_respuestas(p_respuestas jsonb) to authenticated;
grant execute on function public.invitaciones_pendientes() to authenticated;
grant execute on function public.marcar_registro_simplificado() to authenticated;
grant execute on function public.mi_circulo() to authenticated;
grant execute on function public.mi_circulo_con_intereses() to authenticated;
grant execute on function public.mis_eventos(p_incluir_circulo boolean) to authenticated;
grant execute on function public.mis_eventos_pasados() to authenticated;
grant execute on function public.nombre_de_quien_invita(p_codigo text) to anon, authenticated;
grant execute on function public.obtener_codigo_invitacion() to authenticated;
grant execute on function public.organizador_del_evento(p_evento uuid) to authenticated;
grant execute on function public.participantes_para_feedback(p_evento uuid) to authenticated;
grant execute on function public.participantes_visibles(p_evento uuid) to authenticated;
grant execute on function public.registrar_invitacion(p_codigo text) to authenticated;
grant execute on function public.registrar_invitacion_evento(p_evento uuid) to authenticated;
grant execute on function public.responder_evento(p_evento uuid, p_respuesta text, p_participacion text) to authenticated;
grant execute on function public.responder_invitacion(p_vinculo uuid, p_acepta boolean) to authenticated;
grant execute on function public.senal_solo_agregar() to anon, authenticated;
grant execute on function public.siguiente_pantalla(p_dimension text, p_idioma text, p_cantidad integer) to authenticated;
grant execute on function public.tabla_solo_agregar() to anon, authenticated;

-- ---------- Catálogo: intereses y preguntas ----------
INSERT INTO public.intereses VALUES ('gastronomia', 'Comer o cenar en un restaurante', 'comer_beber', 1, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('vino_cata', 'Cata de vino o coctelería', 'comer_beber', 2, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('cafe_charla', 'Café y charla', 'comer_beber', 3, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('musica_vivo', 'Música en vivo', 'arte_cultura', 1, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('cine', 'Cine', 'arte_cultura', 2, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('teatro', 'Teatro', 'arte_cultura', 3, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('lectura', 'Club de lectura', 'arte_cultura', 4, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('museos_arte', 'Museos y exposiciones', 'arte_cultura', 5, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('caminatas', 'Caminatas por la ciudad', 'aire_movimiento', 1, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('actividad_suave', 'Actividad física suave', 'aire_movimiento', 2, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('juegos_mesa', 'Juegos de mesa o cartas', 'hacer_compartir', 1, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('juntada_amigos', 'Juntada o reunión con amigos', 'hacer_compartir', 2, true) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('bailar', 'Bailar', 'arte_cultura', 2, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('fotografia', 'Fotografía', 'arte_cultura', 7, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('senderismo', 'Senderismo y naturaleza', 'aire_movimiento', 1, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('viajes', 'Viajes y excursiones', 'aire_movimiento', 3, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('jardineria', 'Jardinería', 'aire_movimiento', 5, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('talleres', 'Talleres y manualidades', 'hacer_compartir', 2, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('cursos_charlas', 'Cursos y charlas', 'hacer_compartir', 3, false) ON CONFLICT DO NOTHING;
INSERT INTO public.intereses VALUES ('voluntariado', 'Voluntariado', 'hacer_compartir', 4, false) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('ambiente_aforo', 2, 'pares', '["multitudinario", "intimo"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('ambiente_energia', 2, 'pares', '["animado", "tranquilo"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('ambiente_formalidad', 2, 'pares', '["formal", "informal"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('ambiente_lugar', 2, 'pares', '["aire_libre", "bajo_techo"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('ambiente_momento', 2, 'pares', '["de_dia", "de_noche"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('ambiente_movimiento', 2, 'pares', '["sentado", "en_movimiento"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('restricciones', 3, 'texto', NULL, true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('social_sociable', 3, 'escala', NULL, true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('social_desconocidos', 3, 'escala', NULL, true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('social_tamano_grupo', 3, 'varias', '["2_3", "4_5", "6_8", "9_12", "mas_12"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('disponibilidad', 3, 'matriz', '{"dias": ["semana", "fin_de_semana"], "franjas": ["manana", "tarde", "noche"]}', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('social_conocer_gente', 3, 'escala', NULL, false) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('social_proponer', 3, 'escala', NULL, false) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('plan_extra', 2, 'texto', NULL, true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('social_tipo_encuentro', 3, 'varias', '["foco_comun", "conversacion_libre"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('logistica_encuentros_mes', 3, 'varias', '["1", "2", "3_4", "mas_4"]', true) ON CONFLICT DO NOTHING;
INSERT INTO public.preguntas VALUES ('logistica_rutina', 3, 'varias', '["fijo", "variable"]', true) ON CONFLICT DO NOTHING;


-- ---------- Fotos de perfil (Supabase Storage, espacio privado) ----------
-- Espacio de almacenamiento privado: máx. 2 MB, solo imágenes.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos', 'fotos', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = false, file_size_limit = 2097152, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- Cada persona solo puede ver, subir, reemplazar y borrar archivos de SU carpeta (carpeta = su id).
drop policy if exists fotos_ver_propia on storage.objects;
create policy fotos_ver_propia on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists fotos_subir_propia on storage.objects;
create policy fotos_subir_propia on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists fotos_reemplazar_propia on storage.objects;
create policy fotos_reemplazar_propia on storage.objects for update to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists fotos_borrar_propia on storage.objects;
create policy fotos_borrar_propia on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);
