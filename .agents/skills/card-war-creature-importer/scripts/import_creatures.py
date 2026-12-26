#!/usr/bin/env python3
"""Flexible Card War creature importer (order-independent folder tagging, dynamic size bands, fuzzy archetypes)."""

import argparse
import hashlib
import json
import random
import re
import sys
import unicodedata
from pathlib import Path

SKILL_DIR = Path(__file__).resolve().parent.parent
IMAGE_EXTS = {".png", ".webp", ".jpg", ".jpeg"}


def get_rules_path(repo_root: Path) -> Path:
    return repo_root / "games" / "card-war" / "client" / "assets" / "data" / "creature_stat_rules.json"


def strip_accents(text: str) -> str:
    text = text.replace("đ", "d").replace("Đ", "D")
    nfd = unicodedata.normalize("NFD", text)
    return "".join(ch for ch in nfd if unicodedata.category(ch) != "Mn")


def norm_key(text: str) -> str:
    s = strip_accents(text).lower().strip()
    return re.sub(r"[^a-z0-9]+", "_", s).strip("_")


def norm_compact(text: str) -> str:
    return norm_key(text).replace("_", "")


def parse_star_tag(tag: str):
    k = norm_key(tag)
    m = re.match(r"^([1-5])(?:_?(?:star|stars|sao|s))$", k)
    if m:
        return int(m.group(1))
    m2 = re.match(r"^(?:star|sao)_?([1-5])$", k)
    if m2:
        return int(m2.group(1))
    return None


def parse_size_tag(tag: str, rules: dict):
    aliases = rules["model_scale"]["aliases"]
    k = norm_key(tag)
    # Direct numeric size like size_12 or lv14
    m_num = re.match(r"^(?:size|lv|level)_?(\d{1,2})$", k)
    if m_num:
        val = int(m_num.group(1))
        if rules["model_scale"]["min"] <= val <= rules["model_scale"]["max"]:
            return ("FIXED", val)

    # Strip leading/trailing "size" token: "XL_size", "size_M", "S"
    tokens = [t for t in k.split("_") if t and t != "size"]
    if not tokens:
        return None
    joined = "".join(tokens)
    if joined in aliases:
        return ("BAND", aliases[joined])
    if len(tokens) == 1 and tokens[0] in aliases:
        return ("BAND", aliases[tokens[0]])
    return None


def parse_faction_tag(tag: str, rules: dict):
    k = norm_key(tag)
    c = norm_compact(tag)
    for canonical, aliases in rules["factions"].items():
        for a in aliases:
            if k == norm_key(a) or c == norm_compact(a):
                return canonical
    # Substring fallback for root folder names like "candy_creature", "ocean_pack"
    tokens = set(k.split("_"))
    for canonical, aliases in rules["factions"].items():
        for a in aliases:
            ak = norm_key(a)
            if ak in tokens:
                return canonical
    return None


def parse_archetype_tag(tag: str, rules: dict):
    k = norm_key(tag)
    c = norm_compact(tag)
    tokens = set(k.split("_"))

    # 1. Exact alias match
    for arch in rules["archetypes"]:
        for a in arch["aliases"]:
            if k == norm_key(a) or c == norm_compact(a):
                return arch["code"]

    # 2. Compositional fuzzy match: extreme modifier + stat keyword
    extreme_mods = {norm_key(m) for m in rules.get("extreme_modifiers", [])}
    extreme_compact = {norm_compact(m) for m in rules.get("extreme_modifiers", [])}
    is_extreme = bool(tokens & extreme_mods) or any(c.startswith(m) or c.endswith(m) for m in extreme_compact)

    atk_kw = {"atk", "attack", "cong", "tancong", "dmg", "damage", "dps", "striker", "assassin", "satthu"}
    def_kw = {"def", "defense", "defence", "thu", "phongthu", "giap", "armor", "tank", "guardian"}
    hp_kw = {"hp", "mau", "nhieumau", "health", "vitality", "juggernaut"}
    bruiser_kw = {"bruiser", "fighter", "dausi", "warrior", "brawler"}
    balanced_kw = {"balanced", "balance", "bal", "canbang", "allrounder"}
    support_kw = {"support", "sup", "sp", "hotro", "healer", "buff", "utility"}

    has_atk = bool(tokens & atk_kw) or any(w in c for w in ("tancong", "striker", "satthu", "atk"))
    has_def = bool(tokens & def_kw) or any(w in c for w in ("phongthu", "tank", "giap", "def"))
    has_hp = bool(tokens & hp_kw) or any(w in c for w in ("nhieumau", "mau", "hp"))

    if is_extreme:
        if has_atk:
            return "GLASS_CANNON"
        if has_def:
            return "FORTRESS"
        if has_hp:
            return "COLOSSUS"

    if bool(tokens & bruiser_kw) or "dausi" in c or "bruiser" in c:
        return "BRUISER"
    if bool(tokens & support_kw) or "hotro" in c or "support" in c:
        return "SUPPORT"
    if bool(tokens & balanced_kw) or "canbang" in c or "balanced" in c:
        return "BALANCED"
    if has_hp and not has_atk and not has_def:
        return "HP_TANK"
    if has_atk and not has_def:
        return "STRIKER"
    if has_def and not has_atk:
        return "TANK"
    return None


def compute_dynamic_size_ranges(used_bands: list[str], rules: dict) -> dict[str, tuple[int, int]]:
    ladder = rules["model_scale"]["ladder"]
    ordered = [b for b in ladder if b in set(used_bands)]
    if not ordered:
        return {}
    if len(ordered) == 1:
        b = ordered[0]
        lo, hi = rules["model_scale"]["single_size_fallback"].get(b, [6, 10])
        return {b: (int(lo), int(hi))}

    s_min = int(rules["model_scale"]["min"])
    s_max = int(rules["model_scale"]["max"])
    total = s_max - s_min + 1
    n = len(ordered)
    base_span = total // n
    remainder = total % n

    ranges = {}
    cur = s_min
    for idx, band in enumerate(ordered):
        span = base_span + (1 if idx < remainder else 0)
        lo = cur
        hi = cur + span - 1
        ranges[band] = (lo, hi)
        cur = hi + 1
    return ranges


def compute_archetype_tier_spec(arch: dict, star: int, rules: dict) -> dict:
    if "tiers" in arch and str(star) in arch["tiers"]:
        return arch["tiers"][str(star)]
    w_hp = max(1, int(rules["weights"]["hp"]))
    w_atk = max(1, int(rules["weights"]["atk"]))
    w_def = max(1, int(rules["weights"]["def"]))
    base_budget = int(rules["star_budgets"][str(star)])
    mult = float(arch.get("budget_multiplier", 1.0))
    target = int(round(base_budget * mult))
    ratios = arch["ratios"]
    hp_min = max(1, int(round(target * float(ratios["hp"][0]) / w_hp)))
    hp_max = max(hp_min, int(round(target * float(ratios["hp"][1]) / w_hp)))
    atk_min = max(1, int(round(target * float(ratios["atk"][0]) / w_atk)))
    atk_max = max(atk_min, int(round(target * float(ratios["atk"][1]) / w_atk)))
    def_min = max(0, int(round(target * float(ratios["def"][0]) / w_def)))
    def_max = max(def_min, int(round(target * float(ratios["def"][1]) / w_def)))
    return {
        "budget": target,
        "hp": [hp_min, hp_max],
        "atk": [atk_min, atk_max],
        "def": [def_min, def_max],
    }


def generate_stats(arch: dict, star: int, rules: dict, rng: random.Random):
    w_hp = int(rules["weights"]["hp"])
    w_atk = int(rules["weights"]["atk"])
    w_def = int(rules["weights"]["def"])
    tol = int(rules["budget_tolerance"])

    spec = compute_archetype_tier_spec(arch, star, rules)
    target = int(spec["budget"])
    hp_min, hp_max = int(spec["hp"][0]), int(spec["hp"][1])
    atk_min, atk_max = int(spec["atk"][0]), int(spec["atk"][1])
    def_min, def_max = int(spec["def"][0]), int(spec["def"][1])

    combos = []
    for atk in range(atk_min, atk_max + 1):
        for dv in range(def_min, def_max + 1):
            spent = atk * w_atk + dv * w_def
            lo = max(hp_min, target - tol - spent)
            hi = min(hp_max, target + tol - spent)
            if lo <= hi:
                combos.append((atk, dv, lo, hi))
    if not combos:
        raise ValueError(f"No valid stat combo for {arch['code']} {star}*")
    atk, dv, lo, hi = rng.choice(combos)
    hp = rng.randint(lo, hi)
    budget = hp * w_hp + atk * w_atk + dv * w_def
    return hp, atk, dv, budget, target


def sql_esc(s: str) -> str:
    return s.replace("'", "''")


def find_repo_root(start: Path) -> Path:
    for p in [start] + list(start.parents):
        if (p / "games" / "card-war" / "client").is_dir():
            return p
    raise FileNotFoundError("Could not locate repository root containing games/card-war/client")


def next_migration_version(migration_dir: Path) -> int:
    max_v = 0
    for f in migration_dir.glob("V*__*.sql"):
        m = re.match(r"^V(\d+)__", f.name)
        if m:
            max_v = max(max_v, int(m.group(1)))
    return max_v + 1


def main():
    parser = argparse.ArgumentParser(description="Import formatted Card War creatures into client bundle and Flyway SQL.")
    parser.add_argument("--input", required=True, help="Input directory containing formatted creature art (e.g. .../ocean/formatted)")
    parser.add_argument("--faction", default="", help="Override faction (e.g. NƯỚC, KẸO, NGÔ, LỬA, ĐẦM LẦY, ĐỒNG BẰNG)")
    parser.add_argument("--pack-slug", default="", help="Slug prefix for card codes (auto-inferred from faction/folder if omitted)")
    parser.add_argument("--names-json", default="", help="Optional JSON file mapping file stem -> Vietnamese display name")
    parser.add_argument("--tag-overrides", default="", help="Optional JSON file mapping unknown folder name -> {type, value}")
    parser.add_argument("--seed", type=int, default=0, help="RNG seed (0 = deterministic from input path)")
    parser.add_argument("--dry-run", action="store_true", help="Inspect and print plan without writing files")
    parser.add_argument("--apply", action="store_true", help="Write custom_cards_bundle.json and Flyway V<next> migration")
    parser.add_argument("--json-out", default="", help="Optional path to dump machine-readable scan summary JSON")
    args = parser.parse_args()

    if not args.dry_run and not args.apply:
        args.dry_run = True

    input_dir = Path(args.input).resolve()
    if not input_dir.is_dir():
        sys.exit(f"[ERROR] Input directory not found: {input_dir}")

    repo_root = find_repo_root(input_dir)
    rules_path = get_rules_path(repo_root)
    if not rules_path.is_file():
        sys.exit(f"[ERROR] Single source of truth rules file not found: {rules_path}")
    rules = json.loads(rules_path.read_text(encoding="utf-8"))
    client_dir = repo_root / "games" / "card-war" / "client"
    bundle_path = client_dir / "assets" / "data" / "custom_cards_bundle.json"
    migration_dir = repo_root / "games" / "card-war" / "backend" / "src" / "main" / "resources" / "db" / "migration"

    names_map = {}
    if args.names_json:
        names_map = json.loads(Path(args.names_json).read_text(encoding="utf-8"))

    tag_overrides = {}
    if args.tag_overrides:
        raw_ov = json.loads(Path(args.tag_overrides).read_text(encoding="utf-8"))
        tag_overrides = {norm_key(k): v for k, v in raw_ov.items()}

    # Infer default faction from input_dir + its immediate parent(s)
    default_faction = args.faction.strip()
    if default_faction:
        inferred = parse_faction_tag(default_faction, rules)
        if inferred:
            default_faction = inferred
    else:
        for cand in [input_dir.name, input_dir.parent.name, input_dir.parent.parent.name]:
            inferred = parse_faction_tag(cand, rules)
            if inferred:
                default_faction = inferred
                break

    # Scan all image pairs grouped by directory
    suffix = rules["defaults"]["model_suffix"]
    grouped_by_dir: dict[Path, dict[str, dict]] = {}
    for f in sorted(input_dir.rglob("*")):
        if not f.is_file() or f.suffix.lower() not in IMAGE_EXTS:
            continue
        stem = f.stem
        if stem.endswith(suffix):
            base = stem[:-len(suffix)]
            grouped_by_dir.setdefault(f.parent, {}).setdefault(base, {})["model"] = f
        else:
            grouped_by_dir.setdefault(f.parent, {}).setdefault(stem, {})["card"] = f

    records = []
    missing_pairs = []
    unknown_tags = set()
    used_size_bands = []

    ignored_folders = {"formatted", "creatures", "art", "assets", "client", "raw", "images"}

    for folder, items in sorted(grouped_by_dir.items()):
        rel_parts = list(folder.relative_to(input_dir).parts) if folder != input_dir else []
        star = None
        size_spec = None
        archetype_code = None
        faction = default_faction

        for part in rel_parts:
            pk = norm_key(part)
            if pk in ignored_folders:
                continue
            if pk in tag_overrides:
                ov = tag_overrides[pk]
                ov_type = str(ov.get("type", "")).lower()
                if ov_type == "star":
                    star = int(ov["value"])
                    continue
                if ov_type == "size":
                    size_spec = ("BAND", str(ov["value"]).upper())
                    continue
                if ov_type == "archetype":
                    archetype_code = str(ov["value"]).upper()
                    continue
                if ov_type == "faction":
                    faction = str(ov["value"])
                    continue

            s_val = parse_star_tag(part)
            if s_val is not None:
                star = s_val
                continue
            sz_val = parse_size_tag(part, rules)
            if sz_val is not None:
                size_spec = sz_val
                continue
            ar_val = parse_archetype_tag(part, rules)
            if ar_val is not None:
                archetype_code = ar_val
                continue
            fc_val = parse_faction_tag(part, rules)
            if fc_val is not None:
                faction = fc_val
                continue
            unknown_tags.add(part)

        if size_spec and size_spec[0] == "BAND":
            used_size_bands.append(size_spec[1])

        for base, rec in sorted(items.items()):
            if "card" not in rec or "model" not in rec:
                missing_pairs.append({
                    "folder": str(folder.relative_to(input_dir)),
                    "base": base,
                    "has_card": "card" in rec,
                    "has_model": "model" in rec,
                })
                continue
            records.append({
                "base": base,
                "folder": str(folder.relative_to(input_dir)) if folder != input_dir else ".",
                "card_file": rec["card"],
                "model_file": rec["model"],
                "star": star if star is not None else 1,
                "size_spec": size_spec,
                "archetype_code": archetype_code,
                "faction": faction or "ĐỒNG BẰNG",
            })

    dynamic_size_ranges = compute_dynamic_size_ranges(used_size_bands, rules)

    seed = args.seed
    if seed == 0:
        digest = hashlib.sha256(str(input_dir.relative_to(repo_root)).encode("utf-8")).hexdigest()
        seed = int(digest[:8], 16)
    rng = random.Random(seed)

    pack_slug = args.pack_slug.strip()
    if not pack_slug:
        src_name = input_dir.parent.name if input_dir.name.lower() == "formatted" else input_dir.name
        pack_slug = re.sub(r"_?creatures?$", "", norm_key(src_name)) or "pack"

    arch_by_code = {a["code"]: a for a in rules["archetypes"]}
    all_archetypes = rules["archetypes"]
    entries = []
    preview_rows = []
    used_codes = set()

    for rec in records:
        base = rec["base"]
        base_slug = norm_key(base)
        code = f"custom_{pack_slug}_{base_slug}"
        if code in used_codes:
            code = f"{code}_{rec['star']}s"
        used_codes.add(code)
        creature_code = f"{code}_unit"
        sprite_key = f"img_{code}"

        display_name = names_map.get(base) or names_map.get(base_slug) or base.replace("_", " ").title()
        star = rec["star"]
        rarity = rules["rarities"][str(star)]
        faction = rec["faction"]

        size_spec = rec["size_spec"]
        if size_spec is None:
            size_label = "AUTO"
            scale_level = rng.randint(6, 12)
        elif size_spec[0] == "FIXED":
            size_label = f"LV{size_spec[1]}"
            scale_level = int(size_spec[1])
        else:
            band = size_spec[1]
            lo, hi = dynamic_size_ranges[band]
            size_label = f"{band}({lo}-{hi})"
            scale_level = rng.randint(lo, hi)

        if rec["archetype_code"] and rec["archetype_code"] in arch_by_code:
            arch = arch_by_code[rec["archetype_code"]]
            arch_source = "folder"
        else:
            arch = rng.choice(all_archetypes)
            arch_source = "random"

        hp, atk, dv, budget, target_budget = generate_stats(arch, star, rules, rng)

        card_res = "res://" + rec["card_file"].relative_to(client_dir).as_posix()
        model_res = "res://" + rec["model_file"].relative_to(client_dir).as_posix()

        entry = {
            "card": {
                "artworkKey": code,
                "artworkPath": card_res,
                "cardType": "CREATURE",
                "code": code,
                "creatureCode": creature_code,
                "description": rules["defaults"]["description"],
                "effect": {"target": "EMPTY_LAND"},
                "name": display_name,
                "power": atk,
                "rarity": rarity,
            },
            "creature": {
                "animAttack": rules["defaults"]["anim_variant"],
                "animBuff": rules["defaults"]["anim_variant"],
                "animDeath": rules["defaults"]["anim_variant"],
                "animHit": rules["defaults"]["anim_variant"],
                "animIdle": rules["defaults"]["anim_variant"],
                "animSkillCast": rules["defaults"]["anim_variant"],
                "animSkillReady": rules["defaults"]["anim_variant"],
                "animSummon": rules["defaults"]["anim_variant"],
                "artworkPath": model_res,
                "baseAtk": atk,
                "baseDef": dv,
                "baseHp": hp,
                "code": creature_code,
                "faction": faction,
                "modelScaleLevel": scale_level,
                "name": display_name,
                "passiveCode": rules["defaults"]["passiveCode"],
                "passiveDescription": "",
                "passiveName": "",
                "passiveSpec": {},
                "rarity": rarity,
                "skillCode": rules["defaults"]["skillCode"],
                "skillCondition": rules["defaults"]["skillCondition"],
                "skillDescription": "",
                "skillName": "",
                "skillSpec": {},
                "spriteKey": sprite_key,
            },
        }
        entries.append(entry)
        preview_rows.append({
            "base": base,
            "code": code,
            "name": display_name,
            "faction": faction,
            "star": star,
            "size": size_label,
            "scale_level": scale_level,
            "archetype": arch["code"],
            "archetype_source": arch_source,
            "hp": hp,
            "atk": atk,
            "def": dv,
            "budget": budget,
            "target_budget": target_budget,
            "card_file": str(rec["card_file"]),
            "model_file": str(rec["model_file"]),
        })

    print(f"=== Card War Creature Importer ({'DRY-RUN' if not args.apply else 'APPLY'}) ===")
    print(f"Input      : {input_dir}")
    print(f"Pack slug  : {pack_slug} | Default faction: {default_faction or '(none)'} | Seed: {seed}")
    print(f"Size bands : {dynamic_size_ranges}")
    print(f"Pairs found: {len(records)} | Missing pairs: {len(missing_pairs)} | Unknown folder tags: {sorted(unknown_tags)}")
    if missing_pairs:
        print("\n[WARN] Missing card/model pairs:")
        for mp in missing_pairs:
            print(f"  - {mp['folder']}/{mp['base']} (card={mp['has_card']}, model={mp['has_model']})")
    if unknown_tags:
        print(f"\n[WARN] Unknown folder tags (resolve via --tag-overrides or rules.json): {sorted(unknown_tags)}")

    print("")
    for r in preview_rows:
        print(
            f"  {r['star']}★ | {r['faction']:8s} | {r['size']:10s} Lv{r['scale_level']:2d} | "
            f"{r['archetype']:12s}({r['archetype_source']:6s}) | "
            f"HP={r['hp']:3d} ATK={r['atk']:2d} DEF={r['def']:2d} (B={r['budget']:3d}/{r['target_budget']:3d}) | "
            f"{r['base']} -> {r['name']}"
        )

    if args.json_out:
        summary = {
            "pack_slug": pack_slug,
            "default_faction": default_faction,
            "size_bands": dynamic_size_ranges,
            "missing_pairs": missing_pairs,
            "unknown_tags": sorted(unknown_tags),
            "rows": preview_rows,
        }
        Path(args.json_out).write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")

    if not args.apply:
        return

    if not entries:
        sys.exit("[ERROR] No complete creature pairs to import.")

    # 1. Update custom_cards_bundle.json
    existing = json.loads(bundle_path.read_text(encoding="utf-8")) if bundle_path.exists() else []
    new_codes = {e["card"]["code"] for e in entries}
    merged = [e for e in existing if e.get("card", {}).get("code") not in new_codes] + entries
    bundle_path.write_text(json.dumps(merged, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")

    # 2. Write Flyway migration V<next>__add_<pack_slug>_creatures.sql
    next_v = next_migration_version(migration_dir)
    mig_file = migration_dir / f"V{next_v}__add_{pack_slug}_creatures.sql"
    sql_lines = [
        f"-- V{next_v}: Seed {len(entries)} {pack_slug} custom creatures & cards",
        "",
        "INSERT INTO creature_definitions (",
        "    code, name, faction, base_hp, base_atk, base_def, rarity, sprite_key,",
        "    passive_code, passive_name, passive_description, passive_spec,",
        "    skill_code, skill_name, skill_description, skill_condition, skill_spec,",
        "    artwork_path, model_scale_level,",
        "    anim_idle, anim_attack, anim_hit, anim_death,",
        "    anim_skill_ready, anim_skill_cast, anim_summon, anim_buff,",
        "    is_custom",
        ") VALUES",
    ]
    cr_vals = []
    for e in entries:
        cr = e["creature"]
        cr_vals.append(
            "    ("
            f"'{sql_esc(cr['code'])}', '{sql_esc(cr['name'])}', '{sql_esc(cr['faction'])}', "
            f"{cr['baseHp']}, {cr['baseAtk']}, {cr['baseDef']}, '{sql_esc(cr['rarity'])}', '{sql_esc(cr['spriteKey'])}', "
            "'NONE', '', '', '{}'::jsonb, "
            "'NONE', '', '', 'ALWAYS', '{}'::jsonb, "
            f"'{sql_esc(cr['artworkPath'])}', {cr['modelScaleLevel']}, "
            "1, 1, 1, 1, 1, 1, 1, 1, TRUE)"
        )
    sql_lines.append(",\n".join(cr_vals))
    sql_lines += [
        "ON CONFLICT (code) DO UPDATE SET",
        "    name = EXCLUDED.name, faction = EXCLUDED.faction,",
        "    base_hp = EXCLUDED.base_hp, base_atk = EXCLUDED.base_atk, base_def = EXCLUDED.base_def,",
        "    rarity = EXCLUDED.rarity, sprite_key = EXCLUDED.sprite_key,",
        "    passive_code = EXCLUDED.passive_code, passive_name = EXCLUDED.passive_name,",
        "    passive_description = EXCLUDED.passive_description, passive_spec = EXCLUDED.passive_spec,",
        "    skill_code = EXCLUDED.skill_code, skill_name = EXCLUDED.skill_name,",
        "    skill_description = EXCLUDED.skill_description, skill_condition = EXCLUDED.skill_condition,",
        "    skill_spec = EXCLUDED.skill_spec, artwork_path = EXCLUDED.artwork_path,",
        "    model_scale_level = EXCLUDED.model_scale_level,",
        "    anim_idle = EXCLUDED.anim_idle, anim_attack = EXCLUDED.anim_attack,",
        "    anim_hit = EXCLUDED.anim_hit, anim_death = EXCLUDED.anim_death,",
        "    anim_skill_ready = EXCLUDED.anim_skill_ready, anim_skill_cast = EXCLUDED.anim_skill_cast,",
        "    anim_summon = EXCLUDED.anim_summon, anim_buff = EXCLUDED.anim_buff,",
        "    is_custom = TRUE;",
        "",
        "INSERT INTO card_definitions (",
        "    code, name, card_type, energy_cost, power, effect_json, rarity, artwork_key, artwork_path, description, is_custom",
        ") VALUES",
    ]
    cd_vals = []
    for e in entries:
        c = e["card"]
        eff_json = json.dumps({"target": "EMPTY_LAND", "creatureCode": c["creatureCode"]}, ensure_ascii=False)
        cd_vals.append(
            "    ("
            f"'{sql_esc(c['code'])}', '{sql_esc(c['name'])}', 'CREATURE', 0, {c['power']}, "
            f"'{sql_esc(eff_json)}'::jsonb, '{sql_esc(c['rarity'])}', '{sql_esc(c['artworkKey'])}', "
            f"'{sql_esc(c['artworkPath'])}', '{sql_esc(c['description'])}', TRUE)"
        )
    sql_lines.append(",\n".join(cd_vals))
    sql_lines += [
        "ON CONFLICT (code) DO UPDATE SET",
        "    name = EXCLUDED.name, power = EXCLUDED.power, effect_json = EXCLUDED.effect_json,",
        "    rarity = EXCLUDED.rarity, artwork_key = EXCLUDED.artwork_key,",
        "    artwork_path = EXCLUDED.artwork_path, description = EXCLUDED.description,",
        "    is_custom = TRUE, updated_at = NOW();",
        "",
        "INSERT INTO player_cards (id, player_id, card_code, quantity)",
        "SELECT gen_random_uuid(), p.player_id, c.code, 3",
        "FROM player_progression p CROSS JOIN card_definitions c",
        f"WHERE c.code LIKE 'custom_{sql_esc(pack_slug)}_%'",
        "  AND NOT EXISTS (SELECT 1 FROM player_cards pc WHERE pc.player_id = p.player_id AND pc.card_code = c.code);",
        "",
        "INSERT INTO player_creatures (id, player_id, creature_code, level)",
        "SELECT gen_random_uuid(), p.player_id, cr.code, 1",
        "FROM player_progression p CROSS JOIN creature_definitions cr",
        f"WHERE cr.code LIKE 'custom_{sql_esc(pack_slug)}_%_unit'",
        "  AND NOT EXISTS (SELECT 1 FROM player_creatures pcr WHERE pcr.player_id = p.player_id AND pcr.creature_code = cr.code);",
        "",
    ]
    mig_file.write_text("\n".join(sql_lines), encoding="utf-8")

    print(f"\n[OK] Updated bundle : {bundle_path}")
    print(f"[OK] Created Flyway : {mig_file}")


if __name__ == "__main__":
    main()
