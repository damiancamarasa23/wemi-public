-- ============================================================
-- 17 · Editar y cancelar eventos propios
-- Idempotente. Correr DESPUÉS de 16.
--
--  * editar_evento(): solo quien creó el evento. Mismas reglas que crear_evento. No deja bajar el aforo
--    por debajo de las personas ya anotadas.
--  * cancelar_evento(): solo quien creó el evento. El evento no se borra: quienes estaban anotados o
--    invitados lo siguen viendo marcado como "Cancelado" (con el motivo, si lo hay) y pueden quitarlo de su lista.
--    Nadie más puede anotarse.
--  * evento_editable(): datos tal cual se cargaron, para precargar el formulario de edición.
-- ============================================================

alter table public.eventos add column if not exists cancelado_en     timestamptz;
alter table public.eventos add column if not exists cancelado_motivo text check (cancelado_motivo is null or char_length(cancelado_motivo) <= 300);

-- ---------- Datos para el formulario de edición ----------
create or replace function public.evento_editable(p_evento uuid)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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
    'aforo', e.aforo, 'ambiente', e.ambiente, 'cosas', to_jsonb(e.cosas_a_saber), 'precio', e.precio, 'anotados', v_n);
end $$;
revoke all on function public.evento_editable(uuid) from public, anon;
grant execute on function public.evento_editable(uuid) to authenticated;

-- ---------- Editar ----------
drop function if exists public.editar_evento(uuid, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric);
create function public.editar_evento(
  p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time, p_hora_fin time,
  p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric
) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  v_ev public.eventos%rowtype;
  v_n integer;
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
  select * into v_ev from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if v_ev.creado_por is distinct from v_uid or v_ev.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  if v_ev.cancelado_en is not null then raise exception 'El evento está cancelado'; end if;
  v_pais := v_ev.pais;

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

  select count(*) into v_n from (
    select distinct on (er.usuario_id) er.respuesta from public.evento_respuestas er
     where er.evento_id = p_evento order by er.usuario_id, er.guardado_en desc, er.id desc) t
   where t.respuesta = 'me_anoto';
  if p_aforo is not null and p_aforo < v_n then
    raise exception 'Ya hay % personas anotadas: el aforo no puede ser menor', v_n;
  end if;

  update public.eventos set titulo = v_titulo, descripcion = v_desc, fecha_inicio = v_ini, fecha_fin = v_fin,
         con_hora = p_hora_inicio is not null, lugar = v_lugar, precio_texto = v_texto, precio = p_precio,
         aforo = p_aforo, ambiente = v_amb, cosas_a_saber = v_cosas
   where id = p_evento;
  delete from public.evento_intereses where evento_id = p_evento;
  insert into public.evento_intereses (evento_id, interes) select p_evento, c from unnest(v_cats) c;
end $$;

revoke all on function public.editar_evento(uuid, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) from public, anon;
grant execute on function public.editar_evento(uuid, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) to authenticated;

-- ---------- Cancelar ----------
create or replace function public.cancelar_evento(p_evento uuid, p_motivo text default null)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); e public.eventos%rowtype; v_motivo text := nullif(btrim(coalesce(p_motivo, '')), '');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into e from public.eventos x where x.id = p_evento and x.activo;
  if not found or e.creado_por is distinct from v_uid or e.origen <> 'propio' then raise exception 'Solo quien creó el evento puede cancelarlo'; end if;
  if e.cancelado_en is not null then return; end if;
  if v_motivo is not null and char_length(v_motivo) > 300 then raise exception 'El motivo es demasiado largo (máximo 300 letras)'; end if;
  update public.eventos set cancelado_en = now(), cancelado_motivo = v_motivo where id = p_evento;
end $$;
revoke all on function public.cancelar_evento(uuid, text) from public, anon;
grant execute on function public.cancelar_evento(uuid, text) to authenticated;


-- ---------- Anotarse: no a un evento cancelado ----------
drop function if exists public.responder_evento(uuid, text);
create function public.responder_evento(p_evento uuid, p_respuesta text)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_aforo integer; v_cancelado boolean; v_actual text; v_n integer;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_respuesta is null or p_respuesta not in ('me_anoto', 'no_me_interesa', 'pendiente') then
    raise exception 'Respuesta inválida';
  end if;
  select e.aforo, e.cancelado_en is not null into v_aforo, v_cancelado from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if v_cancelado and p_respuesta = 'me_anoto' then raise exception 'El evento fue cancelado'; end if;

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

-- ---------- Invitaciones por link: no a un evento cancelado ----------
create or replace function public.registrar_invitacion_evento(p_evento uuid)
returns text
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_creador uuid; v_ult text;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = v_uid) then raise exception 'Usuario sin registro completo'; end if;
  if p_evento is null or not exists (select 1 from public.eventos e where e.id = p_evento and e.activo and e.cancelado_en is null) then return 'invalido'; end if;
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

revoke all on function public.registrar_invitacion_evento(uuid) from public, anon;
grant execute on function public.registrar_invitacion_evento(uuid) to authenticated;

-- ---------- Mis eventos: con cancelados ----------
drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (
  id uuid, titulo text, descripcion text, fecha_inicio timestamp, fecha_fin timestamp, con_hora boolean,
  lugar text, direccion text, barrio text, precio_texto text, url text, origen text,
  estado text, intereses text[], anotados integer,
  aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean,
  cancelado boolean, cancelado_motivo text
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
  inv as (   -- eventos a los que me invitaron por link
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  base as (
    select e.*,
           exists (select 1 from inv where inv.evento_id = e.id) as fue_invitado,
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
     where e.activo
       and (e.pais = v_pais or exists (select 1 from inv where inv.evento_id = e.id))
       and (e.fecha_inicio is null and e.fecha_fin is null
            or coalesce(e.fecha_fin, e.fecha_inicio)::date >= (now() at time zone 'America/Argentina/Buenos_Aires')::date)
  )
  select b.id, b.titulo, b.descripcion, b.fecha_inicio, b.fecha_fin, b.con_hora,
         b.lugar, b.direccion, b.barrio, b.precio_texto, b.url, b.origen,
         case when b.cancelado_en is not null then 'cancelado' when b.resp_actual = 'me_anoto' then 'me_anoto' else 'pendiente' end as estado,
         b.coincide, b.n_anotados,
         b.aforo, b.ambiente, b.cosas_a_saber, b.cats, (b.creado_por = v_uid) as es_mio, b.fue_invitado,
         (b.cancelado_en is not null) as cancelado, b.cancelado_motivo
    from base b
   where (b.cancelado_en is null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado))))
      or (b.cancelado_en is not null
          and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and b.fue_invitado)))
   order by (b.cancelado_en is not null) asc,
            (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

revoke all on function public.mis_eventos() from public, anon;
grant execute on function public.mis_eventos() to authenticated;

notify pgrst, 'reload schema';
