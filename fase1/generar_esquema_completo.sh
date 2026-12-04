#!/usr/bin/env bash
# Regenera esquema_completo.sql a partir de una base local que ya tiene aplicados TODOS los scripts numerados.
# Uso:  ./generar_esquema_completo.sh NOMBRE_DE_LA_BASE [ULTIMO_SCRIPT]     (ejemplo: ./generar_esquema_completo.sh t7 20)
# Después verificalo:  ./pruebas/correr_pruebas.sh   (arma una base nueva desde el archivo generado y corre las pruebas)
set -eu
cd "$(dirname "$0")"
BASE="${1:?Falta el nombre de la base}"; ULT="${2:-?}"
as_pg() { if [ "$(id -u)" = "0" ]; then su postgres -c "$*"; else bash -c "$*"; fi; }
T=$(mktemp -d); chmod 777 "$T"

as_pg "pg_dump -d $BASE -n public --schema-only --no-owner --no-acl --no-comments" > $T/schema.sql
as_pg "pg_dump -d $BASE --data-only --inserts --on-conflict-do-nothing --no-owner -t public.intereses -t public.preguntas" > $T/seed.sql
sed -n '/Espacio de almacenamiento privado/,$p' 05_foto_perfil.sql > $T/storage.sql

cat > $T/acl.sql <<SQL
\o $T/acl.out
\pset tuples_only on
\pset format unaligned
select format('revoke all on table public.%I from public, anon, authenticated;', c.relname) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r' order by c.relname;
select format('grant %s on table public.%I to authenticated;', string_agg(a.privilege_type, ', ' order by a.privilege_type), c.relname)
  from pg_class c join pg_namespace n on n.oid=c.relnamespace, aclexplode(c.relacl) a
 where n.nspname='public' and c.relkind='r' and a.grantee::regrole::text='authenticated' group by c.relname order by c.relname;
select format('revoke all on function public.%I(%s) from public, anon, authenticated;', p.proname, pg_get_function_identity_arguments(p.oid))
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.prokind='f' and not (p.proacl is null or exists (select 1 from aclexplode(p.proacl) a where a.grantee = 0 and a.privilege_type='EXECUTE')) order by p.proname;
select format('grant execute on function public.%I(%s) to %s;', p.proname, pg_get_function_identity_arguments(p.oid), string_agg(distinct a.grantee::regrole::text, ', '))
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace, aclexplode(p.proacl) a
 where n.nspname='public' and p.prokind='f' and a.privilege_type='EXECUTE' and a.grantee::regrole::text in ('anon','authenticated')
 group by p.oid, p.proname order by p.proname;
SQL
chmod 644 $T/acl.sql; as_pg "psql -q -d $BASE -f $T/acl.sql" >/dev/null

python3 - "$T" "$ULT" <<'PY'
import re, sys
t, ult = sys.argv[1], sys.argv[2]
d = open(f"{t}/schema.sql").read()
d = d.replace("CREATE SCHEMA public;\n", "")
d = re.sub(r"^--\n-- (Name|Type|Schema)[^\n]*\n--\n\n?", "", d, flags=re.M)
d = re.sub(r"^\\(un)?restrict[^\n]*\n", "", d, flags=re.M)
d = re.sub(r"\n{3,}", "\n\n", d)
acl = "\n".join(l for l in open(f"{t}/acl.out").read().splitlines() if l.startswith(("revoke", "grant")))
seed = "\n".join(l for l in open(f"{t}/seed.sql").read().splitlines() if l.startswith("INSERT"))
storage = open(f"{t}/storage.sql").read()
head = f"""-- ============================================================
-- ESQUEMA COMPLETO DE ZUMA (estado actual: scripts 01 a {ult} ya aplicados)
--
-- SOLO PARA UN PROYECTO NUEVO Y VACÍO DE SUPABASE (por ejemplo, el de producción).
--   * Pegarlo entero en el SQL Editor y ejecutarlo UNA vez. No es re-ejecutable.
--   * Para un proyecto que ya tiene datos NO se usa: ahí se siguen corriendo los scripts sueltos (el siguiente al {ult}).
--   * Incluye: tablas, funciones, permisos, seguridad por filas, catálogo de intereses y preguntas, y el espacio
--     privado de fotos. No incluye eventos de prueba (08 y 10), que son opcionales.
--   * Después: Authentication > Providers > Phone: activar, y apagar "Enable phone confirmations".
-- Generado con generar_esquema_completo.sh y verificado con pruebas/correr_pruebas.sh.
-- ============================================================

"""
out = (head + d
       + "\n\n-- ---------- Permisos: nadie toca las tablas directamente, solo las funciones ----------\nset search_path = public, pg_temp;\n" + acl
       + "\n\n-- ---------- Catálogo: intereses y preguntas ----------\n" + seed + "\n"
       + "\n\n-- ---------- Fotos de perfil (Supabase Storage, espacio privado) ----------\n" + storage)
open("esquema_completo.sql", "w").write(out)
print("esquema_completo.sql:", len(out.splitlines()), "líneas")
PY
rm -rf "$T"
