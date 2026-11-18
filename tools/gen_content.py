#!/usr/bin/env python3
"""Generate the Storage Delight content tree (slice 1: the oak family).

Upstream is Storage Delight 26.07.01-1.21.11 (axperty/storagedelight, MIT).
The blockstates, models, item definitions, textures, recipes, advancements,
loot tables and lang names are the upstream mod's own MIT assets, rewritten
here into the 26.3 formats the pinned Horizon content loader reads.

The output is the package root's `assets/` and `data/` (the SDK layout: one flat
`.hmod` carries content and code), not the retired `content/` folder:

* blockstates gain the template barrel's `facing=up`/`facing=down` variants
  (upstream's blocks are horizontal-only, but `minecraft:barrel`'s placement
  can face vertically);
* the convention ingredient `#c:glass_panes` becomes
  `#storagedelight:glass_panes`, a tag generated over 26.3's 17 vanilla panes
  (`c:` tags are absent from the prepared jars);
* JSON files with a UTF-8 BOM are rewritten without one;
* `data/storagedelight/horizon/block/*.json` declares each block from the
  `minecraft:barrel` template (27-slot container, block entity, `facing` and
  `open` states), and a creative tab, mineable/axe tag and self-drop loot
  tables are generated for the loader.

Usage:
    python3 tools/gen_content.py --upstream ../_shared/upstream/storagedelight
"""

from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MOD_ID = "storagedelight"
TEMPLATE = "minecraft:barrel"
UPSTREAM = Path("src/main/resources")
ASSETS = UPSTREAM / "assets" / MOD_ID
DATA = UPSTREAM / "data" / MOD_ID

# Upstream's `BlockRegistry` oak section, in registry order. `oak_pantry_cabinet`
# has assets but no registration, so it is deliberately absent.
OAK_BLOCKS = [
    "oak_drawer",
    "oak_drawer_with_door",
    "oak_drawer_with_books",
    "small_oak_drawers",
    "oak_bookshelf_with_door",
    "glass_oak_cabinet",
    "oak_cabinet_with_glass_doors",
    "oak_single_door_cabinet",
    "oak_cabinet_with_polished_deepslate_countertop",
    "oak_cabinet_with_polished_andesite_countertop",
    "oak_cabinet_with_polished_tuff_countertop",
    "oak_cabinet_with_polished_blackstone_countertop",
    "oak_cabinet_with_polished_diorite_countertop",
    "oak_cabinet_with_stone_bricks_countertop",
]

# `ChestMenu.threeRows` / barrel: 2.5 hardness and 2.5 blast resistance.
BARREL_HARDNESS = 2.5
BARREL_RESISTANCE = 2.5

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


def read_json(path: Path):
    """Read a JSON file, tolerating upstream's occasional UTF-8 BOM."""
    return json.loads(path.read_text(encoding="utf-8-sig"))


def write_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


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

    content = ROOT
    assets = content / "assets" / MOD_ID
    data = content / "data" / MOD_ID

    # ------------------------------------------------------ assets / models
    textures: set[str] = set()
    for name in OAK_BLOCKS:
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
    keys = [f"block.{MOD_ID}.{name}" for name in OAK_BLOCKS]
    keys += [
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
    write_json(assets / "lang/en_us.json", {key: upstream_lang[key] for key in keys})

    # ------------------------------------------------------------- data files
    for name in OAK_BLOCKS:
        recipe = read_json(upstream / DATA / "recipe" / f"{name}.json")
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
    for name in OAK_BLOCKS:
        write_json(
            data / "horizon/block" / f"{name}.json",
            {
                "template": TEMPLATE,
                "properties": {
                    "hardness": BARREL_HARDNESS,
                    "explosion_resistance": BARREL_RESISTANCE,
                },
                "item": True,
            },
        )

    # ------------------------------------------------------- creative tab
    write_json(
        data / "horizon/creative_tab" / f"{MOD_ID}.json",
        {
            "title": "Storage Delight",
            "icon": f"{MOD_ID}:oak_drawer",
            "items": [f"{MOD_ID}:{name}" for name in OAK_BLOCKS],
        },
    )

    # The content-drop finding: a mod block needs the tool tag to drop.
    write_json(
        content / "data/minecraft/tags/block/mineable/axe.json",
        {"values": [f"{MOD_ID}:{name}" for name in OAK_BLOCKS]},
    )

    print(
        f"wrote {content}: {len(OAK_BLOCKS)} blocks, {len(textures)} textures, "
        f"{len(OAK_BLOCKS)} recipes/loot/advancements"
    )


if __name__ == "__main__":
    main()
