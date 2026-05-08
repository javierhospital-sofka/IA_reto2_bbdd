# ASSD Spec (BD slice): Persistencia Postgres

> Spec global de referencia: [`../../.github/specs/persistence-postgres.spec.md`](../../.github/specs/persistence-postgres.spec.md)

## Contexto

Slice BD del adaptador `PostgresRetailInventoryStore`. Define el **mapeo aggregate↔SQL**, las decisiones sobre `metadata jsonb` y los soportes que el schema debe ofrecer (idempotency_keys, índice de versionado optimista).

## Alcance

Incluye:
- Mapeo de cada campo del aggregate a columnas/tablas existentes en `0001_initial_schema.sql`.
- Convención `metadata jsonb` para guardar `aggregate_version`, `store_external_id`, `estado_inventario`, etc.
- Uso de `idempotency_keys` con `scope='inventory:create:store'` y `scope='inventory:create:custom'`.
- Patrón de optimistic locking via `UPDATE ... WHERE metadata->>'aggregate_version'=$expected RETURNING id`.

No incluye:
- Implementación TypeScript (cubierta por la spec backend slice).
- DDL adicional (todas las tablas requeridas ya existen en `0001_initial_schema.sql`).

## Mapeo aggregate↔SQL

| Campo aggregate | Tabla / Columna | Notas |
|---|---|---|
| `inventoryId` | `inventarios.id` (uuid) | Generado por backend o por DB default |
| `storeId` | `inventarios.metadata->>'store_external_id'` | string opaco del brief |
| `estadoInventario` | `inventarios.metadata->>'estado_inventario'` | "active" \| "optimized" |
| `version` (aggregate) | `inventarios.metadata->>'aggregate_version'` | int incrementado en cada mutación |
| `fechaUltimaActualizacion` | `inventarios.updated_at` | trigger `set_updated_at` |
| `productsBase[]` | `inventario_productos` (1:N FK `inventario_id`) | Detalles ricos del producto en `metadata` |
| `productsBase[].productId` | `inventario_productos.metadata->>'producto_external_id'` | string opaco |
| `productsBase[].nombre/categoria/providerId/leadTime` | `inventario_productos.metadata` | jsonb |
| `productsBase[].stockMinimo/stockMaximo` | columnas dedicadas | enforce con CHECK |
| `productsBase[].stockInicial` | `inventario_productos.metadata->>'stock_inicial'` | nullable (incompletos) |
| `movements[]` | `movimientos_inventario` (1:N via `inventario_productos`) | Ordenado ASC por `occurred_at` |
| `movements[].cantidad` | `movimientos_inventario.cantidad_delta` | con signo según tipo |
| `movements[].tipoMovimiento` | `movimientos_inventario.tipo_movimiento` | enum CHECK |
| `movements[].estado, version` | `movimientos_inventario.metadata` | jsonb |
| `alerts[]` | `alertas_inventario` | unique parcial por `(inventario_producto_id, tipo_alerta) where estado in ('abierta','en_revision')` |
| `suggestions[]` | `sugerencias_reposicion` | replace-all por inventario al recalcular |
| Idempotencia store | `idempotency_keys.scope='inventory:create:store'` | response_body jsonb con `inventoryId` |
| Idempotencia key | `idempotency_keys.scope='inventory:create:custom'` | mismo formato |

## Reglas (vista BD)

1. **`metadata jsonb`** es el bolsillo libre para campos del agregado que no requieren índices o constraints duros. Mantener mismo shape entre filas para facilitar queries.
2. **`aggregate_version`** vive en jsonb por simplicidad. Si en el futuro se necesita índice, migrar a columna dedicada (migración `0002`).
3. **Lookups por external id**: `catalogo_tiendas.codigo === storeId`, `catalogo_productos.sku === productId`. Si no existen, el adapter los crea on-the-fly con datos mínimos.
4. **TRUNCATE CASCADE** se usa en `clear()` solo para tests; en producción debería ser una RPC con confirmación.

## Criterios de aceptación (BD slice)

| ID | Dado | Cuando | Entonces |
|---|---|---|---|
| PP-1-DB | Aggregate v=1 persistido | `UPDATE ... WHERE metadata->>'aggregate_version'='1' RETURNING id` | 1 row updated, versión bumpea a 2 |
| PP-2-DB | Aggregate v=2, llega UPDATE con expected=1 | misma query | 0 rows updated → backend lanza CONFLICT |
| PP-3-DB | Insert idempotency_keys (mismo scope+key) 2x | INSERT | 2do falla por unique `(scope, key)` |
| PP-4-DB | Update inventario | trigger `set_updated_at` | `updated_at = now()` |
| PP-5-DB | Insert movement con `cantidad_delta=0` | INSERT | Falla CHECK (mapper ya garantiza ≠ 0 para `ajuste`) |
| PP-6-DB | Hidratar aggregate | SELECT join a child tables | movimientos ASC por `occurred_at` |
| PP-7-DB | TRUNCATE CASCADE de `inventarios` | clear() | Hijos eliminados (FK cascade) |

## Trazabilidad (BD)

| Criterio | Implementación | Test |
|---|---|---|
| PP-1-DB, PP-2-DB | jsonb `aggregate_version` + UPDATE conditional | Backend `postgresRetailInventoryStore.integration.test.ts` |
| PP-3-DB | unique `idempotency_keys_scope_key_unique_idx` | smoke INSERT |
| PP-4-DB | trigger `inventarios_set_updated_at` | smoke UPDATE |
| PP-5-DB | CHECK `movimientos_inventario_delta_not_zero` | smoke INSERT |
| PP-6-DB | índice `(inventario_producto_id, occurred_at desc)` | backend integration |
| PP-7-DB | FK `on delete cascade` en `inventario_productos.inventario_id` | backend `clear()` test |

## Pruebas

- Backend integration suite (`postgresRetailInventoryStore.integration.test.ts`) ejercita todo el flujo cuando `DATABASE_URL` está definido.
- Smoke psql para los CHECKs/uniques (manual o pipeline futuro).

## Riesgos y supuestos

- `metadata jsonb` permite drift de shape entre filas. Mitigación: tests integration cubren todos los paths.
- Si el volumen exige índice sobre `aggregate_version`, crear `0002_aggregate_version_column.sql` que añade columna real y backfill desde jsonb.
- El adaptador crea on-the-fly tiendas/productos faltantes en `catalogo_*` para no romper el flujo demo. En producción se prefiere fallar.
