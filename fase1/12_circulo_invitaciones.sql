-- ============================================================
-- 12 · Mi círculo: invitaciones por link y vínculos recíprocos
-- Idempotente (se puede correr más de una vez).
--
-- Cómo funciona:
--  * Cada persona tiene UN código de invitación (aleatorio, no es su ID). Va en el link: /?inv=CODIGO
--  * Quien abre el link y crea su cuenta (o ya tiene una) queda con una invitación PENDIENTE.
--  * La persona invitada decide: "Sumarme" o "No, gracias". Solo si acepta se crea el vínculo.
--  * El vínculo es recíproco: una sola fila por par de personas, y las dos se ven en "Mi círculo".
--  * Si rechaza, quien invitó no se entera (no aparece en ninguna lista suya) y no se le vuelve a preguntar.
--  * No se guarda ningún número ni dato de contactos: la persona manda el link por WhatsApp ella misma.
--  * Lo único que se ve de otra persona es nombre y apellido (nunca celular ni respuestas).
-- ============================================================

create table if not exists public.invitacion_codigos (
  usuario_id uuid primary key references public.usuarios(id) on delete cascade,
  codigo     text not null unique,
  creado_en  timestamptz not null default now()
);

create table if not exists public.circulo_vinculos (
  id            uuid primary key default gen_random_uuid(),
  usuario_a     uuid not null references public.usuarios(id) on delete cascade,
  usuario_b     uuid not null references public.usuarios(id) on delete cascade,
  invitado_por  uuid not null references public.usuarios(id) on delete cascade,  -- quien mandó el link
  estado        text not null default 'pendiente' check (estado in ('pendiente', 'aceptado', 'rechazado')),
  creado_en     timestamptz not null default now(),
  respondido_en timestamptz,
  check (usuario_a < usuario_b),                       -- un solo registro por par, sin importar el orden
  check (invitado_por in (usuario_a, usuario_b)),
  unique (usuario_a, usuario_b)
);
create index if not exists idx_circulo_a on public.circulo_vinculos (usuario_a, estado);
create index if not exists idx_circulo_b on public.circulo_vinculos (usuario_b, estado);

alter table public.invitacion_codigos enable row level security;
alter table public.circulo_vinculos   enable row level security;
revoke all on public.invitacion_codigos, public.circulo_vinculos from anon, authenticated;

-- Mi código de invitación (se crea la primera vez).
create or replace function public.obtener_codigo_invitacion()
returns text
language plpgsql security definer set search_path = public, pg_temp
as $$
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

-- Solo el nombre de pila de quien invita, para mostrarlo antes de crear la cuenta.
create or replace function public.nombre_de_quien_invita(p_codigo text)
returns text
language sql stable security definer set search_path = public, pg_temp
as $$
  select split_part(btrim(u.nombre), ' ', 1)
    from public.invitacion_codigos c join public.usuarios u on u.id = c.usuario_id
   where c.codigo = p_codigo and char_length(coalesce(p_codigo, '')) between 6 and 40;
$$;

-- Registra que la persona logueada llegó con un código. Devuelve: ok | propio | ya_existe | invalido
create or replace function public.registrar_invitacion(p_codigo text)
returns text
language plpgsql security definer set search_path = public, pg_temp
as $$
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

-- Invitaciones que me hicieron y todavía no respondí.
create or replace function public.invitaciones_pendientes()
returns table (vinculo_id uuid, nombre text, apellido text)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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

-- Aceptar o rechazar. Solo puede responder quien fue invitado, y una sola vez.
create or replace function public.responder_invitacion(p_vinculo uuid, p_acepta boolean)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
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

-- Las personas de mi círculo (vínculos aceptados).
create or replace function public.mi_circulo()
returns table (usuario_id uuid, nombre text, apellido text, desde timestamptz)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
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

revoke all on function public.obtener_codigo_invitacion(), public.registrar_invitacion(text), public.invitaciones_pendientes(),
  public.responder_invitacion(uuid, boolean), public.mi_circulo(), public.nombre_de_quien_invita(text) from public, anon;
grant execute on function public.obtener_codigo_invitacion(), public.registrar_invitacion(text), public.invitaciones_pendientes(),
  public.responder_invitacion(uuid, boolean), public.mi_circulo() to authenticated;
grant execute on function public.nombre_de_quien_invita(text) to anon, authenticated;
