# gym-bro

Plataforma de fitness con dos audiencias:

- **Personas:** cualquiera descarga la app, crea sus rutinas personales y registra sus entrenamientos, tenga o no gimnasio. Puede encontrar gimnasios cercanos y hacerse socio desde la app.
- **Gimnasios (SaaS):** gestionan sedes, socios, cobros, acceso, aparatos y rutinas desde un panel web y la app móvil.

Pensada para el contexto cubano: pagos manuales (Transfermóvil y efectivo), conectividad inestable y distribución Android fuera de Play Store.

> Estado: **planificación**. Aún no hay código. Pendiente de definir el estilo de interfaz antes de iniciar la Fase 0.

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

## Modelo de identidad

| Entidad | Qué es |
|---|---|
| `profiles` | Toda persona que usa la app, pertenezca o no a un gimnasio |
| `gyms` | El negocio (cliente del SaaS) |
| `branches` | Cada sede del gimnasio, con su ubicación |
| `gym_staff` | Rol de una persona **en un gimnasio concreto** (admin, recepción, entrenador) |
| `members` | Relación persona ↔ gimnasio; `user_id` opcional para socios dados de alta sin app |

**Vinculación socio ↔ cuenta**, nunca automática por email o teléfono (permitiría apropiarse de la ficha de otro):

- **Desde la recepción:** el gimnasio da de alta al socio y le entrega un código o QR de invitación que reclama en la app.
- **Desde la app:** el usuario encuentra el gimnasio y envía una solicitud; el gimnasio la acepta al confirmar el pago.

---

## Sedes y ubicación

- La ubicación es **de cada sede**, no del gimnasio: una cadena con 3 sedes son 3 puntos en el mapa.
- `branches.location` es `geography(Point, 4326)` con índice GIST, más dirección, municipio, provincia, horario y `is_public`.
- El admin marca la ubicación con un **pin en el mapa**; la geocodificación por dirección es poco fiable en Cuba.
- Búsqueda de cercanos con la RPC `nearby_branches(lat, lng, radio)` (`ST_DWithin`, ordenada por distancia). Solo aparecen sedes publicadas.
- La ubicación del usuario **no se guarda**: solo se usa en la consulta.

---

## Pagos

No hay pasarela automática: Transfermóvil no ofrece una API pública de confirmación.

- **Transfermóvil:** el socio reporta el pago con el número de transacción → queda `pending` → el staff lo confirma. `UNIQUE (gym_id, transaction_id)` impide reusar un comprobante.
- **Efectivo:** lo registra el staff, queda constancia de quién, con cierre de caja por turno.
- `confirm_payment()` confirma el pago y extiende la membresía en una sola transacción.
- Cada pago guarda su moneda (CUP / USD).
- El mismo modelo sirve para que cada gimnasio le pague a la plataforma.

---

## Rutinas y entrenamientos

- Catálogo global de ejercicios y de **tipos** de aparato, precargado (sin videos), ampliable por cada gimnasio.
- **Rutinas personales:** las crea el usuario; el gimnasio no las ve.
- **Rutinas del gimnasio:** plantillas y asignación entrenador → socio. Si el socio se da de baja, conserva una copia de las que le asignaron.
- **Registro de entrenamientos:** series, repeticiones y pesos reales; funciona sin conexión y sincroniza después.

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
| **0. Base** | Monorepo; esquema `profiles`, `gyms`, `branches` (PostGIS), `gym_staff`, `members`; RLS + tests (aislamiento entre gimnasios, lectura pública de sedes publicadas, privacidad de rutinas personales); auth (Google + código por email); CI | Los tests de RLS pasan en CI |
| **1. Cobro y socios** | Web: socios, planes, pagos manuales, reversos, membresías, cierre de caja, sedes con pin en mapa. Móvil: vincular cuenta por invitación, estado de membresía, reporte de pago. Distribución APK/Apklis solo para el piloto | El gimnasio piloto gestiona un mes de cobros sin libreta |
| **2. Acceso** | Check-in con QR firmado (validable sin conexión), asistencia, notificaciones de vencimiento | La recepción funciona aunque se caiga internet |
| **3. Rutinas** | Catálogo de ejercicios y tipos de aparato, rutinas personales, plantillas del gimnasio, asignación entrenador → socio | — |
| **4. Registro de entrenamientos** | Series, repeticiones y pesos reales, progreso, registro sin conexión | Un usuario sin gimnasio usa la app a diario sin conexión. **Lanzamiento público** |
| **5. Aparatos y averías** | Áreas, unidades de aparatos, QR por unidad, incidencias y reparaciones, aviso en rutinas | — |
| **6. Descubrimiento y SaaS** | Perfil público de sede, gimnasios cercanos, solicitud de afiliación, alta de gimnasios por su cuenta, cobro gimnasio → plataforma, límites por plan | — |

**Notas sobre el orden**

- Cobro y acceso van primero porque quien paga es el gimnasio.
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
- [ ] **Estilo de interfaz** (web y móvil): bloquea el inicio de la Fase 0.
