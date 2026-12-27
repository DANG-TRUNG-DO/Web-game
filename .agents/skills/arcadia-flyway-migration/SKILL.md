---
name: arcadia-flyway-migration
description: Safe Flyway SQL migration workflow for Arcadia Web Platform (platform_db) and Card War (cardwar_db). Prevents version collisions, edits to applied migrations, cross-database coupling, and schema drift.
---

# Arcadia Flyway Migration Guard

Use this skill whenever adding or altering database tables, columns, indexes, or seed data in `webplatform/backend` or `games/card-war/backend`.

## 1. Determine Target Database & Next Version

List existing migrations first — **never guess the next `V<N>` number**:

```powershell
# Track A (platform_db)
Get-ChildItem webplatform/backend/src/main/resources/db/migration -Filter "V*.sql" | Sort-Object Name

# Track B (cardwar_db)
Get-ChildItem games/card-war/backend/src/main/resources/db/migration -Filter "V*.sql" | Sort-Object Name
```

Parse the highest integer `N` across all `V<N>__*.sql` files (note: lexicographical sort puts `V10` before `V2`, so always compare numerically!) and name the new file `V<N+1>__<snake_case_description>.sql`.

## 2. Hard Rules

1. **Immutable History:** Never edit, rename, or delete an already-applied `V*__*.sql` migration file. Always create a forward migration.
2. **Strict Ownership:** Never reference `platform_db` tables from `cardwar_db` migrations or vice versa.
3. **Never use `ddl-auto: update`:** Keep JPA entities aligned with Flyway SQL migrations.
4. **Card War Catalog Rules (V15+):** Do not seed `shield` or `shieldValue` in `card_definitions.effect_json` or `creature_definitions.skill_spec/passive_spec` (use `max_hp_buff` / `maxHpValue` / `heal`).
5. **Idempotent Seed Inserts:** When seeding rows, prefer `ON CONFLICT (...) DO NOTHING` or `DO UPDATE` so migrations remain resilient.

## 3. Verification

Run the corresponding backend integration tests (which execute Flyway on PostgreSQL):

```powershell
# Track A
mvn -f webplatform/backend/pom.xml test -Dtest=PlatformIntegrationTest

# Track B
mvn -f games/card-war/backend/pom.xml test -Dtest=CardWarSmokeTest,CardWarIntegrationTest
```
