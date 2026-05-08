# ASSD Spec (BD slice): Local Docker Runtime

> Spec global de referencia: [`../../.github/specs/local-docker-runtime.spec.md`](../../.github/specs/local-docker-runtime.spec.md)

## Contexto

Slice BD del runtime local: imagen Postgres 16, job `db-migrate` que aplica `0001_initial_schema.sql` + `seed.sql`, Adminer para inspección y los healthchecks que el backend espera.

## Alcance

Incluye:
- Servicio `postgres` en `Backend/docker-compose.yml`.
- Volumen persistente para datos.
- Job `db-migrate` (one-shot) que monta `BD_Local/supabase/` y aplica migraciones + seed.
- Servicio `adminer` en puerto 8080.
- Healthcheck `pg_isready` que el backend espera con `condition: service_healthy`.

No incluye:
- Cluster con replicación.
- Backups automáticos.
- pgBouncer.

## Variables de entorno

| Var | Servicio | Default | Notas |
|---|---|---|---|
| `POSTGRES_USER` | postgres | `postgres` | |
| `POSTGRES_PASSWORD` | postgres | `postgres` | dev only |
| `POSTGRES_DB` | postgres | `retail_local` | |
| `DATABASE_URL` | inventory-service | `postgres://postgres:postgres@postgres:5432/retail_local` | activa Postgres canónico |

## Criterios de aceptación (BD slice)

| ID | Dado | Cuando | Entonces |
|---|---|---|---|
| LR-1-DB | Compose limpio | `docker compose up -d postgres` | Healthcheck `pg_isready` pasa en < 30s |
| LR-2-DB | Postgres healthy | `docker compose up -d db-migrate` | Job termina con exit 0 |
| LR-3-DB | Migraciones aplicadas | `psql -c "\\dt public.*"` | 14 tablas presentes |
| LR-4-DB | Seed aplicado | SELECT en `app_users` | Admin demo presente |
| LR-5-DB | Compose down + up | repetir migraciones | Idempotente, no falla |
| LR-6-DB | Adminer abierto | abrir `http://localhost:8080` | Login con creds de Postgres funciona |

## Trazabilidad (BD)

| Criterio | Implementación | Test |
|---|---|---|
| LR-1-DB | `docker-compose.yml` `postgres.healthcheck` | smoke manual |
| LR-2-DB | `db-migrate` job con `psql -f` | smoke manual + log inspection |
| LR-3-DB, LR-4-DB | `0001_initial_schema.sql` + `seed.sql` | smoke `psql` |
| LR-5-DB | Idempotencia `if not exists` + `on conflict do nothing` | smoke down/up |
| LR-6-DB | `adminer` service con `ADMINER_DEFAULT_SERVER=postgres` | smoke manual |

## Pruebas

- Smoke local: `docker compose up -d postgres db-migrate` + verificación con Adminer.
- `psql "$DATABASE_URL" -f supabase/migrations/0001_initial_schema.sql` ejecutado dos veces no falla.

## Riesgos y supuestos

- El volumen de Postgres persiste entre `compose down`. Para reset limpio: `docker compose down -v`.
- `db-migrate` corre `psql -f` en orden alfabético; nombres de migraciones deben empezar con timestamp/número.
- Adminer expone Postgres a localhost; no exponer en redes públicas.
- En CI: levantar `postgres + db-migrate`, exportar `DATABASE_URL`, correr `npm test` para activar la suite integration.
