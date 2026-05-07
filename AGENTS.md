# AGENTS.md — BD_Local

Convención **Codex CLI / GitHub Copilot Agents / Cursor / Claude Code**: instrucciones para agentes que operan en este repo.

## Stack

- Supabase / Postgres 16 (alpine en Docker)
- Migraciones SQL idempotentes
- Adminer disponible en `http://localhost:8080` cuando el stack está levantado
- Conexión host: `postgres://postgres:postgres@localhost:5432/retail_local`

## Estructura

```
BD_Local/
├── README.md
├── docs/
│   └── data-model.md           ← modelo y relaciones
├── specs/
│   └── README.md
└── supabase/
    ├── migrations/
    │   └── 0001_initial_schema.sql
    └── seed.sql
```

## Reglas duras

- **Migraciones idempotentes**: deben poder ejecutarse N veces sin efectos colaterales (`IF NOT EXISTS`, `ON CONFLICT`).
- **RLS habilitada** en todas las tablas de `public` (defense-in-depth). Sin políticas explícitas hasta definir el contrato de roles.
- **Service role solo desde backend**, nunca desde frontend.
- **Catálogos como tablas de referencia**: `catalog_products`, `catalog_stores`, `catalog_suppliers`, `replenishment_rules`.
- **Tablas operativas**: `inventories`, `inventory_movements`, `inventory_product_policies`.

## Cuándo intervenir

- Nueva tabla / columna requerida por una spec ASSD.
- Cambio en seed para enriquecer datos demo.
- Migración correctiva (rename, índice, constraint).

## Cuándo NO intervenir

- El reto permite mocks; el catálogo canónico vive in-memory en `Backend/services/core-retail-service`. La capa Postgres es opcional.
- Si la solicitud puede resolverse con catálogo in-memory, preferir esa ruta.

## Comandos

### Con Supabase CLI

```bash
cd BD_Local
supabase start
supabase db reset          # aplica migraciones + seed.sql
```

### Con Postgres directo

```bash
psql "$DATABASE_URL" -f supabase/migrations/0001_initial_schema.sql
psql "$DATABASE_URL" -f supabase/seed.sql
```

### Desde el stack docker-compose del Backend

```bash
cd ../Backend
docker compose up -d postgres db-migrate
# El servicio db-migrate aplica BD_Local/supabase/migrations + Backend/db/migrations idempotentemente
```

## Definition of Done para un cambio de BD

1. Migración nueva en `supabase/migrations/<timestamp>_<slug>.sql`.
2. Idempotente verificado (correr dos veces no falla).
3. `seed.sql` actualizado si aplica.
4. `docs/data-model.md` actualizado si cambian relaciones.
5. Backend repository tipos actualizados.
6. Si se expone vía Supabase REST: definir RLS explícita.

## Agentes especializados aplicables

- [`backend-developer`](../.github/agents/backend-developer.agent.md) — para sincronizar repos Postgres del backend.
- [`spec-generator`](../.github/agents/spec-generator.agent.md) — antes de la migración.
- [`orchestrator`](../.github/agents/orchestrator.agent.md) — para validar que el cambio no rompe el flujo cross-stack.

## Lecturas obligatorias

- `BD_Local/README.md`
- `BD_Local/docs/data-model.md`
- `../.github/specs/retail-inventory.spec.md` (sección de modelo)
