#!/usr/bin/env python3
"""Generate the Storage Delight content tree (all twelve wood families).

Upstream is Storage Delight 26.07.01-1.21.11 (axperty/storagedelight, MIT).
The blockstates, models, item definitions, textures, recipes, advancements,
loot tables and lang names are the upstream mod's own MIT assets, rewritten
here into the 26.3 formats the pinned Horizon content loader reads.

The output is the package root's `assets/` and `data/` (the SDK layout: one flat
`.hmod` carries content and code):

* the block list and the creative-tab order come from upstream's
  `BlockRegistry.java` / `CreativeTabRegistry.java` and are cross-checked
  against `src/runtime.rs`'s `BLOCKS`, which is the port's source of truth;
  a drift fails the generator instead of shipping a partial tree;
* blockstates gain the template barrel's `facing=up`/`facing=down` variants
  (upstream's blocks are horizontal-only, but `minecraft:barrel`'s placement
  can face vertically);
* the convention ingredient `#c:glass_panes` becomes
  `#storagedelight:glass_panes`, a tag generated over 26.3's 17 vanilla panes
  (`c:` tags are absent from the prepared jars);
* `neoforge:conditions` (a loader key with no 26.3 counterpart) is dropped;
  the one recipe that carries it, `pale_oak_cabinet`, is carried
  unconditionally so the block stays obtainable;
* JSON files with a UTF-8 BOM are rewritten without one;
* `data/storagedelight/horizon/block/*.json` declares each block from the
  `minecraft:barrel` template (27-slot container, block entity, `facing` and
  `open` states) with upstream's furnace-fuel data map as the item's
  `minecraft:cooking_fuel` component (300 ticks: the 141 wooden blocks;
  crimson/warped stems are not fuel upstream and stay unfuelled);
* a creative tab, mineable/axe tag and self-drop loot tables are generated for
  the loader.

Usage:
    python3 tools/gen_content.py --upstream ../_shared/upstream/storagedelight
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MOD_ID = "storagedelight"
TEMPLATE = "minecraft:barrel"
UPSTREAM = Path("src/main/resources")
ASSETS = UPSTREAM / "assets" / MOD_ID
DATA = UPSTREAM / "data" / MOD_ID
BLOCK_REGISTRY = Path(
    "src/main/java/com/axperty/storagedelight/registry/BlockRegistry.java"
)
TAB_REGISTRY = Path(
    "src/main/java/com/axperty/storagedelight/registry/CreativeTabRegistry.java"
)
FUEL_MAP = Path("src/main/resources/data/neoforge/data_maps/item/furnace_fuels.json")

# `BlockBehaviour.Properties.ofFullCopy(Blocks.BARREL)`: 2.5 hardness, 2.5 blast
# resistance.
BARREL_HARDNESS = 2.5
BARREL_RESISTANCE = 2.5

# The upstream data map's value for every wooden block. Crimson and warped are
# nether stems: the map leaves them out, so they stay unfuelled.
WOOD_BURN_TIME = 300

GLASS_PANES = [
    "minecraft:glass_pane",
    "minecraft:white_stained_glass_pane",
    "minecraft:orange_stained_glass_pane",
    "minecraft:magenta_stained_glass_pane",
    "minecraft:light_blue_stained_glass_pane",
    "minecraft:yellow_stained_glass_pane",
    "minecraft:lime_stained_glass_pane",
    "minecraft:pink_stained_glass_pane",
    "minecraft:gray_stained_glass_pane",
    "minecraft:light_gray_stained_glass_pane",
    "minecraft:cyan_stained_glass_pane",
    "minecraft:purple_stained_glass_pane",
    "minecraft:blue_stained_glass_pane",
    "minecraft:brown_stained_glass_pane",
    "minecraft:green_stained_glass_pane",
    "minecraft:red_stained_glass_pane",
    "minecraft:black_stained_glass_pane",
]

# The two upstream inconsistencies this port fixes (recorded in notes.md under
# "Upstream defects fixed"): `pale_oak_cabinet` is registered but has no
# translation key and no furnace-fuel entry, while its 168 siblings do.
LANG_FIXES = {"block.storagedelight.pale_oak_cabinet": "Pale Oak Cabinet"}

CONTAINER_KEYS = [
    "container.storagedelight.drawer",
    "container.storagedelight.drawer_door",
    "container.storagedelight.drawer_books",
    "container.storagedelight.glass_cabinet",
    "container.storagedelight.cabinet_variant",
    "container.storagedelight.bookshelf_door",
    "container.storagedelight.small_drawers",
    "container.storagedelight.cabinet_countertop",
    "container.storagedelight.cabinet",
    "itemGroup.storagedelight",
]


def read_json(path: Path):
    """Read a JSON file, tolerating upstream's occasional UTF-8 BOM."""
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def registry_blocks(upstream: Path) -> list[str]:
    """Every block upstream registers, in registry order."""
    text = (upstream / BLOCK_REGISTRY).read_text(encoding="utf-8")
    return re.findall(r'BLOCKS\.register\("([a-z0-9_]+)"', text)


def rust_blocks(port: Path) -> list[str]:
    """The port's own list (`src/runtime.rs`), which the glue and tests read."""
    text = (port / "src/runtime.rs").read_text(encoding="utf-8")
    match = re.search(r"pub const BLOCKS: &\[&str\] = &\[(.*?)\n\];", text, re.S)
    if not match:
        raise SystemExit("src/runtime.rs has no BLOCKS list")
    ids = re.findall(r'"(storagedelight:[a-z0-9_]+)"', match.group(1))
    return [name.split(":", 1)[1] for name in ids]


def tab_order(upstream: Path) -> list[str]:
    """The creative tab's item order, from the registry constants it names."""
    block_text = (upstream / BLOCK_REGISTRY).read_text(encoding="utf-8")
    names = dict(
        re.findall(
            r"DeferredBlock<Block> ([A-Z0-9_]+) = BLOCKS\.register\(\"([a-z0-9_]+)\"",
            block_text,
        )
    )
    tab_text = (upstream / TAB_REGISTRY).read_text(encoding="utf-8")
    order = re.findall(r"output\.accept\(BlockRegistry\.([A-Z0-9_]+)\.get\(\)\)", tab_text)
    missing = [name for name in order if name not in names]
    if missing:
        raise SystemExit(f"tab names blocks the registry does not declare: {missing}")
    return [names[name] for name in order]


def family_of(name: str) -> str:
    """The block's wood family, as `runtime::family_of` reads it (longest match)."""
    for family in sorted(
        [
            "oak", "birch", "spruce", "jungle", "acacia", "dark_oak", "mangrove",
            "cherry", "pale_oak", "bamboo", "crimson", "warped",
        ],
        key=len,
        reverse=True,
    ):
        if (
            name == family
            or name.startswith(f"{family}_")
            or name.endswith(f"_{family}")
            or f"_{family}_" in name
        ):
            return family
    raise SystemExit(f"{name} names no wood family")


def fuel_times(upstream: Path) -> dict[str, int]:
    """The upstream furnace-fuel data map: item id -> burn time."""
    data = read_json(upstream / FUEL_MAP)
    return {
        item.split(":", 1)[1]: int(fuel["burn_time"])
        for item, fuel in data["values"].items()
    }


def copy_texture(upstream: Path, texture: str, target: Path) -> None:
    source = upstream / ASSETS / "textures" / f"{texture}.png"
    if not source.is_file():
        raise SystemExit(f"missing upstream texture: {source}")
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)


def blockstate_with_vertical_facings(blockstate: dict) -> dict:
    """Add the template barrel's up/down variants to upstream's 4x2 blockstate."""
    variants = blockstate["variants"]
    if len(variants) != 8:
        raise SystemExit(f"expected 8 horizontal variants, got {len(variants)}")
    for open_value in ("false", "true"):
        model = variants[f"facing=north,open={open_value}"]["model"]
        # Rotate the north-facing model onto the vertical faces: x=-90 (270)
        # turns north up, x=90 turns it down.
        variants[f"facing=up,open={open_value}"] = {"model": model, "x": 270}
        variants[f"facing=down,open={open_value}"] = {"model": model, "x": 90}
    return {"variants": dict(sorted(variants.items()))}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--upstream",
        type=Path,
        default=ROOT.parent / "_shared/upstream/storagedelight",
        help="the Storage Delight checkout (analysis aid, never shipped)",
    )
    args = parser.parse_args()
    upstream = args.upstream.resolve()
    if not (upstream / "gradle.properties").is_file():
        raise SystemExit(f"not a Storage Delight checkout: {upstream}")

    blocks = registry_blocks(upstream)
    ours = rust_blocks(ROOT)
    if blocks != ours:
        only_up = [b for b in blocks if b not in ours]
        only_rust = [b for b in ours if b not in blocks]
        raise SystemExit(
            "src/runtime.rs BLOCKS drifted from upstream BlockRegistry: "
            f"upstream-only {only_up[:5]}, runtime-only {only_rust[:5]}"
        )
    if len(blocks) != 169:
        raise SystemExit(f"expected 169 registered blocks, got {len(blocks)}")

    tab = tab_order(upstream)
    if sorted(tab) != sorted(blocks) or len(tab) != len(blocks):
        raise SystemExit("the creative tab and the registry disagree")

    fuels = fuel_times(upstream)
    # Upstream's data map was written before `pale_oak_cabinet`; it is pale oak
    # and every other pale-oak block burns, so it carries the same 300 ticks
    # (recorded as a fixed upstream inconsistency in notes.md).
    for block in blocks:
        if block in fuels:
            continue
        if family_of(block) in ("crimson", "warped"):
            continue  # nether stems: not fuel upstream either
        if block == "pale_oak_cabinet":
            fuels[block] = WOOD_BURN_TIME
        else:
            raise SystemExit(f"{block} is wooden but has no upstream burn time")

    content = ROOT
    assets = content / "assets" / MOD_ID
    data = content / "data" / MOD_ID

    # The tree is fully derived from upstream: drop the previous generation so a
    # removed id cannot leave a stale model or recipe behind.
    for stale in (assets, data, content / "data/minecraft/tags/block"):
        if stale.exists():
            shutil.rmtree(stale)

    # ------------------------------------------------------ assets / models
    textures: set[str] = set()
    for name in blocks:
        for suffix in ("", "_open"):
            model = read_json(upstream / ASSETS / "models/block" / f"{name}{suffix}.json")
            if model.get("parent") != "minecraft:block/cube_bottom_top":
                raise SystemExit(f"{name}{suffix}: unexpected parent {model.get('parent')!r}")
            for texture in model.get("textures", {}).values():
                if texture.startswith(f"{MOD_ID}:"):
                    textures.add(texture.split(":", 1)[1])
            write_json(assets / "models/block" / f"{name}{suffix}.json", model)

        write_json(
            assets / "models/item" / f"{name}.json",
            read_json(upstream / ASSETS / "models/item" / f"{name}.json"),
        )
        write_json(
            assets / "items" / f"{name}.json",
            read_json(upstream / ASSETS / "items" / f"{name}.json"),
        )
        write_json(
            assets / "blockstates" / f"{name}.json",
            blockstate_with_vertical_facings(
                read_json(upstream / ASSETS / "blockstates" / f"{name}.json")
            ),
        )

    for texture in sorted(textures):
        copy_texture(upstream, texture, assets / "textures" / f"{texture}.png")

    # ---------------------------------------------------------------- lang
    upstream_lang = read_json(upstream / ASSETS / "lang/en_us.json")
    keys = [f"block.{MOD_ID}.{name}" for name in blocks] + CONTAINER_KEYS
    missing = [key for key in keys if key not in upstream_lang]
    if set(missing) - set(LANG_FIXES):
        raise SystemExit(f"upstream has no name for {sorted(set(missing) - set(LANG_FIXES))}")
    write_json(
        assets / "lang/en_us.json",
        {
            key: (upstream_lang[key] if key in upstream_lang else LANG_FIXES[key])
            for key in keys
        },
    )

    # ------------------------------------------------------------- data files
    for name in blocks:
        recipe = read_json(upstream / DATA / "recipe" / f"{name}.json")
        # A loader condition has no 26.3 counterpart; the recipe is carried
        # unconditionally so the block stays obtainable.
        recipe.pop("neoforge:conditions", None)
        recipe_text = json.dumps(recipe)
        recipe_text = recipe_text.replace("#c:glass_panes", f"#{MOD_ID}:glass_panes")
        write_json(data / "recipe" / f"{name}.json", json.loads(recipe_text))

        write_json(
            data / "advancement/recipes/decorations" / f"{name}.json",
            read_json(upstream / DATA / "advancement/recipes/decorations" / f"{name}.json"),
        )
        # 26.3's loot schema: a pool's `condition` is one carrier object with
        # a `type`, not the 1.21 `conditions` list (an invalid table drops
        # nothing; the e2e caught this).
        write_json(
            data / "loot_table/blocks" / f"{name}.json",
            {
                "type": "minecraft:block",
                "pools": [
                    {
                        "condition": {"type": "minecraft:survives_explosion"},
                        "entries": [{"type": "minecraft:item", "name": f"{MOD_ID}:{name}"}],
                        "rolls": 1,
                    }
                ],
                "random_sequence": f"{MOD_ID}:blocks/{name}",
            },
        )

    # The `c:glass_panes` convention tag is absent at 26.3; name the panes.
    write_json(data / "tags/item/glass_panes.json", {"values": GLASS_PANES})

    # ------------------------------------------------- block declarations
    for name in blocks:
        declaration = {
            "template": TEMPLATE,
            "properties": {
                "hardness": BARREL_HARDNESS,
                "explosion_resistance": BARREL_RESISTANCE,
            },
            "item": True,
        }
        if name in fuels:
            declaration["components"] = {
                "minecraft:cooking_fuel": {
                    "burn_time": fuels[name],
                    "speed_multiplier": 1.0,
                }
            }
        write_json(data / "horizon/block" / f"{name}.json", declaration)

    # ------------------------------------------------------- creative tab
    write_json(
        data / "horizon/creative_tab" / f"{MOD_ID}.json",
        {
            "title": "Storage Delight",
            "icon": f"{MOD_ID}:oak_drawer",
            "items": [f"{MOD_ID}:{name}" for name in tab],
        },
    )

    # The content-drop finding: a mod block needs the tool tag to drop.
    write_json(
        content / "data/minecraft/tags/block/mineable/axe.json",
        {"values": [f"{MOD_ID}:{name}" for name in blocks]},
    )

    print(
        f"wrote {content}: {len(blocks)} blocks, {len(textures)} textures, "
        f"{len(blocks)} recipes/loot/advancements, {len(fuels)} fuels"
    )


if __name__ == "__main__":
    main()
