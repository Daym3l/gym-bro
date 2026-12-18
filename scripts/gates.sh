#!/usr/bin/env bash
# Compuertas deterministas de gym-bro. Las usan los agentes (AGENTS.md) y la CI.
# Uso: scripts/gates.sh [db] [web] [mobile] [tokens]   (sin argumentos: todas)
# Un área cuya app aún no existe se salta con aviso; cualquier comando en rojo corta con error.
set -euo pipefail
cd "$(dirname "$0")/.."

run() { echo "▶ $*"; "$@"; }
skip() { echo "⏭  $1: $2 aún no existe, se salta"; }

areas=("$@")
[ ${#areas[@]} -eq 0 ] && areas=(db web mobile tokens)

for area in "${areas[@]}"; do
  echo "=== $area"
  case "$area" in
    db)
      if ! pnpm exec supabase status >/dev/null 2>&1; then
        echo "✖ db: Supabase local no está corriendo. Ejecuta: pnpm db:start" >&2
        exit 1
      fi
      run pnpm db:test
      ;;
    web)
      if [ -f apps/web/package.json ]; then
        run pnpm --filter ./apps/web lint
        run pnpm --filter ./apps/web typecheck
        run pnpm --filter ./apps/web test
        run pnpm --filter ./apps/web build
      else
        skip web apps/web/package.json
      fi
      ;;
    mobile)
      if [ -f apps/mobile/pubspec.yaml ]; then
        (
          cd apps/mobile
          run flutter pub get
          run dart format --output=none --set-exit-if-changed .
          run flutter analyze
          run flutter test
        )
      else
        skip mobile apps/mobile/pubspec.yaml
      fi
      ;;
    tokens)
      if [ -f packages/design-tokens/package.json ]; then
        run pnpm --filter ./packages/design-tokens tokens
        run git diff --exit-code -- apps packages
      else
        skip tokens packages/design-tokens/package.json
      fi
      ;;
    *)
      echo "✖ Área desconocida: $area (usa db, web, mobile o tokens)" >&2
      exit 2
      ;;
  esac
done
echo "✔ Compuertas en verde: ${areas[*]}"
