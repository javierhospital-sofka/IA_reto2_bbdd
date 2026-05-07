-- Initial local schema for Sofka AI Retail.
-- This migration is intentionally explicit and reproducible for Supabase local.

create extension if not exists pgcrypto;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create table public.app_users (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid unique,
  email text not null,
  full_name text not null,
  role text not null default 'operator',
  password_hash text,
  is_active boolean not null default true,
  last_login_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint app_users_email_not_blank check (length(trim(email)) > 3),
  constraint app_users_email_format check (position('@' in email) > 1),
  constraint app_users_full_name_not_blank check (length(trim(full_name)) > 0),
  constraint app_users_role_check check (role in ('admin', 'planner', 'operator', 'auditor'))
);

create unique index app_users_email_unique_idx on public.app_users (lower(email));

create table public.auth_audit_log (
  id uuid primary key default gen_random_uuid(),
  app_user_id uuid references public.app_users(id) on delete set null,
  event_type text not null,
  event_status text not null,
  ip_address inet,
  user_agent text,
  metadata jsonb not null default '{}'::jsonb,
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  constraint auth_audit_log_event_type_check check (
    event_type in ('login', 'logout', 'login_failed', 'password_changed', 'token_refreshed', 'account_locked')
  ),
  constraint auth_audit_log_event_status_check check (event_status in ('success', 'failure', 'blocked'))
);

create index auth_audit_log_user_occurred_idx on public.auth_audit_log (app_user_id, occurred_at desc);
create index auth_audit_log_event_type_idx on public.auth_audit_log (event_type, occurred_at desc);

create table public.catalogo_tiendas (
  id uuid primary key default gen_random_uuid(),
  codigo text not null,
  nombre text not null,
  ciudad text not null,
  direccion text,
  zona_horaria text not null default 'America/Bogota',
  estado text not null default 'activa',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint catalogo_tiendas_codigo_not_blank check (length(trim(codigo)) > 0),
  constraint catalogo_tiendas_nombre_not_blank check (length(trim(nombre)) > 0),
  constraint catalogo_tiendas_estado_check check (estado in ('activa', 'inactiva', 'preparacion'))
);

create unique index catalogo_tiendas_codigo_unique_idx on public.catalogo_tiendas (lower(codigo));
create index catalogo_tiendas_estado_idx on public.catalogo_tiendas (estado);

create table public.catalogo_productos (
  id uuid primary key default gen_random_uuid(),
  sku text,
  nombre text not null,
  descripcion text,
  categoria text,
  marca text,
  unidad_medida text not null default 'unidad',
  codigo_barras text,
  costo_unitario numeric(12, 2),
  precio_venta numeric(12, 2),
  es_completo boolean not null default false,
  estado text not null default 'activo',
  datos_incompletos jsonb not null default '{}'::jsonb,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint catalogo_productos_nombre_not_blank check (length(trim(nombre)) > 0),
  constraint catalogo_productos_unidad_not_blank check (length(trim(unidad_medida)) > 0),
  constraint catalogo_productos_costo_nonnegative check (costo_unitario is null or costo_unitario >= 0),
  constraint catalogo_productos_precio_nonnegative check (precio_venta is null or precio_venta >= 0),
  constraint catalogo_productos_estado_check check (estado in ('activo', 'inactivo', 'pendiente_datos'))
);

create unique index catalogo_productos_sku_unique_idx
  on public.catalogo_productos (lower(sku))
  where sku is not null;
create unique index catalogo_productos_codigo_barras_unique_idx
  on public.catalogo_productos (codigo_barras)
  where codigo_barras is not null;
create index catalogo_productos_categoria_idx on public.catalogo_productos (categoria);
create index catalogo_productos_estado_idx on public.catalogo_productos (estado);
create index catalogo_productos_es_completo_idx on public.catalogo_productos (es_completo);

create table public.catalogo_proveedores (
  id uuid primary key default gen_random_uuid(),
  codigo text not null,
  nombre text not null,
  contacto_nombre text,
  contacto_email text,
  telefono text,
  pais text not null default 'Colombia',
  estado text not null default 'activo',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint catalogo_proveedores_codigo_not_blank check (length(trim(codigo)) > 0),
  constraint catalogo_proveedores_nombre_not_blank check (length(trim(nombre)) > 0),
  constraint catalogo_proveedores_estado_check check (estado in ('activo', 'inactivo', 'suspendido'))
);

create unique index catalogo_proveedores_codigo_unique_idx on public.catalogo_proveedores (lower(codigo));
create unique index catalogo_proveedores_email_unique_idx
  on public.catalogo_proveedores (lower(contacto_email))
  where contacto_email is not null;
create index catalogo_proveedores_estado_idx on public.catalogo_proveedores (estado);

create table public.inventarios (
  id uuid primary key default gen_random_uuid(),
  tienda_id uuid not null references public.catalogo_tiendas(id) on delete restrict,
  nombre text not null,
  estado text not null default 'activo',
  fecha_apertura date not null default current_date,
  fecha_cierre date,
  created_by uuid references public.app_users(id) on delete set null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint inventarios_nombre_not_blank check (length(trim(nombre)) > 0),
  constraint inventarios_estado_check check (estado in ('activo', 'cerrado', 'conteo')),
  constraint inventarios_fecha_cierre_check check (fecha_cierre is null or fecha_cierre >= fecha_apertura)
);

create unique index inventarios_tienda_activo_unique_idx
  on public.inventarios (tienda_id)
  where estado = 'activo';
create index inventarios_tienda_estado_idx on public.inventarios (tienda_id, estado);

create table public.inventario_productos (
  id uuid primary key default gen_random_uuid(),
  inventario_id uuid not null references public.inventarios(id) on delete cascade,
  producto_id uuid not null references public.catalogo_productos(id) on delete restrict,
  stock_actual numeric(14, 3) not null default 0,
  stock_reservado numeric(14, 3) not null default 0,
  stock_en_transito numeric(14, 3) not null default 0,
  stock_minimo numeric(14, 3) not null default 0,
  stock_maximo numeric(14, 3),
  punto_reorden numeric(14, 3),
  ubicacion text,
  ultimo_movimiento_at timestamptz,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint inventario_productos_stock_actual_nonnegative check (stock_actual >= 0),
  constraint inventario_productos_stock_reservado_nonnegative check (stock_reservado >= 0),
  constraint inventario_productos_stock_transito_nonnegative check (stock_en_transito >= 0),
  constraint inventario_productos_stock_minimo_nonnegative check (stock_minimo >= 0),
  constraint inventario_productos_stock_maximo_check check (stock_maximo is null or stock_maximo >= stock_minimo),
  constraint inventario_productos_punto_reorden_check check (punto_reorden is null or punto_reorden >= 0)
);

create unique index inventario_productos_inventario_producto_unique_idx
  on public.inventario_productos (inventario_id, producto_id);
create index inventario_productos_producto_idx on public.inventario_productos (producto_id);
create index inventario_productos_bajo_stock_idx
  on public.inventario_productos (inventario_id, producto_id)
  where punto_reorden is not null and stock_actual <= punto_reorden;

create table public.idempotency_keys (
  id uuid primary key default gen_random_uuid(),
  scope text not null,
  key text not null,
  request_hash text,
  status text not null default 'processing',
  response_code integer,
  response_body jsonb,
  locked_until timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint idempotency_keys_scope_not_blank check (length(trim(scope)) > 0),
  constraint idempotency_keys_key_not_blank check (length(trim(key)) > 0),
  constraint idempotency_keys_status_check check (status in ('processing', 'completed', 'failed', 'expired'))
);

create unique index idempotency_keys_scope_key_unique_idx on public.idempotency_keys (scope, key);
create index idempotency_keys_status_idx on public.idempotency_keys (status, locked_until);
create index idempotency_keys_expires_at_idx on public.idempotency_keys (expires_at);

create table public.movimientos_inventario (
  id uuid primary key default gen_random_uuid(),
  inventario_producto_id uuid not null references public.inventario_productos(id) on delete restrict,
  tipo_movimiento text not null,
  cantidad_delta numeric(14, 3) not null,
  cantidad_resultante numeric(14, 3) not null,
  referencia_externa text,
  idempotency_key_id uuid references public.idempotency_keys(id) on delete set null,
  motivo text,
  moved_by uuid references public.app_users(id) on delete set null,
  occurred_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint movimientos_inventario_tipo_check check (
    tipo_movimiento in ('entrada', 'salida', 'ajuste', 'transferencia', 'reserva', 'liberacion_reserva')
  ),
  constraint movimientos_inventario_delta_not_zero check (cantidad_delta <> 0),
  constraint movimientos_inventario_resultante_nonnegative check (cantidad_resultante >= 0)
);

create index movimientos_inventario_producto_occurred_idx
  on public.movimientos_inventario (inventario_producto_id, occurred_at desc);
create index movimientos_inventario_tipo_idx on public.movimientos_inventario (tipo_movimiento, occurred_at desc);
create unique index movimientos_inventario_referencia_unique_idx
  on public.movimientos_inventario (referencia_externa)
  where referencia_externa is not null;

create table public.alertas_inventario (
  id uuid primary key default gen_random_uuid(),
  inventario_producto_id uuid not null references public.inventario_productos(id) on delete cascade,
  tipo_alerta text not null,
  severidad text not null default 'media',
  estado text not null default 'abierta',
  mensaje text not null,
  detected_at timestamptz not null default now(),
  resolved_at timestamptz,
  resolved_by uuid references public.app_users(id) on delete set null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint alertas_inventario_tipo_check check (
    tipo_alerta in ('bajo_stock', 'agotado', 'sobrestock', 'vencimiento', 'demanda_alta', 'datos_incompletos')
  ),
  constraint alertas_inventario_severidad_check check (severidad in ('baja', 'media', 'alta', 'critica')),
  constraint alertas_inventario_estado_check check (estado in ('abierta', 'en_revision', 'resuelta', 'descartada')),
  constraint alertas_inventario_mensaje_not_blank check (length(trim(mensaje)) > 0),
  constraint alertas_inventario_resolved_check check (resolved_at is null or resolved_at >= detected_at)
);

create index alertas_inventario_estado_idx on public.alertas_inventario (estado, severidad, detected_at desc);
create index alertas_inventario_producto_idx on public.alertas_inventario (inventario_producto_id, detected_at desc);
create unique index alertas_inventario_abierta_unique_idx
  on public.alertas_inventario (inventario_producto_id, tipo_alerta)
  where estado in ('abierta', 'en_revision');

create table public.reglas_reposicion (
  id uuid primary key default gen_random_uuid(),
  tienda_id uuid not null references public.catalogo_tiendas(id) on delete cascade,
  producto_id uuid not null references public.catalogo_productos(id) on delete cascade,
  proveedor_id uuid references public.catalogo_proveedores(id) on delete set null,
  stock_minimo numeric(14, 3) not null default 0,
  stock_maximo numeric(14, 3) not null,
  punto_reorden numeric(14, 3) not null,
  cantidad_sugerida numeric(14, 3) not null,
  prioridad integer not null default 3,
  activa boolean not null default true,
  vigencia_desde date not null default current_date,
  vigencia_hasta date,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint reglas_reposicion_stock_minimo_nonnegative check (stock_minimo >= 0),
  constraint reglas_reposicion_stock_maximo_check check (stock_maximo >= stock_minimo),
  constraint reglas_reposicion_punto_reorden_check check (punto_reorden >= stock_minimo and punto_reorden <= stock_maximo),
  constraint reglas_reposicion_cantidad_sugerida_positive check (cantidad_sugerida > 0),
  constraint reglas_reposicion_prioridad_check check (prioridad between 1 and 5),
  constraint reglas_reposicion_vigencia_check check (vigencia_hasta is null or vigencia_hasta >= vigencia_desde)
);

create unique index reglas_reposicion_tienda_producto_activa_unique_idx
  on public.reglas_reposicion (tienda_id, producto_id)
  where activa;
create index reglas_reposicion_proveedor_idx on public.reglas_reposicion (proveedor_id);

create table public.parametros_reposicion (
  id uuid primary key default gen_random_uuid(),
  scope text not null,
  scope_ref uuid,
  nombre text not null,
  valor jsonb not null,
  descripcion text,
  activa boolean not null default true,
  created_by uuid references public.app_users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint parametros_reposicion_scope_check check (scope in ('global', 'tienda', 'categoria', 'producto')),
  constraint parametros_reposicion_nombre_not_blank check (length(trim(nombre)) > 0)
);

create unique index parametros_reposicion_scope_nombre_unique_idx
  on public.parametros_reposicion (scope, coalesce(scope_ref, '00000000-0000-0000-0000-000000000000'::uuid), lower(nombre));
create index parametros_reposicion_activa_idx on public.parametros_reposicion (activa);

create table public.historial_demanda (
  id uuid primary key default gen_random_uuid(),
  tienda_id uuid not null references public.catalogo_tiendas(id) on delete cascade,
  producto_id uuid not null references public.catalogo_productos(id) on delete cascade,
  periodo_inicio date not null,
  periodo_fin date not null,
  cantidad_vendida numeric(14, 3) not null default 0,
  cantidad_perdida numeric(14, 3) not null default 0,
  canal text not null default 'tienda',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint historial_demanda_periodo_check check (periodo_fin >= periodo_inicio),
  constraint historial_demanda_cantidad_vendida_nonnegative check (cantidad_vendida >= 0),
  constraint historial_demanda_cantidad_perdida_nonnegative check (cantidad_perdida >= 0),
  constraint historial_demanda_canal_check check (canal in ('tienda', 'online', 'mayorista', 'mixto'))
);

create unique index historial_demanda_tienda_producto_periodo_unique_idx
  on public.historial_demanda (tienda_id, producto_id, periodo_inicio, periodo_fin, canal);
create index historial_demanda_producto_periodo_idx
  on public.historial_demanda (producto_id, periodo_inicio desc);

create table public.lead_times (
  id uuid primary key default gen_random_uuid(),
  proveedor_id uuid not null references public.catalogo_proveedores(id) on delete cascade,
  tienda_id uuid references public.catalogo_tiendas(id) on delete cascade,
  producto_id uuid references public.catalogo_productos(id) on delete cascade,
  dias_minimos integer not null,
  dias_promedio integer not null,
  dias_maximos integer not null,
  fuente text not null default 'manual',
  vigente_desde date not null default current_date,
  vigente_hasta date,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint lead_times_dias_check check (
    dias_minimos >= 0 and dias_promedio >= dias_minimos and dias_maximos >= dias_promedio
  ),
  constraint lead_times_fuente_check check (fuente in ('manual', 'historico', 'contrato')),
  constraint lead_times_vigencia_check check (vigente_hasta is null or vigente_hasta >= vigente_desde)
);

create index lead_times_lookup_idx on public.lead_times (proveedor_id, tienda_id, producto_id);
create index lead_times_vigente_idx on public.lead_times (vigente_desde desc) where vigente_hasta is null;
create unique index lead_times_vigente_unique_idx
  on public.lead_times (
    proveedor_id,
    coalesce(tienda_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(producto_id, '00000000-0000-0000-0000-000000000000'::uuid),
    vigente_desde
  )
  where vigente_hasta is null;

create table public.sugerencias_reposicion (
  id uuid primary key default gen_random_uuid(),
  regla_reposicion_id uuid references public.reglas_reposicion(id) on delete set null,
  tienda_id uuid not null references public.catalogo_tiendas(id) on delete cascade,
  producto_id uuid not null references public.catalogo_productos(id) on delete cascade,
  proveedor_id uuid references public.catalogo_proveedores(id) on delete set null,
  cantidad_sugerida numeric(14, 3) not null,
  cantidad_aprobada numeric(14, 3),
  prioridad integer not null default 3,
  estado text not null default 'pendiente',
  razones jsonb not null default '[]'::jsonb,
  generated_at timestamptz not null default now(),
  decided_at timestamptz,
  decided_by uuid references public.app_users(id) on delete set null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint sugerencias_reposicion_cantidad_sugerida_positive check (cantidad_sugerida > 0),
  constraint sugerencias_reposicion_cantidad_aprobada_nonnegative check (cantidad_aprobada is null or cantidad_aprobada >= 0),
  constraint sugerencias_reposicion_prioridad_check check (prioridad between 1 and 5),
  constraint sugerencias_reposicion_estado_check check (estado in ('pendiente', 'aprobada', 'rechazada', 'ejecutada', 'expirada')),
  constraint sugerencias_reposicion_decision_check check (decided_at is null or decided_at >= generated_at)
);

create index sugerencias_reposicion_estado_idx on public.sugerencias_reposicion (estado, prioridad, generated_at desc);
create index sugerencias_reposicion_tienda_producto_idx on public.sugerencias_reposicion (tienda_id, producto_id, generated_at desc);
create unique index sugerencias_reposicion_pendiente_regla_unique_idx
  on public.sugerencias_reposicion (regla_reposicion_id)
  where estado = 'pendiente' and regla_reposicion_id is not null;

create trigger app_users_set_updated_at
before update on public.app_users
for each row execute function public.set_updated_at();

create trigger catalogo_tiendas_set_updated_at
before update on public.catalogo_tiendas
for each row execute function public.set_updated_at();

create trigger catalogo_productos_set_updated_at
before update on public.catalogo_productos
for each row execute function public.set_updated_at();

create trigger catalogo_proveedores_set_updated_at
before update on public.catalogo_proveedores
for each row execute function public.set_updated_at();

create trigger inventarios_set_updated_at
before update on public.inventarios
for each row execute function public.set_updated_at();

create trigger inventario_productos_set_updated_at
before update on public.inventario_productos
for each row execute function public.set_updated_at();

create trigger idempotency_keys_set_updated_at
before update on public.idempotency_keys
for each row execute function public.set_updated_at();

create trigger alertas_inventario_set_updated_at
before update on public.alertas_inventario
for each row execute function public.set_updated_at();

create trigger reglas_reposicion_set_updated_at
before update on public.reglas_reposicion
for each row execute function public.set_updated_at();

create trigger parametros_reposicion_set_updated_at
before update on public.parametros_reposicion
for each row execute function public.set_updated_at();

create trigger historial_demanda_set_updated_at
before update on public.historial_demanda
for each row execute function public.set_updated_at();

create trigger lead_times_set_updated_at
before update on public.lead_times
for each row execute function public.set_updated_at();

create trigger sugerencias_reposicion_set_updated_at
before update on public.sugerencias_reposicion
for each row execute function public.set_updated_at();

alter table public.app_users enable row level security;
alter table public.auth_audit_log enable row level security;
alter table public.catalogo_tiendas enable row level security;
alter table public.catalogo_productos enable row level security;
alter table public.catalogo_proveedores enable row level security;
alter table public.inventarios enable row level security;
alter table public.inventario_productos enable row level security;
alter table public.movimientos_inventario enable row level security;
alter table public.alertas_inventario enable row level security;
alter table public.sugerencias_reposicion enable row level security;
alter table public.reglas_reposicion enable row level security;
alter table public.parametros_reposicion enable row level security;
alter table public.historial_demanda enable row level security;
alter table public.lead_times enable row level security;
alter table public.idempotency_keys enable row level security;
