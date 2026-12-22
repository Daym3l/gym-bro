# gym-bro

Plataforma de fitness con dos audiencias:

- **Personas:** cualquiera descarga la app, crea sus rutinas personales y registra sus entrenamientos, tenga o no gimnasio. Puede encontrar gimnasios cercanos y hacerse socio desde la app.
- **Gimnasios (SaaS):** gestionan sedes, socios, cobros, acceso, aparatos y rutinas desde un panel web y la app móvil.

Pensada para el contexto cubano: pagos manuales (Transfermóvil y efectivo), conectividad inestable y distribución Android fuera de Play Store.

> Estado: **planificación**. Aún no hay código. Estilo de interfaz decidido; quedan decisiones abiertas (ver al final) antes de iniciar la Fase 0.

Desarrollo: ver [docs/desarrollo.md](docs/desarrollo.md).

---

## Stack

| Capa | Tecnología | Uso |
|---|---|---|
| Móvil | Flutter (Android primero) | Usuarios y socios: rutinas, registro de entrenamientos, membresía, pagos, check-in, averías, gimnasios cercanos |
| Web | Next.js (App Router) + Tailwind + shadcn/ui | Administración del gimnasio: sedes, socios, planes, pagos, caja, aparatos, rutinas |
| Backend | Supabase (Postgres + PostGIS, Auth, RLS, RPCs, Edge Functions, pg_cron, Storage) | Datos, reglas de negocio, geolocalización y notificaciones |
| Notificaciones | Firebase Cloud Messaging | Vencimientos y avisos |

### Estructura (monorepo)

```
apps/
  web/        — Next.js (panel de administración)
  mobile/     — Flutter (app de usuarios, socios y staff)
supabase/
  migrations/ — esquema SQL versionado (fuente única de verdad)
  functions/  — Edge Functions
  tests/      — tests de RLS (pgTAP)
```

---

## Principios de diseño

- **Multi-tenant desde la primera migración.** Toda tabla de negocio lleva `gym_id` y está protegida por RLS. Un gimnasio nunca ve datos de otro, y hay tests que lo verifican.
- **Lógica de negocio en la base de datos.** Vencimientos, confirmación de pagos y validaciones viven en RPCs y triggers; web y móvil solo presentan los datos, para no duplicar lógica entre TypeScript y Dart.
- **El dinero no se edita.** Los pagos no se modifican ni se borran: un error se corrige con una fila de reverso.
- **Zona horaria por gimnasio** (`gyms.timezone`, por defecto `America/Havana`).
- **Funciona sin conexión** donde importa: check-in en recepción y registro de entrenamientos.

---

## Estilo de interfaz: «Pizarra»

Un solo sistema de diseño para la app y el panel, inspirado en la pizarra donde el entrenador escribe la rutina del día.

- **Sistema de diseño:** [Gym Bro — Pizarra](https://claude.ai/artifact/WGPdzeDbaGeGdN4xNW6rXU) (tokens, tipografía, componentes y guía de uso).
- **Propuestas y pantallas de referencia:** [lienzo de estilos](https://claude.ai/artifact/VjC1wtHFfWjiCQ7WSk4sC8). Elegidas: app **F** y panel **F1**.

| | App móvil | Panel de administración |
|---|---|---|
| Tema | `pizarra` (oscuro) | `pizarra` (oscuro); `blanca` (claro) como opción en ajustes |
| Tipografía | Permanent Marker para títulos y notas; Inter para datos; JetBrains Mono para códigos | Igual |
| Color de acción | Tiza amarilla `#F2D45C` | Igual |

Reglas clave:

- **La letra a mano solo va en títulos, notas y el botón principal de la app.** Nunca en cifras, tablas, formularios ni navegación.
- **Las series se tachan, lo no disponible se tacha, se cuenta con palitos y los estados son sellos** (PENDIENTE, CONFIRMADO, DUPLICADO, FUERA DE SERVICIO).
- El amarillo es el único color de acción. El rojo solo marca problemas.

Cuando empiece la Fase 0, los tokens se copian al repo (`packages/design-tokens/`) para generar el tema de Tailwind y el `ThemeData` de Flutter desde una sola fuente.

---

## Modelo de identidad

| Entidad | Qué es |
|---|---|
| `profiles` | Toda persona que usa la app, pertenezca o no a un gimnasio |
| `gyms` | El negocio (cliente del SaaS) |
| `branches` | Cada sede del gimnasio, con su ubicación |
| `gym_staff` | Rol de una persona **en un gimnasio concreto** (dueño, recepción, entrenador); puede tener varios |
| `members` | Relación persona ↔ gimnasio; `user_id` opcional para socios dados de alta sin app |

**Vinculación socio ↔ cuenta**, nunca automática por email o teléfono (permitiría apropiarse de la ficha de otro):

- **Desde la recepción:** el gimnasio da de alta al socio y le entrega un código o QR de invitación que reclama en la app.
- **Desde la app:** el usuario encuentra el gimnasio y envía una solicitud; el gimnasio la acepta al confirmar el pago.

---

## Sedes y ubicación

- La ubicación es **de cada sede**, no del gimnasio: una cadena con 3 sedes son 3 puntos en el mapa.
- `branches.location` es `geography(Point, 4326)` con índice GIST, más dirección, municipio, provincia, horario y `is_public`.
- El dueño marca la ubicación con un **pin en el mapa**; la geocodificación por dirección es poco fiable en Cuba.
- Búsqueda de cercanos con la RPC `nearby_branches(lat, lng, radio)` (`ST_DWithin`, ordenada por distancia). Solo aparecen sedes publicadas.
- La ubicación del usuario **no se guarda**: solo se usa en la consulta.

---

## Pagos

No hay pasarela automática: Transfermóvil no ofrece una API pública de confirmación.

- **Transfermóvil:** el socio reporta el pago con el número de transacción → queda `pending` → el staff lo confirma. `UNIQUE (gym_id, transaction_id)` impide reusar un comprobante.
- **Efectivo:** lo registra el staff, queda constancia de quién, con cierre de caja por turno.
- `confirm_payment()` confirma el pago y extiende la membresía en una sola transacción.
- Cada pago guarda su moneda (CUP / USD / EUR).
- El mismo modelo sirve para que cada gimnasio le pague a la plataforma.

---

## Rutinas y entrenamientos

- Catálogo global de ejercicios y de **tipos** de aparato, precargado (sin videos), ampliable por cada gimnasio.
- **Rutinas personales:** las crea el usuario; el gimnasio no las ve.
- **Rutinas del gimnasio:** plantillas y asignación entrenador → socio. Si el socio se da de baja, conserva una copia de las que le asignaron.
- **Registro de entrenamientos:** series, repeticiones y pesos reales; funciona sin conexión y sincroniza después.
- **Progreso del mes:** total levantado en toneladas (series × repeticiones × peso) comparado con objetos (almendrón 1,8 t → guagua 13 t → Boeing 737 41 t → locomotora → ballena azul), con un dibujo a tiza, una escalera de hitos que se reinicia cada mes y una tarjeta para compartir con el nombre del gimnasio.
  - Los ejercicios con el propio peso no suman toneladas: cuentan aparte como repeticiones.
  - Un peso muy por encima del máximo registrado del usuario en ese ejercicio pide confirmación, para que un error de escritura no infle el mes.
  - Los escalones se ajustan con datos reales del gimnasio piloto; los pesos de los objetos se verifican antes de lanzar.

## Medidas corporales

- Estatura en el perfil de la persona; **peso como historial** (`body_measurements`: fecha + peso), no como un campo que se sobrescribe. Así el IMC tiene evolución y el progreso puede mostrar la curva de peso.
- Son datos de la **persona**, no del gimnasio: el entrenador solo los ve si el socio lo permite (interruptor en su perfil).
- El IMC se muestra con contexto: en gente que entrena fuerza clasifica como "sobrepeso" a quien tiene mucha masa muscular. Se presenta como un dato más, no como diagnóstico.
- Solo adultos en el MVP: en menores de 18 el IMC se interpreta con percentiles por edad y sexo.

## Aparatos y averías

- **Tipo ≠ unidad.** "Prensa de piernas" es un tipo; "Prensa #2 de la sede Vedado" es una unidad. Las rutinas apuntan al tipo; las averías, a la unidad.
- Algunos aparatos se gestionan por unidad (máquinas) y otros por cantidad (mancuernas, discos).
- Cada unidad lleva un QR con código propio, reimprimible.
- Un reporte deja la unidad `reportada`; solo el staff la pasa a `fuera de servicio`.
- Foto opcional, comprimida en el móvil antes de subirla.
- La rutina avisa cuando un aparato no está disponible en la sede del socio.

---

## Fases

| Fase | Alcance | Criterio de cierre |
|---|---|---|
| **0. Base** ([tareas](docs/fase-0.md)) | Monorepo; esquema `profiles`, `gyms`, `branches` (PostGIS), `gym_staff`, `members`; RLS + tests (aislamiento entre gimnasios, lectura de sedes publicadas con cuenta, privacidad de rutinas personales); auth (Google + código por email); CI | Los tests de RLS pasan en CI |
| **1. Cobro y socios** | Alta manual del gimnasio piloto y su dueño (la hace el equipo). Web: personal (el dueño añade recepción y entrenadores; la persona acepta el nombramiento y puede renunciar a su rol), socios, planes, pagos manuales, reversos, membresías, cierre de caja, sedes con pin en mapa, logo del gimnasio (opcional, lo sube el dueño). Móvil: vincular cuenta por invitación, estado de membresía, reporte de pago. Distribución APK/Apklis solo para el piloto | El gimnasio piloto gestiona un mes de cobros sin libreta |
| **2. Acceso** | Check-in con QR firmado (validable sin conexión), asistencia, notificaciones de vencimiento | La recepción funciona aunque se caiga internet |
| **3. Rutinas** | Catálogo de ejercicios y tipos de aparato, rutinas personales, plantillas del gimnasio, asignación entrenador → socio | — |
| **4. Registro de entrenamientos** | Series, repeticiones y pesos reales, registro sin conexión, progreso del mes (toneladas equivalentes, escalera de hitos, tarjeta para compartir), medidas corporales (estatura, historial de peso, IMC) | Un usuario sin gimnasio usa la app a diario sin conexión. **Lanzamiento público** |
| **5. Aparatos y averías** | Áreas, unidades de aparatos, QR por unidad, incidencias y reparaciones, aviso en rutinas | — |
| **6. Descubrimiento y SaaS** | Perfil público de sede, gimnasios cercanos (con nombre y logo del gimnasio), solicitud de afiliación, alta de gimnasios por su cuenta, cobro gimnasio → plataforma, límites por plan | — |

**Notas sobre el orden**

- Cobro y acceso van primero porque quien paga es el gimnasio.
- Hasta la Fase 6 los gimnasios no se registran por su cuenta: los da de alta el equipo.
- Rutinas antes que averías: sirven a las dos audiencias, y el catálogo de tipos de aparato que crean lo reutilizan las averías.
- El registro de entrenamientos sigue a las rutinas: sin él, la app no aporta valor diario a quien no tiene gimnasio.
- El buscador de cercanos sale con el alta de gimnasios: con pocos gimnasios en el mapa no aporta valor. La ubicación se guarda desde la Fase 0.
- El catálogo de ejercicios es trabajo de contenido: empezar a prepararlo durante la Fase 2.

**Fuera del plan por ahora:** clases y reservas, reportes para el dueño. Se priorizan si el gimnasio piloto los pide.

---

## Decisiones

- [x] Un gimnasio puede tener varias sedes, cada una con su ubicación.
- [x] Cualquier persona usa la app sin gimnasio y puede hacerse socio después.
- [x] Los usuarios tienen rutinas personales.
- [x] Registro de entrenamientos justo después de las rutinas (Fase 4).
- [x] Gimnasio piloto: a cargo del equipo.
- [x] Estilo de interfaz: sistema «Pizarra» (app F + panel F1, tema oscuro con opción clara en el panel).
- [x] Progreso del mes con equivalencias en objetos, en la Fase 4.
- [x] Acceso desde Cuba: el mismo stack (Supabase, Firebase) ya funciona sin VPN en Virtual Garage.
- [x] Login: Google + código de 6 dígitos por email (OTP, no enlace mágico: el código se escribe en la app sin salir de ella). Requiere un SMTP propio en Supabase; el integrado solo envía unos pocos correos por hora. Probar la entrega a buzones `@nauta.cu` antes de la Fase 1.
- [x] Nombre final: **Gym Bro**. Falta logotipo.
- [x] Identificador Android: `com.gymbro.app`. Antes de la primera publicación, comprobar que no esté ocupado en Apklis ni en Google Play: después de publicar ya no se puede cambiar.
- [x] Monedas: **CUP, USD y EUR**. Cada plan tiene precio en una o varias monedas; cada pago guarda su moneda. **Nunca se convierte automáticamente** (la tasa informal cambia a diario): la caja y los reportes muestran un total por moneda.
- [x] Datos del socio: nombre y apellidos (más un contacto: teléfono o email, para la invitación). Peso y estatura para el IMC (ver «Medidas corporales»).

### Pendiente de decidir

**Bloquean la Fase 0**

Ninguna.

**Bloquean la Fase 1**

- [ ] **Tipos de plan de membresía.** Mensual, por días, por cantidad de entradas, congelar membresía.
- [ ] **Distribución Android.** Apklis, APK directo o ambos; política de actualizaciones.

**Pueden esperar**

- [ ] Precio del SaaS y límites por plan (Fase 6).
- [ ] Métodos de pago en USD y EUR: ¿solo efectivo, o también transferencias (USD/EUR/MLC)?
- [ ] Unidades de peso: solo kg o también lb (Fase 4).
- [ ] Escalera de objetos y sus pesos verificados (Fase 4).
- [ ] iOS: fuera por ahora.
