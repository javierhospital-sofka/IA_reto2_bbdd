# ASSD Spec (BD slice): Auth Bearer Token

> Spec global de referencia: [`../../.github/specs/auth-bearer-token.spec.md`](../../.github/specs/auth-bearer-token.spec.md)

## Contexto

Slice BD del soporte para autenticación: tablas `app_users` y `auth_audit_log`, índices únicos por email, constraints, RLS y seed del usuario demo.

## Alcance

Incluye:
- Tabla `app_users` con `email`, `full_name`, `role`, `password_hash`, `is_active`, `last_login_at`, `metadata`.
- Tabla `auth_audit_log` con eventos `login | logout | login_failed | password_changed | token_refreshed | account_locked`.
- Índice único `lower(email)` en `app_users`.
- Constraints CHECK para `role in ('admin','planner','operator','auditor')` y `event_status in ('success','failure','blocked')`.
- Seed del usuario demo `admin.retail@sofka.local`.
- RLS habilitada en ambas tablas.

No incluye:
- Tabla de sessions / refresh tokens (no aplica al brief).
- Sincronización con `auth.users` de Supabase (opcional vía `auth_user_id`).

## Reglas (vista BD)

1. `password_hash` se almacena **hasheado** (bcrypt o argon2). El backend actual usa texto plano por simplicidad demo, pero la columna está preparada.
2. `auth_audit_log.app_user_id` con `on delete set null` para preservar histórico.
3. Email se valida con CHECK `position('@' in email) > 1` y normalizado por índice único `lower(email)`.
4. RLS habilitada; policies futuras restrigirán `auth_audit_log` a admins.

## Seed esperado

```sql
insert into public.app_users (email, full_name, role, password_hash, metadata)
values (
  'admin.retail@sofka.local',
  'Admin Retail',
  'admin',
  '<bcrypt-hash-of-RetailDemo2026!>',
  jsonb_build_object('demo', true)
)
on conflict do nothing;
```

## Criterios de aceptación (BD slice)

| ID | Dado | Cuando | Entonces |
|---|---|---|---|
| AT-1-DB | Postgres con migración aplicada | seed.sql ejecutado | `app_users` contiene admin demo |
| AT-2-DB | Insertar 2 usuarios mismo email (case mixto) | INSERT | 2do falla por índice único `lower(email)` |
| AT-3-DB | Insertar usuario con email sin `@` | INSERT | Falla CHECK `app_users_email_format` |
| AT-4-DB | Insertar usuario con role inválido | INSERT | Falla CHECK `app_users_role_check` |
| AT-5-DB | Login exitoso del backend | `INSERT auth_audit_log event_type='login', event_status='success'` | Row insertado, índices `(app_user_id, occurred_at desc)` filtrables |
| AT-6-DB | Login fallido | `INSERT auth_audit_log event_type='login_failed', event_status='failure'` | Row insertado |
| AT-7-DB | Borrar usuario con auditoría | `DELETE app_users` | `app_user_id` queda NULL en `auth_audit_log` (set null) |

## Trazabilidad (BD)

| Criterio | Implementación | Test |
|---|---|---|
| AT-1-DB | `seed.sql` insert idempotente | smoke `psql -f seed.sql` |
| AT-2-DB | Índice `app_users_email_unique_idx` | smoke INSERT esperando 23505 |
| AT-3-DB, AT-4-DB | CHECK constraints en `0001_initial_schema.sql` | smoke INSERT esperando 23514 |
| AT-5-DB, AT-6-DB | Tabla `auth_audit_log` | manual smoke + revisión Adminer |
| AT-7-DB | FK `on delete set null` | smoke `DELETE FROM app_users` + verificar audit |

## Pruebas

- Smoke local: aplicar migración + seed en Postgres limpio, validar SELECTs.
- Inserts negativos para verificar constraints.
- Backend integration tests del Login usan in-memory; activar Postgres requiere variante específica (futuro).

## Riesgos y supuestos

- Backend demo usa password en texto plano (`InMemoryUserRepository`). Migrar a `password_hash` con bcrypt es trivial cuando se quiera persistencia real.
- RLS habilitada pero sin policies. Service role del backend bypassa todo. Frontend nunca debe acceder directo a estas tablas.
- `auth_audit_log` puede crecer sin límite; si se vuelve grande, se rota por mes (TODO si aplica).
