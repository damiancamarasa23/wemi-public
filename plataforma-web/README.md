# Wemi — versión web

Proyecto independiente de la app de celular. Corre solo en el navegador.

## Requisitos
Node 22.13 o superior (o 24.3+).

## Configuración (una sola vez)
1. Dentro de esta carpeta, copiá `.env.example` como `.env`.
2. Completá en `.env`:
   - `EXPO_PUBLIC_SUPABASE_URL` con la URL de tu proyecto Supabase.
   - `EXPO_PUBLIC_SUPABASE_KEY` con la clave **pública** (anon o publishable). Nunca la secreta (service_role).
   - (Opcional) `EXPO_PUBLIC_URL_PUBLICA` con la dirección del sitio publicado (por ejemplo `https://wemi.piloto-vivo.workers.dev`). Si está, los links de invitación siempre apuntan ahí, también cuando probás en localhost.
   - Proyecto nuevo y vacío de Supabase: en lugar de correr los scripts uno por uno, se usa `esquema_completo.sql` (una sola vez).
3. `npm install`

## Probar en tu computadora
`npm run web`  (se abre en el navegador)

## Publicar
El sitio se publica solo en Cloudflare cada vez que se actualiza la rama `main` del repositorio. La configuración está descrita en el README de la raíz del repo, sección "Publicar el sitio". Para armar el sitio en tu compu: `npm run build` (crea la carpeta `dist`, usando el `.env` de esta carpeta).

## Qué incluye
Ingreso y creación de cuenta, motivación, intereses, ambiente, estilo social, logística, home con "Mis eventos" (los eventos importados se proponen por intereses en común; los que crea una persona los ven solo quienes entran por su link; hay que correr los SQL 07, 08, 09, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28 y 29), "Mis intereses" (ver y editar lo respondido en el registro) y perfil con foto.
No incluye lectura de contactos ni invitaciones (eso queda para la app de celular).

## Base de datos
Usa el mismo Supabase que la app de celular (archivos SQL ya corridos, incluidos 04, 05 y 06).

## Pruebas automáticas de la base de datos
Están en la carpeta `fase1/pruebas` (junto a los SQL). Necesitan PostgreSQL 16 local; no tocan tu Supabase.
- `./pruebas/correr_pruebas.sh` arma una base temporal desde `esquema_completo.sql` y corre los 19 archivos de prueba (registro, eventos, invitaciones, círculo, permisos, organizador, motivos, catálogo de intereses, plan extra, logística, feedback, eventos pasados, visibilidad, participación, círculo para invitar, intereses en común y eventos de mi círculo). Con un script nuevo todavía sin sumar al esquema: `./pruebas/correr_pruebas.sh ../40_nuevo.sql`.
- `./generar_esquema_completo.sh BASE ULTIMO_SCRIPT` regenera `esquema_completo.sql` desde una base que tiene todos los scripts aplicados.
