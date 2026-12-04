#!/usr/bin/env bash
# Corre todas las pruebas de SQL sobre una base nueva armada con esquema_completo.sql.
# Uso:  ./correr_pruebas.sh [script.sql ...]
#       Los scripts que se indiquen se aplican después del esquema (para probar un script nuevo antes de consolidarlo).
#       Necesita PostgreSQL 15 o superior y poder crear bases (usuario postgres).
set -u
cd "$(dirname "$0")"
DB=zuma_pruebas
PSQL="psql -X -q -v ON_ERROR_STOP=1 -d $DB"
as_pg() { if [ "$(id -u)" = "0" ]; then su postgres -c "$*"; else bash -c "$*"; fi; }

as_pg "dropdb --if-exists $DB >/dev/null 2>&1; createdb $DB"
as_pg "psql -X -q -d $DB -f $PWD/mock_supabase.sql" >/dev/null 2>&1
if ! as_pg "psql -X -q -v ON_ERROR_STOP=1 -d $DB -f $PWD/../esquema_completo.sql" >/tmp/esquema.log 2>&1; then
  echo "NO SE PUDO APLICAR esquema_completo.sql:"; tail -5 /tmp/esquema.log; exit 2
fi
for extra in "$@"; do
  if ! as_pg "psql -X -q -v ON_ERROR_STOP=1 -d $DB -f $(readlink -f "$extra")" >/tmp/extra.log 2>&1; then echo "NO SE PUDO APLICAR $extra:"; tail -5 /tmp/extra.log; exit 2; fi
done

fallas=0; total=0
for t in *.test.sql; do
  total=$((total+1))
  # cada prueba parte de una base limpia de datos de personas/eventos (no del catálogo)
  as_pg "psql -X -q -d $DB -c \"truncate public.usuarios, public.eventos cascade; delete from auth.users;\"" >/dev/null 2>&1
  salida=$(as_pg "psql -X -q -v ON_ERROR_STOP=1 -t -A -d $DB -f $PWD/$t" 2>&1)
  if echo "$salida" | grep -q "^OK "; then echo "  ✓ $t"; else echo "  ✗ $t"; echo "$salida" | grep -i "error\|FALLÓ" | head -3 | sed 's/^/      /'; fallas=$((fallas+1)); fi
done
echo; echo "$((total-fallas)) de $total archivos de pruebas pasaron."
exit $fallas
