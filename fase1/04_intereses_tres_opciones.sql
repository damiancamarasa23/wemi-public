-- 04: Intereses con 3 opciones por actividad (como el formulario inicial).
--   habitual     = "Lo hago habitualmente"
--   interesa     = "Me interesa pero no lo hago"
--   no_interesa  = "No me interesa"
-- Se contestan todas las actividades. Se quita el paso de "favoritos" (por ahora no se usa).
-- Se puede correr más de una vez sin romper nada.

alter table public.perfil_intereses add column if not exists nivel text;
alter table public.perfil_intereses alter column favorito set default false;
alter table public.perfil_intereses alter column favorito drop not null;
alter table public.perfil_intereses alter column habitual drop not null;

-- Lo guardado antes (con el formato anterior) se traduce a las nuevas opciones.
-- (la tabla es de solo agregar: se apaga el freno un instante solo para esta traducción)
alter table public.perfil_intereses disable trigger trg_intereses_no_update;
update public.perfil_intereses
   set nivel = case when habitual then 'habitual' else 'interesa' end
 where nivel is null;
alter table public.perfil_intereses enable trigger trg_intereses_no_update;

alter table public.perfil_intereses drop constraint if exists perfil_intereses_nivel_check;
alter table public.perfil_intereses add constraint perfil_intereses_nivel_check
  check (nivel in ('habitual', 'interesa', 'no_interesa'));

drop function if exists public.guardar_intereses(text[], text[], text[]);

-- p_niveles: {"gastronomia":"habitual","cine":"no_interesa", ...} con TODAS las actividades activas.
create or replace function public.guardar_intereses(p_niveles jsonb)
returns int
language plpgsql security definer set search_path = public, pg_temp
as $$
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
  if exists (select 1 from public.intereses i
             where i.activo and not (p_niveles ? i.clave)) then
    raise exception 'Falta contestar alguna actividad';
  end if;
  insert into public.perfil_intereses (usuario_id, interes, nivel, habitual, favorito, guardado_en)
  select auth.uid(), e.key, e.value #>> '{}', (e.value #>> '{}') = 'habitual', false, ahora
    from jsonb_each(p_niveles) e;
  get diagnostics n = row_count;
  return n;
end $$;

revoke all on function public.guardar_intereses(jsonb) from public, anon;
grant execute on function public.guardar_intereses(jsonb) to authenticated;

-- La vista del perfil ahora trae el nivel de cada actividad.
drop view if exists public.mi_perfil;
create view public.mi_perfil as
select u.id as usuario_id,
  (select coalesce(jsonb_agg(m.motivo order by m.posicion), '[]'::jsonb)
     from public.perfil_motivacion m
    where m.usuario_id = u.id
      and m.guardado_en = (select max(guardado_en) from public.perfil_motivacion where usuario_id = u.id)) as motivacion,
  (select coalesce(jsonb_agg(jsonb_build_object('interes', i.interes, 'nivel', i.nivel) order by i.interes), '[]'::jsonb)
     from public.perfil_intereses i
    where i.usuario_id = u.id
      and i.guardado_en = (select max(guardado_en) from public.perfil_intereses where usuario_id = u.id)) as intereses,
  (select coalesce(jsonb_object_agg(r.pregunta, r.valor), '{}'::jsonb)
     from (select distinct on (pregunta) pregunta, valor
             from public.perfil_respuestas
            where usuario_id = u.id
            order by pregunta, guardado_en desc, id desc) r) as respuestas
from public.usuarios u
where u.id = auth.uid();

revoke all on public.mi_perfil from anon, authenticated;
grant select on public.mi_perfil to authenticated;
