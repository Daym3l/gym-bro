# Fase 0 — Base

**Objetivo:** que exista el esqueleto sobre el que se construye todo lo demás, con la garantía, comprobada por tests, de que un gimnasio no puede ver los datos de otro.

**Criterio de cierre de la fase:**

1. El CI está en verde en `main`, incluida la suite de RLS.
2. En staging, desde Cuba y sin VPN, una persona inicia sesión con Google y con código por email, en la web y en Android.

Cada tarea tiene un **«Hecho cuando»** que se puede comprobar con un comando, un test o una prueba concreta. Si no se cumple, la tarea no está terminada.

Las estimaciones son para una persona y sirven para detectar desvíos, no para comprometer fechas.

---

## Bloque A — Repositorio y herramientas

### 0.1 Estructura del monorepo · ½ día
`apps/web`, `apps/mobile`, `supabase/`, `packages/design-tokens/`, `.gitignore` válido para Node, Next.js, Flutter y Supabase, y README de desarrollo (requisitos y cómo levantar todo).

**Hecho cuando:**
- Después de compilar la web, compilar el APK y ejecutar `supabase start`, `git status` no muestra ningún archivo generado.
- Siguiendo el README desde un clon limpio, otra persona levanta el entorno en menos de 30 minutos.

### 0.2 Supabase local con PostGIS · ½ día
`supabase init`, migración inicial con `create extension postgis`.

**Hecho cuando:**
- `supabase db reset` termina sin errores.
- `select postgis_version();` devuelve una versión.

---

## Bloque B — Base de datos

### 0.3 Esquema núcleo · 1½ días
Una migración con:

| Tabla | Contenido |
|---|---|
| `profiles` | Persona que usa la app: nombre, apellidos, estatura |
| `gyms` | Nombre, `slug` único, `timezone` (por defecto `America/Havana`), monedas aceptadas (`CUP`, `USD`, `EUR`) |
| `branches` | `gym_id`, nombre, dirección, municipio, provincia, `location geography(Point,4326)` con índice GIST, horario, `is_public` |
| `gym_staff` | `user_id`, `gym_id`, `role` (`owner`, `reception`, `trainer`; una persona puede tener varios), `branch_id` opcional |
| `members` | `gym_id`, `user_id` opcional, nombre, apellidos, teléfono o email (al menos uno, por `CHECK`; únicos por gimnasio) |

**Hecho cuando:**
- La migración aplica con `supabase db reset`.
- `supabase gen types typescript` genera `packages/db-types/` y el archivo queda versionado.
- Existen y pasan tests pgTAP para cada `CHECK`, `UNIQUE` y `FOREIGN KEY`. Mínimo: un socio sin teléfono ni email se rechaza, un `slug` duplicado se rechaza y un `role` inválido se rechaza.

### 0.4 Perfil automático al registrarse · ½ día
Trigger sobre `auth.users` que crea la fila de `profiles`, con el nombre que venga de Google si lo hay.

**Hecho cuando:** un test pgTAP inserta un usuario en `auth.users` y comprueba que existe su `profiles` con el mismo `id`.

### 0.5 Funciones de autorización · ½ día
`is_gym_staff(gym_id, roles[])` y `is_gym_member(gym_id)`, ambas `security definer`, `stable` y con `search_path` fijo.

**Hecho cuando:**
- Los tests cubren los casos verdadero y falso de cada función para cada rol.
- Un test comprueba que las funciones no recurren entre políticas: una consulta a `gym_staff` desde una política no da error.

### 0.6 Políticas RLS y suite de aislamiento · 3 días
Políticas para todas las tablas. La suite pgTAP prueba la matriz actor × tabla × operación (select, insert, update, delete) con estos actores:

- anónimo;
- usuario sin gimnasio;
- socio del gimnasio A;
- recepción A, entrenador A y dueño A;
- dueño del gimnasio B.

**Hecho cuando:**
- Todas las combinaciones de la matriz tienen al menos una aserción: hay 7 actores × 5 tablas × 4 operaciones, ≥ 140 aserciones.
- 0 fallos.
- Hay un test que lista las tablas de `public` con `rowsecurity = false` y exige que el resultado esté vacío. Así ninguna tabla futura se olvida de RLS.
- Al quitar una política a propósito, la suite se pone en rojo. Esto se comprueba una vez y se deja anotado en el PR.

### 0.7 Gimnasios cercanos · 1 día
RPC `nearby_branches(lat, lng, radius_km)` que devuelve solo sedes con `is_public = true`, ordenadas por distancia, con la distancia en km.

**Hecho cuando:**
- Los tests verifican: el orden por distancia, que excluye las sedes no públicas, que respeta el radio y que un radio de 0 o negativo da error.
- Con 1 000 sedes de prueba, `EXPLAIN ANALYZE` muestra que se usa el índice GIST y la consulta tarda < 50 ms en local.

### 0.8 Datos de prueba · ½ día
`supabase/seed.sql` con 2 gimnasios, 3 sedes (una no pública), staff de todos los roles y 10 socios (3 de ellos sin cuenta). Todos los datos son ficticios.

**Hecho cuando:** `supabase db reset` carga el seed y la web local permite entrar con un usuario de cada rol.

---

## Bloque C — Sistema de diseño en código

### 0.9 Paquete de tokens · 1 día
`packages/design-tokens/tokens.json`, copiado del sistema de diseño «Pizarra». Un script genera:

- variables CSS y el tema de Tailwind para la web;
- `app_colors.dart` y `app_text_styles.dart` (claro y oscuro) para Flutter.

**Hecho cuando:**
- `npm run tokens` regenera los tres archivos.
- En el CI, un archivo generado que no coincida con `tokens.json` pone el build en rojo.
- Un test compara cinco colores al azar entre `tokens.json`, el CSS generado y el Dart generado.

---

## Bloque D — Autenticación

### 0.10 Configuración de Auth · 1 día
- Proveedor Google con los clientes OAuth de web y Android. El de Android usa el SHA-1 de la clave de firma de la tarea 0.12.
- Email OTP de 6 dígitos que caduca a los 10 minutos, con la plantilla de correo en español.
- SMTP propio: el integrado de Supabase envía muy pocos correos por hora.

**Hecho cuando:**
- `supabase/config.toml` refleja la configuración local y el proyecto de staging tiene la misma.
- Se mide la entrega del código a **3 buzones `@nauta.cu`** y a 2 de Gmail, con 5 envíos a cada uno, y se anota el tiempo de llegada. El **criterio** es que el 95 % llegue en menos de 2 minutos. Si no se cumple, se cambia de proveedor SMTP antes de seguir.

---

## Bloque E — Aplicaciones

### 0.11 Web: esqueleto y login · 2 días
Next.js (App Router), Tailwind, shadcn/ui y el tema de tokens, con las fuentes Permanent Marker, Inter y JetBrains Mono.

Pantallas: login (Google + código), layout protegido con la barra lateral del panel F1 y cerrar sesión. Las rutas van bajo `/g/[slug]`.

Tras el primer inicio de sesión, una pantalla pide siempre confirmar nombre y apellidos («¿Cómo te llamas?»), con lo que ya tenga el perfil escrito para corregirlo. Sale aunque el nombre venga relleno: cualquiera puede registrar un correo ajeno con un nombre falso, y su dueño debe poder verlo y cambiarlo. La spec de esta tarea define cómo se guarda que ya se confirmó.

**Hecho cuando:**
- Un test e2e de Playwright cubre:
  - sin sesión, `/g/demo` redirige a `/login`;
  - el login por código funciona, leyendo el código del buzón local de Supabase (Mailpit);
  - un usuario del gimnasio A que entra en `/g/<slug-B>` recibe 404, no los datos;
  - cerrar sesión vuelve a `/login`;
  - en el primer inicio de sesión sale la pantalla del nombre, tanto si el perfil lo trae como si no, y al confirmarlo no vuelve a aparecer.
- En la web local se entra desde el navegador con una persona de cada rol de los datos de prueba (0.8): dueña, recepción, entrenador y socio.
- `lint`, `typecheck` y `build` terminan sin errores ni warnings.
- Lighthouse en la página de login da accesibilidad ≥ 95.

### 0.12 Android: esqueleto y login · 2½ días
Flutter con `applicationId com.gymbro.app`, el tema de tokens, la `AuthGate`, login con Google y con código, y cerrar sesión. Incluye la misma pantalla para confirmar nombre y apellidos en el primer inicio de sesión (ver 0.11).

Incluye crear la **clave de firma de release**, guardarla fuera del repo con copia de seguridad y documentar dónde está. Si esa clave se pierde, no se pueden publicar más actualizaciones de la app.

**Hecho cuando:**
- `flutter analyze` da 0 issues.
- Hay tests de widget de la `AuthGate` (sin sesión → login; con sesión y nombre sin confirmar → pantalla del nombre; con sesión y nombre confirmado → inicio).
- `flutter build apk --release` genera el APK firmado.
- En un teléfono real, sin VPN y desde Cuba, se completa esta lista:
  - login con Google;
  - login con código;
  - cerrar sesión;
  - reabrir la app y que la sesión siga abierta.
- La ubicación y la copia de seguridad de la clave de firma están anotadas en el README de desarrollo, sin la clave.

---

## Bloque F — Entrega

### 0.13 CI · 1 día
GitHub Actions con 4 trabajos en paralelo:

| Trabajo | Qué hace |
|---|---|
| `db` | `supabase start`, `db reset` y pgTAP |
| `web` | lint, typecheck, tests y build |
| `mobile` | analyze, tests y build del APK debug |
| `tokens` | Comprueba que los archivos generados estén al día |

**Hecho cuando:**
- Un PR muestra los 4 en verde.
- El CI completo tarda < 15 min.
- La rama `main` está protegida: no se puede fusionar con un trabajo en rojo.

### 0.14 Staging · 1 día
Proyecto de Supabase para staging, con migraciones aplicadas por el CI al fusionar en `main`, y la web desplegada.

**Decisión dentro de la tarea:** proveedor de hosting web. Hay que confirmar que responde desde Cuba sin VPN; Virtual Garage no lo demuestra si se usa otro proveedor.

**Hecho cuando:**
- Al fusionar en `main` se despliegan solos la base y la web.
- El despliegue de la base usa `supabase db push` sin `--include-seed`, y se comprueba que staging no tiene cuentas `@example.com`.
- Desde una conexión cubana sin VPN (datos móviles y Wi-Fi de ETECSA) la web de staging carga y el login funciona.
- Se anota el tiempo de carga del login con datos móviles: objetivo < 5 s.

---

## Orden y dependencias

```
0.1 → 0.2 → 0.3 → 0.4 → 0.5 → 0.6 → 0.7 → 0.8
              ↘ 0.9 (en paralelo con el bloque B)
0.10 ← necesita la clave de firma de 0.12 (SHA-1)
0.8 + 0.9 + 0.10 → 0.11 y 0.12 (en paralelo)
0.13 puede empezar tras 0.3 e ir creciendo
0.14 al final
```

**Total estimado:** ~17 días de trabajo de una persona.

## Fuera de la Fase 0 (para que no se cuele)

- Pagos, planes y membresías: Fase 1.
- Códigos de invitación socio ↔ cuenta: Fase 1.
- Mapa de gimnasios en la app: la RPC queda lista en 0.7, pero la pantalla es de la Fase 6.
- Medidas corporales y el IMC.
- Notificaciones push.
