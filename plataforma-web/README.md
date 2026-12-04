# Zuma — versión web

Versión web de Zuma. Corre solo en el navegador. El paso a paso completo (crear el proyecto en Supabase, cargar la base y arrancar) está en el README de la raíz del repositorio.

## Requisitos
Node 22.13 o superior (o 24.3+).

## Configuración (una sola vez)
1. Dentro de esta carpeta, copiá `.env.example` como `.env`.
2. Completá en `.env`:
   - `EXPO_PUBLIC_SUPABASE_URL` con la URL de tu proyecto Supabase.
   - `EXPO_PUBLIC_SUPABASE_KEY` con la clave **pública** (anon o publishable). Nunca la secreta (service_role).
   - (Opcional) `EXPO_PUBLIC_URL_PUBLICA` con la dirección del sitio publicado (por ejemplo `https://zuma-test.netlify.app`). Si está, los links de invitación siempre apuntan ahí, también cuando probás en localhost.
3. `npm install`

## Probar en tu computadora
`npm run web`  (se abre en el navegador)

## Publicar
1. `npm run build` (crea la carpeta `dist`; hay que correrlo en la carpeta que tiene el `.env`).
2. Arrastrá la carpeta `dist` a https://app.netlify.com/drop y obtenés un link para compartir.

Cada vez que cambie la app, volvé a correr `npm run build` y subir `dist` de nuevo.

## Qué incluye
Ingreso y creación de cuenta, motivación, intereses, ambiente, estilo social, logística, home con "Mis eventos" (eventos propuestos por intereses en común; hay que correr los SQL 07, 08, 09, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20 y 21), "Mis intereses" (ver y editar lo respondido en el registro) y perfil con foto.
También incluye crear, editar y cancelar eventos, invitar por link (círculo y eventos) y ver quién de tu círculo va a cada evento. No incluye lectura de contactos de la agenda.

## Base de datos
Usa un proyecto de Supabase con la base de `fase1/` cargada (ver el README de la raíz).

## Pruebas automáticas de la base de datos
Están en la carpeta `fase1/pruebas` (junto a los SQL). Necesitan PostgreSQL 16 local; no tocan tu Supabase.
- `./pruebas/correr_pruebas.sh` arma una base temporal desde `esquema_completo.sql` y corre los 6 archivos de prueba (registro, eventos, invitaciones, círculo, permisos y organizador). Con un script nuevo todavía sin sumar al esquema: `./pruebas/correr_pruebas.sh ../22_nuevo.sql`.
- `./generar_esquema_completo.sh BASE ULTIMO_SCRIPT` regenera `esquema_completo.sql` desde una base que tiene todos los scripts aplicados.
