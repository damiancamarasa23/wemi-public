-- ============================================================
-- 30 · Dar por finalizado un evento, pedir feedback y conectar entre asistentes
-- Idempotente. Correr DESPUÉS de 29.
--
-- Quien organiza puede dar por finalizado su evento (eventos.finalizado_en). Un evento finalizado ya no se edita,
-- no se cancela, no recibe invitaciones nuevas ni cambios de participación.
--
-- Quién ve qué (decidido para esta prueba de concepto):
--  * Quien organiza ve nombre, apellido y CELULAR de quienes se sumaron, para pedirles feedback por WhatsApp, y lo que
--    cada persona contestó (con nombre).
--  * Quien fue al evento (contestó "Asistí") ve nombre y celular de las demás personas que se sumaron y que no
--    estén ya en su círculo, para invitarlas a conectar. La app avisa de todo esto antes de sumarse.
--
--  finalizar_evento(evento)                         solo quien organiza
--  participantes_para_feedback(evento)              solo quien organiza, con el evento finalizado
--  evento_para_feedback(evento)                     quien se sumó (no quien organiza), con el evento finalizado
--  guardar_feedback(evento, asistio, puntaje, texto)
--  asistentes_para_conectar(evento)                 quien se sumó y contestó "Asistí"
--  mis_eventos()                                    ahora devuelve `finalizado` y no oculta el evento pasado a quien lo organiza
-- ============================================================

alter table public.eventos add column if not exists finalizado_en timestamptz;

create table if not exists public.evento_feedback (
  evento_id      uuid not null references public.eventos(id) on delete cascade,
  usuario_id     uuid not null references public.usuarios(id) on delete cascade,
  asistio        boolean not null,
  puntaje        smallint check (puntaje between 1 and 5),
  comentario     text check (char_length(comentario) <= 1000),
  creado_en      timestamptz not null default now(),
  actualizado_en timestamptz not null default now(),
  primary key (evento_id, usuario_id),
  check (asistio or (puntaje is null and comentario is null))
);
alter table public.evento_feedback enable row level security;
revoke all on public.evento_feedback from anon, authenticated;

-- Interna: ¿esta persona está anotada (su última respuesta es "me sumo")?
create or replace function public.esta_anotada(p_evento uuid, p_usuario uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp
as $$
  select coalesce((select er.respuesta = 'me_anoto' from public.evento_respuestas er
                    where er.evento_id = p_evento and er.usuario_id = p_usuario
                    order by er.guardado_en desc, er.id desc limit 1), false);
$$;
revoke all on function public.esta_anotada(uuid, uuid) from public, anon, authenticated;

-- ---------- Dar por finalizado ----------
create or replace function public.finalizar_evento(p_evento uuid) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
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

-- ---------- Un evento finalizado ya no se toca ----------
create or replace function public.cancelar_evento(p_evento uuid, p_motivo text default null) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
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

create or replace function public.editar_evento(p_evento uuid, p_titulo text, p_descripcion text, p_fecha date, p_hora_inicio time without time zone, p_hora_fin time without time zone, p_lugar text, p_categorias text[], p_aforo integer, p_ambiente jsonb, p_cosas text[], p_precio numeric) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_ev public.eventos%rowtype; v_n integer; d record;
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  select * into v_ev from public.eventos e where e.id = p_evento and e.activo;
  if not found then raise exception 'El evento no existe'; end if;
  if v_ev.creado_por is distinct from v_uid or v_ev.origen <> 'propio' then raise exception 'Solo quien creó el evento puede modificarlo'; end if;
  if v_ev.cancelado_en is not null then raise exception 'El evento está cancelado'; end if;
  if v_ev.finalizado_en is not null then raise exception 'El evento ya finalizó'; end if;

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

create or replace function public.registrar_invitacion_evento(p_evento uuid) returns text
language plpgsql security definer set search_path = public, pg_temp
as $$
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

create or replace function public.responder_evento(p_evento uuid, p_respuesta text) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_aforo integer; v_cancelado boolean; v_finalizado boolean; v_actual text; v_n integer;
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
  insert into public.evento_respuestas (usuario_id, evento_id, respuesta) values (v_uid, p_evento, p_respuesta);
end $$;

-- ---------- Mis eventos: ahora con `finalizado` ----------
drop function if exists public.mis_eventos();
create function public.mis_eventos()
returns table (id uuid, titulo text, descripcion text, fecha_inicio timestamp without time zone, fecha_fin timestamp without time zone, con_hora boolean, lugar text, direccion text, barrio text, precio_texto text, url text, origen text, estado text, intereses text[], anotados integer, aforo integer, ambiente jsonb, cosas_a_saber text[], categorias text[], es_mio boolean, invitado boolean, cancelado boolean, cancelado_motivo text, finalizado boolean)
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
  inv as (   -- eventos a los que me invitaron por link
    select ei.evento_id from public.evento_invitaciones ei where ei.usuario_id = v_uid
  ),
  candidatos as (   -- los únicos eventos que pueden terminar en la lista (el detalle se calcula solo para ellos)
    select r.evento_id from resp r where r.respuesta = 'me_anoto'
    union select inv.evento_id from inv
    union select ei.evento_id from public.evento_intereses ei
           join public.eventos ev on ev.id = ei.evento_id
          where ei.interes in (select interes from mios)
            and ev.creado_por is null          -- los eventos de una persona se ven solo con invitación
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
           0 as n_anotados
      from public.eventos e
      join candidatos cand on cand.evento_id = e.id
      left join resp r on r.evento_id = e.id
     where e.activo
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
         (b.finalizado_en is not null) as finalizado
    from base b
   where (b.finalizado_en is not null and b.creado_por = v_uid)   -- un evento finalizado lo ve solo quien lo organizó
      or (b.finalizado_en is null and (
           (b.cancelado_en is null
            and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and (cardinality(b.coincide) > 0 or b.fue_invitado))))
        or (b.cancelado_en is not null
            and (b.resp_actual = 'me_anoto' or (b.resp_actual = 'pendiente' and b.fue_invitado)))))
   order by (b.cancelado_en is not null) asc,
            (b.finalizado_en is not null) asc,
            (b.resp_actual = 'me_anoto') desc,
            b.fue_invitado desc,
            b.fecha_inicio asc nulls last,
            cardinality(b.coincide) desc,
            b.titulo;
end $$;

-- ---------- Quien organiza: participantes y lo que contestaron ----------
create or replace function public.participantes_para_feedback(p_evento uuid)
returns table (usuario_id uuid, nombre text, apellido text, celular text, respondio boolean, asistio boolean, puntaje smallint, comentario text)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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

-- ---------- Quien se sumó: datos para contestar ----------
create or replace function public.evento_para_feedback(p_evento uuid)
returns table (titulo text, organizador text, asistio boolean, puntaje smallint, comentario text)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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

create or replace function public.guardar_feedback(p_evento uuid, p_asistio boolean, p_puntaje integer default null, p_comentario text default null) returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare v_uid uuid := auth.uid(); v_coment text := nullif(btrim(coalesce(p_comentario, '')), '');
begin
  if v_uid is null then raise exception 'No autenticado'; end if;
  if p_asistio is null then raise exception 'Contanos si fuiste al evento'; end if;
  if not exists (select 1 from public.eventos e
                  where e.id = p_evento and e.activo and e.finalizado_en is not null and e.creado_por <> v_uid)
     or not public.esta_anotada(p_evento, v_uid) then
    raise exception 'No podés dar feedback sobre este evento';
  end if;
  if p_asistio then
    if p_puntaje is null or p_puntaje not between 1 and 5 then raise exception 'Elegí un puntaje del 1 al 5'; end if;
    if v_coment is not null and char_length(v_coment) > 1000 then raise exception 'El comentario es demasiado largo (máximo 1000 letras)'; end if;
  else
    p_puntaje := null; v_coment := null;
  end if;
  insert into public.evento_feedback (evento_id, usuario_id, asistio, puntaje, comentario)
  values (p_evento, v_uid, p_asistio, p_puntaje::smallint, v_coment)
  on conflict (evento_id, usuario_id) do update
    set asistio = excluded.asistio, puntaje = excluded.puntaje, comentario = excluded.comentario, actualizado_en = now();
end $$;

-- ---------- Quien fue: con quién del evento invitar a conectar ----------
create or replace function public.asistentes_para_conectar(p_evento uuid)
returns table (usuario_id uuid, nombre text, apellido text, celular text, es_organizador boolean)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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
     and not exists (select 1 from public.circulo_vinculos v
                      where v.usuario_a = least(v_uid, u.id) and v.usuario_b = greatest(v_uid, u.id))   -- ya en el círculo o con invitación hecha
     and not exists (select 1 from public.evento_feedback f2
                      where f2.evento_id = e.id and f2.usuario_id = u.id and not f2.asistio)         -- dijo que no fue
   order by (u.id = e.creado_por) desc, u.nombre, u.apellido;
end $$;

revoke all on function
  public.finalizar_evento(uuid), public.cancelar_evento(uuid, text), public.registrar_invitacion_evento(uuid), public.responder_evento(uuid, text),
  public.mis_eventos(), public.participantes_para_feedback(uuid), public.evento_para_feedback(uuid),
  public.guardar_feedback(uuid, boolean, integer, text), public.asistentes_para_conectar(uuid)
  from public, anon;
grant execute on function
  public.finalizar_evento(uuid), public.cancelar_evento(uuid, text), public.registrar_invitacion_evento(uuid), public.responder_evento(uuid, text),
  public.mis_eventos(), public.participantes_para_feedback(uuid), public.evento_para_feedback(uuid),
  public.guardar_feedback(uuid, boolean, integer, text), public.asistentes_para_conectar(uuid)
  to authenticated;
-- editar_evento ya tenía sus permisos; se vuelven a fijar por si el entorno los perdió.
revoke all on function public.editar_evento(uuid, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) from public, anon;
grant execute on function public.editar_evento(uuid, text, text, date, time, time, text, text[], integer, jsonb, text[], numeric) to authenticated;
