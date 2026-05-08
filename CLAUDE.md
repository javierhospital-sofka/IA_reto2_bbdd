# CLAUDE.md — BD_Local

Instrucciones para **Claude Code** dentro de este repo. Para la convención Codex / Copilot ver [`AGENTS.md`](AGENTS.md).

## Contexto

Capa Postgres / Supabase opcional. El catálogo canónico vive in-memory en `Backend/services/core-retail-service` (504 productos / 24 tiendas / 12 proveedores generados deterministamente). Esta capa SQL es para:

- Activar persistencia real cuando se setea `DATABASE_URL` en backend.
- Demos de larga duración sin perder estado al reiniciar.
- Auditoría/inspección con Adminer (`http://localhost:8080`).

## Subagentes locales

`.claude/agents/` contiene un agente restringido a operaciones de BD:

- `@db-engineer` — migraciones SQL, seeds, RLS, modelado relacional

## Reglas duras

1. **Migraciones idempotentes** (`IF NOT EXISTS`, `ON CONFLICT DO NOTHING`).
2. **RLS habilitada** en todas las tablas de `public`.
3. **Service role solo desde backend**, nunca expuesto al frontend.
4. **Nombres de tabla en `snake_case`**.
5. **Constraints simples en BD, lógica compleja en backend**.

## Estructura

```
BD_Local/
├── docs/data-model.md
├── specs/
└── supabase/
    ├── migrations/0001_initial_schema.sql
    └── seed.sql
```

## Comandos

```bash
# Supabase CLI
supabase start
supabase db reset

# Postgres directo
psql "$DATABASE_URL" -f supabase/migrations/0001_initial_schema.sql
psql "$DATABASE_URL" -f supabase/seed.sql

# Desde el stack docker-compose
cd ../Backend
docker compose up -d postgres db-migrate
```

## Cuándo intervenir

- Spec ASSD requiere nueva tabla / columna.
- Cambio en seed (más datos demo, fix de inconsistencia).
- Migración correctiva (rename, índice, constraint, RLS).

## Cuándo NO intervenir

- Si el cambio puede resolverse en el catálogo in-memory del backend, preferir esa ruta (más simple, brief permite mocks).

## Definition of Done

- ✅ Migración nueva en `supabase/migrations/<timestamp>_<slug>.sql`.
- ✅ Idempotente (verificar correr dos veces).
- ✅ `seed.sql` actualizado si aplica.
- ✅ `docs/data-model.md` actualizado si cambian relaciones.
- ✅ Backend repository tipos actualizados si la columna se expone.

## Lecturas obligatorias

- [`README.md`](README.md)
- [`AGENTS.md`](AGENTS.md)
- [`docs/data-model.md`](docs/data-model.md)
- [`specs/README.md`](specs/README.md) — índice de specs slice BD
- [`specs/retail-schema.spec.md`](specs/retail-schema.spec.md) — slice BD del schema retail
- [`specs/auth-bearer-token.spec.md`](specs/auth-bearer-token.spec.md) — slice BD de auth (`app_users`, `auth_audit_log`)
- [`specs/persistence-postgres.spec.md`](specs/persistence-postgres.spec.md) — slice BD del mapeo aggregate↔SQL
- [`specs/local-docker-runtime.spec.md`](specs/local-docker-runtime.spec.md) — slice BD del runtime compose
- `../.github/specs/` — specs globales / cross-stack (autoridad)
