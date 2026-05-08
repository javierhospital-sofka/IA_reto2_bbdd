# ASSD Spec (BD slice): Retail Schema

> Spec global de referencia: [`../../.github/specs/retail-inventory.spec.md`](../../.github/specs/retail-inventory.spec.md)

## Contexto

Slice de base de datos del agregado `RetailInventoryAggregate` y sus colecciones. Define las 14 tablas, índices, constraints, triggers y RLS necesarios para soportar el dominio retail desde Postgres.

## Alcance

Incluye:
- DDL idempotente en `supabase/migrations/0001_initial_schema.sql`.
- Triggers `set_updated_at` en todas las tablas operativas.
- RLS habilitada en todas las tablas de `public`.
- Constraints `CHECK` para enums (`estado`, `tipo_movimiento`, `severidad`, etc.).
- Índices selectivos: únicos parciales, ordenados por columnas de filtrado típico.
- `idempotency_keys` para deduplicación cross-request.

No incluye:
- Vistas o funciones `security definer` (se evaluarán cuando haya consultas estabilizadas).
- Particionamiento (volumen actual no lo requiere).
- Réplicas o backups (responsabilidad de la operación).

## Tablas y propósito

| Tabla | Propósito | Sección del brief |
|---|---|---|
| `app_users` | Usuarios propios de la app | Auth |
| `auth_audit_log` | Eventos de auth y seguridad | Auth |
| `catalogo_tiendas` | Tiendas / puntos operación | Catálogos |
| `catalogo_productos` | Productos maestros (con soporte incompletos) | Catálogos |
| `catalogo_proveedores` | Proveedores | Catálogos |
| `inventarios` | Cabecera por tienda (aggregate root) | Dominio |
| `inventario_productos` | Stock actual por producto-inventario | Dominio |
| `movimientos_inventario` | Entradas/salidas/ajustes/transferencias/reservas | Dominio |
| `alertas_inventario` | Bajo stock / agotado / sobrestock / etc. | Dominio |
| `sugerencias_reposicion` | Recomendaciones calculadas o manuales | Dominio |
| `reglas_reposicion` | Reglas por tienda/producto/proveedor | Reglas |
| `parametros_reposicion` | Parámetros globales/categoría/producto | Reglas |
| `historial_demanda` | Demanda observada por periodo | Reglas |
| `lead_times` | Tiempos de entrega | Reglas |
| `idempotency_keys` | Control de operaciones repetibles | Operación |

## Reglas duras (vista BD)

1. **Migración idempotente** (`create table if not exists`, `create index if not exists`).
2. **RLS habilitada** en toda tabla de `public`. Service role bypassa.
3. **Constraints simples en BD, lógica compleja en backend**: CHECKs y FKs sí; triggers complejos no.
4. **Snake_case en español** del brief (`inventarios`, `movimientos_inventario`).
5. **Trigger común** `set_updated_at` instalado por la migración inicial.
6. **No DROP** de columnas con datos: deprecar primero, migrar, luego borrar.

## Reglas de consistencia

- Emails de usuarios y proveedores: índice único `lower(email)`.
- SKU de productos: índice único parcial `lower(sku) where sku is not null`.
- `inventarios` activos por tienda: índice único parcial `where estado='activo'` (un solo activo por tienda).
- Cantidades no-negativas excepto `cantidad_delta` (CHECK `<> 0`).
- Estados y tipos restringidos con `CHECK` (no enums Postgres prematuros).
- FKs con `on delete restrict` para datos críticos, `cascade` para hijos del aggregate.

## Criterios de aceptación (BD slice)

| ID | Dado | Cuando | Entonces |
|---|---|---|---|
| RS-1 | Postgres limpio | aplicar `0001_initial_schema.sql` 1x | Las 14 tablas existen + RLS habilitada |
| RS-2 | Migración aplicada | aplicar la misma migración 2x | No falla (idempotente) |
| RS-3 | Insertar producto sin nombre | INSERT | Falla por `catalogo_productos_nombre_not_blank` |
| RS-4 | Insertar inventario `estado='activo'` para una tienda 2 veces | INSERT | 2do falla por índice único parcial |
| RS-5 | UPDATE en `inventarios` | reload row | `updated_at` cambia (trigger) |
| RS-6 | Insertar movimiento con `cantidad_delta=0` | INSERT | Falla CHECK `delta_not_zero` |
| RS-7 | Insertar alerta abierta para mismo producto+tipo 2 veces | INSERT | 2do falla por índice único parcial `where estado in ('abierta', 'en_revision')` |
| RS-8 | Insertar `historial_demanda` con período inverso | INSERT | Falla CHECK `periodo_check` |
| RS-9 | Insertar `lead_times` con `dias_minimos > dias_promedio` | INSERT | Falla CHECK `dias_check` |

## Trazabilidad (BD)

| Criterio | Implementación | Test |
|---|---|---|
| RS-1, RS-2 | `0001_initial_schema.sql` con `if not exists` | smoke `psql -f migration.sql` x2 |
| RS-3..RS-9 | Constraints `CHECK` en cada CREATE TABLE | smoke INSERT esperando rechazo |
| RS-5 | Trigger `set_updated_at` + 13 `create trigger` | smoke UPDATE + SELECT |

## Pruebas

- Smoke local: `supabase db reset` o `psql -f supabase/migrations/0001_initial_schema.sql`.
- Backend integration tests con `DATABASE_URL` ejercitan el schema indirectamente (creación, mutación, hidratación).

## Riesgos y supuestos

- RLS solo está **habilitada**; las **policies** explícitas se definirán cuando haya roles diferenciados (próxima fase).
- Sin particionamiento; viable hasta ~10M rows en `movimientos_inventario`.
- `auth_user_id` en `app_users` referencia futura a `auth.users` de Supabase; opcional.
