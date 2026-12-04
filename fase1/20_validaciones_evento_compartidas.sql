-- ============================================================
-- 20 · Validaciones de evento en un solo lugar
-- Idempotente. Correr DESPUÉS de 19.
--
-- crear_evento y editar_evento tenían ~40 líneas de validación idénticas. Ahora ambas usan
-- validar_datos_evento(): una regla nueva se cambia en un solo sitio. El comportamiento es el mismo.
-- ============================================================

-- ---------- Validación compartida (solo la usan crear_evento y editar_evento) ----------
-- Devuelve los datos ya limpios y normalizados, o lanza un error en castellano.
drop function if exists public.validar_datos_evento(text, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric);
create function public.validar_datos_evento(
  p_pais text, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time, p_hora_fin time,
  p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric
) returns table (titulo text, descripcion text, lugar text, inicio timestamp, fin timestamp,
                 categorias text[], ambiente jsonb, cosas text[], precio_texto text)
language plpgsql stable set search_path = public, pg_temp
as $$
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
end $$;
revoke all on function public.validar_datos_evento(text, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) from public, anon, authenticated;

-- ---------- Crear (ahora usa la validación compartida) ----------
create or replace function public.crear_evento(
  p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time, p_hora_fin time,
  p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric
) returns uuid
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_pais text; v_id uuid; d record;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  if v_pais is null then raise exception 'Usuario sin registro completo'; end if;

  select * into d from public.validar_datos_evento(v_pais, p_titulo, p_descripcion, p_fecha, p_hora_inicio, p_hora_fin,
                                                   p_lugar, p_categorias, p_aforo, p_ambiente, p_cosas, p_precio);

  insert into public.eventos (titulo, descripcion, pais, fecha_inicio, fecha_fin, con_hora, lugar, precio_texto, precio,
                              aforo, ambiente, cosas_a_saber, origen, creado_por)
  values (d.titulo, d.descripcion, v_pais, d.inicio, d.fin, p_hora_inicio is not null, d.lugar, d.precio_texto, p_precio,
          p_aforo, d.ambiente, d.cosas, 'propio', v_uid)
  returning id into v_id;

  insert into public.evento_intereses (evento_id, interes) select v_id, c from unnest(d.categorias) c;
  -- Quien lo crea queda anotado.
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, v_id, 'me_anoto');
  return v_id;
end $$;

-- ---------- Editar (ahora usa la validación compartida) ----------
create or replace function public.editar_evento(
  p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time, p_hora_fin time,
  p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric
) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_ev public.eventos%rowtype; v_n integer; d record;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into v_ev from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if v_ev.creado_por is distinct from v_uid or v_ev.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  if v_ev.cancelado_en is not null then raise exception 'El evento está cancelado'; end if;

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
         aforo = p_aforo, ambiente = d.ambiente, cosas_a_saber = d.cosas
   where id = p_evento;
  delete from public.evento_intereses where evento_id = p_evento;
  insert into public.evento_intereses (evento_id, interes) select p_evento, c from unnest(d.categorias) c;
end $$;

notify pgrst, 'reload schema';
