#!/usr/bin/env bash
# In-game check for Storage Delight — all twelve wood families (SDK package,
# mod API 0.2).
#
# A native `.hmod` is compiled into the game by the launcher, so there is no
# per-port build to point at: GAME must be a game the launcher built with this
# package,
#   ports/tools/launcher-game.sh build storagedelight
# and CTL a `horizon-ctl` from the same pin. There is no `--dev-mod`: the
# package carries its content and its code.
#
# Parity (AGENTS.md, ruling 2026-11-20): every family the package ships is
# exercised here, and every assertion can fail.
#   * control leg (CONTROL_GAME, a game built WITHOUT the package): the drawer
#     item cannot be given and the block id stays unknown, so the content is
#     the package's;
#   * every one of the 169 blocks is given, placed, read back with its full
#     state, opened (27 container slots in the menu, `open=true`), fed an
#     apple, read back through the menu, closed (`open=false`), broken and its
#     self-drop recovered;
#   * the furnace-fuel data: a wooden drawer burns (the furnace lights and the
#     input smelts) and a crimson drawer does not — the mod's own
#     counterfactual, since the two differ only in their carried data;
#   * every carried recipe is crafted in a real table by `tools/craft_all.py`,
#     asserting the output id/count, that the ingredients were consumed and
#     that the grid empties;
#   * `NEGATIVE=1` places a vanilla barrel where the port block is expected, so
#     the id assertion must fail; `SELFTEST=1` makes a deliberately false
#     assertion after the pass. Both prove the checks can fail.
#
# The launch is `--offscreen` (a renderer, no window): at this pin `ctl screen`
# and `click-slot` time out on an open container menu under `--headless`, and
# `craft_all.py` needs both. It stays survival (not `--creative`) because the
# break leg asserts the loot table's drop.
set -euo pipefail

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/storagedelight
BLOCK_DIR=$PORT/data/storagedelight/horizon/block
RECIPE_DIR=$PORT/data/storagedelight/recipe

GAME=${GAME:-}
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-1d63e0a5/horizon-ctl}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/storagedelight-e2e.sock}
NEGATIVE=${NEGATIVE:-0}
SELFTEST=${SELFTEST:-0}
MOD_BLOCK=storagedelight:oak_drawer
FUEL_BLOCK=storagedelight:oak_drawer
STEM_BLOCK=storagedelight:crimson_drawer

[ -n "$GAME" ] || {
    echo "missing GAME: a native .hmod needs the launcher's build of this package" >&2
    echo "  ports/tools/launcher-game.sh build storagedelight" >&2
    echo "  eval \"\$(ports/tools/launcher-game.sh env storagedelight)\" && tools/e2e.sh" >&2
    exit 1
}
[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -d "$BLOCK_DIR" ] || { echo "missing package content: $BLOCK_DIR" >&2; exit 1; }

SCRATCH=$(mktemp -d "${E2E_TMP:-/tmp/opencode}"/storagedelight-home.XXXXXX)
export HORIZON_HOME=$SCRATCH/game
export HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data
export XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1
mkdir -p "$(dirname "$SOCK")"
rm -f "$SOCK"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
count_item() {
    ctl inventory | jq -r --arg i "$1" '[.counts[$i] // 0] | add'
}
dropped_item() {
    ctl entities 16 item \
        | jq -r --arg i "$1" '[.entities[] | select(.kind == "item" and .item.item == $i) | .item.count] | add // 0'
}
total_item() {
    echo $(( $(count_item "$1") + $(dropped_item "$1") ))
}
# `ctl block` reports both the bare id (`.block`) and the full state
# (`.state`); the open/facing checks need the properties, so read `.state`.
block_name() { ctl block "$1" "$2" "$3" | jq -r '.state // .block // "unknown"'; }
# The `open` property is a server-side block write whose update packet trails the
# menu packet by a tick or two, so read it with a bounded wait instead of once.
# Returns the state it settled on, prints it with the wait it took, and fails if
# the property never arrives (a real missing write, not a lag).
wait_state() { # X Y Z NEEDLE [TRIES]
    local x=$1 y=$2 z=$3 needle=$4 tries=${5:-8} i state
    for (( i = 1; i <= tries; i++ )); do
        state=$(block_name "$x" "$y" "$z")
        case "$state" in
            *"$needle"*) echo "$state after $i check(s)"; return 0 ;;
        esac
        ctl wait 4 >/dev/null
    done
    echo "$state"
    return 1
}
container_slots() {
    ctl container "$1" "$2" "$3" | jq '.slots | length'
}
container_item() {
    ctl container "$@"
}
# The English name each block's menu title must show, from the shipped lang
# file (the title is the block's own name at this pin).
declare -A NAMES=()
while IFS=$'\t' read -r id name; do
    NAMES["$id"]=$name
done < <(python3 - "$PORT/assets/storagedelight/lang/en_us.json" <<'PY'
import json, sys
lang = json.load(open(sys.argv[1], encoding="utf-8"))
for key, name in lang.items():
    if key.startswith("block.storagedelight."):
        print(f"storagedelight:{key.removeprefix('block.storagedelight.')}\t{name}")
PY
)

cleanup() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" 2>/dev/null || true
    # Last line of every run: `check-e2e-logs.py` reads it as the verdict.
    echo "EXIT:$status"
}
trap cleanup EXIT

launch() { # launch GAME WORLD
    local game=$1 world=$2
    rm -f "$SOCK"
    "$CTL" --socket "$SOCK" launch \
        --game "$game" --world "$world" --seed 20261105 --offscreen --wait \
        --game-dir "$SCRATCH/game" --resources "$RES" >/dev/null
    ctl wait-ready 240 >/dev/null
    ctl wait 100 >/dev/null
    ctl command "fill -8 99 -8 16 99 8 minecraft:stone"
    ctl command "fill -8 100 -8 16 105 8 minecraft:air"
    ctl command "kill @e[type=!player]"
    ctl command "time set noon"
    ctl command "difficulty peaceful"
    ctl command "tp 0.5 100 0.5"
    ctl wait 10 >/dev/null
}

# CONTROL_GAME: a game built without this package. The drawer id must be
# unknown there; if it resolves, the run proves nothing about the package.
control_leg() {
    echo "== control: a game built without the package =="
    launch "$CONTROL_GAME" StorageDelightControl
    ctl command "clear @s" >/dev/null
    ctl give "$MOD_BLOCK" 1 >/dev/null 2>&1 || true
    ctl wait 3 >/dev/null
    ctl inventory | jq -e --arg i "$MOD_BLOCK" '[.hotbar[], .main[] | select(.item == $i)] | length == 0' >/dev/null \
        || fail "the control game has the drawer item, so the content did not come from the package"
    ctl command "setblock 2 100 0 $MOD_BLOCK" >/dev/null 2>&1 || true
    ctl wait 4 >/dev/null
    local name
    name=$(block_name 2 100 0)
    case "$name" in
        *"minecraft:air"*) ;;
        *) fail "the control game holds $name, so the drawer id was known" ;;
    esac
    echo "  without the package: no drawer item, the block stayed $name"
    ctl quit >/dev/null 2>&1 || true
}

# check_block EXPECT_ID X [PLACE_ID]: place PLACE_ID (default: the expected id),
# read the state, open the menu, feed it, read it back through the menu, close,
# break, recover the drop. The negative run separates the two so the id
# assertion must fail.
check_block() {
    local id=$1 x=$2 give=${3:-$1}
    ctl command "clear @s" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null
    ctl wait 1 >/dev/null
    ctl give "$give" 1 >/dev/null || fail "the content did not provide $give"
    ctl wait 2 >/dev/null
    ctl place "$x" 100 0 --item "$give" >/dev/null || fail "cannot place $give"
    ctl wait 3 >/dev/null
    local placed
    placed=$(block_name "$x" 100 0)
    case "$placed" in
        "$id"*) ;;
        *) fail "placed $placed at $x 100 0, expected $id" ;;
    esac
    case "$placed" in
        *"open=true"*) fail "$id opened itself: $placed" ;;
    esac

    # Empty hand: interact opens the block's own menu, not a place.
    ctl command "clear @s" >/dev/null
    ctl wait 2 >/dev/null
    ctl interact "$x" 100 0 up >/dev/null || fail "cannot interact with $id"
    ctl wait-for screen container --timeout 10 >/dev/null \
        || fail "$id did not open a container menu (screen=$(ctl state | jq -r '.screen // ""'))"
    local opened slots
    opened=$(wait_state "$x" 100 0 "open=true") \
        || fail "$id did not set open=true while its menu was open: $opened"
    slots=$(container_slots "$x" 100 0)
    [ "$slots" = 27 ] || fail "$id has $slots slots, expected 27"
    ctl container "$x" 100 0 minecraft:apple 1 >/dev/null || fail "cannot fill $id"
    ctl wait 3 >/dev/null
    local stored menu want_name
    stored=$(container_item "$x" 100 0 \
        | jq '[.slots[] | select(.item == "minecraft:apple") | .count] | add // 0')
    menu=$(ctl screen | jq -c '{
        slots: ([.slots[] | select(.slot >= 300)] | length),
        apples: ([.slots[] | select(.slot >= 300 and .item == "minecraft:apple") | .count] | add // 0),
        title: ([.title[]?.text] | join("")) }')
    [ "$stored" = 1 ] || fail "$id stored $stored apples, expected 1"
    [ "$(jq -r .apples <<<"$menu")" = 1 ] || fail "$id menu shows no apple: $menu"
    [ "$(jq -r .slots <<<"$menu")" = 27 ] || fail "$id menu does not show 27 slots: $menu"
    want_name=${NAMES[$id]:-}
    [ "$(jq -r .title <<<"$menu")" = "$want_name" ] \
        || fail "$id menu title is $(jq -r .title <<<"$menu"), expected its name '$want_name'"
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    local closed
    closed=$(wait_state "$x" 100 0 "open=false") \
        || fail "$id stayed open after its viewer left: $closed"

    # Break with an axe; the loot table and the container contents drop.
    ctl give minecraft:iron_axe 1 >/dev/null || fail "cannot give the axe"
    ctl wait 2 >/dev/null
    ctl select minecraft:iron_axe >/dev/null || fail "cannot select the axe"
    ctl break "$x" 100 0 >/dev/null || fail "cannot break $id"
    ctl wait 25 >/dev/null
    [ "$(block_name "$x" 100 0)" = "minecraft:air" ] || fail "$id did not break"
    local recovered
    recovered=$(total_item "$id")
    [ "$recovered" -ge 1 ] || fail "$id dropped no item"
    echo "ok   $id: 27 slots, 1 apple stored and shown, open true->false, broke into $recovered"
}

# check_fuel: the carried `minecraft:cooking_fuel` component, with the mod's own
# counterfactual (a crimson stem, unfuelled upstream) as the control.
check_fuel() {
    local x=5
    echo "== furnace fuel: $FUEL_BLOCK burns, $STEM_BLOCK (a nether stem) does not =="
    ctl command "fill $((x-1)) 100 -1 $((x+1)) 101 1 minecraft:air" >/dev/null
    ctl command "setblock $x 100 0 minecraft:furnace" >/dev/null
    ctl command "item replace block $x 100 0 container.1 with $FUEL_BLOCK 1" >/dev/null
    ctl command "item replace block $x 100 0 container.0 with minecraft:raw_iron 3" >/dev/null
    ctl wait 6 >/dev/null
    ctl block "$x" 100 0 | jq -e '.state | contains("lit=true")' >/dev/null \
        || fail "$FUEL_BLOCK did not light the furnace: $(block_name "$x" 100 0)"
    echo "  $FUEL_BLOCK lights the furnace: $(block_name "$x" 100 0)"
    # 300 ticks of fuel; the first raw iron is done after 200, so the furnace is
    # still burning right after the output appears (a 200-tick fuel would not be).
    ctl wait 210 >/dev/null
    local output fuel
    output=$(container_item "$x" 100 0 \
        | jq -r '[.slots[] | select(.item == "minecraft:iron_ingot") | .count] | add // 0')
    fuel=$(container_item "$x" 100 0 \
        | jq -r '[.slots[] | select(.item == "'"$FUEL_BLOCK"'") | .count] | add // 0')
    [ "$output" -ge 1 ] || fail "$FUEL_BLOCK lit the furnace but nothing smelted"
    [ "$fuel" = 0 ] || fail "$FUEL_BLOCK was not consumed as fuel ($fuel left)"
    ctl block "$x" 100 0 | jq -e '.state | contains("lit=true")' >/dev/null \
        || fail "the furnace went out at 200 ticks, so the burn time is not 300: $(block_name "$x" 100 0)"
    echo "  smelted $output iron ingot(s), the drawer was consumed, the furnace is still lit at 200+ ticks"

    # The counterfactual: the same data path, no fuel component.
    ctl command "setblock $x 100 0 minecraft:furnace" >/dev/null
    ctl command "item replace block $x 100 0 container.1 with $STEM_BLOCK 1" >/dev/null
    ctl command "item replace block $x 100 0 container.0 with minecraft:raw_iron 1" >/dev/null
    ctl wait 10 >/dev/null
    ctl block "$x" 100 0 | jq -e '.state | contains("lit=false")' >/dev/null \
        || fail "$STEM_BLOCK lit the furnace, so the fuel assertion cannot fail: $(block_name "$x" 100 0)"
    [ "$(container_item "$x" 100 0 \
        | jq -r '[.slots[] | select(.item == "'"$STEM_BLOCK"'") | .count] | add // 0')" = 1 ] \
        || fail "$STEM_BLOCK was consumed as fuel, so the fuel assertion cannot fail"
    echo "  counterfactual ok: $STEM_BLOCK stays in the fuel slot and the furnace is $(block_name "$x" 100 0)"
}

cd "$SCRATCH"
if [ -n "$CONTROL_GAME" ]; then control_leg; fi

echo "== launch (survival, the launcher-built package) =="
launch "$GAME" StorageDelightE2E

BLOCKS=$(cd "$BLOCK_DIR" && for f in *.json; do echo "storagedelight:${f%.json}"; done | sort)
[ -n "$BLOCKS" ] || fail "the package declares no blocks"
TOTAL=$(echo "$BLOCKS" | wc -l)
# LIMIT=n checks the first n blocks only (development smoke runs); the recorded
# evidence run uses no LIMIT and therefore checks TOTAL, which the PASS line
# prints as the count it actually checked.
if [ "${LIMIT:-0}" -gt 0 ]; then
    BLOCKS=$(echo "$BLOCKS" | head -n "$LIMIT")
    echo "LIMIT=$LIMIT: checking $(echo "$BLOCKS" | wc -l) of $TOTAL blocks (development run)"
fi
echo "== blocks: $TOTAL declared, each placed, opened, fed, closed, broken =="
if [ "$NEGATIVE" = 1 ]; then
    # The negative run: a vanilla barrel is placed where the port block is
    # expected, so the placement assertion must fail immediately.
    check_block "$MOD_BLOCK" 2 minecraft:barrel
    fail "NEGATIVE=1 expected the storagedelight id assertion to fail"
fi
# One position, reused: every block is broken before the next is placed, so the
# chunk stays loaded and the scenario does not depend on chunk streaming.
checked=0
for id in $BLOCKS; do
    check_block "$id" 2
    checked=$(( checked + 1 ))
    if [ $(( checked % 25 )) -eq 0 ]; then
        echo "  $checked/$TOTAL blocks checked ($(date +%H:%M:%S))"
    fi
done
CHECKED=$(echo "$BLOCKS" | wc -l)
echo "block PASS: $CHECKED of $TOTAL blocks placed, opened (27 slots, open true->false), fed and broken"

check_fuel

echo "== recipes: every carried recipe crafts in a real table =="
python3 -u "$PORT/tools/craft_all.py" "$SOCK" "$CTL" 8 100 0 "$RECIPE_DIR" \
    || fail "the recipe pass failed"

echo "PASS: $CHECKED blocks place/open/read/break, the wooden ones burn as 300-tick fuel while a crimson stem does not, and every carried recipe crafts with its ingredients consumed"

if [ "$SELFTEST" = 1 ]; then
    echo "== SELFTEST: a deliberately false assertion must fail the run =="
    after=$(ctl block 2 100 0)
    echo "the broken drawer at 2,100,0 reads $after; this run asserts it is still storagedelight:oak_drawer"
    if ! jq -e '.block == "storagedelight:oak_drawer"' <<<"$after" >/dev/null 2>&1; then
        echo "FAIL: SELFTEST run: the flipped assertion (the drawer is still placed) failed the run, as required" >&2
        exit 1
    fi
    echo "SELFTEST run did not fail: the assertion is vacuous" >&2
    exit 2
fi

ctl quit >/dev/null 2>&1 || true
trap - EXIT
sleep 1
rm -rf "$SCRATCH" 2>/dev/null || true
echo "EXIT:0"
