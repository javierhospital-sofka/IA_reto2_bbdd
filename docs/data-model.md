# Modelo de Datos

## Vision general

El dominio se organiza alrededor de tiendas, productos, proveedores e inventarios. Los catalogos describen los maestros; las tablas de inventario capturan estado y movimientos; las tablas de reposicion contienen reglas, parametros, demanda historica, lead times y recomendaciones.

```mermaid
erDiagram
  catalogo_tiendas ||--o{ inventarios : tiene
  inventarios ||--o{ inventario_productos : contiene
  catalogo_productos ||--o{ inventario_productos : registra
  inventario_productos ||--o{ movimientos_inventario : mueve
  inventario_productos ||--o{ alertas_inventario : alerta
  catalogo_productos ||--o{ reglas_reposicion : configura
  catalogo_tiendas ||--o{ reglas_reposicion : configura
  catalogo_proveedores ||--o{ reglas_reposicion : abastece
  reglas_reposicion ||--o{ sugerencias_reposicion : genera
  catalogo_productos ||--o{ historial_demanda : demanda
  catalogo_tiendas ||--o{ historial_demanda : observa
  catalogo_proveedores ||--o{ lead_times : mide
```

## Catalogos

### `catalogo_tiendas`

Representa tiendas o puntos de operacion. Incluye codigo unico, nombre, ciudad, direccion, zona horaria y estado operativo.

### `catalogo_productos`

Producto maestro identificado por SKU cuando esta disponible. Soporta productos incompletos mediante `es_completo = false`, campos opcionales y `datos_incompletos`, lo que permite cargar informacion temprana sin bloquear el flujo. El seed usa SKUs locales estables tambien para productos incompletos para que pueda re-ejecutarse sin duplicarlos.

### `catalogo_proveedores`

Proveedor comercial/logistico. Se relaciona con reglas de reposicion y lead times. El correo es unico cuando existe, normalizado a minusculas.

## Inventario

### `inventarios`

Cabecera por tienda. Permite separar inventario activo, cerrado o en conteo.

### `inventario_productos`

Estado actual por inventario/producto. Mantiene cantidades disponible, reservada y en transito, junto con niveles minimo, maximo y punto de reorden.

### `movimientos_inventario`

Bitacora de cambios de stock. `cantidad_delta` admite valores positivos o negativos segun el tipo de movimiento. La tabla conserva referencia externa opcional e idempotency key para trazabilidad.

### `alertas_inventario`

Alertas de negocio sobre inventario: bajo stock, agotado, sobrestock, vencimiento, demanda alta o datos incompletos.

## Reposicion

### `reglas_reposicion`

Reglas por tienda/producto/proveedor. Define minimo, maximo, punto de reorden, cantidad sugerida, prioridad y vigencia.

### `parametros_reposicion`

Parametros flexibles por alcance (`global`, `tienda`, `categoria`, `producto`). Usa `jsonb` para conservar configuracion evolutiva sin forzar cambios de schema en fases tempranas.

### `historial_demanda`

Demanda agregada por periodo para una tienda y producto. Sirve como base para promedios, estacionalidad y recomendaciones.

### `lead_times`

Lead times observados o acordados por proveedor, tienda y producto opcional. Guarda dias minimos, promedio y maximos.

### `sugerencias_reposicion`

Resultado de una regla o motor de sugerencia. Registra cantidad sugerida, razones, prioridad, estado y fechas de decision.

## Seguridad y operacion

### `app_users`

Usuarios propios de la aplicacion. `auth_user_id` permite vincularlos en una fase posterior con Supabase Auth. `password_hash` existe solo para ambientes locales o adaptadores heredados; el seed usa un hash bcrypt placeholder documentado.

### `auth_audit_log`

Eventos de login, logout, fallos, cambios de password, refresh de token y bloqueo. Mantiene IP, user agent y metadata.

### `idempotency_keys`

Registro de comandos o integraciones que deben ser repetibles sin duplicar efectos. El par `scope` + `key` es unico.
