-- ============================================================
-- 11 · Crear evento propio
-- Idempotente (se puede correr más de una vez). Correr DESPUÉS de 07, 09 (y 08/10 si se usaron).
--
-- Qué agrega:
--  * Categoría nueva "Juntada con amigos" en el catálogo de intereses (aparece en el registro
--    y en "Mis intereses" sin tocar la app, porque la lista sale de la base).
--  * eventos: aforo, ambiente, cosas_a_saber, precio, creado_por.
--  * crear_evento(): valida y guarda el evento (una o varias categorías); quien lo crea queda anotado.
--  * mis_eventos(): ahora devuelve también esos datos.
--  * responder_evento(): no deja anotarse si el evento ya llegó a su aforo.
--
-- Nota: la categoría nueva es obligatoria en el registro, así que las personas ya registradas
-- tendrán que contestarla la próxima vez que guarden sus intereses (hasta entonces no les
-- llegan eventos propuestos solo por esa categoría).
-- ============================================================

insert into public.intereses (clave, nombre, grupo, orden)
values ('juntada_amigos', 'Juntada con amigos', 'hacer_compartir', 5)
on conflict (clave) do nothing;

alter table public.eventos add column if not exists aforo         integer check (aforo is null or aforo between 2 and 100000);
alter table public.eventos add column if not exists ambiente      jsonb;
alter table public.eventos add column if not exists cosas_a_saber text[] not null default '{}';
alter table public.eventos add column if not exists precio        numeric(12,2) check (precio is null or precio >= 0);
alter table public.eventos add column if not exists creado_por    uuid references public.usuarios(id) on delete cascade;
alter table public.eventos drop constraint if exists eventos_cosas_validas;
alter table public.eventos add constraint eventos_cosas_validas
  check (cosas_a_saber <@ array['movilidad_reducida', 'kids_friendly', 'pets_friendly']);

-- ---------- Crear un evento ----------
-- (la versión anterior aceptaba una sola categoría; ahora son varias)
drop function if exists public.crear_evento(text, text, date, time, time, text, text, integer, jsonb, text[], numeric);
drop function if exists public.crear_evento(text, text, date, time, time, text, text[], integer, jsonb, text[], numeric);
create function public.crear_evento(
  p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time, p_hora_fin time,
  p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric
) returns uuid
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_pais text;
  v_id uuid;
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
  if v_uid is null then raise exception 'No autenticado'; end if;
  select u.pais into v_pais from public.usuarios u where u.id = v_uid;
  if v_pais is null then raise exception 'Usuario sin registro completo'; end if;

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

  insert into public.eventos (titulo, descripcion, pais, fecha_inicio, fecha_fin, con_hora, lugar, precio_texto, precio,
                              aforo, ambiente, cosas_a_saber, origen, creado_por)
  values (v_titulo, v_desc, v_pais, v_ini, v_fin, p_hora_inicio is not null, v_lugar, v_texto, p_precio,
          p_aforo, v_amb, v_cosas, 'propio', v_uid)
  returning id into v_id;

  insert into public.evento_intereses (evento_id, interes) select v_id, c from unnest(v_cats) c;
  -- Quien lo crea queda anotado.
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, v_id, 'me_anoto');
  return v_id;
end $$;

revoke all on function public.crear_evento(text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) from public, anon;
grant execute on function public.crear_evento(text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) to authenticated;

-- ---------- Anotarse: respeta el aforo ----------
drop function if exists public.responder_evento(uuid, text);
create function public.responder_evento(p_evento uuid, p_respuesta text)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_aforo integer; v_actual text; v_n integer;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_respuesta is null or p_respuesta not in ('me_anoto', 'no_me_interesa', 'pendiente') then
    raise exception 'Respuesta inválida';
  end if;
  select e.aforo into v_aforo from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;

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
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, p_evento, p_respuesta);
end $$;

revoke all on function public.responder_evento(uuid, text) from public, anon;
grant execute on function public.responder_evento(uuid, text) to authenticated;

-- ---------- Mis eventos: con los datos nuevos ----------
drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (
  id uuid, titulo text, descripcion text, fecha_inicio timestamp, fecha_fin timestamp, con_hora boolean,
  lugar text, direccion text, barrio text, precio_texto text, url text, origen text,
  estado text, intereses text[], anotados integer,
  aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean
)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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
  cuenta as (
    select t.evento_id, count(*)::int as n
      from (select distinct on (er.usuario_id, er.evento_id) er.usuario_id, er.evento_id, er.respuesta
              from public.evento_respuestas er
             order by er.usuario_id, er.evento_id, er.guardado_en desc, er.id desc) t
     where t.respuesta = 'me_anoto'
     group by t.evento_id
  ),
  base as (
    select e.*,
           coalesce(r.respuesta, 'pendiente') as resp_actual,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id and ei.interes in (select interes from mios)), '{}'::text[]) as coincide,
           coalesce((select array_agg(i.nombre order by i.orden)
                       from public.evento_intereses ei
                       join public.intereses i on i.clave = ei.interes
                      where ei.evento_id = e.id), '{}'::text[]) as cats,
           coalesce(c.n, 0) as n_anotados
      from public.eventos e
      left join resp r on r.evento_id = e.id
      left join cuenta c on c.evento_id = e.id
     where e.activo and e.pais = v_pais
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide, b.n_anotados,
         b.aforo, b.ambiente, b.cosas_a_saber, b.cats, (b.creado_por = v_uid) as es_mio
    from base b
   where b.resp_actual = 'me_anoto'
      or (b.resp_actual = 'pendiente' and cardinality(b.coincide) > 0)
   order by (b.resp_actual = 'me_anoto') desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

revoke all on function public.mis_eventos() from public, anon;
grant execute on function public.mis_eventos() to authenticated;
