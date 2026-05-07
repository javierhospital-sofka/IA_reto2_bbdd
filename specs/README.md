# Especificacion Inicial

## Objetivo

Crear una base local reproducible para soportar inventario retail, reposicion sugerida y datos maestros. La estructura sigue una separacion documental inspirada en clean architecture: el dominio se describe en `docs/`, las reglas funcionales en `specs/` y los detalles persistentes en `supabase/`.

## Entidades requeridas

- `app_users`: usuarios propios de la aplicacion.
- `auth_audit_log`: eventos de autenticacion y seguridad.
- `catalogo_tiendas`: tiendas, centros o puntos de operacion.
- `catalogo_productos`: productos maestros, con soporte para registros incompletos.
- `catalogo_proveedores`: proveedores comerciales y logisticos.
- `inventarios`: cabecera de inventario por tienda.
- `inventario_productos`: stock actual por producto e inventario.
- `movimientos_inventario`: entradas, salidas, ajustes, transferencias y reservas.
- `alertas_inventario`: alertas derivadas del estado de inventario.
- `sugerencias_reposicion`: recomendaciones calculadas o manuales.
- `reglas_reposicion`: reglas por tienda/producto/proveedor.
- `parametros_reposicion`: parametros globales, por tienda o por categoria.
- `historial_demanda`: demanda observada por periodo.
- `lead_times`: tiempos de entrega observados o acordados.
- `idempotency_keys`: control de operaciones repetibles.

## Reglas de consistencia

- Los correos de usuarios y proveedores se normalizan con indices unicos en minuscula.
- Los SKU se normalizan con indice unico en minuscula cuando existen.
- Los conteos y cantidades no pueden ser negativos salvo movimientos de ajuste que usan `cantidad_delta`.
- Los estados y tipos se restringen con `CHECK` para evitar enums prematuros.
- Las relaciones criticas usan claves foraneas y borrado restringido o cascada segun propiedad del dato.
- Cada tabla operativa tiene `created_at` y `updated_at`; la migracion instala un trigger comun para actualizar `updated_at`.

## Datos seed esperados

- Usuario demo administrador: `admin.retail@sofka.local`.
- Dos tiendas activas y una tienda en preparacion.
- Productos completos e incompletos para probar validaciones de completitud.
- Proveedores activos con contratos de lead time.
- Inventarios iniciales, movimientos, alertas, sugerencias, reglas, parametros e historial de demanda.

## Notas para fases siguientes

- Definir politicas RLS por rol real de aplicacion.
- Decidir si `app_users` se sincronizara con `auth.users` mediante `auth_user_id`.
- Agregar vistas o funciones solo cuando existan casos de consulta estabilizados.
- Separar schemas privados si se incorporan funciones `security definer`.
