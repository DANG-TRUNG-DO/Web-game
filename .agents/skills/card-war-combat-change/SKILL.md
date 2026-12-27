---
name: card-war-combat-change
description: Mandatory dual-engine workflow for any change to Card War combat rules, status effects, spell specs, land mechanics, reactions, or creature passives/skills. Ensures 100% parity between Godot GDScript (PvE) and Java Spring Boot (PvP) with shared combat test vectors.
---

# Card War Combat Change (Dual-Engine Parity Workflow)

Use this skill **every time** a task modifies Card War combat behavior, status effects, spell resolution, land states, tribute summon rules, or reaction timing.

## 1. Identify the Mirrored Files

Before editing, locate **both** sides from [`docs/CODE_GRAPH.md`](../../../docs/CODE_GRAPH.md) and review [`docs/DOMAIN_INVARIANTS.md`](../../../docs/DOMAIN_INVARIANTS.md):

| Responsibility | Godot GDScript (`games/card-war/client/scripts/core/`) | Java Backend (`games/card-war/backend/src/main/java/com/arcadia/cardwar/pvp/combat/`) |
| :--- | :--- | :--- |
| Engine / Turn / State | `combat_engine.gd`, `turn_manager.gd`, `game_state.gd` | `PvpCombatEngine.java` |
| Creature State | `creature_instance.gd` | `PvpCreatureInstance.java` |
| Deck / Hand / Graveyard | `deck_manager.gd` | `PvpDeckManager.java` |
| Effect Resolution | `effect_resolver.gd` | `PvpEffectResolver.java` |
| Land / Biome State | `land_state.gd` | `PvpLandState.java` |
| Reactions / Counters | `reaction_system.gd` | `PvpReactionSystem.java` |
| Spell Spec v2 | `spell_spec.gd` | `PvpSpellSpec.java` |
| Status Effects | `status_registry.gd` | `PvpStatusRegistry.java` |

## 2. Guardrails

- **Never** edit only GDScript or only Java for a combat rule change.
- **No Virtual Shield (ADR-005 / V15):** Never introduce `shield` or `shieldValue` grants; use `max_hp_buff`, `maxHpValue`, `heal`, or `FORTIFY`.
- **Keep `scripts/core/` UI-free:** Never import or reference Godot UI scene nodes inside `scripts/core/`.

## 3. Implementation & Test Vector Steps

1. Apply the rule change identically to the GDScript file(s) and the corresponding Java class(es).
2. Add or update a deterministic scenario in `contracts/card-war/combat-test-vectors.json` covering the new or modified behavior.
3. Add targeted unit tests in:
   - `games/card-war/backend/src/test/java/com/arcadia/cardwar/pvp/combat/`
   - `games/card-war/client/tests/`
4. Run **both** verification suites:

```powershell
# Java Parity + Combat Engine Tests
mvn -f games/card-war/backend/pom.xml test -Dtest=CombatVectorParityTest,PvpCombatEngineTest

# Godot Headless Parity + Core Tests
$godot = "C:\Users\PC\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path games/card-war/client --script res://tests/test_combat_vector_parity.gd
& $godot --headless --path games/card-war/client --script res://tests/run_tests.gd
```

5. Do not report done until **both** Java and Godot test suites pass with 0 failures.
