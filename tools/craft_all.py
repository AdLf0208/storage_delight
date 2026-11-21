#!/usr/bin/env python3
"""Craft every carried Storage Delight recipe in a real crafting table.

Called by `tools/e2e.sh` with the running game's control socket and a recipe
directory (the port's `data/storagedelight/recipe/`, which is what the package
packs). For each `minecraft:crafting_shaped` file it:

1. reads the shipped pattern, key and result (no expectation is written here:
   the recipe file itself is the claim under test);
2. clears the inventory, gives exactly the pattern's cells of each ingredient
   and opens the harness's crafting table (grid slots 100-108 row-major,
   result 200);
3. fills the grid the way the pattern declares, one item per cell;
4. asserts the result slot shows the recipe's own `result` id and count;
5. takes the result and asserts **all three** consequences: the crafted stack
   is in the inventory, every ingredient was consumed by exactly the cells it
   filled, and the grid is empty again.

Any mismatch exits 1 with the recipe, the expectation and what was found, so a
recipe that loads but does not work (a wrong ingredient id, a lost count, a
pattern that no longer matches) fails the run.

Usage (from tools/e2e.sh):
    python3 tools/craft_all.py SOCK CTL TABLE_X TABLE_Y TABLE_Z RECIPE_DIR
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

# The one convention tag the recipes use: `#storagedelight:glass_panes` stands
# for any pane, and a plain pane is the cheapest concrete member.
TAG_ITEMS = {"#storagedelight:glass_panes": "minecraft:glass_pane"}

CRAFT_WAIT = 2


def main() -> int:
    sock, ctl, tx, ty, tz, recipe_dir = sys.argv[1:7]
    tx, ty, tz = int(tx), int(ty), int(tz)

    def run(*args: str) -> dict:
        out = subprocess.run(
            [ctl, "--socket", sock, *map(str, args)], text=True, capture_output=True
        )
        try:
            return json.loads(out.stdout)
        except json.JSONDecodeError:
            raise SystemExit(f"ctl {' '.join(map(str, args))}: {out.stdout}{out.stderr}")

    def wait(ticks: int = CRAFT_WAIT) -> None:
        run("wait", ticks)

    def screen() -> dict:
        reply = run("screen")
        if "slots" not in reply:
            raise SystemExit(f"no menu is open: {reply}")
        return reply

    def slots() -> list[dict]:
        return screen()["slots"]

    def slot_of(slot_id: int) -> dict | None:
        for slot in slots():
            if slot.get("slot") == slot_id:
                return slot
        return None

    def find(item: str) -> int:
        for slot in slots():
            if slot.get("item") == item:
                return slot["slot"]
        raise SystemExit(f"missing ingredient {item} in the inventory")

    def count(item: str) -> int:
        reply = run("inventory")
        return int(reply.get("counts", {}).get(item, 0))

    def empty_slot() -> int:
        # A hotbar slot first (0-8), then the main inventory: anything the menu
        # shows with no stack is a legal place to put the crafted result.
        for want in list(range(0, 36)):
            slot = slot_of(want)
            if slot is not None and not slot.get("item"):
                return want
        raise SystemExit("the inventory has no empty slot for the crafted result")

    recipes = sorted(Path(recipe_dir).glob("*.json"))
    if not recipes:
        raise SystemExit(f"no recipes in {recipe_dir}")

    # One table, one menu, every recipe: the grid is asserted empty after each
    # take, so nothing leaks between them.
    run("setblock", tx, ty, tz, "minecraft:air")
    run("command", f"fill {tx - 2} {ty - 1} {tz - 2} {tx + 2} {ty - 1} {tz + 2} minecraft:stone")
    run("setblock", tx, ty, tz, "minecraft:crafting_table")
    run("command", f"tp @s {tx - 0.5} {ty} {tz + 0.5}")
    wait(4)
    run("interact", tx, ty, tz)
    wait(6)
    if "slots" not in run("screen"):
        raise SystemExit("the crafting table did not open")

    failures: list[str] = []
    done = 0
    for path in recipes:
        recipe = json.loads(path.read_text(encoding="utf-8-sig"))
        name = f"storagedelight:{path.stem}"
        if recipe.get("type") != "minecraft:crafting_shaped":
            failures.append(f"{name}: unexpected recipe type {recipe.get('type')!r}")
            continue
        pattern = recipe["pattern"]
        key = recipe["key"]
        result = recipe["result"]
        want_item = result["id"]
        want_count = int(result.get("count", 1))

        # ingredient -> the cells it fills, row-major on the 3x3 grid.
        cells: dict[str, list[int]] = {}
        for row, line in enumerate(pattern):
            for col, char in enumerate(line):
                if char == " ":
                    continue
                ingredient = key[char]
                ingredient = TAG_ITEMS.get(ingredient, ingredient)
                cells.setdefault(ingredient, []).append(100 + row * 3 + col)

        run("command", "clear @s")
        for ingredient, targets in cells.items():
            run("give", ingredient, len(targets))
        wait(3)
        # The inventory before the craft: each ingredient at the count given.
        before = {ingredient: count(ingredient) for ingredient in cells}

        # Fill the grid: pick the whole stack up, right-click one into each
        # cell, then put the remainder back.
        for ingredient, targets in cells.items():
            source = find(ingredient)
            run("click-slot", source)
            for target in targets:
                run("click-slot", target, "right")
                wait(1)
            run("click-slot", source)

        shown = slot_of(200)
        got_item = shown.get("item") if shown else None
        got_count = shown.get("count") if shown else 0
        line = f"{path.stem}: {got_count}x{got_item}"
        if got_item != want_item or got_count != want_count:
            failures.append(
                f"{name}: expected {want_count}x{want_item}, result slot shows "
                f"{got_count}x{got_item}"
            )
            print(f"FAIL {line}")
            # Recover: close and reopen the table so the next recipe starts clean.
            run("close")
            wait(2)
            run("interact", tx, ty, tz)
            wait(4)
            continue

        # Take the result, put it in the inventory, and assert the three
        # consequences of a real craft.
        run("click-slot", 200)
        wait(2)
        run("click-slot", empty_slot())
        wait(2)

        after_result = count(want_item)
        if after_result < want_count:
            failures.append(
                f"{name}: took the result but the inventory has {after_result}x{want_item}"
            )
        for ingredient, targets in cells.items():
            after = count(ingredient)
            want = before[ingredient] - len(targets)
            if after != want:
                failures.append(
                    f"{name}: {ingredient} went {before[ingredient]} -> {after}, expected {want}"
                )
        leftovers = [
            s["slot"] for s in slots() if 100 <= s["slot"] <= 108 and s.get("item")
        ]
        if leftovers:
            failures.append(f"{name}: the grid still holds {leftovers}")
        done += 1
        print(f"ok   {line}, {len(cells)} ingredients consumed, grid empty", flush=True)
        if done % 25 == 0:
            print(f"  {done}/{len(recipes)} recipes crafted", flush=True)

    run("close")
    wait(2)
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        print(f"FAIL: {len(failures)} of {len(recipes)} recipes did not craft", file=sys.stderr)
        return 1
    print(f"recipe PASS: all {len(recipes)} carried recipes craft, consume their ingredients and empty the grid")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
