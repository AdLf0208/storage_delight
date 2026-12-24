# Storage Delight for Horizon

A native Horizon port of **Storage Delight** (`axperty/storagedelight`, MIT) for
Minecraft 26.4.1: barrel-like storage furniture.

Every block the original registers is carried — **169** across twelve wood
families (oak, birch, spruce, jungle, acacia, dark oak, mangrove, cherry, pale
oak, bamboo, crimson, warped), fourteen furniture kinds per wood plus pale oak's
extra cabinet. Each is a barrel-shaped 27-slot container whose slots every face
reaches, opened with the vanilla three-row chest menu, drawn by the port as
upstream draws it — the vanilla chest screen texture, each block entity's own
`container.storagedelight.*` title and the inventory label — with the barrel's
`open` state driven by its viewer count:

- a drawer, a drawer with a door, a drawer with books, small drawers, a bookshelf
  with a door;
- a glass cabinet, a cabinet with glass doors, a single-door cabinet;
- six countertop cabinets (polished deepslate, polished andesite, polished tuff,
  polished blackstone, polished diorite, stone bricks).

The wooden furniture (141 blocks; the crimson and warped stems are not fuel
upstream) carries the original's 300-tick furnace fuel. The blockstates, models,
item definitions, textures, recipes, advancements, loot tables and language names
are the upstream mod's own MIT assets, rewritten for 26.4.1; the block entity
types, container, screen, `open` state and fuel data are a clean-room
Rust/content rewrite.

**Format: the SDK package (Horizon mod API 0.2).** One flat `storagedelight.hmod`
holds `horizon-mod.toml`, `Cargo.toml`, `src/lib.rs` (the one
`impl mod_api::Hooks`), `src/support.rs` (game glue), `src/runtime.rs` (the pure
model and its tests), and the content in `assets/` + `data/`. See
[notes.md § "Migration to the SDK format"](notes.md#migration-to-the-sdk-format)
for the file map, the helper→hook table and the traps.

Placement is horizontal only, as upstream's `HORIZONTAL_FACING`: clicking the up
or down face of a block still places the furniture on one of the four horizontal
facings, while a vanilla barrel clicked the same way faces up or down.

Not ported yet: the piglin anger on opening (the pin has no piglin-anger surface).
The per-block open/close sound, the `OPEN_BARREL` statistic and the horizontal
placement are ported. See [notes.md](notes.md) for the upstream analysis, the
gaps and the evidence.

The creative catalog is read back by the port's own client command,
`/storagedelight creative [edit on|off]`: it lists the carried tab's ids, the
search index's port items, and the tabs showing the oak drawer; `edit on` turns
on the `edit_creative_mode_tab_contents` hook, which inserts two marker stacks
around the mod tab's first item so the built tab can be compared with the base one.

## Build and test

No staging step and no mixin plan: the crate is compiled in place against the
SDK the build fetches into `.horizon/sdk/` (gitignored).

```sh
CARGO_INCREMENTAL=0 cargo test                        # runtime + glue tests
CARGO_INCREMENTAL=0 cargo clippy --all-targets -- -D warnings
cargo fmt --check                                     # not --all: that checks the SDK
rm -f Cargo.lock                                      # a packed lock changes the artifact
CARGO_INCREMENTAL=0 cargo horizon-mod build           # -> target/horizon-mod/storagedelight.hmod
cp target/horizon-mod/storagedelight.hmod ./storagedelight.hmod
cargo horizon-mod check storagedelight.hmod           # the registry's own check
cargo horizon-mod fits storagedelight.hmod --build ee172b7   # made for
sha256sum storagedelight.hmod
```

The ladder and in-game run are GitHub-hosted (Tier G primary) through
`ports/tools/gh-slice.sh prepare|dispatch|watch|mirror storagedelight`; local
build slots are fallback only.

`tools/gen_content.py` regenerates `assets/` and `data/` from an upstream checkout
(analysis aid; the carried files are in the tree).

`tools/e2e.sh` is the in-game scenario (every block, the fuel data, the screen
pixels against a vanilla chest, every recipe, plus a no-package control game and
fail-capable counterfactuals). A native `.hmod` needs a game the launcher built
with this package and `horizon-ctl` at the same pin:

```sh
ports/tools/launcher-game.sh build storagedelight
eval "$(ports/tools/launcher-game.sh env storagedelight)"
tools/e2e.sh
```

The pinned revisions are `[native]` in `horizon-mod.toml` (SDK `ee172b7`, mixins
`4b21053b`, game 26.4.1). Minecraft 26.4.1 assets come only from the campaign's
prepared root (`/home/adlf/Desktop/horizon/.local/horizon-client/26.4.1`).
