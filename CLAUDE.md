@AGENTS.md

# Notas para Claude Code

- El flujo de trabajo con agentes está en `docs/WORKFLOW.md`. Comandos: `/kaydo-spec`, `/kaydo-run`, `/kaydo-pr`.
- Las tareas de `docs/fase-0.md` ya traen su «Hecho cuando»: el spec-writer los convierte en criterios de aceptación.
- El `code-reviewer` usa las secciones de abajo para validar arquitectura, estilos y componentes.

## Arquitectura

```
apps/
  web/              Next.js (App Router) — panel de administración del gimnasio, rutas /g/[slug]
  mobile/           Flutter (Android primero, applicationId com.gymbro.app) — personas, socios y staff
packages/
  db-types/         Tipos TypeScript generados desde el esquema (supabase gen types), versionados
  design-tokens/    tokens.json «Pizarra» → CSS/Tailwind y Dart (app_colors.dart, app_text_styles.dart)
supabase/
  migrations/       Esquema SQL versionado: fuente única de verdad
  functions/        Edge Functions
  tests/database/   Tests pgTAP (constraints, RLS, RPCs)
  seed.sql          Datos ficticios para local
scripts/gates.sh    Compuertas (las mismas en local y en CI)
```

- **Capas:** Postgres (datos + reglas de negocio en RPCs/triggers + RLS) → clientes web y móvil que solo presentan y llaman a RPCs. Nada de reglas de negocio duplicadas en TypeScript o Dart.
- **Modelo de identidad:** `profiles` (toda persona) · `gyms` (cliente del SaaS) · `branches` (sedes con `location geography(Point,4326)`) · `gym_staff` (roles por gimnasio: owner, reception, trainer; una persona puede tener varios) · `members` (persona ↔ gimnasio, `user_id` opcional).
- **Autorización:** funciones `is_gym_staff(gym_id, roles[])` e `is_gym_member(gym_id)` usadas por las políticas RLS.
- **Auth:** Google + código OTP de 6 dígitos por email (no enlace mágico).
- **Geolocalización:** RPC `nearby_branches(lat, lng, radius_km)`; solo sedes con `is_public = true`.
- **Notificaciones:** Firebase Cloud Messaging (fase posterior).

## Sistema de diseño: «Pizarra»

Referencia completa: [Gym Bro — Pizarra](https://claude.ai/artifact/WGPdzeDbaGeGdN4xNW6rXU). Pantallas elegidas: app **F**, panel **F1**.
Fuente de verdad en código: `packages/design-tokens/tokens.json` (tarea 0.9). Hasta que exista, no se introducen colores ni fuentes nuevos.

- **Temas:** `pizarra` (oscuro) en app y panel; `blanca` (claro) solo como opción del panel en ajustes.
- **Tipografía:** Permanent Marker para títulos, notas y el botón principal de la app · Inter para datos, formularios, tablas y navegación · JetBrains Mono para códigos (transacciones, QR, invitaciones).
- **La letra a mano nunca va en cifras, tablas, formularios ni navegación.**
- **Color:** tiza amarilla `#F2D45C` es el único color de acción. El rojo solo marca problemas.
- **Lenguaje visual:** las series hechas se tachan, lo no disponible se tacha, se cuenta con palitos y los estados son sellos (PENDIENTE, CONFIRMADO, DUPLICADO, FUERA DE SERVICIO).
- **Web:** componentes de shadcn/ui tematizados con los tokens; reutilizar antes de crear.
- **Móvil:** `ThemeData` generado desde los tokens; nada de `Color(0x...)` sueltos en widgets.
- Accesibilidad: la página de login debe dar ≥ 95 en Lighthouse; contraste suficiente sobre el fondo de pizarra.
