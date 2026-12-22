---
id: 20261222-datos-de-prueba
type: feat
status: approved
risk: medio
implementer_model: opus
---

# Datos de prueba: `supabase/seed.sql` (tarea 0.8)

## Qué
Quien desarrolla ejecuta `pnpm db:reset` y obtiene dos gimnasios ficticios con sedes, personal y socios, y cuentas con las que puede entrar por correo en local.

Los tests actuales cuentan filas de tablas enteras, así que fallan si la base trae datos. También se resuelve aquí.

**Fuera de alcance:** la pantalla de login (0.11 y 0.12), Google y la plantilla de correo en español (0.10), y staging (0.14).

### Criterios de aceptación
**Datos** (`026_datos_de_prueba.test.sql`)
- **AC-1** — Given la base recién reseteada When se cuentan las filas del seed Then hay 2 gimnasios, 3 sedes (2 públicas y 1 no), personal con los roles `owner`, `reception` y `trainer`, y 10 fichas de socio, 3 de ellas sin `user_id`.
- **AC-2** — Given el seed When se listan correo, gimnasio y rol o ficha Then coinciden exactamente con «Personas» y «Socios sin cuenta».
- **AC-3** — Given el seed When se busca con `nearby_branches(23.13, -82.38, radio)` Then con radio 30 sale solo Sede Centro, y con radio 100 salen Sede Centro y Sede Matanzas, en ese orden.
- **AC-4** — Given el seed When se revisan los contactos Then todos los correos de sus cuentas y fichas terminan en `@example.com`, y todos los teléfonos cumplen `^\+53 0000 [0-9]{4}$`.
- **AC-5** — Given las 9 cuentas del seed When se consultan `auth.users` y `auth.identities` Then cumplen lo descrito en «Cuentas», y ninguna tiene contraseña.
- **AC-6** — Given las 9 cuentas When se consulta `profiles` Then cada una tiene su perfil con el nombre y los apellidos de sus metadatos; el de `socio.sinnombre@example.com` los tiene nulos.

**Comprobaciones por comando** (salida anotada en el PR)
- **AC-7** — Given `010` a `025` con la línea de vaciado When se ejecuta `pnpm db:test` en una base sin seed y en otra con seed Then las 683 aserciones existentes (`000` a `025`) pasan en las dos.
- **AC-8** — Given la rama When se ejecuta `git diff --numstat origin/main -- supabase/tests/database` Then cada archivo de `010` a `025` muestra 1 línea añadida y 0 borradas.
- **AC-9** — Given el seed y la API local When la dueña, la recepción, el entrenador y `socio.demo` de Gimnasio Demo piden entrar por correo y canjean lo recibido Then cada uno obtiene una sesión con el `id` de su cuenta del seed, y con ella lee su propio rol en `gym_staff` (el socio, su ficha en `members`).
- **AC-10** — Given una base que ya tiene cuentas o gimnasios When se ejecuta `seed.sql` con `psql -v ON_ERROR_STOP=1` Then falla con un mensaje claro y no cambia ninguna fila.
- **AC-11** — Given `docs/desarrollo.md` When se buscan en él los correos de las 9 cuentas Then aparecen todos.

### Casos de borde
- Correo que no está en el seed: en local crea una cuenta nueva sin gimnasio. Sirve para probar ese caso sin añadir otra persona.
- Datos del seed cambiados a mano: `026` puede fallar en local. Se arregla con `pnpm db:reset` y se documenta. En la CI la base es siempre nueva.
- Seed con un error: `pnpm db:reset` y `pnpm db:start` fallan, y la CI queda en rojo.
- Base local anterior a esta tarea: `db:start` no carga el seed en una base que ya existe. Hace falta `pnpm db:reset`.

## Cómo

### Datos
UUID fijos con un prefijo por tipo, distinto del `00000000-` de los tests: `a0000000-0000-4000-8000-00000000000N` personas, `b…` gimnasios, `c…` sedes, `d…` personal y `e…` fichas. Los tests de `026` filtran por ese prefijo.

| Gimnasio | `slug` | Monedas | Por qué |
|---|---|---|---|
| Gimnasio Demo | `demo` | CUP, USD, EUR | La 0.11 usa `/g/demo`; varias monedas |
| Gimnasio Ejemplo | `ejemplo` | CUP | El gimnasio ajeno; una sola moneda |

| Sede | Gimnasio | Pública | Punto (lng lat) | Horario | Por qué |
|---|---|---|---|---|---|
| Sede Centro (Centro Habana, La Habana) | Demo | sí | `-82.366 23.136` | `Mo-Fr 06:00-21:00; Sa 08:00-13:00` | Caso normal |
| Sede Playa (Playa, La Habana) | Demo | no | `-82.440 23.100` | nulo | Tiene ubicación, así que solo la oculta `is_public` |
| Sede Matanzas (Matanzas, Matanzas) | Ejemplo | sí | `-81.577 23.041` | `Mo-Fr 06:00-12:00,15:00-21:00` | Horario partido; a unos 80 km, para probar el radio |

Los puntos son aproximados al municipio y las direcciones, inventadas («Calle Ficticia No. 1»).

**Personas** (con cuenta)

| Correo (`@example.com`) | Nombre | Personal | Ficha de socio | Por qué |
|---|---|---|---|---|
| `duena.demo` | Dalia Prueba | Demo: `owner` | — | Dueña |
| `recepcion.demo` | Rita Prueba | Demo: `reception`, solo Sede Centro | — | Recepción de una sede |
| `entrenador.demo` | Ernesto Prueba | Demo: `trainer`, todas las sedes | Ejemplo: solo correo | Trabaja en un gimnasio y entrena en otro |
| `dueno.ejemplo` | Darío Prueba | Ejemplo: `owner` y `trainer` | — | Dos roles; dueño ajeno a Demo |
| `socio.demo` | Pablo Prueba | — | Demo: teléfono y correo | Socio normal |
| `socio.ambos` | Sonia Prueba | — | Demo y Ejemplo: teléfono y correo | Socia de los dos |
| `socio.sinnombre` | sin nombre en el perfil | — | Demo: solo correo, a nombre de Nora Prueba | La 0.11 pide el nombre aunque falte |
| `socio.inactivo` | Iván Prueba | — | Demo: solo teléfono, **desactivada** | Tiene cuenta, pero ya no cuenta como socio |
| `socio.ejemplo` | Elsa Prueba | — | Ejemplo: teléfono y correo | Socia solo del otro gimnasio |

**Socios sin cuenta**

| Ficha | Gimnasio | Contacto | Por qué |
|---|---|---|---|
| Tomás Prueba | Demo | solo teléfono | Un único contacto |
| Celia Prueba | Demo | solo `sincuenta.demo@example.com` | Si ese correo se registra, la ficha no debe vincularse sola |
| Omar Prueba | Ejemplo | teléfono y correo (`sincuenta.ejemplo@example.com`) | Sin cuenta en el otro gimnasio |

«10 socios» se interpreta como 10 fichas: Sonia tiene dos. Son 6 en Demo y 4 en Ejemplo.

**Teléfonos:** `+53 0000 0001` y siguientes. Tienen la longitud de uno cubano, pero, que sepamos, ningún número nacional empieza por 0. Si más adelante se valida el formato del teléfono, habrá que cambiarlos.

### Cuentas
Una inserción en `auth.users` y otra en `auth.identities` por persona. El trigger `handle_new_user` crea los perfiles: el seed no inserta en `profiles`.

| Tabla | Columnas |
|---|---|
| `auth.users` | `instance_id` todo a ceros · `aud` y `role` = `authenticated` · `email` · `email_confirmed_at`, `created_at`, `updated_at` = `now()` · `raw_app_meta_data` = `{"provider":"email","providers":["email"]}` · `raw_user_meta_data` con `given_name` y `family_name`, o `{}` |
| `auth.users`, como cadena vacía y nunca nulas | `confirmation_token`, `recovery_token`, `email_change`, `email_change_token_new`, `email_change_token_current`, `phone_change`, `phone_change_token`, `reauthentication_token` |
| `auth.identities` | `provider` = `email` · `provider_id` = `id` de la cuenta en texto · `user_id` · `identity_data` con `sub`, `email` y `email_verified: true` · `last_sign_in_at`, `created_at`, `updated_at`. `email` es una columna generada: no se inserta |

El servicio de Auth no sabe leer esos campos de texto si son nulos, y el login fallaría con un error 500. `encrypted_password` se deja nula; si la versión local no lo admite, cadena vacía, que tampoco permite entrar.

El implementer confirma los nombres de columna en la base local antes de escribir el seed.

### Los tests existentes
Con datos de prueba cargados fallan los tests: 25 aserciones en una prueba, y con este seed `010`, `021`, `022`, `023` y `025`. `010` choca porque usa el mismo `slug` y `023` se corta.

Solución: añadir esta línea justo después de `begin;`:

```sql
truncate auth.users, public.gyms cascade; -- Parte sin el seed; el rollback final lo restaura.
```

Se añade a los 16 archivos de `010` a `025`: `010_gyms`, `011_profiles`, `012_branches`, `013_gym_staff`, `014_members`, `015_rls_activado`, `016_perfil_automatico`, `017_funciones_autorizacion`, `018_desactivacion`, `019_ultimo_dueno`, `020_permisos_tablas`, `021_matriz_rls`, `022_reglas_rls`, `023_gimnasios_cercanos`, `024_gimnasios_cercanos_indice` y `025_sedes_sin_cuenta`. `000_postgis` no usa datos y no cambia.

- **Ninguna aserción ni `plan()` cambia.** Los tests fijan su punto de partida, que hasta hoy era una base vacía por casualidad. AGENTS.md prohíbe modificar tests para que pasen, y el humano ha autorizado expresamente este cambio.
- **En los 16 y no solo en los que fallan:** así, ampliar el seed no vuelve a romper tests, y son los mismos archivos con los que ya se probó un vaciado equivalente.
- `026` es la excepción: no vacía nada, porque comprueba el seed que cargó `db reset`.

| Alternativa | Por qué no |
|---|---|
| No cargar el seed automáticamente | Incumple el «Hecho cuando», obliga a tocar `config.toml` (riesgo alto) y la CI no comprobaría el seed |
| Ejecutar los tests en otra base | Obliga a cambiar `gates.sh` o el comando que ejecuta, y a preparar otra base con Auth |
| Reescribir las aserciones para ignorar el seed | Cambia lo que prueban los tests de aislamiento |

### Que no llegue a staging ni a producción

| Comando | ¿Carga el seed en remoto? |
|---|---|
| `supabase db push` | No |
| `supabase db push --include-seed` | **Sí** |
| `supabase db reset --linked` o con `--db-url` remota | **Sí, y antes borra la base** |
| Ramas de vista previa de Supabase | **Sí**, si se activan |

- El seed empieza con un bloque `do` que lanza una excepción si `auth.users` o `public.gyms` tienen filas (AC-10). Protege una base en uso, pero **no una vacía**: desde SQL no hay una forma fiable de saber si la base es local.
- Si aun así llegara, nadie podría entrar con esas cuentas por correo: no tienen contraseña y `example.com` es un dominio reservado para ejemplos.
- `docs/desarrollo.md` avisa de que el seed es solo local y nombra los comandos prohibidos. `docs/fase-0.md` añade a la 0.14 que el despliegue usa `db push` sin `--include-seed` y que se comprueba que staging no tiene cuentas `@example.com`.

### Entrar sin la web (AC-9)
Por cada persona, contra la API local:

1. Guardar la clave pública local en una variable, a partir de `pnpm exec supabase status -o env`, sin mostrarla.
2. `POST /auth/v1/otp` con `{"email": "…", "create_user": false}`. Sin `create_user: false`, un seed mal hecho pasaría la prueba creando una cuenta nueva.
3. Leer el último correo de esa persona con la API de Mailpit (`http://127.0.0.1:54324/api/v1/search?query=to:<correo>` y `/message/<ID>`) y extraer el parámetro `token` del enlace. La plantilla por defecto trae solo un enlace; el código de 6 dígitos no aparece hasta que la 0.10 ponga la suya.
4. `POST /auth/v1/verify` con `{"type": "email", "token_hash": "<token>"}`.
5. Comparar `user.id` con el del seed y leer `gym_staff` o `members` con esa sesión.

Solo se imprime y se anota persona, «id correcto» y rol leído. Nunca enlaces, claves ni tokens. Al terminar, `pnpm db:reset`. No se guarda un script: la 0.11 lo cubrirá con Playwright.

- **Límites de `config.toml`:** 1 segundo entre correos a la misma persona y 30 inicios y 30 verificaciones cada 5 minutos; bastan para 4 personas. `email_sent = 2` por hora no se aplica en local: 11 envíos seguidos salieron bien. Si aparece un error 429, se reporta; no se cambia `config.toml`.

**Queda para la 0.11:** entrar desde el navegador con una persona de cada rol. Se añade a su «Hecho cuando» en `docs/fase-0.md`.

### Documentación
En `docs/desarrollo.md`, una sección «Datos de prueba»: tabla de personas (correo, rol, gimnasio), cómo entrar cuando exista la web (el correo llega a Mailpit; el código de 6 dígitos, desde la 0.10), `pnpm db:reset` para volver al estado inicial, el aviso sobre remoto y la regla de que todo test nuevo empiece con la línea de vaciado.

### Comprobado con un prototipo
El 2026-12-22, en la base local, con un seed reducido (6 cuentas y 2 fichas) y todo deshecho después:
- La línea exacta de `truncate` pasa los 683 tests con y sin seed, y los datos siguen ahí al terminar.
- `pnpm db:reset` carga el seed. Las columnas de «Cuentas» son correctas y `encrypted_password` admite nulo.
- Un segundo seed sobre la misma base se detiene con el mensaje y sin cambios.
- La dueña, la recepción, el entrenador, un socio y la cuenta sin nombre entran por correo con el `id` correcto y leen lo que les toca. Un correo desconocido con `create_user: false` da 422.
- `nearby_branches`: Sede Centro a 1,58 km y Sede Matanzas a 82,86 km.
- `supabase db push --include-seed` y `db reset --linked` o `--db-url` existen, según la ayuda de la CLI.

### Sin comprobar
- Las ramas de vista previa de Supabase cargan el seed: descrito por conocimiento, sin ejecutarlo.
- El plan de numeración cubano, en una fuente oficial.

### Alcance
- Archivos/carpetas permitidos:
  - `supabase/seed.sql` y `supabase/tests/database/026_datos_de_prueba.test.sql` (nuevos)
  - Los 16 tests listados, solo para añadir la línea de vaciado
  - `docs/desarrollo.md`
  - `docs/fase-0.md`, solo las adiciones descritas en la 0.11 y la 0.14
- Archivos/carpetas prohibidos: todo lo demás; en particular `supabase/migrations/`, `supabase/config.toml`, `supabase/functions/`, `000_postgis.test.sql`, `packages/`, `scripts/`, `.github/`, `.claude/`, `apps/`, `package.json` y `pnpm-lock.yaml`.
- Dependencias nuevas: NO
- Rutas de riesgo alto tocadas: ninguna

### Datos sensibles
Ninguno real: nombres, correos y teléfonos son ficticios. Los enlaces, claves y tokens locales de AC-9 no se imprimen ni se guardan.

## Tareas
Van en orden y cada una deja la suite en verde.

| # | Tarea | Criterios | Archivos |
|---|---|---|---|
| T1 | Añadir la línea de vaciado y pasar la suite en la base aún sin seed | AC-7 (sin seed), AC-8 | `010` a `025` |
| T2 | Escribir `026` en rojo y después el seed; pasar la suite completa | AC-1 a AC-6, AC-7 (con seed), AC-10 | `seed.sql`, `026` |
| T3 | Demostrar la entrada con cada rol | AC-9 | ninguno |
| T4 | Documentar | AC-11 | `docs/desarrollo.md`, `docs/fase-0.md` |

En T2 se quita un momento la línea de `021` con el seed cargado, se comprueba que falla, se restaura y se anota en el PR.

## Decisiones del humano (2026-12-22)
1. **Autoriza añadir la línea de vaciado a los 16 tests listados**, solo esa línea y solo en esos archivos.
2. **La 0.8 se cierra sin la web:** la entrada se demuestra por comandos, y la prueba en el navegador con cada rol pasa a la 0.11.
3. **«10 socios» son 10 fichas** de 9 personas: una socia está en los dos gimnasios.

## Definición de terminado
- [ ] AC-1 a AC-6 tienen un test etiquetado que falló antes de implementar; AC-7 a AC-11, su salida anotada en el PR
- [ ] `pnpm db:reset` y compuertas en verde
- [ ] En los tests fusionados solo cambia la línea autorizada
- [ ] Sin cambios fuera de alcance
- [ ] Revisores sin hallazgos bloqueantes; approver: APRUEBA
- [ ] Ok humano antes del PR
