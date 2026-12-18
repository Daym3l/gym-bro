# Mapa de riesgo

El spec-writer clasifica cada spec con este mapa y el security-reviewer marca como hallazgo cualquier ruta de riesgo alto tocada sin declararse.
Si un cambio cae en varias filas, manda la más alta.

| Riesgo | Rutas / cambios | Control |
|---|---|---|
| **Alto** | Migraciones con políticas RLS, `enable/disable row level security`, `grant`/`revoke`, funciones `security definer` o triggers sobre `auth.*` · funciones de autorización (`is_gym_staff`, `is_gym_member`) · pagos, reversos, caja y `confirm_payment()` · `supabase/config.toml` (auth, SMTP) · `supabase/functions/` · `apps/web/middleware.ts`/`proxy.ts`, `apps/web/app/auth/`, `apps/web/**/supabase/*admin*`, route handlers de webhooks · almacenamiento de sesión en móvil · `apps/mobile/android/` (`AndroidManifest.xml`, `build.gradle*`, firma, flavors) · `.github/`, `.claude/`, `scripts/gates.sh`, `CODEOWNERS` | Implementer opus · revisión humana línea por línea |
| **Medio** | Migraciones que crean o cambian tablas, índices, constraints o RPCs sin tocar permisos · `supabase/seed.sql` · `packages/db-types/` · generador de `packages/design-tokens/` · server actions y route handlers sin privilegios · servicios y repositorios del móvil · formularios | Implementer opus · revisores + ok humano |
| **Bajo** | Componentes de UI y pantallas sin lógica · estilos y tokens (valores) · textos y copy · documentación · tests nuevos que no cambian código | Implementer sonnet · revisores + ok humano |

Notas:
- "Lógica de negocio en la base de datos" hace que muchas specs toquen `supabase/migrations/`. Lo que sube el riesgo a alto no es la carpeta sino el contenido: permisos, RLS, `security definer`, auth y dinero.
- Una tabla nueva sin RLS activada en la misma migración es siempre un hallazgo bloqueante.
- Riesgo alto en este proyecto, por encima de todo: que un gimnasio vea datos de otro, que se pueda editar o borrar un pago, o que alguien se apropie de la ficha de un socio.
