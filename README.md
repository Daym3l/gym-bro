# gym-bro

Plataforma SaaS para la gestión de gimnasios: una **app móvil** para socios y staff y un **panel web** de administración. Pensada para el contexto cubano: pagos manuales (Transfermóvil y efectivo), conectividad inestable y distribución Android fuera de Play Store.

> Estado: **planificación**. Aún no hay código.

---

## Stack

| Capa | Tecnología | Uso |
|---|---|---|
| Móvil | Flutter (Android primero) | Socios: estado de membresía, reporte de pagos, check-in, rutinas, reporte de averías |
| Web | Next.js (App Router) + Tailwind + shadcn/ui | Administración: socios, planes, pagos, caja, sedes, aparatos, rutinas |
| Backend | Supabase (Postgres, Auth, RLS, RPCs, Edge Functions, pg_cron, Storage) | Datos, reglas de negocio y notificaciones |
| Notificaciones | Firebase Cloud Messaging | Vencimientos y avisos |

### Estructura (monorepo)

```
apps/
  web/        — Next.js (panel de administración)
  mobile/     — Flutter (app de socios y staff)
supabase/
  migrations/ — esquema SQL versionado (fuente única de verdad)
  functions/  — Edge Functions
  tests/      — tests de RLS (pgTAP)
```

---

## Principios de diseño

- **Multi-tenant desde la primera migración.** Toda tabla de negocio lleva `gym_id` y está protegida por RLS. Un gimnasio nunca puede ver datos de otro, y hay tests que lo verifican.
- **Rol por gimnasio, no por usuario.** Un entrenador o un socio puede pertenecer a varios gimnasios (`gym_staff(user_id, gym_id, role)`).
- **El socio no necesita cuenta.** `members` es independiente de `auth.users`; se enlaza cuando el socio se registra en la app.
- **Sedes desde el inicio.** `gyms → branches → areas`, aunque al principio cada gimnasio tenga una sola sede.
- **Lógica de negocio en la base de datos.** Vencimientos, confirmación de pagos y validaciones viven en RPCs y triggers; web y móvil solo presentan los datos. Así no se duplica la lógica entre TypeScript y Dart.
- **El dinero no se edita.** Los pagos no se modifican ni se borran: un error se corrige con una fila de reverso.
- **Zona horaria por gimnasio** (`gyms.timezone`, por defecto `America/Havana`).

---

## Pagos

No hay pasarela automática: Transfermóvil no ofrece una API pública de confirmación.

- **Transfermóvil:** el socio reporta el pago con el número de transacción → queda `pending` → el staff lo confirma. `UNIQUE (gym_id, transaction_id)` impide reusar un comprobante.
- **Efectivo:** lo registra el staff, queda constancia de quién lo registró, con cierre de caja por turno.
- `confirm_payment()` confirma el pago y extiende la membresía en una sola transacción.
- Cada pago guarda su moneda (CUP / USD).
- El mismo modelo sirve después para que cada gimnasio le pague a la plataforma.

---

## Aparatos y averías

- **Tipo ≠ unidad.** "Prensa de piernas" es un tipo (catálogo global o propio del gimnasio); "Prensa #2 de la sede Vedado" es una unidad.
- Algunos aparatos se gestionan por unidad (máquinas) y otros por cantidad (mancuernas, discos).
- Cada unidad lleva un QR con un código propio, reimprimible. El socio lo escanea para reportar una avería.
- Un reporte deja la unidad como `reportada`; solo el staff la pasa a `fuera de servicio`.
- Foto opcional, comprimida en el móvil antes de subirla.

## Rutinas

- Catálogo global de ejercicios precargado (sin videos), ampliable por cada gimnasio.
- Ejercicio → **tipo** de aparato; avería → **unidad**. Así la rutina puede avisar cuando los aparatos que necesita están fuera de servicio en la sede del socio.
- Las rutinas las crea el entrenador (asignadas a un socio) o el gimnasio (plantillas).

---

## Fases

| Fase | Alcance | Criterio de cierre |
|---|---|---|
| **0. Base** | Monorepo, esquema multi-tenant (`gyms`, `branches`, `gym_staff`, `members`), RLS + tests, auth (Google + código por email), CI | Los tests de aislamiento entre gimnasios pasan en CI |
| **1. Cobro y socios** | Socios, planes, pagos manuales, reversos, membresías, cierre de caja; en móvil: estado de membresía y reporte de pago; distribución por APK/Apklis | Un gimnasio piloto gestiona un mes completo de cobros sin libreta |
| **2. Acceso** | Check-in con QR firmado (validable sin conexión), asistencia, notificaciones de vencimiento | La recepción funciona aunque se caiga internet |
| **3. Aparatos y averías** | Áreas, tipos y unidades de aparatos, QR por unidad, incidencias y reparaciones | — |
| **4. Rutinas** | Catálogo de ejercicios, plantillas, asignación entrenador → socio, aviso de aparato fuera de servicio | — |
| **5. Registro de entrenamientos** | Series, repeticiones y pesos reales, progreso, registro sin conexión | — |
| **6. SaaS** | Alta de gimnasios por su cuenta, cobro gimnasio → plataforma, límites por plan | — |

Fuera de las fases por ahora: clases y reservas, reportes para el dueño. Se priorizan si el gimnasio piloto los pide.

---

## Decisiones pendientes

- [ ] Confirmar que un gimnasio puede tener varias sedes.
- [ ] Confirmar que el socio no crea sus propias rutinas en el MVP.
- [ ] Confirmar que el registro de entrenamientos queda en la fase 5.
- [ ] Conseguir un gimnasio piloto para la fase 1.
