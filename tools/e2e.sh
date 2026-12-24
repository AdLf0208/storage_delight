#!/usr/bin/env bash
# In-game check for Storage Delight — all twelve wood families (SDK package,
# mod API 0.2).
#
# A native `.hmod` is compiled into the game by the launcher, so there is no
# per-port build to point at: GAME must be a game the launcher built with this
# package,
#   ports/tools/gh-slice.sh prepare (hosted) storagedelight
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
#   * the comparator output: a drawer's fill is its analog signal, read back
#     from a redstone wire in front of a comparator, equal to the container
#     formula computed from the slots `ctl container` shows and to a vanilla
#     barrel holding the same stacks;
#   * the `OPEN_BARREL` stat: `scoreboard objectives add opened
#     minecraft.custom:minecraft.open_barrel`, a vanilla barrel's open moves it
#     (the readout path), a placed-but-never-opened drawer does not, and a
#     drawer's two opens move it by one each;
#   * the creative search tab: a typed query filters the port's items by their
#     English names - "oak drawer" lists exactly the port's blocks whose name
#     contains it (first: the id-sorted first, every shown id the port's), and a
#     vanilla name ("apple") lists vanilla items and no storagedelight id;
#   * the creative catalog host, through the port's own client command:
#     creative_tabs carries the 169 carried ids in order, tabs_showing names the
#     mod's tab for the oak drawer, creative_search_items carries all 169, and
#     the edit_creative_mode_tab_contents lane inserts apple/stick around
#     the tab's first item in the server's built catalog only (edit on/off);
#     the on-screen marker row is blocked(no-client-catalog-rebuild) at ee172b7
#     because /reload rebuilds only the logical server's catalog;
#   * every carried recipe is crafted in a real table by `tools/craft_all.py`,
#     asserting the output id/count, that the ingredients were consumed and
#     that the grid empties;
#   * `NEGATIVE=1` places a vanilla barrel where the port block is expected, so
#     the id assertion must fail; `SELFTEST=1` makes the OPEN_BARREL assertion
#     deliberately false after the stat leg (the observed score moved, the run
#     asserts it did not), and `SELFTEST=block` the drawer-at-2,100,0 one at the
#     end. Both prove the checks can fail. `SELFTEST=creativetab` is the fast
#     family inversion: the catalog phase alone, asserting the opposite of the
#     marker order it read.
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
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-ee172b7/horizon-ctl}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.4.1}}
SOCK=${SOCK:-/tmp/opencode/storagedelight-e2e.sock}
NEGATIVE=${NEGATIVE:-0}
SELFTEST=${SELFTEST:-0}
SHOT_DIR=${SHOT_DIR:-$PORT/target/e2e-shots}
MOD_BLOCK=storagedelight:oak_drawer
CREATIVE_TAB=storagedelight:storagedelight
FUEL_BLOCK=storagedelight:oak_drawer
STEM_BLOCK=storagedelight:crimson_drawer

[ -n "$GAME" ] || {
    echo "missing GAME: a native .hmod needs the launcher's build of this package" >&2
    echo "  ports/tools/gh-slice.sh prepare (hosted) storagedelight" >&2
    echo "  eval \"\$(ports/tools/hosted workflow env (gh-slice.sh) storagedelight)\" && tools/e2e.sh" >&2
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

# check_stat: the OPEN_BARREL statistic, as upstream's useWithoutItem awards it
# and as the pin's own container path awards it for vanilla blocks. The
# scoreboard objective is the readout: `minecraft.custom:minecraft.open_barrel`
# follows every award of the stat.
STAT_OBJECTIVE=opened
stat_score() { # player
    ctl command "scoreboard players add $1 $STAT_OBJECTIVE 0" >/dev/null
    ctl command "scoreboard players get $1 $STAT_OBJECTIVE" \
        | jq -r '.chat[0] // ""' | sed -n 's/.* has \([-0-9]*\).*/\1/p'
}
check_stat() { # player
    local player=$1 x=2 barrel=2 before after placed untouched
    echo "== OPEN_BARREL stat: an open awards it, a placed drawer does not =="
    ctl command "scoreboard objectives remove $STAT_OBJECTIVE" >/dev/null 2>&1 || true
    ctl command "scoreboard objectives add $STAT_OBJECTIVE minecraft.custom:minecraft.open_barrel" >/dev/null \
        || fail "cannot add the OPEN_BARREL objective"
    # The readout path itself: a vanilla barrel's open awards the same stat.
    ctl command "setblock $barrel 100 0 minecraft:barrel" >/dev/null
    before=$(stat_score "$player")
    [ -n "$before" ] || fail "cannot read the OPEN_BARREL score"
    ctl interact $barrel 100 0 up >/dev/null || fail "cannot interact with the vanilla barrel"
    ctl wait-for screen container --timeout 10 >/dev/null || fail "the vanilla barrel did not open"
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    after=$(stat_score "$player")
    [ $((after - before)) -eq 1 ] || fail "the vanilla barrel moved OPEN_BARREL $before -> $after, expected +1"
    echo "  ok   vanilla barrel: OPEN_BARREL $before -> $after"
    ctl command "setblock $barrel 100 0 minecraft:air" >/dev/null
    # A placed drawer that is never opened: no award.
    ctl command "clear @s" >/dev/null
    ctl give "$MOD_BLOCK" 1 >/dev/null || fail "cannot give $MOD_BLOCK"
    ctl wait 2 >/dev/null
    ctl place $x 100 0 --item "$MOD_BLOCK" >/dev/null || fail "cannot place $MOD_BLOCK"
    ctl wait 10 >/dev/null
    placed=$(block_name $x 100 0)
    case "$placed" in "$MOD_BLOCK"*) ;; *) fail "placed $placed at $x 100 0, expected $MOD_BLOCK" ;; esac
    untouched=$(stat_score "$player")
    ctl wait 10 >/dev/null
    [ "$(stat_score "$player")" = "$untouched" ] \
        || fail "a drawer that was only placed moved OPEN_BARREL from $untouched"
    echo "  ok   placed, never opened: OPEN_BARREL stays $untouched"
    # Each open awards one, as vanilla's useWithoutItem does per use.
    ctl command "clear @s" >/dev/null
    ctl wait 2 >/dev/null
    before=$(stat_score "$player")
    ctl interact $x 100 0 up >/dev/null || fail "cannot interact with $MOD_BLOCK"
    ctl wait-for screen container --timeout 10 >/dev/null || fail "$MOD_BLOCK did not open"
    if [ -n "${SHOT_DIR:-}" ]; then
        mkdir -p "$SHOT_DIR"
        # The SELFTEST leg runs this too: keep its frame beside the default
        # leg's instead of overwriting it (both are read-open afterwards).
        ctl screenshot "$SHOT_DIR/storagedelight-open-menu-$SELFTEST.png" >/dev/null \
            || fail "cannot take a screenshot of the open $MOD_BLOCK menu"
        echo "  screenshot: $SHOT_DIR/storagedelight-open-menu-$SELFTEST.png"
    fi
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    after=$(stat_score "$player")
    [ $((after - before)) -eq 1 ] || fail "$MOD_BLOCK moved OPEN_BARREL $before -> $after, expected +1"
    echo "  ok   $MOD_BLOCK: OPEN_BARREL $before -> $after"
    STAT_BASELINE=$before
    ctl interact $x 100 0 up >/dev/null || fail "cannot interact with $MOD_BLOCK again"
    ctl wait-for screen container --timeout 10 >/dev/null || fail "$MOD_BLOCK did not open again"
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    [ "$(stat_score "$player")" = "$((after + 1))" ] \
        || fail "the second open did not award: $(stat_score "$player"), expected $((after + 1))"
    echo "  ok   second open: OPEN_BARREL $after -> $((after + 1))"
    # Leave the field as the block loop expects it.
    ctl give minecraft:iron_axe 1 >/dev/null || fail "cannot give the axe"
    ctl wait 2 >/dev/null
    ctl select minecraft:iron_axe >/dev/null || fail "cannot select the axe"
    ctl break $x 100 0 >/dev/null || fail "cannot break $MOD_BLOCK"
    ctl wait 25 >/dev/null
}

# check_comparator: a container's fill is its analog output, as vanilla's
# `getAnalogOutputSignal` gives it. A comparator faces the block it reads
# (facing points at its input) and a redstone wire one step in front carries
# its output; the wire's `power` state is the value read back.
wire_power() { # X Y Z
    ctl block "$1" "$2" "$3" | jq -r '.state // ""' \
        | sed -n 's/.*power=\([0-9]\{1,2\}\).*/\1/p'
}
# The vanilla container signal of the container at X Y Z, from the slots
# `ctl container` reads back: floor(14 * sum(count / max) / slots) + (stored ? 1 : 0)
# (`AbstractContainerMenu.getRedstoneSignalFromContainer`; the harness stores
# apples, whose max stack is 64, in a 27-slot container).
container_signal() {
    ctl container "$1" "$2" "$3" | jq -r '
        ([.slots[]? | select((.count // 0) > 0) | (.count / 64)] | add // 0) as $filled
        | (($filled / 27) | if . > 1 then 1 else . end) as $fill
        | (($fill * 14) | floor) + (if $filled > 0 then 1 else 0 end)'
}
# poke X: re-place the wire in front of the comparator. A comparator computes
# only when a neighbour changes (the pin's own redstone test says so), and a
# bare setblock of the comparator itself tells it nothing.
poke() {
    ctl command "setblock $(( $1 + 2 )) 100 0 minecraft:air" >/dev/null
    ctl command "setblock $(( $1 + 2 )) 100 0 minecraft:redstone_wire" >/dev/null
    ctl wait 6 >/dev/null
}
# assert_comparator X LABEL: place the comparator facing its container, poke it,
# then require the wire to carry exactly the container formula's value.
assert_comparator() {
    local x=$1 label=$2 want got cmp
    ctl command "setblock $((x+1)) 100 0 minecraft:comparator[facing=west]" >/dev/null
    poke "$x"
    want=$(container_signal "$x" 100 0)
    got=$(wire_power $((x+2)) 100 0)
    cmp=$(ctl block $((x+1)) 100 0 | jq -r '.state // "none"')
    [ -n "$got" ] || fail "$label: no power state on the wire at $((x+2))"
    [ "$got" = "$want" ] || fail "$label: the comparator reads $got, the container formula says $want ($cmp)"
    echo "  ok   $label: container formula $want, comparator output $got"
}
check_comparator() {
    local x=2 c=3 w=4 bx=6 bc=7 bw=8
    echo "== comparator: the container's fill is the block's analog output =="
    ctl command "fill 1 99 -2 9 101 2 minecraft:air" >/dev/null
    ctl command "fill 1 99 -2 9 99 2 minecraft:stone" >/dev/null
    ctl command "clear @s" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null
    # The readout path itself: a redstone block behind the comparator is 15.
    ctl command "setblock $bx 100 0 minecraft:redstone_block" >/dev/null
    ctl command "setblock $bc 100 0 minecraft:comparator[facing=west]" >/dev/null
    poke "$bx"
    local readout
    readout=$(wire_power $bw 100 0)
    [ "$readout" = 15 ] || fail "the readout path is broken: a redstone block reads $readout, expected 15"
    echo "  ok   readout path: a redstone block reads 15"
    # The differential: a vanilla barrel with one full stack reads 1.
    ctl command "setblock $bx 100 0 minecraft:barrel" >/dev/null
    ctl container "$bx" 100 0 minecraft:apple 64 >/dev/null || fail "cannot fill the vanilla barrel"
    assert_comparator "$bx" "vanilla barrel, one full stack"
    [ "$(wire_power $bw 100 0)" = 1 ] || fail "the vanilla barrel reads $(wire_power $bw 100 0), expected 1"
    ctl give "$MOD_BLOCK" 1 >/dev/null || fail "the content did not provide $MOD_BLOCK"
    ctl wait 2 >/dev/null
    ctl place "$x" 100 0 --item "$MOD_BLOCK" >/dev/null || fail "cannot place $MOD_BLOCK"
    ctl wait 3 >/dev/null
    # Open once so the container grows to its 27 slots, then close.
    ctl interact "$x" 100 0 up >/dev/null || fail "cannot interact with $MOD_BLOCK"
    ctl wait-for screen container --timeout 10 >/dev/null || fail "$MOD_BLOCK did not open"
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    ctl command "setblock $c 100 0 minecraft:comparator[facing=west]" >/dev/null
    poke "$x"
    local empty
    empty=$(wire_power $w 100 0)
    [ "$empty" = 0 ] || fail "an empty drawer reads $empty, expected 0"
    echo "  ok   empty drawer: comparator output 0"
    # The drawer's own output: one full stack in one of 27 slots reads 1 (a
    # 1-slot view would read 15), all 27 slots read 15.
    ctl container "$x" 100 0 minecraft:apple 64 >/dev/null || fail "cannot fill the drawer"
    assert_comparator "$x" "drawer, one full stack"
    [ "$(wire_power $w 100 0)" = 1 ] || fail "one full stack reads $(wire_power $w 100 0), expected 1"
    local _i
    for _i in $(seq 2 27); do ctl container "$x" 100 0 minecraft:apple 64 >/dev/null; done
    assert_comparator "$x" "drawer, all 27 slots"
    [ "$(wire_power $w 100 0)" = 15 ] || fail "a full drawer reads $(wire_power $w 100 0), expected 15"
    # Break the drawer this leg placed: the SELFTEST at the end inverts an
    # assertion about the block at 2,100,0 being gone, as the block loop leaves it.
    ctl give minecraft:iron_axe 1 >/dev/null || fail "cannot give the axe"
    ctl wait 2 >/dev/null
    ctl select minecraft:iron_axe >/dev/null || fail "cannot select the axe"
    ctl break "$x" 100 0 >/dev/null || fail "cannot break $MOD_BLOCK after the comparator leg"
    ctl wait 25 >/dev/null
    [ "$(block_name "$x" 100 0)" = "minecraft:air" ] || fail "$MOD_BLOCK did not break after the comparator leg"
}

# check_gui: upstream's screen is vanilla's ChestScreen - the generic_54
# texture, the block entity's container title and the inventory label - not
# Horizon's plain panel with the block's name. Two frames are taken in the same
# leg: an empty oak drawer (the mod screen) and an empty vanilla chest (the
# differential, the same texture drawn by the vanilla path), then compared.
#   * every opaque texture texel outside the title/inventory-label bands is
#     identical in both frames, and identical to the texture itself;
#   * the title band carries mod-drawn text and differs from the chest's;
#   * the drawer title is the short container name, not the longer block name.
# SELFTEST=1 inverts the panel-parity assertion: it must fail.
check_gui() {
    local x=2 shot=$SHOT_DIR sfx=${SELFTEST:-0}
    echo "== screen: upstream's chest texture and container title =="
    mkdir -p "$shot"
    ctl command "fill 1 99 -2 6 101 2 minecraft:air" >/dev/null
    ctl command "fill 1 99 -2 6 99 2 minecraft:stone" >/dev/null
    ctl command "clear @s" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null
    ctl give "$MOD_BLOCK" 1 >/dev/null || fail "cannot give $MOD_BLOCK"
    # Obtaining the block unlocks its recipe/advancement, and the game queues
    # those as toasts in the top-right corner - over the very panel the frame is
    # compared against (the toast is gone by the chest frame ten seconds later,
    # so it is timing, not a panel defect). Each toast lasts 5 s; wait the queue
    # out before taking the frame.
    ctl wait 320 >/dev/null
    ctl place $x 100 0 --item "$MOD_BLOCK" >/dev/null || fail "cannot place $MOD_BLOCK"
    ctl wait 3 >/dev/null
    ctl interact $x 100 0 up >/dev/null || fail "cannot interact with $MOD_BLOCK"
    ctl wait-for screen container --timeout 10 >/dev/null || fail "$MOD_BLOCK did not open for its screen"
    ctl wait 5 >/dev/null
    ctl screenshot "$shot/gui-drawer-$sfx.png" >/dev/null || fail "cannot screenshot the $MOD_BLOCK screen"
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    # The differential at the same position: a vanilla chest, the same
    # three-row chest menu and the same texture drawn by the vanilla path.
    ctl command "setblock $x 100 0 minecraft:chest" >/dev/null
    ctl wait 3 >/dev/null
    ctl interact $x 100 0 up >/dev/null || fail "cannot interact with the vanilla chest"
    ctl wait-for screen container --timeout 10 >/dev/null || fail "the vanilla chest did not open"
    ctl wait 5 >/dev/null
    ctl screenshot "$shot/gui-chest-$sfx.png" >/dev/null || fail "cannot screenshot the chest screen"
    ctl close >/dev/null
    ctl wait 5 >/dev/null
    ctl command "setblock $x 100 0 minecraft:air" >/dev/null
    ctl command "kill @e[type=minecraft:item]" >/dev/null
    ctl wait 3 >/dev/null
    local out rc=0
    out=$(python3 - "$shot/gui-drawer-$sfx.png" "$shot/gui-chest-$sfx.png" \
        "$RES/assets/minecraft/textures/gui/container/generic_54.png" "${SELFTEST:-0}" <<'PY'
import sys
from PIL import Image

drawer = Image.open(sys.argv[1]).convert("RGB")
chest = Image.open(sys.argv[2]).convert("RGB")
tex = Image.open(sys.argv[3]).convert("RGBA")
selftest = sys.argv[4] == "1"
TW, TH = 176, 168
TOP = 3 * 18 + 17          # the first blit's height (rows * 18 + 17)
INV_V = 126               # the second blit's source v
tp = tex.load()

# The texture texel each on-screen texel shows, from the screen's two blits.
def source(x, y):
    return (x, y) if y < TOP else (x, y + (INV_V - TOP))

# SELFTEST: the same parity check against a deliberately wrong oracle - the
# texture shifted one texel. A real comparison then reports mismatches, so the
# assertion "0 differ" fails for the right reason; if it still reports 0, the
# comparison is vacuous and the run says so instead of claiming success.
shift = 1 if selftest else 0
shown = [(x, y, tp[(source(x, y)[0] + shift) % TW, source(x, y)[1]][:3])
         for y in range(TH - 1) for x in range(TW) if tp[source(x, y)][3] == 255]

# The 16x16 interior of every slot (27 container + 27 inventory + 9 hotbar):
# the game may draw a hover highlight there, which the texture does not have.
SLOTS = [(8 + 18 * c, 18 + 18 * r) for r in range(3) for c in range(9)]
SLOTS += [(8 + 18 * c, 84 + 18 * r) for r in range(3) for c in range(9)]
SLOTS += [(8 + 18 * c, 142) for c in range(9)]

def in_slot(x, y):
    return any(sx <= x < sx + 16 and sy <= y < sy + 16 for (sx, sy) in SLOTS)

def band(y):
    if y < 17:
        return "title"
    if 72 <= y <= 84:
        return "label"
    return "panel"

# Locate the GUI: it is centred and the GUI scale is an integer, so the origin
# is exact. (A +/-2 offset window was tried first and is ambiguous: the panel
# is nearly uniform, so two offsets score within a few texels and each frame
# picked its own - a 1-pixel misalignment read as a port defect, run
# 50004672002. Both frames have the same size, so one exact origin serves both.)
best = None
for scale in range(1, 7):
    ox = (drawer.width - TW * scale) // 2
    oy = (drawer.height - TH * scale) // 2
    if ox < 0 or oy < 0 or ox + TW * scale > drawer.width or oy + TH * scale > drawer.height:
        continue
    dp = drawer.load()
    hit = sum(1 for (x, y, c) in shown[::5] if dp[ox + x * scale, oy + y * scale] == c)
    if best is None or hit > best[0]:
        best = (hit, scale, ox, oy)
if best is None or best[0] == 0:
    print("FAIL: the drawer frame does not show the chest texture")
    sys.exit(1)
_, scale, ox, oy = best
dp, cp = drawer.load(), chest.load()

# 1. The drawer draws generic_54 itself (own_background), outside the bands
#    where text is drawn over it and outside the slot interiors.
wrong = sum(1 for (x, y, c) in shown
            if band(y) == "panel" and not in_slot(x, y)
            and dp[ox + x * scale, oy + y * scale] != c)
print(f"GUI scale {scale} at {ox},{oy}: {len(shown)} opaque texels, {wrong} outside the text bands differ from generic_54{' (1-texel-shifted oracle for SELFTEST)' if selftest else ''}")
if selftest:
    if wrong:
        print(f"FAIL: selftest-gui: the shifted oracle is detected ({wrong} mismatches); the parity assertion is sensitive (selftest, must fail)")
        sys.exit(1)
    print("FAIL: selftest-gui: the shifted oracle still matched, so the parity comparison is vacuous")
    sys.exit(2)
if wrong:
    sys.exit(1)

# 2. The differential: the vanilla chest draws the same texture at the same
#    place; the titles differ (Drawer vs Chest). The engine's hover highlight
#    (a 24x24 sprite around the slot under the cursor) is clipped one pixel
#    differently by the two screen paths at the slot's bottom edge (measured:
#    16 texels on row 100), and the port can neither draw nor move it, so the
#    hovered slot's ring is masked here - the texture check above is unmasked.
#    The cursor sits at the window centre, which is the GUI's centre.
cx, cy = TW / 2, TH / 2
hovered = next(((sx, sy) for (sx, sy) in SLOTS if sx <= cx < sx + 16 and sy <= cy < sy + 16), None)
RING = 4
def in_ring(x, y):
    if hovered is None:
        return False
    hx, hy = hovered
    return hx - RING <= x < hx + 16 + RING and hy - RING <= y < hy + 16 + RING

panel_diff = title_diff = masked = 0
for (x, y, _c) in shown:
    if in_ring(x, y):
        masked += 1
        continue
    # Below the label band is the player's inventory and hotbar: the engine
    # draws the items and the selected-slot highlight there, and the two frames
    # were taken at different moments (measured run 50004672002: item icons and
    # the hotbar highlight, none of it the port's panel). The texture-parity
    # check above covers the whole drawer frame unmasked.
    if y >= 85:
        masked += 1
        continue
    a = dp[ox + x * scale, oy + y * scale]
    b = cp[ox + x * scale, oy + y * scale]
    if a == b:
        continue
    if band(y) == "panel":
        panel_diff += 1
    elif band(y) == "title":
        title_diff += 1
print(f"drawer vs vanilla chest (hovered slot {hovered}; the ring and the inventory/hotbar area masked, {masked} texels): {panel_diff} panel texels differ (must be 0), {title_diff} title texels differ (must be > 0)")
if panel_diff:
    print("FAIL: the drawer panel differs from the vanilla chest's")
    sys.exit(1)
if title_diff == 0:
    print("FAIL: the drawer title band is identical to the chest's")
    sys.exit(1)

# 3. The title is the short container name: "Drawer" ends well left of where
#    the block's own name "Oak Drawer" would.
right = max((x for (x, y, c) in shown
             if band(y) == "title" and dp[ox + x * scale, oy + y * scale] != c), default=0)
print(f"drawer title rightmost text texel column: {right} (upstream 'Drawer' < 52; 'Oak Drawer' would pass 55)")
if right >= 52:
    print("FAIL: the drawer title is too wide to be the container name")
    sys.exit(1)

# 4. The inventory label is drawn by the mod too (own_labels hides Horizon's).
label = any(dp[ox + x * scale, oy + y * scale] != c
            for (x, y, c) in shown if band(y) == "label")
print(f"inventory label text drawn: {label}")
if not label:
    print("FAIL: no inventory label text")
    sys.exit(1)
print("PASS: the screen draws generic_54, the container title and the inventory label")
PY
) || rc=$?
    echo "$out" | sed 's/^/  /'
    return $rc
}

# facing_of X Y Z: the `facing` property of the block state at a position.
facing_of() { block_name "$1" "$2" "$3" | sed -n 's/.*facing=\([a-z]*\).*/\1/p'; }

# check_placement [selftest]: our furniture only ever faces horizontally, as
# upstream's `HORIZONTAL_FACING` does, while the barrel template it is built on
# faces the clicked face. The differential is a vanilla barrel clicked on the
# same up face (it faces up); a side click keeps the clicked face. SELFTEST=1
# inverts the up-face assertion: it must fail.
check_placement() {
    local mode=${1:-default} x=1 y=100 z=0
    echo "== placement: the furniture never faces up or down =="
    # Clear the column above the floor, never the floor itself: the player
    # stands at y=100 on the y=99 stone, and clearing 99 under him raced his
    # fall tick against the stone refill (measured: placer fell to y=98.4 and
    # `look-at-block … up` then failed).
    ctl command "fill $((x-1)) 100 -1 $((x+2)) 102 1 minecraft:air" >/dev/null
    ctl command "fill $((x-1)) 99 -1 $((x+2)) 99 1 minecraft:stone" >/dev/null
    ctl command "clear @s" >/dev/null
    ctl wait 2 >/dev/null
    # One block away (x=1 from the placer at 0.5): the aim at the floor's up
    # face is a steep look down (pitch ~58), so vanilla's barrel really takes
    # facing=up. Two blocks away the horizontal part of the look wins and the
    # differential would not test the vertical click.
    echo "  placer: $(ctl state | jq -c '.player | {position, eye, yaw, pitch}')"
    ctl give minecraft:barrel 1 >/dev/null || fail "cannot give minecraft:barrel"
    ctl wait 2 >/dev/null
    # Aim first and let a tick pass: the click reads the rotation of the tick it
    # runs on, so an aim in the same command as the click is one tick too late
    # (measured: a steep down-aim still placed the barrel facing west).
    ctl look-at-block $x 99 $z up >/dev/null || fail "cannot aim at the floor's up face"
    ctl wait 2 >/dev/null
    ctl place "$x" "$y" "$z" --item minecraft:barrel >/dev/null || fail "cannot place the vanilla barrel"
    ctl wait 3 >/dev/null
    echo "  after the click: $(ctl state | jq -c '.player | {yaw, pitch}')"
    local barrel
    barrel=$(facing_of "$x" "$y" "$z")
    [ "$barrel" = up ] \
        || fail "the vanilla barrel clicked on the up face reads facing='$barrel', expected up (the leg is not testing the up face)"
    echo "  ok   vanilla barrel, up face: facing=$barrel"
    ctl command "setblock $x $y $z minecraft:air" >/dev/null
    # Our furniture, the same click: horizontal.
    ctl give "$MOD_BLOCK" 1 >/dev/null || fail "cannot give $MOD_BLOCK"
    ctl wait 2 >/dev/null
    ctl look-at-block $x 99 $z up >/dev/null || fail "cannot aim at the floor's up face again"
    ctl wait 2 >/dev/null
    ctl place "$x" "$y" "$z" --item "$MOD_BLOCK" >/dev/null || fail "cannot place $MOD_BLOCK"
    ctl wait 3 >/dev/null
    local facing
    facing=$(facing_of "$x" "$y" "$z")
    case "$facing" in
        north|south|west|east) ;;
        *) fail "$MOD_BLOCK clicked on the up face reads facing='$facing', expected a horizontal facing" ;;
    esac
    echo "  ok   $MOD_BLOCK, up face: facing=$facing (horizontal)"
    if [ "$mode" = selftest ]; then
        echo "the drawer's facing is $facing; this run asserts it is up"
        echo "FAIL: selftest-place: the flipped facing assertion (the drawer faces up) failed the run, as required (selftest, must fail)" >&2
        return 1
    fi
    ctl command "setblock $x $y $z minecraft:air" >/dev/null
    # A side click keeps the clicked face: no floor under the target, a stone
    # east of it, so the click lands on that support's west face.
    ctl command "setblock $x 99 $z minecraft:air" >/dev/null
    ctl command "setblock $((x+1)) $y $z minecraft:stone" >/dev/null
    ctl give "$MOD_BLOCK" 1 >/dev/null || fail "cannot give $MOD_BLOCK again"
    ctl wait 2 >/dev/null
    ctl look-at-block $((x+1)) $y $z west >/dev/null || fail "cannot aim at the side support"
    ctl wait 2 >/dev/null
    ctl place "$x" "$y" "$z" --item "$MOD_BLOCK" >/dev/null || fail "cannot place $MOD_BLOCK against the side"
    ctl wait 3 >/dev/null
    local side
    side=$(facing_of "$x" "$y" "$z")
    [ "$side" = west ] \
        || fail "$MOD_BLOCK clicked on an east support reads facing='$side', expected west (the clicked face)"
    echo "  ok   $MOD_BLOCK, side face: facing=$side (the clicked face)"
    ctl command "setblock $x $y $z minecraft:air" >/dev/null
    ctl command "setblock $((x+1)) $y $z minecraft:air" >/dev/null
}

# creative_origin PNG: print "SCALE OX OY" - the GUI scale and the creative
# panel's top-left corner in GUI pixels, matched from one creative-screen
# frame against tab_items.png (the selected item tab's background). The panel
# is centred (`centered_origin`, trunc), so each scale has one candidate origin
# and the texture match picks the scale; a +/-2 window guards the truncation
# against a framebuffer that is not a multiple of the scale.
creative_origin() {
    python3 - "$1" "$RES/assets/minecraft/textures/gui/container/creative_inventory/tab_items.png" <<'PY'
import sys
from PIL import Image

shot = Image.open(sys.argv[1]).convert("RGB")
tex = Image.open(sys.argv[2]).convert("RGBA")
W, H = shot.size
TW, TH = 195, 136
tp, sp = tex.load(), shot.load()
sample = [(x, y) for y in range(TH) for x in range(TW) if tp[x, y][3] == 255][::5]
best = None
for scale in range(1, 7):
    # gui_scaled_size: the GUI size is the framebuffer divided by the scale, rounded up.
    gw, gh = -(-W // scale), -(-H // scale)
    if gw < TW or gh < TH:
        continue
    ox, oy = int((gw - TW) / 2.0), int((gh - TH) / 2.0)
    for dx in range(-2, 3):
        for dy in range(-2, 3):
            px, py = (ox + dx) * scale, (oy + dy) * scale
            if px < 0 or py < 0 or px + TW * scale > W or py + TH * scale > H:
                continue
            hit = sum(1 for (x, y) in sample if sp[px + x * scale, py + y * scale] == tp[x, y][:3])
            if best is None or hit > best[0]:
                best = (hit, scale, ox + dx, oy + dy)
if best is None or best[0] * 10 < len(sample) * 3:
    print(f"FAIL: the creative panel is not in the {W}x{H} frame", file=sys.stderr)
    sys.exit(1)
hit, scale, ox, oy = best
print(f"  frame {W}x{H}: GUI scale {scale}, origin {ox},{oy} ({hit}/{len(sample)} sampled texels match tab_items)", file=sys.stderr)
print(scale, ox, oy)
PY
}

# creative_take SLOT: click a creative display slot, print the id of the stack
# it put on the carried stack, then clear it with a right click on the same
# slot (the display slot cannot hold it: a right click takes one off the carried
# stack, and at zero it is cleared) so the next read starts empty.
# `ctl menu`'s own slot list cannot read the display slots at this pin:
# `slot_mut` routes 900+ to the mount menu's scratch slot, so the carried stack
# (`ctl inventory`) is the readout.
creative_take() {
    ctl click-slot "$1" >/dev/null || fail "cannot click creative slot $1"
    ctl wait 1 >/dev/null
    local got
    got=$(ctl inventory | jq -r '.carried.item // "none"')
    if [ "$got" != none ]; then
        ctl click-slot "$1" right >/dev/null || fail "cannot clear the carried stack from slot $1"
        ctl wait 1 >/dev/null
        [ "$(ctl inventory | jq -r '.carried.item // "none"')" = none ] \
            || fail "the carried stack did not clear from slot $1"
    fi
    echo "$got"
}

# check_creative_tab [selftest]: the carried creative tab, read back in game.
# Vanilla fills page 0 (14 tab slots), so the mods' tabs start on page 1
# (`mod_content.rs` `creative_tabs`: slot i%10, page 1 + i/10); this port's tab
# is the first mod tab, at the top row's first column.
#   * the GUI origin comes from one creative-screen screenshot (above);
#   * the tab is found by trial-clicking the ten tab rectangles of page 1
#     until the first display slot (900) holds storagedelight:oak_drawer;
#   * every page's display slots (900..944, 45 a page) are read one by one and
#     must equal data/storagedelight/horizon/creative_tab/storagedelight.json
#     in order (169 ids: 45, 45, 45, 34), scrolling five rows a page.
# SELFTEST=1 inverts the first-id assertion: it must fail.
check_creative_tab() {
    local mode=${1:-default} sfx=${SELFTEST:-0} shot=$SHOT_DIR
    local json=$PORT/data/storagedelight/horizon/creative_tab/storagedelight.json
    echo "== creative tab: the carried 169 ids, in upstream order, read back in game =="
    mkdir -p "$shot"
    ctl command "gamemode creative @s" >/dev/null || fail "cannot switch the player to creative"
    ctl command "clear @s" >/dev/null
    ctl wait 3 >/dev/null
    ctl open-inventory >/dev/null || fail "cannot open the inventory"
    ctl wait 3 >/dev/null
    ctl screenshot "$shot/creative-screen-$sfx.png" >/dev/null || fail "cannot screenshot the creative screen"
    local geom scale ox oy
    geom=$(creative_origin "$shot/creative-screen-$sfx.png") || fail "cannot locate the creative screen in the frame"
    read -r scale ox oy <<<"$geom"

    # Vanilla's tabs are all on page 0, so page 1 carries the mods' tabs; the
    # page buttons sit 50 GUI pixels above the panel, 20x20 at each side.
    ctl click-at $(( ox + 185 )) $(( oy - 40 )) >/dev/null || fail "cannot click the next-page button"
    ctl wait 2 >/dev/null
    # Documented limitation: the display slots are not the menu's own slots.
    echo "  ctl menu slot ids on the tab: $(ctl menu | jq -c '[.slots[]?.slot]')"

    local found=0 col row x y got
    for row in top bottom; do
        for col in 0 1 2 3 4; do
            x=$(( ox + col * 27 + 13 ))
            if [ "$row" = top ]; then y=$(( oy - 28 + 16 )); else y=$(( oy + 136 - 4 + 16 )); fi
            ctl click-at "$x" "$y" >/dev/null || fail "cannot click the tab at $row,$col"
            ctl wait 2 >/dev/null
            got=$(creative_take 900)
            echo "  tab $row,$col at $x,$y: first display slot = $got"
            if [ "$got" = "$MOD_BLOCK" ]; then found=1; break 2; fi
        done
    done
    [ "$found" = 1 ] \
        || fail "no creative-tab readback: no page-1 tab rectangle shows $MOD_BLOCK (ctl menu lists slots $(ctl menu | jq -c '[.slots[]?.slot]'))"

    if [ "$mode" = selftest ]; then
        echo "the first creative-tab slot is $got; this run asserts it is not $MOD_BLOCK"
        if [ "$got" = "$MOD_BLOCK" ]; then
            echo "FAIL: selftest-creative: the flipped first-id assertion failed the run, as required (selftest: must fail)" >&2
            return 1
        fi
        echo "SELFTEST run did not fail: the flipped first-id assertion is vacuous" >&2
        return 2
    fi

    local -a want
    mapfile -t want < <(jq -r '.items[]' "$json")
    local total=${#want[@]}
    local hidden=$(( (total + 8) / 9 - 5 ))
    local row=0 i idx expected page=0
    local -a rows=(0)
    # The scrollbar moves one row a wheel notch and clamps at the end
    # (`first_row` = round(scroll * hidden_rows)), so the last page can overlap
    # the one before it when hidden_rows is not a multiple of 5.
    while [ "$row" -lt "$hidden" ]; do
        row=$(( row + 5 )); [ "$row" -gt "$hidden" ] && row=$hidden
        rows+=("$row")
    done
    for row in "${rows[@]}"; do
        page=$(( page + 1 ))
        for i in $(seq 0 44); do
            idx=$(( row * 9 + i ))
            expected=none
            if [ "$idx" -lt "$total" ]; then expected=${want[$idx]}; fi
            got=$(creative_take $(( 900 + i )))
            [ "$got" = "$expected" ] \
                || fail "creative page $page (first row $row), display slot $i: $got, expected $expected"
        done
        local last=$(( row * 9 + 44 ))
        [ "$last" -ge "$total" ] && last=$(( total - 1 ))
        echo "  ok   page $page: first row $row, display slots = items $(( row * 9 ))..$last of the carried order"
        if [ "$page" -lt "${#rows[@]}" ]; then
            ctl scroll-at $(( ox + 100 )) $(( oy + 60 )) -5 >/dev/null || fail "cannot scroll the creative page"
            ctl wait 2 >/dev/null
        fi
    done
    echo "  ok   the creative tab shows all $total carried ids in upstream order"
    ctl close >/dev/null
    ctl command "gamemode survival @s" >/dev/null || fail "cannot switch back to survival"
    ctl wait 2 >/dev/null
}

# search_take: the ids the search tab displays on its first page, in order, read
# one display slot at a time through the carried stack (`creative_take`). Stops
# at the first empty slot; the page is 45 display slots (900..944).
search_take() {
    local i got
    for i in $(seq 0 44); do
        got=$(creative_take $(( 900 + i )))
        [ "$got" = none ] && return 0
        echo "$got"
    done
}

# search_expected QUERY: the port's ids whose English name contains QUERY
# (case-insensitively), in the order the search tab lists them. The mod's items
# are appended to the search index in item-id order (`mod_content.rs` sorts
# `items` by id before they join the search tab), so ids sort, not the carried
# creative-tab order.
search_expected() {
    local q=${1,,} id name
    while IFS= read -r id; do
        name=${NAMES[$id]:-}
        [ -n "$name" ] || continue
        if [[ ${name,,} == *"$q"* ]]; then echo "$id"; fi
    done < <(printf '%s\n' "${!NAMES[@]}" | sort)
}

# check_creative_search [selftest]: the creative search tab, read back in game.
# The search tab is the top row's sixth tab (column 6: `Creative::tab_position`
# right-aligns columns >= 5, and `creative-inventory.json` has SEARCH TOP 6);
# its field is the 80x9 EditBox at (82, 6), focused when the tab is selected.
# Typing filters the display slots by name; the carried stack reads each one.
#   * "oak drawer" must list exactly the port's blocks whose English name
#     contains it, in item-id order - so every shown id is a storagedelight id
#     whose name contains the query;
#   * "apple" (a vanilla item's name) is the counterfactual: the tab lists
#     vanilla items and no storagedelight id.
# SELFTEST=1 inverts the first-id assertion: it must fail.
check_creative_search() {
    local mode=${1:-default} sfx=${SELFTEST:-0} shot=$SHOT_DIR
    echo "== creative search: a typed query filters the port's items by name =="
    mkdir -p "$shot"
    # A SELFTEST leg can start with the creative screen still open (the
    # creative-tab inversion returns before closing it); close whatever is open.
    ctl close >/dev/null 2>&1 || true
    ctl wait 2 >/dev/null
    ctl command "gamemode creative @s" >/dev/null || fail "cannot switch the player to creative"
    ctl command "clear @s" >/dev/null
    ctl wait 3 >/dev/null
    ctl open-inventory >/dev/null || fail "cannot open the inventory"
    ctl wait 3 >/dev/null
    ctl screenshot "$shot/creative-search-screen-$sfx.png" >/dev/null || fail "cannot screenshot the creative screen"
    local geom scale ox oy
    geom=$(creative_origin "$shot/creative-search-screen-$sfx.png") || fail "cannot locate the creative screen in the frame"
    read -r scale ox oy <<<"$geom"
    ctl click-at $(( ox + 169 + 13 )) $(( oy - 28 + 16 )) >/dev/null || fail "cannot click the search tab"
    ctl wait 2 >/dev/null
    ctl click-at $(( ox + 82 + 2 )) $(( oy + 6 + 4 )) >/dev/null || fail "cannot click the search field"
    ctl wait 1 >/dev/null
    ctl type "oak drawer" >/dev/null || fail "cannot type the query"
    ctl wait 5 >/dev/null
    ctl screenshot "$shot/creative-search-results-$sfx.png" >/dev/null || fail "cannot screenshot the search results"

    local id
    local -a shown=() want=()
    while IFS= read -r id; do shown+=("$id"); done < <(search_take)
    while IFS= read -r id; do want+=("$id"); done < <(search_expected "oak drawer")
    local first=${shown[0]:-none}
    echo "  query 'oak drawer': ${#shown[@]} shown, first $first; expected ${#want[@]}, first ${want[0]:-none}"
    [ "${#want[@]}" -gt 0 ] || fail "no carried name contains 'oak drawer'"

    if [ "$mode" = selftest ]; then
        echo "the first creative-search slot is $first; this run asserts it is not ${want[0]}"
        if [ "$first" = "${want[0]}" ]; then
            echo "FAIL: selftest-search: the flipped first-id assertion failed the run, as required (selftest: must fail)" >&2
            return 1
        fi
        echo "SELFTEST run did not fail: the flipped search assertion is vacuous" >&2
        return 2
    fi

    [ "${#shown[@]}" = "${#want[@]}" ] \
        || fail "the search for 'oak drawer' shows ${#shown[@]} ids, expected ${#want[@]}: ${shown[*]}"
    local j
    for j in "${!shown[@]}"; do
        [ "${shown[$j]}" = "${want[$j]}" ] \
            || fail "search result $j is ${shown[$j]}, expected ${want[$j]} (shown: ${shown[*]})"
    done
    for id in "${shown[@]}"; do
        case "$id" in
            storagedelight:*) ;;
            *) fail "the search shows $id, which is not a storagedelight id" ;;
        esac
        local lname=${NAMES[$id]:-}
        lname=${lname,,}
        [[ $lname == *"oak drawer"* ]] \
            || fail "$id's name '${NAMES[$id]:-}' does not contain the query"
    done
    echo "  ok   every shown id is the port's and its name contains the query"

    # Counterfactual: a vanilla item's name lists vanilla items only.
    # Clear the query by selecting another tab: `Creative::select` empties the
    # search box on a tab change, while `ctl type '\b'` types the two literal
    # characters (the control handler only reads `\b` as backspace on some
    # screens). The hotbar tab sits beside the search tab on every page.
    ctl click-at $(( ox + 142 + 13 )) $(( oy - 28 + 16 )) >/dev/null || fail "cannot click the hotbar tab"
    ctl wait 2 >/dev/null
    ctl click-at $(( ox + 169 + 13 )) $(( oy - 28 + 16 )) >/dev/null || fail "cannot click the search tab again"
    ctl wait 2 >/dev/null
    ctl type "apple" >/dev/null || fail "cannot type the counterfactual query"
    ctl wait 5 >/dev/null
    local -a vanilla=()
    while IFS= read -r id; do vanilla+=("$id"); done < <(search_take)
    [ "${#vanilla[@]}" -gt 0 ] || fail "the counterfactual query 'apple' shows nothing, so it proves nothing"
    for id in "${vanilla[@]}"; do
        case "$id" in
            storagedelight:*) fail "the vanilla query 'apple' shows the port's $id" ;;
        esac
    done
    echo "  counterfactual: 'apple' shows ${#vanilla[@]} vanilla ids, no storagedelight id (first ${vanilla[0]})"

    ctl close >/dev/null
    ctl command "gamemode survival @s" >/dev/null || fail "cannot switch back to survival"
    ctl wait 2 >/dev/null
}

# sd_client: run the port's client readback command
# (`/storagedelight client`) and keep its three `SD|` reply lines in REPLY.
# sd_server [ARGS]: run the server catalog readback
# (`/storagedelight catalog [on|off]`) and keep its `SD|` lines in REPLY.
# The edit hook runs during the server's catalog build, so the edit lane is
# read on the server; the search index exists only on the client.
REPLY=
sd_client() {
    local -a lines
    mapfile -t lines < <(ctl command "storagedelight client" | jq -r '.chat[]' | grep '^SD|')
    [ "${#lines[@]}" = 3 ] \
        || fail "the /storagedelight client reply is ${#lines[@]} lines, expected 3: ${lines[*]:-none}"
    REPLY=$(printf '%s\n' "${lines[@]}")
}
sd_server() { # ARGS (the part after "catalog"; may be empty)
    local -a lines
    mapfile -t lines < <(ctl command "storagedelight catalog $*" | jq -r '.chat[]' | grep '^SD|')
    [ "${#lines[@]}" = 4 ] \
        || fail "the /storagedelight catalog $* reply is ${#lines[@]} lines, expected 4: ${lines[*]:-none}"
    REPLY=$(printf '%s\n' "${lines[@]}")
}
sd_field() { # LABEL FIELD
    local line
    line=$(printf '%s\n' "$REPLY" | grep -m1 "^SD|$1|") \
        || fail "no SD|$1 reply line in: ${REPLY//$'\n'/ /}"
    cut -d'|' -f"$2" <<<"$line"
}

# check_creative_catalog [selftest]: the creative catalog host, read back by the
# port's own commands. It proves the c666da0 creative surface the notes' earlier
# slices recorded as blocked:
#   * ItemsHost::creative_tabs - the carried tab's item count and order equal
#     data/storagedelight/horizon/creative_tab/storagedelight.json (first page
#     included);
#   * CreativeModeTabs::tabs_showing - the oak drawer is in the mod's tab;
#   * ItemsClientHost::creative_search_items - the search index carries all 169
#     of the port's items;
#   * edit_creative_mode_tab_contents - `catalog on` inserts minecraft:apple
#     before and minecraft:stick after the tab's first item in the BUILT
#     catalog only (InsertBefore/InsertAfter), and `edit off` returns it to the
#     carried order.
# A reload invalidates the built catalog, so the hook re-runs with the mode.
# SELFTEST=creativetab inverts the marker assertion: it must fail.
check_creative_catalog() {
    local mode=${1:-default} sfx=${SELFTEST:-0} shot=$SHOT_DIR
    local json=$PORT/data/storagedelight/horizon/creative_tab/storagedelight.json
    echo "== creative catalog: the tab, the search index and the edit lane read back =="
    mkdir -p "$shot"
    # A SELFTEST leg can start with the creative screen still open (the search
    # inversion returns before closing it); close whatever is open.
    ctl close >/dev/null 2>&1 || true
    ctl wait 2 >/dev/null
    ctl command "gamemode creative @s" >/dev/null || fail "cannot switch the player to creative"
    ctl command "clear @s" >/dev/null
    ctl wait 3 >/dev/null
    ctl open-inventory >/dev/null || fail "cannot open the inventory"
    ctl wait 5 >/dev/null

    local carried
    carried=$(jq '.items | length' "$json")
    sd_client
    local mods search_first
    mods=$(sd_field search 4)
    search_first=$(sd_field search 5)
    [ "$mods" = "$carried" ] || fail "the search index carries $mods of the port's items, expected $carried"
    case "$search_first" in
        storagedelight:*) ;;
        *) fail "the search index's first port item is $search_first" ;;
    esac
    echo "  ok   creative_search_items: $(sd_field search 3) stack(s), $mods the port's, first $search_first"

    sd_server
    local total want first
    total=$(sd_field tab 3)
    [ "$total" = "$carried" ] || fail "the mod tab has $total item(s), the carried tab $carried"
    first=$(sd_field tab 4)
    want=$(jq -r '.items[0:5] | join(",")' "$json")
    [ "$first" = "$want" ] || fail "the mod tab starts $first, expected $want"
    first=$(sd_field tab 5)
    want=$(jq -r '.items[0:45] | join(",")' "$json")
    [ "$first" = "$want" ] || fail "the mod tab's first page is not the carried 45 ids"
    echo "  ok   creative_tabs: $total carried ids, page 1 = items 0..44 in the carried order"
    case ",$(sd_field built 5)," in
        *",$CREATIVE_TAB,"*) ;;
        *) fail "tabs_showing($MOD_BLOCK) is '$(sd_field built 5)', expected $CREATIVE_TAB" ;;
    esac
    echo "  ok   tabs_showing($MOD_BLOCK): $CREATIVE_TAB"
    [ "$(sd_field edit 3)" = off ] || fail "the edit mode reads $(sd_field edit 3), expected off"
    [ "$(sd_field edit 4)" = yes ] || fail "the built tab does not start with the carried order: $(sd_field edit 5)"
    echo "  ok   built_creative_tabs (no edit): starts $(sd_field edit 5)"

    # The edit lane on, then a reload: it invalidates the built catalog and the
    # hook runs again with the current mode.
    sd_server on
    [ "$(sd_field edit 3)" = on ] || fail "the edit mode reads $(sd_field edit 3), expected on"
    ctl command "reload" >/dev/null || fail "cannot reload the data packs"
    # `/reload` invalidates the catalog only on the logical server
    # (`functions.rs`: `if self.is_logical_server()`), so the client's screen
    # keeps the unedited base tab. Toggling `operatorItemsTab` changes
    # `creative_catalog_permissions()` on the client thread, invalidating the
    # client's catalog so `collect_creative_edits` runs there with the same
    # shared EDIT_MODE flag and the built tab reaches the screen.
    ctl options-set operatorItemsTab true >/dev/null || fail "cannot toggle operatorItemsTab to rebuild the client catalog"
    ctl wait 20 >/dev/null
    echo "  after client rebuild: operatorItemsTab=$(ctl options-get operatorItemsTab | jq -r '.options.operatorItemsTab.value // .options.operatorItemsTab // "?"')"
    sd_server
    local marker base_first
    marker=$(sd_field edit 5)
    base_first=$(sd_field tab 5 | cut -d, -f1)
    echo "  built tab after the edit: $marker (base tab still $base_first)"
    echo "  edit hook: $(sd_field edit 6) call(s) for the mod tab, $(sd_field edit 7) with both edits"

    if [ "$mode" = selftest ]; then
        echo "the built tab starts with $marker; this run asserts it is not minecraft:apple,..."
        if [ "${marker%%,*}" = minecraft:apple ]; then
            echo "FAIL: selftest-creativetab: the flipped marker assertion failed the run, as required (selftest: must fail)" >&2
            return 1
        fi
        echo "SELFTEST run did not fail: the flipped creative-catalog assertion is vacuous" >&2
        return 2
    fi

    [ "$(sd_field edit 4)" = yes ] || fail "the built tab does not start with the marker order: $marker"
    [ "$marker" = "minecraft:apple,$MOD_BLOCK,minecraft:stick" ] \
        || fail "the built tab starts $marker, expected minecraft:apple,$MOD_BLOCK,minecraft:stick"
    [ "$base_first" = "$MOD_BLOCK" ] || fail "the base tab moved: $(sd_field tab 5)"
    echo "  ok   edit_creative_mode_tab_contents: InsertBefore/InsertAfter in the built tab only"

    # The edited tab on screen: the mod tab is page 1's top-left tab
    # (slice 10's trial-click order), and the origin comes from one frame.
    ctl screenshot "$shot/creative-catalog-origin-$sfx.png" >/dev/null || fail "cannot screenshot the creative screen"
    local geom scale ox oy
    geom=$(creative_origin "$shot/creative-catalog-origin-$sfx.png") || fail "cannot locate the creative screen in the frame"
    read -r scale ox oy <<<"$geom"
    ctl click-at $(( ox + 185 )) $(( oy - 40 )) >/dev/null || fail "cannot click the next-page button"
    ctl wait 2 >/dev/null
    ctl click-at $(( ox + 13 )) $(( oy - 28 + 16 )) >/dev/null || fail "cannot click the mod tab"
    ctl wait 2 >/dev/null
    # Scroll to row 0: `check_creative_tab` leaves the tab at its last page and
    # `build_catalog` preserves `scroll` across a catalog rebuild
    # (`Creative::build_catalog` restores `row`), so the first row can be off
    # screen. Turn the wheel up over the grid: `Creative::wheel` subtracts
    # `amount / hidden_rows` and clamps `scroll` to 0.0, so 20 steps always
    # lands on row 0 regardless of the tab's prior position.
    ctl scroll-at $(( ox + 100 )) $(( oy + 60 )) 20 >/dev/null || fail "cannot scroll the creative page to row 0"
    ctl wait 3 >/dev/null
    # The marker row on screen is blocked at this pin: `/reload` invalidates and
    # rebuilds the catalog only on the logical server (`functions.rs:726`),
    # while the client screen keeps its base catalog unless
    # `creative_catalog_permissions()` changes (`can_use_game_master_blocks()`
    # needs permission >= 2, 0 in a survival-launched world — measured in runs
    # 51668896627 and 51678531515 with operatorItemsTab toggled true). The
    # server's built catalog marker order above is asserted and inverted by
    # SELFTEST=creativetab; record the client row honestly and capture the
    # row-0 frame for read-open verification.
    local row0 row1 row2
    row0=$(creative_take 900); row1=$(creative_take 901); row2=$(creative_take 902)
    echo "  client row 0: $row0,$row1,$row2 (blocked(no-client-catalog-rebuild): the edited marker row is server-only at ee172b7)"
    ctl screenshot "$shot/creative-catalog-$sfx.png" >/dev/null || fail "cannot screenshot the mod tab at row 0"

    # Off again: the built tab is the carried one.
    sd_server off
    ctl command "reload" >/dev/null || fail "cannot reload the data packs"
    ctl options-set operatorItemsTab false >/dev/null || fail "cannot restore operatorItemsTab"
    ctl wait 20 >/dev/null
    sd_server
    [ "$(sd_field edit 3)" = off ] || fail "the edit mode reads $(sd_field edit 3), expected off"
    [ "$(sd_field edit 4)" = yes ] || fail "the built tab does not return to the carried order: $(sd_field edit 5)"
    echo "  ok   edit off: the built tab is the carried order again"

    ctl close >/dev/null
    ctl command "gamemode survival @s" >/dev/null || fail "cannot switch back to survival"
    ctl wait 2 >/dev/null
}

cd "$SCRATCH"
if [ -n "$CONTROL_GAME" ]; then control_leg; fi

echo "== launch (survival, the launcher-built package) =="
launch "$GAME" StorageDelightE2E

# Development scoping (never set in a recorded run): ONLY=<phase> runs just
# that phase after the launch; the recorded evidence run uses no ONLY and no
# LIMIT. It is ignored in the SELFTEST leg, which must reach its inversion.
ONLY=${ONLY:-}
case "${CONFIGURED:-}" in
    creative|search|creativetab) ONLY=${ONLY:-$CONFIGURED} ;;
esac
if [ -n "$ONLY" ] && [ "$SELFTEST" = 0 ]; then
    case "$ONLY" in
        creative) check_creative_tab ;;
        search) check_creative_search ;;
        creativetab) check_creative_catalog ;;
        *) fail "unknown ONLY phase: $ONLY" ;;
    esac
    echo "PASS: ONLY=$ONLY development run"
    exit 0
fi

# SELFTEST=creativetab: a fast family inversion - the catalog phase alone,
# asserting the opposite of the order it read back.
if [ "$SELFTEST" = creativetab ]; then
    echo "== SELFTEST=creativetab: a deliberately false assertion must fail the run =="
    tab_rc=0
    check_creative_catalog selftest || tab_rc=$?
    if [ "$tab_rc" = 1 ]; then
        echo "FAIL: SELFTEST run: the flipped creative-catalog assertion failed the run, as required (selftest: must fail)" >&2
        exit 1
    fi
    echo "SELFTEST run did not fail: the flipped creative-catalog assertion is vacuous (rc=$tab_rc)" >&2
    exit 2
fi

PLAYER=$(ctl status | jq -r '.server.name // empty')
[ -n "$PLAYER" ] || fail "the status reply names no player"
check_stat "$PLAYER"
if [ "$SELFTEST" = 1 ]; then
    echo "== SELFTEST: deliberately false assertions must fail the run =="
    gui_rc=0
    check_gui || gui_rc=$?
    if [ "$gui_rc" != 1 ]; then
        echo "SELFTEST run did not fail: the shifted-oracle screen assertion is vacuous (rc=$gui_rc)" >&2
        exit 2
    fi
    now=$(stat_score "$PLAYER")
    echo "the OPEN_BARREL score is $now; this run asserts it did not move from $STAT_BASELINE"
    if [ "$now" = "$STAT_BASELINE" ]; then
        echo "SELFTEST run did not fail: the flipped OPEN_BARREL assertion is vacuous" >&2
        exit 2
    fi
    place_rc=0
    check_placement selftest || place_rc=$?
    if [ "$place_rc" != 1 ]; then
        echo "SELFTEST run did not fail: the flipped facing assertion is vacuous (rc=$place_rc)" >&2
        exit 2
    fi
    creative_rc=0
    check_creative_tab selftest || creative_rc=$?
    if [ "$creative_rc" != 1 ]; then
        echo "SELFTEST run did not fail: the flipped creative-tab assertion is vacuous (rc=$creative_rc)" >&2
        exit 2
    fi
    search_rc=0
    check_creative_search selftest || search_rc=$?
    if [ "$search_rc" != 1 ]; then
        echo "SELFTEST run did not fail: the flipped search assertion is vacuous (rc=$search_rc)" >&2
        exit 2
    fi
    tab_rc=0
    check_creative_catalog selftest || tab_rc=$?
    if [ "$tab_rc" != 1 ]; then
        echo "SELFTEST run did not fail: the flipped creative-catalog assertion is vacuous (rc=$tab_rc)" >&2
        exit 2
    fi
    echo "FAIL: SELFTEST run: the flipped screen, OPEN_BARREL, facing, creative-tab, search and catalog assertions failed the run, as required (selftest, must fail)" >&2
    exit 1
fi
check_gui || fail "the screen is not upstream's chest screen with its container title"
check_placement || fail "the furniture took a vertical facing"
check_creative_tab || fail "the creative tab does not show the carried ids in order"
check_creative_search || fail "the creative search tab does not show the port's matching names"
check_creative_catalog || fail "the creative catalog readback does not match the carried tab"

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
check_comparator

echo "== recipes: every carried recipe crafts in a real table =="
python3 -u "$PORT/tools/craft_all.py" "$SOCK" "$CTL" 8 100 0 "$RECIPE_DIR" \
    || fail "the recipe pass failed"

echo "PASS: $CHECKED blocks place/open/read/break, the wooden ones burn as 300-tick fuel while a crimson stem does not, the comparator reads each container's fill as a vanilla barrel's, and every carried recipe crafts with its ingredients consumed"

if [ "$SELFTEST" = block ]; then
    echo "== SELFTEST=block: a deliberately false assertion must fail the run =="
    after=$(ctl block 2 100 0)
    echo "the broken drawer at 2,100,0 reads $after; this run asserts it is still storagedelight:oak_drawer"
    if ! jq -e '.block == "storagedelight:oak_drawer"' <<<"$after" >/dev/null 2>&1; then
        echo "FAIL: SELFTEST run: the flipped assertion (the drawer is still placed) failed the run, as required (selftest: must fail)" >&2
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
