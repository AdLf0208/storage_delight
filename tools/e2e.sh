#!/usr/bin/env bash
# In-game check for Storage Delight slice 1 (the oak storage furniture) — the
# SDK package (mod API 0.2, 2026-11-18).
#
# A native `.hmod` is compiled into the game by the launcher, so there is no
# per-port build to point at: GAME must be a game the launcher built with this
# package,
#   horizon-launcher native-build ports/storagedelight --instance <i> --trust-native-code
# and CTL a `horizon-ctl` from the same pin. There is no `--dev-mod`: the package
# carries its content and its code.
#
# The scenario is a differential against a vanilla barrel, which has the same
# 27-slot container/menu shape:
#   1. a vanilla `minecraft:barrel` placed by the player: `container` lists 27
#      slots, an inserted apple shows in the 27-slot menu, breaking it returns
#      the barrel and the apple, and the barrel's own `open` state tracks its
#      viewers;
#   2. the same steps on `storagedelight:oak_drawer`, plus the block id/state
#      assertion only the port can satisfy;
#   3. `NEGATIVE=1` places a vanilla barrel in phase 2 while still expecting
#      `storagedelight:oak_drawer`, so the id assertion must fail. `SELFTEST=1`
#      makes a deliberately false assertion after the pass; both prove the check
#      can fail.
#
# `CONTROL_GAME=` optionally names a second game built **without** this package
# (the content control): there the drawer item cannot be given and the block id
# stays unknown. It is the strongest control and needs a second launcher build.
#
# Headless `click-slot` needs a renderer, so the menu is read with `screen`
# (its slot list) rather than clicked. The container is filled with the
# `container` control command, which reads the same block entity the menu does.
#
# Historical: the 0.1.0 `.hnmod` runs in
# `ports/_shared/evidence/storagedelight/e2e-embedded.log` /
# `e2e-negative.log` used the retired embedded-content leg (the AE2 pattern,
# `.horizon-cache` written at start). Neither the leg nor the code exists in
# 0.2.0: one flat `.hmod` carries the content. Those logs are evidence for
# 0.1.0 only.
set -euo pipefail

CLONE=/home/adlf/Desktop/all_the_mods_10_rust_rewrite
PORT=$CLONE/ports/storagedelight

# The game must be the launcher's build of THIS package, so it has no default:
# GAME=... tools/e2e.sh. The control binary may be the campaign's shared ctl at
# the same pin (`ports/_shared/bin/horizon-<pin8>/horizon-ctl`).
GAME=${GAME:-}
CTL=${CTL:-$CLONE/ports/_shared/bin/horizon-1d63e0a5/horizon-ctl}
CONTROL_GAME=${CONTROL_GAME:-}
RES=${RES:-${HORIZON_RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}}
SOCK=${SOCK:-/tmp/opencode/storagedelight-e2e.sock}
NEGATIVE=${NEGATIVE:-0}
SELFTEST=${SELFTEST:-0}
MOD_BLOCK=storagedelight:oak_drawer
if [ "$NEGATIVE" = 1 ]; then
    PORT_BLOCK=minecraft:barrel
else
    PORT_BLOCK=$MOD_BLOCK
fi

[ -n "$GAME" ] || {
    echo "missing GAME: a native .hmod needs the launcher's build of this package" >&2
    echo "  horizon-launcher native-build ports/storagedelight --instance <i> --trust-native-code" >&2
    echo "  GAME=<that instance's horizon-client> CTL=<horizon-ctl> tools/e2e.sh" >&2
    exit 1
}
[ -x "$CTL" ] || { echo "missing horizon-ctl: $CTL" >&2; exit 1; }
[ -x "$GAME" ] || { echo "missing horizon-client: $GAME" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
[ -f "$PORT/horizon-mod.toml" ] || { echo "missing package: $PORT/horizon-mod.toml" >&2; exit 1; }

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
container_slots() {
    ctl container "$1" "$2" "$3" | jq '.slots | length'
}
container_apple() {
    ctl container "$1" "$2" "$3" \
        | jq '[.slots[] | select(.item == "minecraft:apple") | .count] | add // 0'
}
menu_container_slots() {
    ctl screen | jq '[.slots[] | select(.slot >= 300)] | length'
}
menu_apple() {
    ctl screen \
        | jq '[.slots[] | select(.slot >= 300 and .item == "minecraft:apple") | .count] | add // 0'
}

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
        --game "$game" --world "$world" --seed 20261105 --headless --wait \
        --game-dir "$SCRATCH/game" --resources "$RES" >/dev/null
    ctl wait-ready 180
    ctl wait 100
    ctl command "fill -8 99 -8 8 99 8 minecraft:stone"
    ctl command "fill -8 100 -8 8 105 8 minecraft:air"
    ctl command "kill @e[type=!player]"
    ctl command "time set noon"
    ctl command "difficulty peaceful"
    ctl command "tp 0.5 100 0.5"
    ctl wait 10
}

# CONTROL_GAME: a game built without this package. The drawer id must be
# unknown there; if it resolves, the run proves nothing about the package.
control_leg() {
    echo "== control: a game built without the package =="
    launch "$CONTROL_GAME" StorageDelightControl
    ctl command "clear @s" >/dev/null
    ctl give "$MOD_BLOCK" 1 >/dev/null 2>&1 || true
    ctl wait 3
    ctl inventory | jq -e --arg i "$MOD_BLOCK" '[.hotbar[], .main[] | select(.item == $i)] | length == 0' >/dev/null \
        || fail "the control game has the drawer item, so the content did not come from the package"
    ctl command "setblock 2 100 0 $MOD_BLOCK" >/dev/null 2>&1 || true
    ctl wait 4
    local name
    name=$(block_name 2 100 0)
    case "$name" in
        *"minecraft:air"*) ;;
        *) fail "the control game holds $name, so the drawer id was known" ;;
    esac
    echo "  without the package: no drawer item, the block stayed $name"
    ctl quit >/dev/null 2>&1 || true
}

cd "$SCRATCH"
if [ -n "$CONTROL_GAME" ]; then control_leg; fi

echo "== launch (survival, The End, the launcher-built package) =="
launch "$GAME" StorageDelightE2E

# run_furniture PHASE PLACE_BLOCK EXPECT_BLOCK X: the same place/read/menu/drop
# scenario. PLACE_BLOCK is what the player holds; EXPECT_BLOCK is the id the
# port must have placed (the negative run separates them).
run_furniture() {
    local phase=$1 block=$2 expect=$3 x=$4
    echo "== $phase: place $block at $x 100 0, expect $expect =="
    ctl command "clear @s"
    ctl command "kill @e[type=minecraft:item]"
    ctl wait 2
    ctl give "$block" 1 >/dev/null || fail "the content did not provide $block"
    ctl wait 3
    ctl place "$x" 100 0 --item "$block" >/dev/null || fail "cannot place $block"
    ctl wait 5

    local placed is_port=0
    placed=$(block_name "$x" 100 0)
    echo "placed: $placed"
    case "$placed" in
        "$expect"*) ;;
        *) fail "placed $placed, expected $expect" ;;
    esac
    case "$placed" in
        storagedelight:*) is_port=1 ;;
    esac
    # The vanilla barrel's default state prints as its bare id; the port
    # block's non-default facing/open properties are printed, so only the
    # port block asserts the open state.
    case "$expect" in
        storagedelight:*)
            case "$placed" in
                *"open=true"*) fail "$expect opened itself: $placed" ;;
                *) ;;
            esac
            ;;
    esac

    # Empty hand: interact opens the block's own menu, not a place. A mod
    # container grows its item vector to the menu's slot count when the menu
    # opens, so the `container` command is used after this point (before it,
    # the mod block entity has no slots yet).
    ctl command "clear @s"
    ctl wait 3
    ctl interact "$x" 100 0 up >/dev/null || fail "cannot interact with $expect"
    ctl wait-for screen container --timeout 10 >/dev/null \
        || fail "$expect did not open a container menu (screen=$(ctl state | jq -r '.screen // ""'))"
    if [ "$is_port" = 1 ]; then
        local opened
        opened=$(block_name "$x" 100 0)
        echo "open with a viewer: $opened"
        case "$opened" in
            *"open=true"*) ;;
            *) fail "$expect did not set open=true while its menu was open: $opened" ;;
        esac
    fi
    local slots
    slots=$(container_slots "$x" 100 0)
    echo "container slots: $slots"
    [ "$slots" = 27 ] || fail "$expect has $slots slots, expected 27"

    ctl container "$x" 100 0 minecraft:apple 3 >/dev/null || fail "cannot fill $expect"
    ctl wait 5
    local stored apple_shown
    stored=$(container_apple "$x" 100 0)
    apple_shown=$(menu_apple)
    echo "apple count in container: $stored, in menu: $apple_shown"
    [ "$stored" = 3 ] || fail "$expect stored $stored apples, expected 3"
    [ "$apple_shown" = 3 ] || fail "$expect menu shows $apple_shown apples, expected 3"
    local shown
    shown=$(menu_container_slots)
    echo "menu slots: $shown"
    [ "$shown" = 27 ] || fail "$expect menu shows $shown slots, expected 27"
    ctl close
    ctl wait 8
    if [ "$is_port" = 1 ]; then
        local closed
        closed=$(block_name "$x" 100 0)
        echo "open after the viewer left: $closed"
        case "$closed" in
            *"open=false"*) ;;
            *) fail "$expect stayed open after its viewer left: $closed" ;;
        esac
    fi

    # Break with an axe; the loot table and the container contents drop.
    ctl give minecraft:iron_axe 1 >/dev/null || fail "cannot give the axe"
    ctl wait 3
    ctl select minecraft:iron_axe >/dev/null || fail "cannot select the axe"
    ctl break "$x" 100 0 >/dev/null || fail "cannot break $expect"
    ctl wait 30
    [ "$(block_name "$x" 100 0)" = "minecraft:air" ] || fail "$expect did not break"
    local item_count apple_count
    item_count=$(total_item "$expect")
    apple_count=$(total_item minecraft:apple)
    echo "recovered: $expect x$item_count, apple x$apple_count"
    [ "$item_count" -ge 1 ] || fail "$expect dropped no item"
    [ "$apple_count" -ge 3 ] || fail "$expect dropped $apple_count apples, expected 3"
}

# Phase 1 is the vanilla control: the same harness, the same menu shape.
run_furniture "control (vanilla barrel)" minecraft:barrel minecraft:barrel 3
# Phase 2 is the port. NEGATIVE=1 swaps in a barrel so the id assertion fails.
run_furniture "port" "$PORT_BLOCK" "$MOD_BLOCK" 1

if [ "$NEGATIVE" = 1 ]; then
    fail "NEGATIVE=1 expected the storagedelight id assertion to fail"
fi

echo "PASS: vanilla-barrel control and storagedelight:oak_drawer place, 27-slot read, menu read, break/drop"

if [ "$SELFTEST" = 1 ]; then
    echo "== SELFTEST: a deliberately false assertion must fail the run =="
    after=$(ctl block 1 100 0)
    echo "the broken drawer at 1,100,0 reads $after; this run asserts it is still storagedelight:oak_drawer"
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
