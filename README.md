# Zuma (repositorio `wemi`)

Prueba de concepto de una plataforma para **conectar y reconectar personas a través de actividades recreativas** en Buenos Aires y Barcelona. Cada persona arma su perfil de intereses y su círculo de contactos; cuando alguien de su círculo comparte un interés o va a un evento, lo ve en la app, y las invitaciones se comparten por WhatsApp.

## Estructura

| Carpeta | Qué es |
| --- | --- |
| `plataforma-web/` | La aplicación web (Expo / React Native Web, TypeScript). Se publica como sitio estático (por ejemplo en Netlify). |
| `fase1/` | La base de datos en Supabase (Postgres): scripts SQL numerados, esquema completo y pruebas automáticas. |

La web y la base se conectan solo a través de Supabase: la app llama a funciones definidas en los scripts de `fase1/`.

## Cómo levantarlo

1. Creá un proyecto en [Supabase](https://supabase.com).
2. Cargá la base: en un proyecto **nuevo y vacío**, pegá `fase1/esquema_completo.sql` en el SQL Editor y ejecutalo una vez. Después, en *Authentication > Providers > Phone*, activá el proveedor y apagá "Enable phone confirmations".
3. Configurá la web: copiá `plataforma-web/.env.example` a `plataforma-web/.env` y completá la URL y la clave pública (anon) de tu proyecto.
4. Desde `plataforma-web/`: `npm install` y `npm run web` para probar en tu compu, o `npm run build` para generar la carpeta `dist` que se sube al hosting.

Más detalle en `plataforma-web/README.md`.

## Cambios en la base

En un proyecto que ya tiene datos no se usa `esquema_completo.sql`: se corren, en orden, los scripts numerados que falten (hoy llegan hasta el `21`). El script siguiente sería el `22`.

## Pruebas

`fase1/pruebas/correr_pruebas.sh` arma una base PostgreSQL local temporal y corre las pruebas de registro, eventos, invitaciones, círculo, permisos y organizador. No toca Supabase. Necesita PostgreSQL 15 o superior.

## Seguridad

- No subas nunca el archivo `.env`. El `.gitignore` ya lo excluye.
- Las tablas no se acceden directamente desde la app: todo pasa por funciones con permisos acotados y seguridad por filas.
- **Pendiente:** verificar el celular al registrarse (hoy se puede crear una cuenta con un número ajeno).
