# BD Local - Sofka AI Retail

Fase inicial de base de datos local para Supabase. Este repositorio contiene una estructura reproducible y documentada para levantar el modelo transaccional de inventarios, reposicion y catalogos de tiendas retail.

## Estructura

```text
.
├── docs/
│   └── data-model.md
├── specs/
│   └── README.md
└── supabase/
    ├── migrations/
    │   └── 0001_initial_schema.sql
    └── seed.sql
```

## Como aplicar localmente

Desde esta carpeta:

```bash
supabase start
supabase db reset
```

`supabase db reset` aplica las migraciones en `supabase/migrations` y luego ejecuta `supabase/seed.sql`.

Si se usa Postgres directo:

```bash
psql "$DATABASE_URL" -f supabase/migrations/0001_initial_schema.sql
psql "$DATABASE_URL" -f supabase/seed.sql
```

## Alcance inicial

- Catalogos base: tiendas, productos y proveedores.
- Usuarios de aplicacion y auditoria de autenticacion.
- Inventarios por tienda, productos en inventario y movimientos.
- Alertas de inventario y sugerencias de reposicion.
- Reglas y parametros de reposicion.
- Historial de demanda y lead times por tienda/proveedor/producto.
- Claves de idempotencia para integraciones o comandos repetibles.

## Seguridad local

Todas las tablas viven en `public` y tienen RLS habilitado como defensa base para Supabase. Esta fase no define politicas de acceso porque aun no existe el contrato de roles de API; antes de exponer tablas a `anon` o `authenticated`, se deben agregar politicas especificas por caso de uso.

El seed crea el usuario demo `admin.retail@sofka.local` con un `password_hash` bcrypt placeholder documentado. No es una credencial real ni debe usarse en produccion.

## Documentacion

- [Especificacion inicial](specs/README.md)
- [Modelo de datos](docs/data-model.md)
- [ASSD spec retail-inventory](../.github/specs/retail-inventory.spec.md) — modelo del agregado, reglas de negocio y trazabilidad

## Relación con los servicios

El runtime canónico de la solución usa el **store in-memory** del `inventory-service` (permitido por el brief). Esta capa Postgres queda disponible para:

- Persistir el aggregate cuando se setea `DATABASE_URL` en el backend.
- Catálogos del `core-retail-service` (productos, tiendas, proveedores, reglas).
- Demos de larga duración donde no se quiere perder el estado al reiniciar.

Para activar Postgres en lugar del store in-memory, exporta `DATABASE_URL` antes de levantar `inventory-service` — el container resolverá `PostgresInventoryRepository` automáticamente (rama legada).

## Supuestos

- RLS habilitada por defecto, sin políticas explícitas (solo se accede vía service role del backend).
- El password del usuario demo es un placeholder bcrypt; no usar en producción.
- Migraciones idempotentes: `supabase db reset` debe poder correrse N veces sin efectos colaterales.
