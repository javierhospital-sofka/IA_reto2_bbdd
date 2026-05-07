-- Local seed data for Sofka AI Retail.
-- Demo user password hash is a bcrypt placeholder only:
--   email: admin.retail@sofka.local
--   password_hash: $2b$12$REPLACE_WITH_REAL_BCRYPT_HASH_FOR_LOCAL_ONLY
-- Replace it with a real bcrypt hash before using password-based login flows.

with demo_user as (
  insert into public.app_users (email, full_name, role, password_hash, metadata)
  values (
    'admin.retail@sofka.local',
    'Admin Retail Demo',
    'admin',
    '$2b$12$REPLACE_WITH_REAL_BCRYPT_HASH_FOR_LOCAL_ONLY',
    '{"source":"seed","note":"bcrypt placeholder for local documentation"}'::jsonb
  )
  on conflict ((lower(email))) do update
    set full_name = excluded.full_name,
        role = excluded.role,
        password_hash = excluded.password_hash,
        metadata = excluded.metadata
  returning id
),
tiendas as (
  insert into public.catalogo_tiendas (codigo, nombre, ciudad, direccion, estado, metadata)
  values
    ('BOG-NORTE', 'Sofka Retail Bogota Norte', 'Bogota', 'Calle 100 # 15-20', 'activa', '{"region":"andina"}'),
    ('MED-POBLADO', 'Sofka Retail Medellin Poblado', 'Medellin', 'Carrera 43A # 7-50', 'activa', '{"region":"antioquia"}'),
    ('CLO-SUR', 'Sofka Retail Cali Sur', 'Cali', null, 'preparacion', '{"region":"pacifico","pending":["direccion"]}')
  on conflict ((lower(codigo))) do update
    set nombre = excluded.nombre,
        ciudad = excluded.ciudad,
        direccion = excluded.direccion,
        estado = excluded.estado,
        metadata = excluded.metadata
  returning id, codigo
),
productos as (
  insert into public.catalogo_productos (
    sku, nombre, descripcion, categoria, marca, unidad_medida, codigo_barras,
    costo_unitario, precio_venta, es_completo, estado, datos_incompletos, metadata
  )
  values
    ('SKU-CAF-001', 'Cafe premium 500g', 'Cafe molido premium paquete 500g', 'alimentos', 'Sofka Select', 'unidad', '7700000000011', 14500, 21900, true, 'activo', '{}'::jsonb, '{"rotacion":"alta"}'),
    ('SKU-ARR-001', 'Arroz blanco 1kg', 'Arroz blanco bolsa 1kg', 'alimentos', 'Campo Claro', 'unidad', '7700000000028', 3200, 5200, true, 'activo', '{}'::jsonb, '{"rotacion":"alta"}'),
    ('SKU-DET-001', 'Detergente liquido 2L', 'Detergente liquido multiusos 2 litros', 'aseo', 'Casa Limpia', 'unidad', '7700000000035', 9800, 15900, true, 'activo', '{}'::jsonb, '{"rotacion":"media"}'),
    ('SKU-LAC-001', 'Leche entera 1L', 'Leche entera larga vida 1 litro', 'lacteos', 'Finca Viva', 'unidad', '7700000000042', 2800, 4300, true, 'activo', '{}'::jsonb, '{"rotacion":"alta","perecedero":true}'),
    ('SKU-PEND-001', 'Producto pendiente proveedor', null, null, null, 'unidad', null, null, null, false, 'pendiente_datos', '{"missing":["categoria","marca","costos","codigo_barras"]}'::jsonb, '{"source":"seed_incomplete"}'),
    ('SKU-INC-001', 'Snack importado pendiente costo', 'Snack importado sin costo confirmado', 'snacks', null, 'unidad', null, null, 8900, false, 'pendiente_datos', '{"missing":["marca","costo_unitario","codigo_barras"]}'::jsonb, '{"source":"seed_incomplete"}')
  on conflict ((lower(sku))) where sku is not null do update
    set nombre = excluded.nombre,
        descripcion = excluded.descripcion,
        categoria = excluded.categoria,
        marca = excluded.marca,
        unidad_medida = excluded.unidad_medida,
        codigo_barras = excluded.codigo_barras,
        costo_unitario = excluded.costo_unitario,
        precio_venta = excluded.precio_venta,
        es_completo = excluded.es_completo,
        estado = excluded.estado,
        datos_incompletos = excluded.datos_incompletos,
        metadata = excluded.metadata
  returning id, sku, nombre
),
proveedores as (
  insert into public.catalogo_proveedores (codigo, nombre, contacto_nombre, contacto_email, telefono, pais, estado, metadata)
  values
    ('PROV-ANDINA', 'Distribuidora Andina SAS', 'Laura Perez', 'laura.perez@andina.example', '+57 601 555 0101', 'Colombia', 'activo', '{"categorias":["alimentos","lacteos"]}'),
    ('PROV-LIMPIO', 'Limpieza Total Colombia', 'Mateo Ruiz', 'mateo.ruiz@limpieza.example', '+57 604 555 0102', 'Colombia', 'activo', '{"categorias":["aseo"]}'),
    ('PROV-IMPORT', 'Importadora Pacifico', 'Sara Gomez', 'sara.gomez@importadora.example', '+57 602 555 0103', 'Colombia', 'activo', '{"categorias":["snacks","importados"]}')
  on conflict ((lower(codigo))) do update
    set nombre = excluded.nombre,
        contacto_nombre = excluded.contacto_nombre,
        contacto_email = excluded.contacto_email,
        telefono = excluded.telefono,
        pais = excluded.pais,
        estado = excluded.estado,
        metadata = excluded.metadata
  returning id, codigo
),
inventarios_seed as (
  insert into public.inventarios (tienda_id, nombre, estado, fecha_apertura, created_by, metadata)
  select t.id, 'Inventario principal ' || t.codigo, 'activo', current_date - 30, du.id, '{"source":"seed"}'
  from tiendas t
  cross join demo_user du
  where t.codigo in ('BOG-NORTE', 'MED-POBLADO')
  on conflict (tienda_id) where estado = 'activo' do update
    set nombre = excluded.nombre,
        fecha_apertura = excluded.fecha_apertura,
        created_by = excluded.created_by,
        metadata = excluded.metadata
  returning id, tienda_id
),
inventario_productos_seed as (
  insert into public.inventario_productos (
    inventario_id, producto_id, stock_actual, stock_reservado, stock_en_transito,
    stock_minimo, stock_maximo, punto_reorden, ubicacion, ultimo_movimiento_at, metadata
  )
  select i.id, p.id,
    case
      when p.sku = 'SKU-CAF-001' then 18
      when p.sku = 'SKU-ARR-001' then 80
      when p.sku = 'SKU-DET-001' then 22
      when p.sku = 'SKU-LAC-001' then 9
      else 0
    end,
    case when p.sku = 'SKU-LAC-001' then 2 else 0 end,
    case when p.sku in ('SKU-CAF-001', 'SKU-LAC-001') then 24 else 0 end,
    case
      when p.sku = 'SKU-CAF-001' then 20
      when p.sku = 'SKU-ARR-001' then 35
      when p.sku = 'SKU-DET-001' then 15
      when p.sku = 'SKU-LAC-001' then 18
      else 0
    end,
    case
      when p.sku = 'SKU-CAF-001' then 120
      when p.sku = 'SKU-ARR-001' then 220
      when p.sku = 'SKU-DET-001' then 90
      when p.sku = 'SKU-LAC-001' then 140
      else null
    end,
    case
      when p.sku = 'SKU-CAF-001' then 35
      when p.sku = 'SKU-ARR-001' then 60
      when p.sku = 'SKU-DET-001' then 25
      when p.sku = 'SKU-LAC-001' then 30
      else null
    end,
    'PASILLO-' || row_number() over (partition by i.id order by p.sku nulls last),
    now() - interval '2 days',
    '{"source":"seed"}'
  from inventarios_seed i
  join productos p on p.sku in ('SKU-CAF-001', 'SKU-ARR-001', 'SKU-DET-001', 'SKU-LAC-001', 'SKU-INC-001')
  on conflict (inventario_id, producto_id) do update
    set stock_actual = excluded.stock_actual,
        stock_reservado = excluded.stock_reservado,
        stock_en_transito = excluded.stock_en_transito,
        stock_minimo = excluded.stock_minimo,
        stock_maximo = excluded.stock_maximo,
        punto_reorden = excluded.punto_reorden,
        ubicacion = excluded.ubicacion,
        ultimo_movimiento_at = excluded.ultimo_movimiento_at,
        metadata = excluded.metadata
  returning id, inventario_id, producto_id, stock_actual
),
idempotency_seed as (
  insert into public.idempotency_keys (scope, key, request_hash, status, response_code, response_body, expires_at)
  values
    ('seed.movimientos', 'initial-load-2026-05-06', 'sha256:seed-placeholder', 'completed', 201, '{"inserted":true}'::jsonb, now() + interval '30 days')
  on conflict (scope, key) do update
    set request_hash = excluded.request_hash,
        status = excluded.status,
        response_code = excluded.response_code,
        response_body = excluded.response_body,
        expires_at = excluded.expires_at
  returning id
)
insert into public.auth_audit_log (app_user_id, event_type, event_status, ip_address, user_agent, metadata)
select id, 'login', 'success', '127.0.0.1'::inet, 'seed/local', '{"source":"seed"}'
from demo_user;

insert into public.movimientos_inventario (
  inventario_producto_id, tipo_movimiento, cantidad_delta, cantidad_resultante,
  referencia_externa, idempotency_key_id, motivo, moved_by, occurred_at, metadata
)
select ip.id, 'entrada', ip.stock_actual, ip.stock_actual,
  'SEED-' || ip.id::text, ik.id, 'Carga inicial local', du.id, now() - interval '2 days', '{"source":"seed"}'
from public.inventario_productos ip
cross join public.idempotency_keys ik
cross join public.app_users du
where ik.scope = 'seed.movimientos'
  and ik.key = 'initial-load-2026-05-06'
  and du.email = 'admin.retail@sofka.local'
  and ip.stock_actual <> 0
on conflict (referencia_externa) where referencia_externa is not null do nothing;

insert into public.alertas_inventario (inventario_producto_id, tipo_alerta, severidad, estado, mensaje, metadata)
select ip.id, 'bajo_stock', 'alta', 'abierta',
  'Stock actual por debajo del punto de reorden',
  '{"source":"seed","rule":"stock_actual <= punto_reorden"}'
from public.inventario_productos ip
where ip.punto_reorden is not null
  and ip.stock_actual <= ip.punto_reorden
on conflict (inventario_producto_id, tipo_alerta) where estado in ('abierta', 'en_revision') do update
  set severidad = excluded.severidad,
      mensaje = excluded.mensaje,
      metadata = excluded.metadata;

insert into public.alertas_inventario (inventario_producto_id, tipo_alerta, severidad, estado, mensaje, metadata)
select ip.id, 'datos_incompletos', 'media', 'abierta',
  'Producto maestro con informacion incompleta',
  '{"source":"seed"}'
from public.inventario_productos ip
join public.catalogo_productos p on p.id = ip.producto_id
where p.es_completo = false
on conflict (inventario_producto_id, tipo_alerta) where estado in ('abierta', 'en_revision') do update
  set severidad = excluded.severidad,
      mensaje = excluded.mensaje,
      metadata = excluded.metadata;

insert into public.reglas_reposicion (
  tienda_id, producto_id, proveedor_id, stock_minimo, stock_maximo,
  punto_reorden, cantidad_sugerida, prioridad, activa, metadata
)
select t.id, p.id, pr.id,
  case when p.sku = 'SKU-CAF-001' then 20 when p.sku = 'SKU-LAC-001' then 18 else 15 end,
  case when p.sku = 'SKU-CAF-001' then 120 when p.sku = 'SKU-LAC-001' then 140 else 90 end,
  case when p.sku = 'SKU-CAF-001' then 35 when p.sku = 'SKU-LAC-001' then 30 else 25 end,
  case when p.sku = 'SKU-CAF-001' then 60 when p.sku = 'SKU-LAC-001' then 72 else 36 end,
  case when p.sku = 'SKU-LAC-001' then 1 else 2 end,
  true,
  '{"source":"seed"}'
from public.catalogo_tiendas t
join public.catalogo_productos p on p.sku in ('SKU-CAF-001', 'SKU-DET-001', 'SKU-LAC-001')
join public.catalogo_proveedores pr on (
  (p.sku in ('SKU-CAF-001', 'SKU-LAC-001') and pr.codigo = 'PROV-ANDINA')
  or (p.sku = 'SKU-DET-001' and pr.codigo = 'PROV-LIMPIO')
)
where t.codigo in ('BOG-NORTE', 'MED-POBLADO')
on conflict (tienda_id, producto_id) where activa do update
  set proveedor_id = excluded.proveedor_id,
      stock_minimo = excluded.stock_minimo,
      stock_maximo = excluded.stock_maximo,
      punto_reorden = excluded.punto_reorden,
      cantidad_sugerida = excluded.cantidad_sugerida,
      prioridad = excluded.prioridad,
      metadata = excluded.metadata;

insert into public.parametros_reposicion (scope, scope_ref, nombre, valor, descripcion, created_by)
select 'global', null, 'ventana_demanda_dias', '{"dias":30}'::jsonb, 'Ventana por defecto para calcular demanda promedio.', u.id
from public.app_users u
where u.email = 'admin.retail@sofka.local'
on conflict (scope, (coalesce(scope_ref, '00000000-0000-0000-0000-000000000000'::uuid)), (lower(nombre))) do update
  set valor = excluded.valor,
      descripcion = excluded.descripcion,
      created_by = excluded.created_by;

insert into public.parametros_reposicion (scope, scope_ref, nombre, valor, descripcion, created_by)
select 'tienda', t.id, 'factor_seguridad', '{"factor":1.20}'::jsonb, 'Factor de seguridad para tiendas con alta rotacion.', u.id
from public.catalogo_tiendas t
cross join public.app_users u
where t.codigo = 'BOG-NORTE'
  and u.email = 'admin.retail@sofka.local'
on conflict (scope, (coalesce(scope_ref, '00000000-0000-0000-0000-000000000000'::uuid)), (lower(nombre))) do update
  set valor = excluded.valor,
      descripcion = excluded.descripcion,
      created_by = excluded.created_by;

insert into public.historial_demanda (
  tienda_id, producto_id, periodo_inicio, periodo_fin, cantidad_vendida, cantidad_perdida, canal, metadata
)
select t.id, p.id, current_date - 7, current_date - 1,
  case when p.sku = 'SKU-CAF-001' then 42 when p.sku = 'SKU-ARR-001' then 58 when p.sku = 'SKU-LAC-001' then 75 else 20 end,
  case when p.sku = 'SKU-LAC-001' then 6 else 0 end,
  'tienda',
  '{"source":"seed","period":"last_7_days"}'
from public.catalogo_tiendas t
join public.catalogo_productos p on p.sku in ('SKU-CAF-001', 'SKU-ARR-001', 'SKU-LAC-001', 'SKU-DET-001')
where t.codigo in ('BOG-NORTE', 'MED-POBLADO')
on conflict (tienda_id, producto_id, periodo_inicio, periodo_fin, canal) do update
  set cantidad_vendida = excluded.cantidad_vendida,
      cantidad_perdida = excluded.cantidad_perdida,
      metadata = excluded.metadata;

insert into public.lead_times (
  proveedor_id, tienda_id, producto_id, dias_minimos, dias_promedio, dias_maximos, fuente, metadata
)
select pr.id, t.id, p.id,
  case when pr.codigo = 'PROV-ANDINA' then 2 else 3 end,
  case when pr.codigo = 'PROV-ANDINA' then 4 else 5 end,
  case when pr.codigo = 'PROV-ANDINA' then 7 else 9 end,
  'contrato',
  '{"source":"seed"}'
from public.catalogo_proveedores pr
join public.catalogo_tiendas t on t.codigo in ('BOG-NORTE', 'MED-POBLADO')
left join public.catalogo_productos p on (
  (pr.codigo = 'PROV-ANDINA' and p.sku in ('SKU-CAF-001', 'SKU-LAC-001'))
  or (pr.codigo = 'PROV-LIMPIO' and p.sku = 'SKU-DET-001')
)
where pr.codigo in ('PROV-ANDINA', 'PROV-LIMPIO')
on conflict (
  proveedor_id,
  (coalesce(tienda_id, '00000000-0000-0000-0000-000000000000'::uuid)),
  (coalesce(producto_id, '00000000-0000-0000-0000-000000000000'::uuid)),
  vigente_desde
) where vigente_hasta is null do update
  set dias_minimos = excluded.dias_minimos,
      dias_promedio = excluded.dias_promedio,
      dias_maximos = excluded.dias_maximos,
      fuente = excluded.fuente,
      metadata = excluded.metadata;

insert into public.sugerencias_reposicion (
  regla_reposicion_id, tienda_id, producto_id, proveedor_id,
  cantidad_sugerida, prioridad, estado, razones, metadata
)
select r.id, r.tienda_id, r.producto_id, r.proveedor_id,
  r.cantidad_sugerida,
  r.prioridad,
  'pendiente',
  jsonb_build_array(
    jsonb_build_object('type', 'stock_bajo', 'detail', 'Stock actual bajo punto de reorden'),
    jsonb_build_object('type', 'lead_time', 'detail', 'Lead time cubierto por stock sugerido')
  ),
  '{"source":"seed"}'
from public.reglas_reposicion r
join public.inventarios i on i.tienda_id = r.tienda_id and i.estado = 'activo'
join public.inventario_productos ip on ip.inventario_id = i.id and ip.producto_id = r.producto_id
where ip.stock_actual <= r.punto_reorden
on conflict (regla_reposicion_id) where estado = 'pendiente' and regla_reposicion_id is not null do update
  set cantidad_sugerida = excluded.cantidad_sugerida,
      prioridad = excluded.prioridad,
      razones = excluded.razones,
      metadata = excluded.metadata;
