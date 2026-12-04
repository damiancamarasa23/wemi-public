# Zuma (repositorio `wemi`)

Prueba de concepto de una plataforma para **conectar y reconectar personas a través de actividades recreativas** en Buenos Aires y Barcelona. Cada persona arma su perfil de intereses y su círculo de contactos; cuando alguien de su círculo comparte un interés o va a un evento, lo ve en la app, y las invitaciones se comparten por WhatsApp.

## Estructura

| Carpeta | Qué es |
| --- | --- |
| `plataforma-web/` | La aplicación web (Expo / React Native Web, TypeScript). Se publica como sitio estático (por ejemplo en Netlify). |
| `fase1/` | La base de datos en Supabase (Postgres): scripts SQL numerados, esquema completo y pruebas automáticas. |

La web y la base se conectan solo a través de Supabase: la app llama a funciones definidas en los scripts de `fase1/`.

---

## Correr el sitio en tu computadora, paso a paso

Tiempo estimado: 20 a 30 minutos la primera vez. No cuesta nada: Supabase tiene plan gratuito y la web corre en tu propia compu.

### Qué necesitás antes de empezar
- **Node.js 22.13 o superior** (o 24.3 o superior). Para ver tu versión, abrí una terminal y escribí `node -v`. Si no lo tenés o es más viejo, descargalo de https://nodejs.org (la versión LTS).
- **Git**, para bajar el código (`git --version` para comprobar).
- **Una cuenta gratuita en Supabase**: https://supabase.com
- Un navegador. Una terminal: en Mac, la app "Terminal"; en Windows, "PowerShell".

> **¿Ya existe un proyecto de Supabase compartido con la base cargada?** Entonces los pasos 2 a 5 ya están hechos: pedile a quien administra el proyecto la **URL** y la **clave pública (anon / publishable)**, y seguí desde el paso 1 saltando directo al paso 6. Tené en cuenta que todas las personas que usen ese proyecto comparten los mismos datos: ven los mismos eventos y usuarios de prueba.

### Paso 1. Bajar el código
Este repositorio es privado: para clonarlo tenés que tener acceso a la cuenta de GitHub que lo creó y estar logueado en tu computadora.

```bash
git clone https://github.com/damiancamarasa23/wemi.git
cd wemi
```

### Paso 2. Crear tu proyecto en Supabase
1. En https://supabase.com entrá a tu cuenta y tocá **New project**.
2. Elegí un nombre (por ejemplo `zuma-prueba`), una contraseña para la base de datos (guardala, aunque no la vas a usar en este paso) y la región más cercana.
3. Esperá un par de minutos a que termine de crearse.

Cada persona debe crear **su propio proyecto**. No compartas la base de otra persona ni mezcles datos de prueba con datos reales.

### Paso 3. Cargar la base de datos
1. En tu proyecto de Supabase, abrí **SQL Editor** (menú de la izquierda) y creá una consulta nueva (**New query**).
2. Abrí el archivo `fase1/esquema_completo.sql` de este repositorio, copiá **todo** su contenido y pegalo en el editor.
3. Tocá **Run**. Tiene que terminar con el mensaje *Success*. Corrélo **una sola vez**: el archivo no está pensado para ejecutarse de nuevo en el mismo proyecto.

Esto crea las tablas, las funciones, los permisos, el catálogo de intereses y el espacio privado de fotos de perfil.

### Paso 4. Permitir el registro con celular
En Supabase, entrá a **Authentication → Sign In / Providers** (el nombre puede variar un poco según la versión) y:
1. Abrí **Phone** y activalo (**Enable Phone provider**).
2. **Apagá** la opción **Enable phone confirmations**. En esta prueba de concepto no se verifica el celular por SMS; si queda activada, el registro falla con un mensaje que lo avisa.
3. Guardá los cambios.

### Paso 5. Copiar las claves del proyecto
En Supabase, abrí **Project Settings → API** (en algunas versiones, **API Keys**) y copiá:
- **Project URL** (algo como `https://abcdefgh.supabase.co`).
- La clave **pública**: se llama **anon** o **publishable**.

> **Nunca uses la clave `service_role` ni la `secret`.** Esa clave da acceso total a la base. Si la ponés en el archivo de configuración, la app lo detecta y no arranca.

### Paso 6. Configurar la web
```bash
cd plataforma-web
cp .env.example .env
```
(En Windows PowerShell: `copy .env.example .env`.)

Abrí el archivo `.env` con cualquier editor de texto y reemplazá los dos valores:
```
EXPO_PUBLIC_SUPABASE_URL=https://abcdefgh.supabase.co
EXPO_PUBLIC_SUPABASE_KEY=la-clave-publica-que-copiaste
```
El archivo `.env` no se sube a GitHub (está excluido a propósito). No lo compartas.

### Paso 7. Instalar y arrancar
```bash
npm install
npm run web
```
La primera vez `npm install` tarda unos minutos. Después se abre el navegador en **http://localhost:8081**. Si no se abre solo, entrá a esa dirección. Cuando cambies algo del `.env`, frená la app con `Ctrl + C` y volvé a correr `npm run web`.

### Paso 8. Probarlo
1. Tocá **Crear cuenta** y completá el registro. Usá un número de celular con el formato que indica el campo (por ejemplo, para Argentina: código de área y número, sin 0 ni 15). **El celular no se verifica en esta versión**: usá números de prueba y no pongas el de otra persona sin su permiso.
2. Pasá por los pasos del perfil (motivación, intereses, ambiente, estilo social y logística).
3. En **Crear evento** armá un evento con categorías, para que a otras personas con esos intereses les aparezca.
4. Para probar invitaciones y círculo necesitás **dos usuarios**: abrí el sitio en otra ventana de incógnito (o en otro navegador) y creá una segunda cuenta. Con **Compartir invitación** copiás un link y lo abrís desde la segunda sesión.

Los links de invitación apuntan a `localhost:8081`, que **solo funciona en tu computadora**. Para invitar desde el celular de otra persona hay que publicar el sitio (ver más abajo).

### Si algo no funciona
| Síntoma | Qué probar |
| --- | --- |
| La pantalla dice que falta configurar la app, o no carga datos | Revisá que el `.env` esté dentro de `plataforma-web/`, que los dos valores estén completos y sin comillas, y reiniciá `npm run web`. |
| "Supabase pide confirmar el celular" al crear la cuenta | Apagá **Enable phone confirmations** (paso 4). |
| Errores 404 al entrar a "Mis eventos" o a otras pantallas | El esquema no se cargó completo. Repetí el paso 3 en un proyecto vacío. Si ya cargaste todo, corré `notify pgrst, 'reload schema';` en el SQL Editor. |
| La app dice que usaste la clave secreta | Cambiá `EXPO_PUBLIC_SUPABASE_KEY` por la clave **anon / publishable** (paso 5). |
| El puerto 8081 está ocupado | Cerrá la otra copia de la app o aceptá el puerto que te ofrezca la terminal. |
| `npm install` falla | Revisá la versión de Node (`node -v`, debe ser 22.13 o más). |

---

## Publicar el sitio para compartirlo (opcional)
1. En `plataforma-web/`: `npm run build`. Crea la carpeta `dist` con el sitio ya armado, usando el `.env` de esa carpeta.
2. Arrastrá la carpeta `dist` a https://app.netlify.com/drop y obtenés un link público.
3. Para que los links de invitación apunten al sitio publicado también cuando probás en tu compu, sumá al `.env`: `EXPO_PUBLIC_URL_PUBLICA=https://tu-sitio.netlify.app`.

Cada vez que cambie la app hay que volver a correr `npm run build` y subir `dist` de nuevo.

## Cambios en la base de datos
En un proyecto que ya tiene datos **no** se usa `esquema_completo.sql`: se corren, en orden, los scripts numerados de `fase1/` que falten (hoy llegan hasta el `21`). El script siguiente sería el `22`. Los scripts `08` y `10` cargan eventos de prueba y son opcionales (muchas de sus fechas ya pasaron y esos eventos no se muestran).

## Pruebas automáticas de la base
`fase1/pruebas/correr_pruebas.sh` arma una base PostgreSQL local temporal y corre las pruebas de registro, eventos, invitaciones, círculo, permisos y organizador. No toca Supabase. Necesita PostgreSQL 15 o superior instalado. Se corre desde la carpeta `fase1/`.

## Seguridad
- No subas nunca el archivo `.env`. El `.gitignore` ya lo excluye.
- Las tablas no se acceden directamente desde la app: todo pasa por funciones con permisos acotados y seguridad por filas.
- **Pendiente:** verificar el celular al registrarse (hoy se puede crear una cuenta con un número ajeno). Por eso esta versión es solo para pruebas con personas conocidas.
