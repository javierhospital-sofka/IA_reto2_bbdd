# Specs ASSD — BD_Local

Slices ASSD aplicados al stack DB (Supabase / Postgres 16 + migraciones idempotentes + RLS + seeds). La autoridad cross-stack vive en [`.github/specs/`](../../.github/specs/); estos archivos son la **vista de la base de datos** sobre cada spec global.

## Archivos

- [`retail-schema.spec.md`](retail-schema.spec.md) — 14 tablas del dominio retail, FKs, índices, triggers, constraints
- [`auth-bearer-token.spec.md`](auth-bearer-token.spec.md) — `app_users` + `auth_audit_log` + RLS
- [`persistence-postgres.spec.md`](persistence-postgres.spec.md) — mapeo aggregate↔tablas + jsonb metadata
- [`local-docker-runtime.spec.md`](local-docker-runtime.spec.md) — Postgres + db-migrate en compose

## Cómo trabajarlas

1. Leer la spec global en `.github/specs/`.
2. Leer la spec local (criterios `RS-*`, `AT-*-DB`, `PP-*-DB`, `LR-*-DB`).
3. Migración nueva en `supabase/migrations/<NNNN>_<slug>.sql` siempre idempotente.
4. Sincronizar `docs/data-model.md` y, si aplica, `Backend/services/inventory-service/src/infrastructure/repositories/PostgresRetailInventoryStore.ts`.
