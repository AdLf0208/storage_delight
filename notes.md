# Storage Delight — port notes

Ported from **Storage Delight 26.07.01-1.21.11** (`axperty/storagedelight`,
branch `1.21.11-neoforge`, commit `6969cdc777c3544f0374053188af9d5b0d46ce82`,
MIT) for Minecraft 26.3. Local-only until the maintainer approves publishing
(ARCHITECTURE.md §8). The full upstream analysis and the pin probe are in
[`FINDINGS.md`](FINDINGS.md).

Status: `ported-partial` — **slice 1 is the oak family**: fourteen barrel-like
27-slot storage blocks, their upstream assets/data, and one native block-entity
+ container + menu + screen declaration shared by all fourteen. The other
eleven wood families are the same slice repeated (same template, container and
screen), deferred as content extension.

**Format (2026-11-18): the SDK package, mod API 0.2.** One flat
`storagedelight.hmod` (85,606 B) holds the manifest, the crate, `src/lib.rs`
(the one `impl mod_api::Hooks`), `src/support.rs` (glue), `src/runtime.rs` (the
pure model, byte-identical to the retired file, 6 tests), and the content in
`assets/` + `data/`. The retired `.hnmod` tree is preserved at
`ports/_shared/evidence/storagedelight/retired-hnmod-0.1.0/`; the migration
section at the end of this file is the map, the ladder and the traps.

**Class + tier (ledger): `integration` / `machines`.** Per
`horizon/docs/modpacks.md` a `machines` port is carried by block entities, a
menu/screen and container state, so the slice is a native port with carried-over
content, not content-only. The container, its screen and the block entity are
the machine half; the re-pin adds the barrel's `open` state.

At the campaign pin `83ad384f` (mixins `e8cd0aa`) the `open` state is
implemented through `mod_container_viewers` + `native_set_block_property`.

## Slice 1 blocks

`oak_drawer`, `oak_drawer_with_door`, `oak_drawer_with_books`,
`small_oak_drawers`, `oak_bookshelf_with_door`, `glass_oak_cabinet`,
`oak_cabinet_with_glass_doors`, `oak_single_door_cabinet`, and six
`oak_cabinet_with_*_countertop` blocks (polished deepslate / andesite / tuff /
blackstone / diorite, stone bricks). `oak_pantry_cabinet` has upstream assets
but is not registered upstream; it is excluded.

## Hooks

| Hook | Helper | What it does |
|---|---|---|
| `block_entity` (v1, API 15) | `block_entity.rs` | Gives each slice block a block entity whose type id is the block id. |
| `block_entity_container` (v1, API 16/17) | `block_entity_container.rs` | 27 slots, all six faces reach/insert/extract, menu `minecraft:generic_9x3`. |
| `screen` (v1, API 19) | `screen.rs` | 176×166 chest panel, 9×3 slots at vanilla chest positions, inventory at y=84. |
| `mod_container_viewers` (v1, API 124) | `container_viewers.rs` | Writes `open=true` while a viewer has the menu open and back to `false` when the last one leaves, as vanilla's `ContainerOpenersCounter`. |

`runtime.rs` holds the pure model (the 14 ids, `Container`, screen geometry,
`is_open(viewers)`) and its six tests; `support.rs` is the game-side glue
injected as `storagedelight_state`.

## Content (`.hmod`)

`content/` is the mod root (`horizon-mod.toml` + `assets/` + `data/`), generated
from the upstream checkout by `tools/gen_content.py`:

- 14 block declarations, each `template: minecraft:barrel`, hardness 2.5 and
  blast resistance 2.5 (upstream's `ofFullCopy(Blocks.BARREL)`), with the
  block item.
- Upstream blockstates (4 horizontal facings × `open`) plus the template
  barrel's `facing=up`/`facing=down` variants, so every one of the template's
  12 states has a model. Upstream places horizontally only; the template can
  face vertically, which is recorded as a deviation.
- Upstream block/item models and 36 textures (closed and open), item
  definitions, and the oak `en_us` names plus the `container.storagedelight.*`
  strings.
- Self-drop loot tables, the 14 shaped recipes and recipe advancements.
  `#c:glass_panes` (absent at 26.3) is replaced by the generated
  `storagedelight:glass_panes` tag over the 17 vanilla panes.
- `minecraft:mineable/axe` membership for all 14 blocks (the content-drop
  finding: the tag is needed for a tool break to drop) and one creative tab.

JSON files that upstream ships with a UTF-8 BOM are rewritten without one.

## Deviations / gaps

- **Menu title.** API 17 opens one of vanilla's `MOD_MENUS`; the three-row
  chest menu's title is vanilla's, not the per-block
  `container.storagedelight.drawer`/`cabinet` name. The names are shipped in
  the lang file for a later screen/title hook.
- **Vertical placement.** The `minecraft:barrel` template's
  `getStateForPlacement` can face up/down; upstream's `HORIZONTAL_FACING`
  never does. The blockstates cover the vertical states, and the storage
  behaviour is identical.
- **Menu is the vanilla chest layout**, not upstream's per-block GUI texture
  (`native_screen` draws Horizon's plain chest panel). No custom background
  or title is drawn.
- **No piglin anger / `OPEN_BARREL` stat.** Upstream's `useWithoutItem` awards
  `Stats.OPEN_BARREL` and angers nearby piglins; the content template's
  `Class::Barrel` opens the menu through the engine's own path, which does
  not run the mod block's `useWithoutItem`. Recorded; a native
  `right_click_block`/stat hook would be needed for parity.
- **Other wood families** (birch, spruce, jungle, acacia, dark oak, mangrove,
  cherry, pale oak, bamboo, crimson, warped) are deferred. They use the same
  `barrel` template and the same 27-slot container/screen, so extending the
  generator and the id list is the only work.

Skills: superpowers/using-superpowers,brainstorming,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

## Verification

Recorded from the job run (commands and exits):

- `cargo fmt --all -- --check`: clean.
- `cargo test --locked --offline`: **5 passed, 0 failed**.
- `cargo clippy --all-targets --locked --offline -- -D warnings`: exit 0,
  0 warnings.
- `cargo-horizon-mod horizon-mod build` (from `content/`): exit 0,
  `target/horizon-mod/storagedelight.hmod`.
- `cargo-horizon-mod horizon-mod check … --json`: exit 0, `"ok":true`,
  API 0.2, **71,196 bytes**, SHA-256
  `81305c26597617049e8275073944a26102940bc7163c76683d5481b261d8cfff`.
- `tools/horizon.py stage`: exit 0, staged at the pin.
- `cargo check` on the staged source: exit 0, **0 warnings** (after the
  `MOD_ID` dead-code fix).
- `cargo test … game::storagedelight::tests`: **5 passed, 0 failed**
  (531 filtered out).
- `cargo build` (dev): exit 0, `debug/horizon-client` and `debug/horizon-ctl`.
- `cargo build --profile fast` (client + ctl): exit 0.
- `tools/e2e.sh` (fast): **PASS**, exit 0.
- `NEGATIVE=1 tools/e2e.sh` (fast): exit 1 with the expected id failure.

| step | command | result |
|---|---|---|
| stage | `tools/horizon.py stage` | exit 0, `target/mixins/modded` |
| check | `cargo check … --bin horizon-client` | exit 0, 0 warnings |
| test | `cargo test … game::storagedelight::tests` | 5 passed, 0 failed |
| build | `cargo build … --bin horizon-client --bin horizon-ctl` (dev) | exit 0 |
| fast build | `cargo build … --profile fast` | exit 0, `fast/horizon-client`, `fast/horizon-ctl` |
| e2e (fast) | `tools/e2e.sh` | **PASS**: `vanilla-barrel control and storagedelight:oak_drawer place, 27-slot read, menu read, break/drop` |
| e2e negative | `NEGATIVE=1 tools/e2e.sh` | exit 1: `FAIL: placed minecraft:barrel, expected storagedelight:oak_drawer` |

The e2e differential is concrete: the vanilla barrel control places, reads 27
slots, shows the apple in a 27-slot menu and drops `barrel x1, apple x3`; the
port block does the same and drops `storagedelight:oak_drawer x1, apple x3`.
`NEGATIVE=1` puts a vanilla barrel in the port phase and the id assertion
fails, so the check is fail-capable.

### Pin bug seen in the debug e2e

`tick_remote_spawners` (`crates/horizon-client/src/game/spawner.rs:483`)
panics with `attempt to negate with overflow` in a debug build while the
remote level ticks. It is not reached by any Storage Delight code; the fast
profile (overflow checks off) is the campaign's e2e profile and is what the
final run uses. Recorded so a later debug-profile run is not mistaken for a
port failure.

### Container-read ordering

A mod container's item vector is grown to the menu's slot count when the menu
opens (`open_mod_menu` resizes `ModBlockEntity.items`). Before the first open,
`horizon-ctl container` therefore sees no slots; the e2e opens the menu first,
then reads/fills the container and reads the menu. The vanilla barrel control
is unaffected.

### Content schema finding (26.3 loot tables)

The first pass generated the 1.21 loot format
(`"conditions": [{"condition": "minecraft:survives_explosion"}]`) and the block
dropped nothing while its container contents spilled. 26.3's schema is a
single pool-level carrier, `"condition": {"type":
"minecraft:survives_explosion"}`; with that, the self-drop works (the e2e's
`recovered: storagedelight:oak_drawer x1`). `horizon-mod check` does not parse
loot tables, so only the in-game check caught it.

### Re-pin verification (2026-11-06, Horizon `83ad384f`, mixins `e8cd0aa`)

| Command | Evidence |
|---|---|
| `tools/horizon.py stage` | exit 0, `stage_changed: false` (tree current) |
| `tools/horizon.py check` | exit 0, 0 warnings (`target/horizon-check.log`) |
| `tools/horizon.py test` | **6 passed; 0 failed; 913 filtered out** (`target/horizon-test.log`) |
| `tools/horizon.py build` (fast) | exit 0, 0 warnings, `fast/horizon-client` |
| `tools/e2e.sh` (fast) | **PASS**, exit 0 (`/tmp/opencode/storagedelight-repin-e2e2.log`) |

The `open` state is now proved in game, with the vanilla barrel as the control:

```
placed: storagedelight:oak_drawer[facing=west,open=false]
open with a viewer: storagedelight:oak_drawer[facing=west,open=true]
open after the viewer left: storagedelight:oak_drawer[facing=west,open=false]
PASS: vanilla-barrel control and storagedelight:oak_drawer place, 27-slot read, menu read, break/drop
```

The e2e's `block_name` reads `ctl block`'s `.state` (the full state string); the
earlier run read `.block` (the bare id) and therefore could not see `open` at
all. The no-viewer control is the `open=false` printed immediately after
placement, before any menu is opened.

### Delivered artifacts

| file | size | SHA-256 |
|---|---:|---|
| `content/storagedelight.hmod` | 71,196 B | `81305c26597617049e8275073944a26102940bc7163c76683d5481b261d8cfff` |
| `storagedelight-26.7.1.hnmod` | 6,702 B | `477b534e77d9235df419a6e2d714d5e666cb771c8892cf880a2c3fe25a232059` |

The per-port build state was cleaned after the verified run; the sources,
`content/`, `notes.md`, `FINDINGS.md`, the `.hmod` and the `.hnmod` are kept.


## Re-pin `1d63e0a5` and the one-file bundle (2026-11-10)

**Class + tier** unchanged (class **integration**, tier **machines** — the
drawer is a 27-slot container with a menu). The port is now a **single
`.hnmod`**: the built content mod (furniture, models, textures, recipes, loot,
lang) travels inside the bundle at
`mixins/storagedelight/data/storagedelight-content.hmod`, and one
`embedded-content` injection at `horizon_client::game::mods::content_root`
writes it to `.horizon-cache/` and appends it to the dev list (AE2 pattern,
proved on `charginggadgets`, PR #526). `tools/package.sh` builds the `.hmod`,
copies it into `data/`, then packages; `tools/package.py` packs `data/` and
refuses a stale copy.

- Pin: Horizon `1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9` (`game.rs` SHA-256
  `64813cf4…cef80f`), mixins `5a64af938ec86b00d53d16a408aabc0038fb3e57`;
  `tools/horizon.py` defaults to the pin checkouts.
- Artifacts: `content/storagedelight.hmod` **71,196 B**, SHA-256
  `81305c26597617049e8275073944a26102940bc7163c76683d5481b261d8cfff`, 167
  entries; `storagedelight.hnmod` **43,262 B**, SHA-256
  `2bee0721f82ee05137cb92914703f9cb847ef0a6dfa963ba414b6662e42f613b`, 10 entries;
  `cargo horizon-mod check … --kind native-mod` exits 0. The superseded
  `storagedelight-26.7.1.hnmod` (no embedded content) was removed.
- Ladder: fmt clean, clippy `-D warnings` clean, `cargo test` 6 passed,
  `horizon.py stage/check/test/build` `cargo_exit: 0`, 0 warnings, 6 embedded
  tests, fast build.
- In game with **no `--dev-mod`**: control leg first (`.horizon-cache` unusable
  → the drawer item cannot be given and the block stays `minecraft:air`), then
  the barrel control and the drawer's place/27-slot read/menu read/break-drop.
  `PASS` + `EXIT:0` (`ports/_shared/evidence/storagedelight/e2e-embedded.log`);
  `NEGATIVE=1` fails as intended (`EXIT:1`).
- **Submission blocker (not a port defect):** `upstream_ready.py storagedelight`
  stands at `blocked(add-on parent not published)` — `farmersdelight` is
  `ported-partial` in the ledger but not yet published to
  `horizon-rust/horizon-mods`, and the registry closes add-ons whose parent is
  absent (`refinedstorage_quartz_arsenal`, #498). Every other gate passes
  (`--ignore-parents` is READY). The port is finished; it ships once the parent
  is published.

## Migration to the SDK format

*2026-11-18. Horizon's mod-API merge (#16941, launcher ≥ 0.2.70, PR #17992) retired `.hnmod`:
the registry closed every `.hnmod` submission with one reason, and an `.hnmod` no longer loads.
The new unit is **one flat `.hmod`** — content, native code, or both. This port's former bundle was
never published (the add-on parent gate held it), so **0.2.0 is a first publication**, not a
resubmission.*

Pins: SDK nightly **`0b14f8acfd97fa2c750e42795249dcc981178ca4`** (2026-11-18, `package_format` 6,
`content_api` "0.2"), mixins **`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`** (moved from
`5a64af93`), game 26.3. The SDK is cached in-tree at `../_shared/sdk/0b14f8a/` and copied into the
port as `.horizon/sdk/` (gitignored) so the builds are offline.

### File map

| 0.1.0 path | Now | Evidence |
|---|---|---|
| `mixins/storagedelight/runtime.rs` | `src/runtime.rs`, **copied with `cp`, `cmp`-checked** | `retired-hnmod-0.1.0/mixins/storagedelight/runtime.rs` |
| `mixins/storagedelight/support.rs` + `block_entity.rs`, `block_entity_container.rs`, `screen.rs`, `container_viewers.rs` | `src/support.rs` (glue) + `src/lib.rs` (the one `Hooks`) | `retired-hnmod-0.1.0/mixins/storagedelight/` |
| `mixins/storagedelight/horizon-mixin.toml` (5 `[[injection]]`, 2 `[[module]]`) | no plan: `Registrar` declarations, one Part, two typed `Hooks` methods | `retired-hnmod-0.1.0/mixins/` |
| `embedded_content.rs` + `mixins/storagedelight/data/storagedelight-content.hmod` (the AE2 write-out) | **gone**: one package carries `assets/` + `data/` itself | `retired-hnmod-0.1.0/mixins/` |
| `content/` (`horizon-mod.toml`, `assets/`, `data/`, its README, `storagedelight.hmod`) | package root: `assets/`, `data/`; the old content manifest merged into the root one | `retired-hnmod-0.1.0/content-old/` |
| `storagedelight.hnmod` (43,262 B) | `storagedelight.hmod` (85,606 B, native + content) | `retired-hnmod-0.1.0/` |
| `compatibility.json`, `rust-toolchain.toml` | `[native]` in `horizon-mod.toml`; the pinned commit decides the toolchain | `retired-hnmod-0.1.0/` |
| `tools/horizon.py`, `tools/package.py`, `tools/package.sh`, `Cargo.lock` | gone: staging and `.hnmod` packaging belong to the retired format; a packed lock changes the artifact | `retired-hnmod-0.1.0/tools/` (lock: deleted) |

**Kept:** `tools/e2e.sh` (rewritten for a launcher-built game, below), `tools/gen_content.py`,
`notes.md`, `FINDINGS.md`, `REPIN-AUDIT.md`, `VALIDATION.md`, `LICENSE`.
**Added:** `LICENSE-NOTICE.md` (licence provenance, inside the package), `README.md` (the package
root is packed, so the old `content/README.md` could not stay there), `.gitignore`
(`/target`, `/.horizon`, `/Cargo.lock`).

### Helper → hook table

Each former `[[injection]]` helper is a typed method, a `Registrar` declaration or a Part method;
the per-hook helper files are gone.

| 0.1.0 injection (hook, API) | 0.2.0 |
|---|---|
| `embedded-content` (`content_root`, AE2 HEAD, cancellable) | **none**: the flat `.hmod` carries the content |
| `block-entity` (`block_entity` 15, returned `(String, Compound)`) | `Hooks::register` declares fourteen `block_entity_type(path).blocks(&[path])`; `StoragePart::block_entity` answers `Some(Compound::new())` |
| `block-entity-container` (`block_entity_container` 16/17) | `Registrar::block_container(&block, container())` in `Hooks::register` — 27 slots, all six faces reach every slot, input and output |
| `screen` (`screen` 19, `NativeScreen`) | `StoragePart::screen` returns the SDK `Screen` (176×166, the 27 vanilla chest positions, inventory at 8/84) |
| `container-viewers` (`mod_container_viewers` 124, `game`/`dimension`/`pos`/`viewers`/`previous`) | `Hooks::mod_container_viewers` → `support::viewers`; the block is identified with `level.block(host,pos).id(host)` and written with `host.set_block_property(pos,"open",…)` |

The two `[[module]]`s (`runtime` as `crate::game::storagedelight`, `support` as
`crate::game::storagedelight_state`) are ordinary modules `src/runtime.rs` and `src/support.rs`;
there is no plan section and no injection site.

`uses.json` in the package is the build's own summary: **122 entries** — 11 hook entries
(`block_entity`, `screen`, `mod_container_viewers` and their fields; `blocks`), 14 methods
(`Hooks::register`, `Hooks::mod_container_viewers`, `BlockEntityPart::block_entity` and `::screen`,
`block_key`, `block_container`, `BlockStatesServerHost::set_block_property`, …), 3 parts
(`block`, `block_entity`, `menu`), 2 macros, 15 traits, 55 types, 1 capability
(`capability:registries`).

### Manifest mapping

| 0.1.0 | 0.2.0 |
|---|---|
| `[mod] id = "storagedelight"` | `id` (also the resource namespace) |
| `[mod] version = "26.7.1"` | `version = "0.2.0"` — the **port's** version, not upstream's `26.09.17` |
| `[mod] priority = 100` | gone; nothing in this slice needed ordering |
| `[compatibility] horizon_revision` | `[native] horizon = "0b14f8a…"` (40 hex) |
| the bundle's mixins revision | `[native] mixins = "e59da90…"` (40 hex; it moved from `5a64af93`) |
| — | `api = "0.2"`, `side = "both"`, `capabilities = ["registries"]`, `[native] game = "26.3"` |

`side = "both"` is the *installation*: an integrated server belongs to the client installation, so
single player and a LAN host need it. `authors = ["Axperty", "AdLf0208"]`; the licence text and its
provenance travel in `LICENSE` / `LICENSE-NOTICE.md`.

### The ladder (measured, all inside a build slot, `CARGO_INCREMENTAL=0`, no `--target-dir`)

| Step | Command | Result | Evidence |
|---|---|---|---|
| runtime only | `cargo test --offline` with `pub mod runtime;` and no glue | **6 passed, 0 failed** | `evidence/storagedelight/sdk-test-red-before-glue.log` (first half) |
| glue red first | the five glue tests with `todo!()` bodies | **6 passed, 5 failed** — `not yet implemented` | same log |
| tests | `cargo test --offline` | **11 passed, 0 failed** (6 `runtime::`, 5 `support::`) | `sdk-test.log` |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** | `sdk-clippy.log` |
| format | `cargo fmt --check` (**not** `--all`) | clean, exit 0 (one `cargo fmt` first; its diff and the `runtime.rs` `cmp` after it are evidence) | `sdk-fmt.log`, `sdk-fmt-red-before-format.log` |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | `SDK 0b14f8a … in ./.horizon/sdk`, `Built ./target/horizon-mod/storagedelight.hmod` | `sdk-build.log` |
| registry check | `cargo horizon-mod check storagedelight.hmod` | exit 0 (output below) | `sdk-check.log` |
| machine form | `cargo horizon-mod check … --json` | `"ok":true, "size":85606, "version":"0.2.0"` | `sdk-check-json.log` |
| fits | `cargo horizon-mod fits storagedelight.hmod --build nightly` | `Storage Delight:` / `0b14f8a  made for`, exit 0 | `sdk-fits.log` |
| second build | `rm -f Cargo.lock && cargo horizon-mod build` | **byte-identical** to the first | `sdk-build-second.log`, `sdk-sha256.log` |
| runtime untouched | `unzip -p storagedelight.hmod src/runtime.rs \| sha256sum` | `ba9d98d5…c44c` = `src/runtime.rs` = the retired file | `sdk-sha256.log` |
| carried content | 166 `assets/`+`data/` files diffed (size + sha256) against the 0.1.0 content package | **166 identical, 0 changed, 0 missing** | `sdk-entries.log` |

`check` output, verbatim:

```
storagedelight 0.2.0 (native-mod, format native-1/0b14f8acfd97fa2c750e42795249dcc981178ca4/e59da9094f0c2fdda6c627fe9eff22dec6a906f0, for 26.3)
  85606 bytes, SHA-256 991ffada5cf8b646226b4cf9db74a336a72ae4b1967d692c1867db398737869d, unsigned
  native source: unsandboxed; not executed by the registry check. Compile and test against the exact pinned Horizon and Mixins revisions before review.
```

The archive is **175 entries**: `horizon-mod.toml`, `Cargo.toml`, `LICENSE`, `LICENSE-NOTICE.md`,
`README.md`, `uses.json`, `src/` (3: `lib.rs`, `runtime.rs`, `support.rs`), `assets/` (107),
`data/` (59). **No `Cargo.lock`** (trap 5).

### Gaps

- **No in-game run of 0.2.0.** `horizon-launcher` is not installed on this machine, so nothing here
  can compile the package into a game: no `0b14f8a` client exists to launch. The 0.1.0 in-game
  evidence (`evidence/storagedelight/e2e-embedded.log`, `e2e-negative.log`) is **historical**: it
  proves the 0.1.0 hook set at the old pin, not this package. `tools/e2e.sh` is updated for a
  launcher-built game (`GAME=`, optional `CONTROL_GAME=`, `NEGATIVE=1`/`SELFTEST=1`) but its run is
  this port's first task on a machine with the launcher.
- **Menu title and background.** The screen keeps `own_labels = false` and `own_background = false`:
  the title is vanilla's three-row chest title, not `container.storagedelight.drawer`/`cabinet`
  (the strings ship in the lang file), and the panel is Horizon's plain one, not upstream's GUI
  texture. Same as 0.1.0.
- **`OPEN_BARREL` stat, piglin anger, open/close sound.** The barrel template's `Class::Barrel`
  opens the menu through the engine, which does not run the mod block's `useWithoutItem`; the
  viewer hook sets `open` but plays no sound. Need a native right-click/stat/sound route.
- **No redstone comparator output.** Upstream's `getAnalogOutputSignal` is
  `AbstractContainerMenu.getRedstoneSignalFromBlockEntity`; the container declaration is slots only.
- **Vertical placement.** The `minecraft:barrel` template can face up/down; upstream's
  `HORIZONTAL_FACING` never does. The blockstates cover both, so the storage behaviour is the same.
- **One block entity type per block** (`storagedelight:oak_drawer`, …) where upstream shares one
  type per furniture kind across woods (`drawer`, `countertop`, …). The retired port did the same;
  it is structural only — the type id is not gameplay-visible and this is the first publication.
- **Eleven wood families** still deferred (same template, container and screen).
- **No logger.** A native mod may not add the `log` crate; nothing in this glue needed diagnostics.

### Traps new to this port

1. **`.blocks()` takes a *path*, not a block id.** `block_entity_type("oak_drawer").blocks(&["oak_drawer"])`
   reads the bare name in the mod's namespace; passing `storagedelight:oak_drawer` would declare a type
   whose block never matches, and neither `build` nor `check` complains — the block would simply have
   no block entity in game. `support::type_path` strips `MOD_ID` + `:` and its test pins it.
2. **A build slot forwards to the remote box by default, where `cd ports/<id>` does not exist.** The
   SDK ladder runs *in the port*, so every step here used `BUILD_LOCAL=1 … build-slot.sh run`. Without
   it the command dies with `cd: ports/storagedelight: No such file or directory` (measured).
3. **A red run piped into `tee` exits 0.** `cargo test | tee …` returned exit 0 on the deliberately red
   glue run; only the log's `test result: FAILED. 6 passed; 5 failed` shows it. Later steps used
   `set -o pipefail` and/or `${PIPESTATUS[0]}` so the recorded exit is the tool's.
4. **`cargo test` creates the `Cargo.lock` the package must not carry.** It reappeared after the test
   and clippy steps, so it is removed immediately before *each* build (recipe trap 5); the delivered
   archive has 175 entries and no lock.
5. **`check --json` reports `"capabilities":[]` and `"side":null` for a native mod** even though the
   manifest declares both. Do not "fix" the manifest to match the JSON: the manifest inside the package
   is the authority and `uses.json` records `capability:registries`. (`enderstorage`'s JSON reads the
   same way.)
6. **`BlockKey::id` `expect`s a game backend** — it panics outside a hook, so the block identity is read
   inside `mod_container_viewers`, never in a test or at registration.
7. **The viewer hook's `dimension` is not "the current dimension".** The 0.1.0 glue compared it with the
   game's current level, which is a different question (the same coordinates exist in every level). The
   SDK route resolves the event's own level, reads the block there and ignores everything that is not
   this mod's furniture — so a vanilla barrel at the same coordinates is never opened from another level.
8. **A 1 → 2 viewer change must not rewrite `open`.** Every write re-sends the block state to clients;
   `should_write` keeps the write on the 0 ↔ non-0 edge only, as `ContainerOpenersCounter` does.
9. **The 0.1.0 e2e leg is not portable.** `EMBEDDED=1`/`CONTROL=1`/`.horizon-cache` asserted the AE2
   embedded-content pattern, which has no 0.2.0 counterpart; carrying it would "prove" a mechanism that
   does not exist. The script now takes `GAME=` (launcher-built) and an optional `CONTROL_GAME=` (a game
   built **without** the package — the real content control), plus `NEGATIVE=1`/`SELFTEST=1`.
10. **`registrar.block_key(id)` in the loop is fine, `registrar.item_part(registrar.item_key(id), …)`
    is not** — this slice attaches no item Parts, so the double-`&mut` trap did not bite here; noted so
    the next slice (which may add a placement Part) binds the key first.

## Slice 2 — the other eleven wood families and the whole jar's block data (0.2.1, 2026-11-21)

Pin **`0a875da91dbb0fdcb7ba8c42c11341aa229af51a`** (SDK nightly 2026-11-20) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.92 with
`nightly-2026-11-20-0a875da`. Class **content**, tier **machines** (unchanged).

**The gap this closes**, quoted from *Deviations / gaps* above:

> - **Eleven wood families** still deferred (same template, container and screen).
> - **One block entity type per block** …

and from the parent section's *Gaps*: *"No in-game run of 0.2.0"* — this slice is that run.
The family is the mod's own content: `BlockRegistry.java` registers **169** blocks, and the
port carried only oak's 14. Every one is the same `minecraft:barrel` template with one
27-slot container, one menu and one screen, so this is one slice of carried content plus the
block list, not eleven ports. Scanning the jar for the rest of the same blocks' data also
turned up the furnace-fuel data map the first slice had dropped (see *Upstream defects*).

### What changed

| area | 0.2.0 | 0.2.1 |
|---|---|---|
| `src/runtime.rs` | `OAK_BLOCKS` (14) | `FAMILIES` (12) + `BLOCKS` (169, `BlockRegistry` order) + `family_of`; container/screen/open rule unchanged |
| `src/support.rs` | declare 14 types/containers | declares all 169 (same loop, same Part); `type_path` test covers every id |
| `assets/` | 107 files | **1,280** — blockstates, closed/open models, item models and item definitions, 434 textures, 169 block names + the 10 container strings |
| `data/` | 59 files | **679** — 169 recipes, 169 advancements, 169 26.3 loot tables, 169 block declarations, the creative tab (169 items, upstream's order), `mineable/axe`, the glass-pane tag |
| fuel | absent | the 141 wooden blocks carry `minecraft:cooking_fuel { burn_time: 300, speed_multiplier: 1.0 }` (upstream's `neoforge/data_maps/item/furnace_fuels.json`); crimson/warped stems stay unfuelled, as upstream |
| package | 0.2.0, SDK `0b14f8a` | 0.2.1, SDK `0a875da` |

`tools/gen_content.py` now reads the ids and the tab order from `BlockRegistry.java` /
`CreativeTabRegistry.java` and **fails if they differ from `src/runtime.rs`'s `BLOCKS`**, so the
two lists cannot drift. Upstream analysis for this slice: `axperty/storagedelight`, branch
`1.21.11-neoforge` at `6969cdc777c3544f0374053188af9d5b0d46ce82` (shallow clone in scratch, deleted
after the read; the jar stays in `licence-cache/`). It also drops `neoforge:conditions` and rewrites the loot tables into
26.3's pool-level `condition` shape.

### Red → green (TDD)

The failing test came first, against the existing API (`sdk-test-red-before-slice2.log`):

```
thread 'runtime::tests::the_other_eleven_families_are_ours' (2028725) panicked at src/runtime.rs:125:13:
storagedelight:birch_drawer is registered upstream but is not ours
test result: FAILED. 11 passed; 1 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

Then the model, the glue and the content; `sdk-test.log`:

```
test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
```

The five new tests pin: 169 unique ids in the mod's namespace; every family contributes its
fourteen furniture kinds (pale oak fifteen); every id names its wood family (longest match, so
`dark_oak`/`pale_oak` are not read as `oak`); only the registered ids are ours (the unregistered
`oak_pantry_cabinet` is not); every block has its own, distinct block entity type path.

### In game (fail-capable, `ports/_shared/evidence/storagedelight-e2e/`)

`e2e-launcher.log` — **PASS + `EXIT:0`**, 2,030 s (launcher-built game, `--offscreen`, survival):

```
block PASS: 169 of 169 blocks placed, opened (27 slots, open true->false), fed and broken
  storagedelight:oak_drawer lights the furnace: minecraft:furnace[facing=north,lit=true]
  smelted 1 iron ingot(s), the drawer was consumed, the furnace is still lit at 200+ ticks
  counterfactual ok: storagedelight:crimson_drawer stays in the fuel slot and the furnace is minecraft:furnace[facing=north,lit=false]
recipe PASS: all 169 carried recipes craft, consume their ingredients and empty the grid
PASS: 169 blocks place/open/read/break, the wooden ones burn as 300-tick fuel while a crimson stem does not, and every carried recipe crafts with its ingredients consumed
EXIT:0
```

Per block the leg asserts: the given id places, the placed state starts with that id and is
`open=false`, an empty-hand interact opens the menu, **the menu shows 27 container slots, the
apple that was put in, and the title equals the block's own English name**, `open=true` while
viewed, `open=false` after closing, and an axe break returns the block and the apple.
The **control game** (`CONTROL_GAME`, built without the package) refuses the item and leaves
`minecraft:air`; `e2e-negative.log` places a vanilla barrel where the drawer is expected and
fails the id assertion (**`EXIT:1`**); `e2e-selftest.log` flips one assertion after the pass and
fails it (**`EXIT:1`**). `check-e2e-logs.py storagedelight-e2e --strict` → `logs=3 ok=3`.
The fuel leg's counterfactual is the mod's own: the two blocks differ only in the carried data.

### Coverage (every jar family → status)

| family (jar) | status | how |
|---|---|---|
| 169 registered blocks (12 woods) | **tested** | placed, state read, menu + title read, fed, opened/closed, broken, drop recovered — all 169 |
| 169 shaped recipes | **tested** | crafted one by one in a real table by `tools/craft_all.py`: result id/count, every ingredient consumed, grid empty |
| 169 self-drop loot tables | **tested** | the break leg recovers the block item for every one |
| `minecraft:mineable/axe` membership | **tested** | the axe break drops the block for every one |
| `#storagedelight:glass_panes` tag | **tested** | the 24 glass-cabinet recipes name it as an ingredient and craft (a missing tag member would leave the result empty) |
| creative tab (169 items, upstream order) | carried, not asserted | `data/storagedelight/horizon/creative_tab/storagedelight.json`; every id in it is given in game, but the creative screen is not read back at this pin |
| furnace fuel (141 wooden blocks) | **tested** | the furnace lights, the drawer is consumed, 1 raw iron smelts and the furnace is still lit past 200 ticks; a crimson stem does not light it |
| container/menu/viewer `open` | **tested** | 27 slots, apple in menu, `open=true`→`false`, during the block leg |
| per-block GUI texture/background | **not ported** | the screen keeps Horizon's plain 176×166 chest panel (`own_background=false`); carrying 169 GUI textures is a client half of its own |
| per-block open/close sound, `OPEN_BARREL` stat, piglin anger | **not ported** | the barrel template opens the menu through the engine, which does not run the mod block's `useWithoutItem`; needs a `right_click_block` + `play_level_sound_at_position` + `player_stat_award` route |
| redstone comparator output | **tested** | the comparator leg of `tools/e2e.sh` (hosted run `49834193381`): empty drawer 0, one full stack 1 (27-slot denominator), all 27 slots 15, vanilla barrel differential 1 |
| per-block menu title (`container.storagedelight.*`) | **deviation** | the menu title is the block's own name ("Oak Drawer"), not upstream's shared "Drawer"; asserted per block |
| vertical placement | **deviation** | the barrel template can face up/down; upstream is horizontal-only; blockstates cover both |

### Upstream defects fixed

1. **`pale_oak_cabinet` had no translation key.** `assets/storagedelight/lang/en_us.json`
   carries 168 `block.storagedelight.*` keys for 169 registered blocks; `pale_oak_cabinet` is
   the only one missing, so it would show its raw key. The port ships
   `"block.storagedelight.pale_oak_cabinet": "Pale Oak Cabinet"` (`LANG_FIXES` in
   `tools/gen_content.py`) and the e2e asserts the menu title for every block.
2. **`pale_oak_cabinet` had no furnace-fuel entry.** The same block is the only wooden block
   missing from `neoforge/data_maps/item/furnace_fuels.json` (140 of 141), while its fourteen
   pale-oak siblings burn 300 ticks. The port gives it the same 300; crimson/warped stay
   unfuelled because they are stems. Visible effect: it burns in a furnace like the rest of the
   set instead of being inert.

Both are worth an upstream report (two one-line data fixes); none was filed (the orchestrator
files).

### Deviations and harness findings at this pin

- **The menu title is the block name** ("Oak Drawer", "Pale Oak Cabinet"), not upstream's
  `container.storagedelight.drawer`/`cabinet` string. The 0.2.0 note said the title was
  vanilla's; at this pin `ctl screen` reports the server's menu title as the block's name, so
  the strings ship unused and the gap is narrower than recorded. Asserted for all 169.
- **`neoforge:conditions` has no 26.3 counterpart.** The one recipe carrying it
  (`pale_oak_cabinet`, "only when Farmer's Delight is absent") is carried unconditionally so
  the block stays obtainable; the port's parent (`farmersdelight`) is a separate package here,
  so the condition has nothing to test.
- **`--headless` cannot read a container menu at this pin.** `ctl screen` times out while a
  container screen is open, and `ctl screen`/`click-slot` are what the menu and recipe legs
  need; `--offscreen` (renderer, no window) works. The leg therefore launches offscreen and
  stays survival (not `--creative`) so the break leg still drops.
- **The `open` write trails the menu packet by a tick or two.** A single read right after
  `wait-for screen container` failed intermittently (2 of 4 short runs) with `open=false`;
  `wait_state` now polls up to 8×4 ticks and prints how long it took. A write that never
  arrives still fails.
- **`ctl screen` reports a container menu's slots only with the renderer on**, and
  `ctl menu` reports the *local* menu (`screen: "inventory"`, no slots) for a remote container —
  the `screen` reply is the one to read.
- The block entity type is still one per block (169 types) where upstream shares one per
  furniture kind; structural only, not gameplay-visible.

### Verification (0.2.1)

| step | command | result | log |
|---|---|---|---|
| tests | `cargo test --offline` | **15 passed, 0 failed** | `sdk-test.log` |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** | `sdk-clippy.log` |
| format | `cargo fmt --check` | clean, exit 0 | `sdk-fmt.log` |
| package A | `rm -f Cargo.lock && cargo horizon-mod build` | 881,594 B | `sdk-build.log` |
| package B | the same again | **`cmp`-identical** to A | `sdk-build-second.log`, `sdk-sha256.log` |
| check | `cargo horizon-mod check storagedelight.hmod` | exit 0 (below) | `sdk-check.log` |
| check (json) | `… --json` | `"ok":true`, `"size":881594`, `"version":"0.2.1"` | `sdk-check-json.log` |
| fits (pin) | `… fits storagedelight.hmod --build 0a875da` | `0a875da  made for`, exit 0 | `sdk-fits.log` |
| fits (other build) | `… --build 0b14f8a` | `0b14f8a  fits`, exit 0 | `sdk-fits-other.log` |
| gate | `python3 ports/tools/verify-sdk-package.py storagedelight` | **1/1** | — |
| in game | `e2e-launcher.log` / `e2e-negative.log` / `e2e-selftest.log` | PASS `EXIT:0` / FAIL `EXIT:1` / FAIL `EXIT:1`; `--strict` `logs=3 ok=3` | `evidence/storagedelight-e2e/` |

`check` output, verbatim:

```
storagedelight 0.2.1 (native-mod, format native-1/0a875da91dbb0fdcb7ba8c42c11341aa229af51a/e59da9094f0c2fdda6c627fe9eff22dec6a906f0, for 26.3)
  881594 bytes, SHA-256 719980df2786c78cf1a239f6c3884ddb61a7187a9ce39d4df9d45b43af973ca3, unsigned
  native source: unsandboxed; not executed by the registry check. Compile and test against the exact pinned Horizon and Mixins revisions before review.
```

### Delivered artifact (0.2.1)

| file | size | SHA-256 | entries |
|---|---:|---|---:|
| `storagedelight.hmod` | **881,594 B** | `719980df2786c78cf1a239f6c3884ddb61a7187a9ce39d4df9d45b43af973ca3` | **1,968** (`horizon-mod.toml`, `Cargo.toml`, `LICENSE`, `LICENSE-NOTICE.md`, `README.md`, `uses.json`, `src/` 3, `assets/` 1,280, `data/` 679) — **no `Cargo.lock`** |

The superseded 0.2.0 (`85,606 B`, `991ffada…3869d`, 175 entries) was replaced. `src/runtime.rs`
inside the package is byte-identical to the tree's (`verify-sdk-package.py`).

## Slice 3 — recut at `7ec3f5b` (0.2.2) and the comparator proof (2026-12-16)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged).

### Gate

- **Scoped goal source.** The notes tail carries no `## Next slice` section
  (`grep -n "Next slice" ports/storagedelight/notes.md` → exit 1, no match), so
  the next workable row is taken from the coverage table above, quoted
  verbatim: *"redstone comparator output | not ported | `analog_output`/`has_analog_output`
  exist at this pin; the container's fill would be read from the block entity"*.
- **Licence.** `licence-gate.py storagedelight` → exit **0**: `MIT status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` → exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
  `precheck-mod.py` exits 0 and prints `DO NOT DISPATCH` only because the port
  is already ported (a continuation slice, not a new dispatch).
- **Merge state** (`gh api repos/horizon-rust/horizon-mods/contents/mods/storagedelight.toml`):
  `main` carries `0.2.0` and `0.2.1`; `gh pr list --author @me --search storagedelight`
  → `[]` (no open request). `0.2.2` is unused.
- **Manifest re-measured:** `version = "0.2.1"`, `[native] horizon = "0a875da9…af51a"`
  (retired pin) → **recut needed**. Delivered package re-measured:
  `storagedelight.hmod` **881,594 B**, SHA-256
  `719980df2786c78cf1a239f6c3884ddb61a7187a9ce39d4df9d45b43af973ca3` = the
  registry's 0.2.1 record.
- **Author repo:** registry `source = https://github.com/AdLf0208/storage_delight`;
  `gh repo view` → public, default branch `main` (only branch). Tier G applies.

### Recut

`ports/tools/repin-port.sh storagedelight --bump patch --apply` → exit 0:
`version = "0.2.2"`, `[native] horizon = "7ec3f5b46c…"`, SDK staged from
`ports/_shared/sdk/7ec3f5b/` (`build = 7ec3f5b46c…`), retired `0a875da`/`0b14f8a`
caches removed. No source change was needed for the pin move (the port uses
`Screen`/`ModContainer`/`BlockEntityPart`/`BlockPart`/`ModContainerViewersEvent`,
none of the pin's enumerated breaking items).

### Comparator family

The pin surface: `BlockPart::analog_output` / `has_analog_output`
(`AnalogOutputEvent { dimension, pos, state, face, output }`,
`HasAnalogOutputEvent { state, output }`); the engine's own container path reads
the mod block entity's slots (`Containers::signal`,
`horizon-client/src/game/blocks/machines/mod.rs:640`, reached from
`level_access.rs:813`). The harness leg proves it in game: an empty drawer
reads 0, one full stack reads 1 (only a 27-slot denominator gives 1), all 27
slots read 15, and a vanilla barrel holding the same stack reads the same
value.

### Package (0.2.2)

| step | command | result |
|---|---|---|
| package A | `rm -f Cargo.lock && cargo horizon-mod build` | exit 0, `SDK 7ec3f5b …`, 881,591 B |
| package B | the same again | **`cmp`-identical** to A: SHA-256 `41b633236f1c19624cb8bfe3d82d992904866aa086255ca3e46959a864391b25` |
| delivered | `storagedelight.hmod` at the port root | **881,591 B**, same SHA-256, version inside `0.2.2` |
| check | `cargo horizon-mod check storagedelight.hmod` | exit 0: `storagedelight 0.2.2 (native-mod, format native-1/7ec3f5b…/e59da909…)` |
| check (json) | `… --json` | `"ok":true`, `"size":881591`, `"version":"0.2.2"` |
| fits (pin) | `… fits storagedelight.hmod --build 7ec3f5b` | `7ec3f5b  made for`, exit 0 |

### Comparator family (measured, hosted run `49834193381`)

The pin's own surface carries `BlockPart::has_analog_output` / `analog_output`
(`HasAnalogOutputEvent { state, output }`, `AnalogOutputEvent { dimension, pos,
state, face, output }`), and the engine already computes a mod container's signal
from its slots (`Containers::signal`, `machines/mod.rs:640`, reached from
`level_access.rs:813`). No glue was needed; the harness proves it in game:

```
== comparator: the container's fill is the block's analog output ==
  ok   readout path: a redstone block reads 15
  ok   vanilla barrel, one full stack: container formula 1, comparator output 1
  ok   empty drawer: comparator output 0
  ok   drawer, one full stack: container formula 1, comparator output 1
  ok   drawer, all 27 slots: container formula 15, comparator output 15
```

The vanilla barrel is the differential (the same readout path against a vanilla
container), and `drawer, one full stack` reads 1, a value only the 27-slot
denominator produces (a 1-slot view would read 15). The readout is a redstone
wire in front of a comparator, read from the wire's `power`.

Two harness defects were found and fixed on the way (kept because both could
have been misread as port defects):

1. **Reach.** `ctl place` at x=6 fails in survival (`FAIL: cannot place
   storagedelight:oak_drawer`, run `49795137409`); the leg now stands at x=2,
   beside the player.
2. **A comparator computes only when a neighbour changes.** Placing it beside
   an existing container tells it nothing (the pin's own redstone test says
   so), so the leg re-places the wire in front of it after every content change
   (`poke`). Before that, both the drawer **and the vanilla barrel** read 0
   with `powered=false` (run `49810292050`) — the barrel reading 0 proved the
   harness, not the port, was wrong.

A third run (`49816572998`) was green but its SELFTEST assertion was vacuous
(`SELFTEST run did not fail`, `EXIT:2`) because the comparator leg left a drawer
at the SELFTEST's position; the leg now breaks its drawer, and run `49834193381`
is the accepted one with a genuine `FAIL` + `EXIT:1` inversion.

### Verification (0.2.2, hosted run `49834193381`)

Tier G primary: `AdLf0208/storage_delight` branch
`test/github-actions-storagedelight` at the exact slice bytes, dispatched with
`gh-slice.sh dispatch storagedelight --backend github` after CircleCI's dispatch
answered **HTTP 401** (suspended token; the route probe asked for Circle first,
the override kept GH on the same prepared branch). Logs mirrored to
`ports/_shared/evidence/github-actions-probes/storagedelight/run-49834193381/`
and copied into `ports/_shared/evidence/storagedelight/repin-7ec3f5b/`.

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **15 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0`, 0 warnings |
| native build | `native-build.log` | `native-7ec3f5b-f116d2345869 built and selected for its instance.`, `EXIT:0` |
| package build (in workflow) | `package-build.log` | `SDK 7ec3f5b …`, `Built ./target/horizon-mod/storagedelight.hmod`, `EXIT:0` |
| package check/fits | local, recorded in `repin-7ec3f5b/` | `check` exit 0 `ok:true` 881591 B; `fits` `7ec3f5b  made for` |
| e2e (default) | `e2e-hosted.log` | **PASS** + `EXIT:0`: 169/169 blocks, fuel, comparator (above), all 169 recipes |
| e2e (inverted SELFTEST) | `e2e-selftest.log` | **FAIL** + `EXIT:1`: `the broken drawer at 2,100,0 reads {"block":"minecraft:air",…}; this run asserts it is still storagedelight:oak_drawer` |
| verify-sdk-package | `python3 ports/tools/verify-sdk-package.py storagedelight` | **1/1**, exit 0 |
| check-slice --strict | `python3 ports/tools/check-slice.py storagedelight --strict` | exit 0, `problems=0` |
| check-e2e-logs --strict | `python3 ports/tools/check-e2e-logs.py storagedelight storagedelight-e2e --strict` | `logs=7 ok=7`, exit 0 |
| skills gate | `python3 ports/tools/check-skills.py --notes ports/storagedelight --strict` | `SKILLS GATE: PASS`, exit 0 |

The earlier hosted attempts (`49795137409`, `49800685056`, `49810292050`,
`49816572998`) are kept in the probes tree; `49816572998` is green overall but
its SELFTEST was vacuous (above), so it is not the acceptance run.

### Delivered artifact (0.2.2)

| file | size | SHA-256 | entries |
|---|---:|---|---:|
| `storagedelight.hmod` | **881,591 B** | `41b633236f1c19624cb8bfe3d82d992904866aa086255ca3e46959a864391b25` | **1,968** — no `Cargo.lock` |

Four builds of the final tree (two before deploying, two re-run for the logs)
were byte-identical; `src/runtime.rs` inside the package is the tree's
(`verify-sdk-package.py`: `runtime byte-identical ae6bb2445780`).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

### Next slice

The next workable gap row from the coverage table is *"per-block open/close
sound, `OPEN_BARREL` stat, piglin anger | not ported | the barrel template opens
the menu through the engine … needs a `right_click_block` +
`play_level_sound_at_position` + `player_stat_award` route"*. It fits the
`machines` tier (behaviour of the block's own interaction, no new content), and
the pin carries all three hooks (`RightClickBlock`, `PlayLevelSoundAtPosition`,
`PlayerStatAward`). The in-game assertion that would prove it:
`ctl command "scoreboard objectives add opened minecraft.custom:minecraft.open_barrel"`
and `ctl command "scoreboard players get <player> opened"` read N before,
`ctl interact X 100 0 up` on a drawer, and the same read is N+1 after; the
counterfactuals are a vanilla barrel (increments the same objective) and a
drawer that is only placed (no increment). Also worth a small slice: the
per-block GUI background (`own_background`), which is the client half of the
screen.

## Slice 4 - the drawer's `OPEN_BARREL` stat and its open/close sound (0.2.3, 2026-12-16)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged).

### Gate

- **Scoped goal.** The previous section's `## Next slice`, quoted verbatim:
  *"per-block open/close sound, `OPEN_BARREL` stat, piglin anger | not ported |
  the barrel template opens the menu through the engine, which does not run the
  mod block's `useWithoutItem`; needs a `right_click_block` +
  `play_level_sound_at_position` + `player_stat_award` route"*.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**:
  `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
  `precheck-mod.py` exits 0 and prints `DO NOT DISPATCH` only because the port
  already exists (a continuation slice, not a new dispatch).
- **Merge state.** `gh api repos/horizon-rust/horizon-mods/contents/mods/storagedelight.toml`:
  `main` carries `0.2.0` and `0.2.1`; `gh pr list --search storagedelight` -> **#2628
  `Update storagedelight 0.2.2` OPEN, `mergedAt: null`**; `0.2.3` unused (search `[]`).
- **Manifest re-measured:** `version = "0.2.2"`, pin `7ec3f5b`; delivered package
  881,591 B, SHA-256 `41b63323…391b25`.
- **Author repo:** `AdLf0208/storage_delight` (public, default `main`, branches
  `main` + `test/github-actions-storagedelight`). Tier G applies.

### Upstream gate (source read, cited from the clone)

Every registered block's `useWithoutItem` opens the menu, awards the stat and
angers piglins: `block/DrawerBlock.java:52-53` (`player.awardStat(Stats.OPEN_BARREL);
PiglinAi.angerNearbyPiglins(serverlevel, player, true);`), the same two lines in
all nine block classes (`BookshelfDoorBlock:54-55`, `CabinetBlock:55-56`,
`CabinetCountertopBlock:55-56`, `CabinetVariantBlock:54-55`, `DrawerBooksBlock:53-54`,
`DrawerDoorBlock:52-53`, `GlassCabinetBlock:54-55`, `SmallDrawersBlock:52-53`).
The block entities play the sound from their `ContainerOpenersCounter`:
**barrel open/close** for `DrawerBlockEntity:39-44`, `DrawerBooksBlockEntity:40-45`,
`SmallDrawersBlockEntity:39-44`, `CabinetBlockEntity:42-47`,
`CabinetCountertopBlockEntity:42-47`; **wooden-trapdoor open/close** for
`DrawerDoorBlockEntity:39-44`, `BookshelfDoorBlockEntity:40-45`,
`CabinetVariantBlockEntity:39-44`, `GlassCabinetBlockEntity:39-44`. Each plays
`level.playSound(null, d0, d1, d2, sound, SoundSource.BLOCKS, 0.5F,
level.random.nextFloat() * 0.1F + 0.9F)` at the block centre
(e.g. `DrawerBlockEntity.java:134`).

The pin: a mod block's use takes `open_mod_menu` (`game.rs:4415`), while the
vanilla block-entity branch above it awards the stat (`game.rs:4405`) and plays
the opener-edge sound (`game.rs:4413`), both keyed by the vanilla block name
(`world/storage.rs:22-33`, `blocks/block_entity_anims.rs:187-199`). So a mod
block on the barrel template gets neither, which is the measured gap.

### Hook route (measured, not the guess in the old notes)

The old `## Next slice` guessed `right_click_block` + `play_level_sound_at_position`
+ `player_stat_award`. The pin has a better, exact surface: **`BlockPart::use_without_item`**
(`hooks/block_use_without_item.rs`: `BlockBehaviour.useWithoutItem`, server, main
hand, after the item phase) - the very method upstream's stat lives in. The port
implements **that**, plus the sound in the existing `mod_container_viewers`
edge. `right_click_block` was not needed; `player_stat_award` and
`play_level_sound_at_position` are the dispatch paths the host helpers route
through (`PlayerRef::award_stat` -> `Player.awardStat`; `LevelRef::play_sound`
-> `Level.playSeededSound`), and the port rewrites/vetoes neither.

### What changed

| area | 0.2.2 | 0.2.3 |
|---|---|---|
| `src/runtime.rs` | 15 tests | `OPEN_BARREL_STAT`, `SOUND_VOLUME`, `SoundFamily`, `sound_family`, `sound`, `sound_pitch`, `sound_position`, `open_stat` + 5 tests (**20**) |
| `src/support.rs` | 5 glue tests | `StoragePart::use_without_item` awards `Stats.OPEN_BARREL` (via `PlayerRef::award_stat`); `viewers()` also plays the family's open/close at the 0<->non-0 edge (via `LevelRef::play_sound`) |
| `tools/e2e.sh` | comparator, fuel, recipes | `check_stat` phase + screenshot in the open menu; `SELFTEST=1` inverts the stat assertion, `SELFTEST=block` keeps the old drawer inversion |

Red first (hosted, `ccc3928f-57a5-4450-b2f5-db82be6a866a`): the new tests
against the missing surface compiled to **EXIT:101**, 27 errors
(`cannot find function sound_family`, `open_stat`, ...). A preceding run
(`3a0762fc-...`) was red at `cargo fmt --check` only; the file was formatted and
re-dispatched, which is why the compile-error red is the recorded TDD step.

### Verification (hosted GitHub run `49864846739`)

Route: `ROUTE_DECISION backend=github kind=full override=--backend (route said circle)`
- Circle was tried first for the full run: its ladder passed (20 tests) but its
  **e2e job died in the template's env step**, `/bin/bash: line 20: E2E_HOME:
  unbound variable` (pipeline `041886c2-155c-4386-8fd4-98e29d96bf24`, workflow
  `dc0977e6-...`); the same template defect is why the fallback re-dispatch ran
  on GitHub. Logs mirrored under
  `ports/_shared/evidence/github-actions-probes/storagedelight/run-49864846739/`
  and copied to `ports/_shared/evidence/storagedelight/stat-7ec3f5b/`.

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **20 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0`, 0 warnings |
| native build | `native-build.log` | `native-7ec3f5b-82e2d14b618a built and selected for its instance.`, `EXIT:0` |
| package build (in workflow) | `package-build.log` | `SDK 7ec3f5b ...`, `Built ./target/horizon-mod/storagedelight.hmod`, `EXIT:0` |
| e2e (default) | `e2e-hosted-stat.log` | **PASS** + `EXIT:0` |
| e2e (inverted SELFTEST) | `e2e-selftest-stat.log` | **FAIL** + `EXIT:1` |

The stat leg in the default run:

```
== OPEN_BARREL stat: an open awards it, a placed drawer does not ==
  ok   vanilla barrel: OPEN_BARREL 0 -> 1
  ok   placed, never opened: OPEN_BARREL stays 1
  ok   storagedelight:oak_drawer: OPEN_BARREL 1 -> 2
  ok   second open: OPEN_BARREL 2 -> 3
```

and the inversion (the same objective after the second open):

```
== SELFTEST: a deliberately false assertion must fail the run ==
the OPEN_BARREL score is 3; this run asserts it did not move from 1
FAIL: SELFTEST run: the flipped assertion (the OPEN_BARREL score is still 1) failed the run, as required
EXIT:1
```

The vanilla barrel is the differential (same objective, +1), the untouched
drawer the counterfactual (no move), and the second open proves one award per
use, not per viewer.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| `OPEN_BARREL` stat on every use | **tested** | `check_stat`: vanilla barrel 0->1, placed drawer stays, drawer 1->2, second open 2->3; `SELFTEST=1` inverts it |
| open/close sound | **tested at the edge, not audible** | unit-pinned family ids per block (`sound_family`); the e2e's `open true->false` is the edge it plays at. `ctl` exposes no played-sound readback at the pin (no sound command, `events` carries none), so no heard assertion is claimed |
| piglin anger | **blocked(no piglin-anger surface)** | the pin has no piglin anger helper or hook (only `enderman_anger`); upstream `PiglinAi.angerNearbyPiglins` has no port target |
| per-block GUI texture/background, menu title | not ported | unchanged; the screen keeps `own_background=false`/`own_labels=false` |

### Deviations / notes

- **Pitch is fixed at 0.95** (the middle of upstream's `0.9..1.0`): the host's
  random is a `horizon_core` type whose draw trait is not re-exported under a
  name the mod API guarantees. Volume 0.5 matches.
- The stat is awarded at `use_without_item` - the exact vanilla point - so no
  hand/spectator/side guard is needed (the pin runs it server-side, main hand,
  after the item phase).
- No upstream defect was found in this family.

### Package (0.2.3)

| step | command | result |
|---|---|---|
| package A | `rm -f Cargo.lock && cargo horizon-mod build` | exit 0, `SDK 7ec3f5b ...`, 885,070 B |
| package B | the same again | **`cmp`-identical** to A: SHA-256 `786c0d50aa40a0741c1bec74b983090d3f7bfd1aa3e9860935318e5aa962feb6` |
| delivered | `storagedelight.hmod` at the port root | **885,070 B**, same SHA-256, version inside `0.2.3` |
| check | `cargo horizon-mod check storagedelight.hmod` | exit 0: `storagedelight 0.2.3 (native-mod, format native-1/7ec3f5b.../e59da909...)` |
| check (json) | `... --json` | `"ok":true`, `"size":885070`, `"version":"0.2.3"` |
| fits (pin) | `... fits storagedelight.hmod --build 7ec3f5b` | `7ec3f5b  made for`, exit 0 |
| gate | `python3 ports/tools/verify-sdk-package.py storagedelight` | **1/1**, exit 0 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 1 frame(s), sha256 175f624279f64c401cbea81f4bbcc0d8db8d7a9a8c7c4eb0e5231f290e3b1178, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend); first tried circle -> failed: E2E_HOME: unbound variable (pipeline 041886c2-155c-4386-8fd4-98e29d96bf24); fallback github

The frame (`storagedelight-open-menu.png`, 320x464, taken while the oak
drawer's menu was open) shows the rendered container screen with the 9x3
storage grid above the player inventory, matching the parsed assertions (menu
open, 27 slots); it was read-open against them, its sha256 recorded above, and
the PNG deleted locally.

## Next slice

The next workable gap row is *"per-block GUI texture/background | not ported |
the screen keeps Horizon's plain 176x166 chest panel (`own_background=false`)"*
plus the menu title row (`own_labels=false`). It fits the `machines` tier (the
screen half of the same block), and the pin's `Screen` carries `own_labels` and
`own_background` with `screen_draw` for the mod's own GUI textures. The concrete
in-game assertion: open `storagedelight:oak_drawer` and read `ctl screen` -
today the title is the block's own name and the panel is Horizon's; after the
slice the title must be the shipped `container.storagedelight.drawer` string and
a screenshot must show the upstream texture (read-open, pixel-different from the
vanilla chest panel), with a vanilla chest as the control.

## Slice 5 - the screen's own chest texture and container title (0.2.4, 2026-12-17)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged).

### Gate

- **Scoped goal.** The previous section's `## Next slice`, quoted verbatim: *"per-block GUI
  texture/background | not ported | the screen keeps Horizon's plain 176x166 chest panel
  (`own_background=false`)"* plus the menu title row (`own_labels=false`).
- **Licence.** `licence-gate.py storagedelight` -> exit **0**:
  `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `gh api repos/horizon-rust/horizon-mods/contents/mods/storagedelight.toml`:
  `main` carries 0.2.0, 0.2.1 and 0.2.2; PR **#2628** (`Update storagedelight 0.2.2`) is
  **MERGED** (2026-12-16T18:23:35Z); PR **#2652** (`Update storagedelight 0.2.3`) is **OPEN**
  (`mergedAt: null`); **0.2.4 is unused**.
- **Manifest re-measured:** `version = "0.2.4"`, `[native] horizon = "7ec3f5b46c…"`; the
  delivered 0.2.3 package was 885,070 B, SHA-256 `786c0d50…62feb6`.
- **Author repo:** `AdLf0208/storage_delight` (public), branch
  `test/github-actions-storagedelight`. Tier G applies.

### Adopted work (disclosure)

The tree already carried unrecorded work of a session that died before recording it:
`src/runtime.rs`/`src/support.rs`/`tools/e2e.sh`/`horizon-mod.toml` were last written
2026-12-16 21:45-22:55 with **no live process** owning the port, and `var/autopilot/NEXT.md`
lists storagedelight among the sessions that died with "Account authentication is
unavailable". This session verified that work (its own test binary reported 24 passed),
finished the harness, and produced all of the evidence below. The red run below is
**reconstructed** by reverting the two new flags - it is not the original session's run,
which left no record.

### Upstream gate

Upstream's screen is vanilla's `ContainerScreen` over a three-row `ChestMenu`: it draws
`generic_54` (176 wide, `114 + 3 * 18 = 168` high), the title from each block entity's
`getName()` (`Component.translatable("container.storagedelight.<kind>")`) and the
`container.inventory` label. Upstream ships **no `textures/gui` of its own** (only block
textures): re-measured here, `find assets -path "*gui*"` over the port's carried assets is
empty, and the port's `en_us.json` carries the nine `container.storagedelight.*` strings.

The pin hands exactly those two decisions to the mod: `draw_native_screen`
(`horizon-client/src/game/native_hooks/shared.rs:3309`) draws the plain panel and slot frames
only when `!own_background`, calls the mod's `screen_draw` over it, and returns before the
title/label drawing when `own_labels` is set. `Screen` carries both flags
(`horizon-mod-vocab/src/client/types.rs:998`), and the draw context has `sprite`
(vanilla `gui/...` names included) and `text` (`host/draw.rs:37`).

### What changed

| area | 0.2.3 | 0.2.4 |
|---|---|---|
| `src/runtime.rs` | 20 tests total | `Furniture::title_key`/`title`, `furniture_of`, `GUI_TEXTURE`, `CONTAINER_ROWS`, `screen_top_height`, `INVENTORY_TEXTURE_V`, `TITLE_AT`, `LABEL_COLOR`, `inventory_label_y`, `INVENTORY_LABEL_KEY`/`INVENTORY_LABEL` + 4 tests (**24** total) |
| `src/support.rs` | `screen()` 176x166, plain panel | `screen()` 176x168 with `own_labels`/`own_background`; `draw_screen` (the two `generic_54` blits, the translated container title at (8,6), the inventory label at (8, height-94)); `StoragePart::screen_draw` |
| `tools/e2e.sh` | stat, comparator, fuel, recipes | `check_gui` (drawer frame + vanilla chest control, texture parity, title differential, hover-ring mask, toast wait) and a `SELFTEST=1` shifted-oracle inversion; `SELFTEST=block` kept |
| `horizon-mod.toml`, `README.md` | 0.2.3 text | 0.2.4, the screen drawn by the port |

### Red -> green (TDD, hosted)

Red (reconstructed: the two flags reverted to `false`, prepared and pushed): run
**49948705438** -

- ladder: `support::tests::the_screen_is_upstreams_own_chest_screen` FAILED ("the mod draws
  the container title and the inventory label"), **23 passed; 1 failed**, `EXIT:101`;
- e2e: `GUI scale 3 at 375,108: 29374 opaque texels, 132 outside the text bands differ from
  generic_54` -> `FAIL: the screen is not upstream's chest screen with its container
  title`, `EXIT:1` - the plain panel really is not the chest texture.

Green: hosted GitHub run **49979278417**, `ROUTE_DECISION backend=github kind=full
override=--backend (route said github)`.

### Verification (hosted run 49979278417)

| leg | evidence | result |
|---|---|---|
| fmt | `fmt-49979278417.log` | `EXIT:0` |
| unit | `unit-49979278417.log` | **24 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy-49979278417.log` | `EXIT:0`, 0 warnings |
| native build | in the run | `native-7ec3f5b-0d7f8120f253 built and selected for its instance.`, `EXIT:0` |
| package build (in workflow) | in the run | `Built ./target/horizon-mod/storagedelight.hmod`, `EXIT:0` |
| e2e (default) | `e2e-hosted-49979278417.log` | **PASS** + `EXIT:0` |
| e2e (inverted SELFTEST) | `e2e-selftest-49979278417.log` | **FAIL** + `EXIT:1` |

The screen leg, verbatim:

```
== screen: upstream's chest texture and container title ==
  GUI scale 3 at 375,108: 29374 opaque texels, 0 outside the text bands differ from generic_54
  drawer vs vanilla chest (hovered slot (80, 84), 576 ring texels masked): 0 panel texels differ (must be 0), 51 title texels differ (must be > 0)
  drawer title rightmost text texel column: 42 (upstream 'Drawer' < 52; 'Oak Drawer' would pass 55)
  inventory label text drawn: True
  PASS: the screen draws generic_54, the container title and the inventory label
```

and the inversion:

```
  GUI scale 3 at 378,108: 29374 opaque texels, 152 outside the text bands differ from generic_54 (1-texel-shifted oracle for SELFTEST)
  FAIL: selftest-gui: the shifted oracle is detected (152 mismatches); the parity assertion is sensitive (selftest, must fail)
the OPEN_BARREL score is 4; this run asserts it did not move from 1
FAIL: SELFTEST run: the flipped screen and OPEN_BARREL assertions failed the run, as required (selftest, must fail)
EXIT:1
```

Three harness defects were found on the way and fixed (kept: each would have been
misread as a port defect):

1. **A toast overlay sat in the top-right corner** of the drawer frame (the recipe/
   advancement toast of the just-given item), 132 texels that also contaminated the title
   band (run `49953307248`). The harness now waits the toast queue out (320 ticks) before
   the frame.
2. **The engine's hover highlight is clipped one pixel row differently** by the vanilla and
   the native screen path (16 texels at the hovered slot's bottom edge, run
   `49962171991`); the port can neither draw nor move that sprite. The frame differential
   masks the hovered slot's 24x24 ring (576 texels, printed); the texture check stays
   unmasked.
3. **The SELFTEST inversion was vacuous and its marker missing** (run `49971837864`: the
   workflow retries a leg that does not print `(selftest, must fail)`). The selftest now runs
   the same parity check against a deliberately **1-texel-shifted oracle**: it fails only
   because the shift is detected (152 mismatches), an exit 2 means the comparison is
   vacuous, and the final FAIL carries the marker.

### Vision (read-open)

Visual: screenshots read-open 6 frame(s), sha256 6f4d03dc798d7512206788ef0d7b788e472253965622a2c349bc748abda8fec3, 2bbd8d0565ca9905c089ba4afe251f4e83385af728f83d0d43aaacfe3e253388, a020b667c4afe7489122ffc4841eb747012b617e7236b39c76feb8b0383f1a82, b04384f3ea604064d3f8b531cc6c5beb9125ba64767242acf2f930c2f12d3464, 98d48dad34aa8b7d993b088c908d77b76010d6f8cb96c49c0946003149ab07d5, 9c16336464a0b1f832b49a6f63a6a4fd00df4c50857594b1b156c72fafe7dfe1, verdict recorded, PNGs deleted

Read open against the parsed assertions (verdicts in
`ports/_shared/evidence/storagedelight/shots-49979278417/VISION-VERDICTS.txt`): the drawer
frame shows the `generic_54` panel with the mod-drawn "Drawer" title and "Inventory" label;
the chest control shows the same panel titled "Chest"; the open-menu frames show the
27-slot menu under the container title. No frame contradicted the parsed values. The
residual frames of the earlier runs were swept and their hashes recorded in
`ports/_shared/evidence/SCREENSHOT-HASHES.txt`.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| per-block GUI background | **tested** | `check_gui`: the drawer frame matches `generic_54` outside the text bands (**0** texels); upstream has no GUI texture of its own, the chest texture *is* the upstream screen |
| menu title (`own_labels`) | **tested** | the title band carries mod-drawn text different from the vanilla chest's (51 texels) and the rightmost column is 42 (< 52); the drawn string is the `container.storagedelight.*` name |
| inventory label | **tested** | the label band carries the mod-drawn "Inventory" (Horizon's own label is off) |
| `ctl screen` `.title` | **deviation** | the server menu title is still the block's own name - the pin exposes no menu-title setter; the drawn title is proved by pixels + read-open instead |

### Deviations

- **`ctl screen`'s `.title` is the server menu title** and stays the block's name ("Oak
  Drawer"); the title drawn on the screen is upstream's `container.storagedelight.*`.
- The hover highlight is the engine's sprite; the frame differential masks its ring as
  described above.

### Package (0.2.4)

| step | command | result |
|---|---|---|
| package A | `rm -f Cargo.lock && cargo horizon-mod build` | exit 0, `SDK 7ec3f5b …`, 887,926 B |
| package B | the same again | **`cmp`-identical** to A: SHA-256 `0072f65e329e214608c4c8e9cd6cc2fda26016487453e2e16a69d11566275df2` |
| delivered | `storagedelight.hmod` at the port root | **887,926 B**, same SHA-256, version inside `0.2.4` |
| check | `cargo horizon-mod check storagedelight.hmod` | exit 0: `storagedelight 0.2.4 (native-mod, format native-1/7ec3f5b…/e59da909…)` |
| check (json) | `… --json` | `"ok":true`, `"size":887926`, `"version":"0.2.4"` |
| fits (pin) | `… fits storagedelight.hmod --build 7ec3f5b` | `7ec3f5b  made for`, exit 0 |
| gate | `python3 ports/tools/verify-sdk-package.py storagedelight` | **1/1**, exit 0 (1968 entries, no `Cargo.lock`) |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend); single backend: no other backend tried

## Next slice

The only family still not ported is **piglin anger** -
`blocked(no piglin-anger surface) | the pin has no piglin anger helper or hook (only
`enderman_anger`); upstream PiglinAi.angerNearbyPiglins has no port target`. The next slice is
a re-check at the next pin (`grep piglin` over the new SDK's `api-source`): if a surface
appears, prove it in game by opening a drawer beside a piglin and reading its anger
(`ctl entities` type-filtered reply / its attack target) with a vanilla barrel as the
differential. If it does not, the next workable item is the vertical-placement deviation:
constrain the barrel template's `getStateForPlacement` to the four horizontal facings through
a placement Part (if the pin exposes one), asserted by placing against an up face and reading
`facing` back as horizontal while the vanilla barrel still faces up.

## Slice 6 - horizontal-only placement, piglin re-check (0.2.5, 2026-12-17)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged).

### Gate

- **Scoped goal.** The previous section's `## Next slice`, quoted verbatim: *"The only family still
  not ported is piglin anger - `blocked(no piglin-anger surface) | the pin has no piglin anger
  helper or hook (only `enderman_anger`); upstream PiglinAi.angerNearbyPiglins has no port target`.
  The next slice is a re-check at the next pin (`grep piglin` over the new SDK's `api-source`): if
  a surface appears, prove it in game by opening a drawer beside a piglin and reading its anger
  (`ctl entities` type-filtered reply / its attack target) with a vanilla barrel as the
  differential. If it does not, the next workable item is the vertical-placement deviation:
  constrain the barrel template's `getStateForPlacement` to the four horizontal facings through a
  placement Part (if the pin exposes one), asserted by placing against an up face and reading
  `facing` back as horizontal while the vanilla barrel still faces up."*
  The dispatched brief file still described the earlier 0.2.3 OPEN_BARREL slice; the notes tail is
  the scoped goal (AGENTS.md: start from the port's own gap list) and was followed.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `gh api .../contents/mods/storagedelight.toml`: `main` carries **0.2.2, 0.2.1,
  0.2.0** (newest first); `gh pr list --search storagedelight --state open` -> **#2652
  `Update storagedelight 0.2.4` OPEN** (it carries 0.2.3 and 0.2.4); **0.2.5 is unused**.
  #2628 (`0.2.2`) merged 2026-12-16T18:23:35Z.
- **Manifest re-measured:** version bumped to `0.2.5`, pin `7ec3f5b`; the delivered 0.2.4 package
  was 887,926 B, SHA-256 `0072f65e…5df2`.
- **Author repo:** `AdLf0208/storage_delight`, branch `test/github-actions-storagedelight`. Tier G applies.

### Piglin re-check at the pin

`grep -rn piglin ports/_shared/sdk/7ec3f5b/crates` finds `is_piglin_currency` and
`makes_piglins_neutral` (item behaviour: barter currency, gold-armour neutrality) plus prose in
`notes.rs`/`finalize_spawn.rs`. The only **anger** hook is `enderman_anger`
(`hooks/enderman_anger.rs`). Upstream's `PiglinAi.angerNearbyPiglins(serverlevel, player, true)`
still has no port target: **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.

### Upstream gate and hook route

Upstream's blocks use `HORIZONTAL_FACING` (`getHorizontalDirection().getOpposite()`), so a click on
an up/down face still places them horizontally. The barrel template the port is built on takes
`ctx.nearest_looking_direction().opposite()` (`horizon-world/src/level/place.rs`, the
`Class::Barrel | Class::Command | Class::Dispenser` arm), which is `up`/`down` when the player looks
steeply down/up - the recorded deviation. The pin exposes exactly the needed Part hook:
**`BlockPart::state_for_placement`** (`hooks/state_for_placement.rs`,
`StateForPlacementEvent { dimension, state, context, fluid }`, `context.face/yaw/pitch`), with
`LevelHost::state_block`, `state_property` and `state_with_property` to read and rebuild the state.

### What changed

| area | 0.2.4 | 0.2.5 |
|---|---|---|
| `src/runtime.rs` | 24 tests | `HORIZONTAL_FACINGS`, `horizontal_facing(yaw)` (vanilla `Direction.fromYRot` argmax, opposite), `placement_facing(clicked, yaw)` + 4 tests (**28** total) |
| `src/support.rs` | - | `state_for_placement` glue: for our blocks only, a vertical click takes the placer's horizontal facing, a horizontal click keeps its face; `StoragePart::state_for_placement` |
| `tools/e2e.sh` | stat, screen, comparator, fuel, recipes | `check_placement` (vanilla-barrel differential on the up face, drawer up face horizontal, side click keeps the face) + a SELFTEST=1 facing inversion; GUI origin made exact and the inventory/hotbar area masked in the frame differential |
| `horizon-mod.toml`, `README.md` | 0.2.4 text | 0.2.5, horizontal placement documented |

### Red -> green (TDD, hosted)

Red, hosted run **49991637761**: the four new runtime tests against the missing surface -
`error[E0425]: cannot find function horizontal_facing` etc., **13 errors**, ladder **`EXIT:101`**
(the e2e in the same run was green on the old harness). Green: the implementation and the harness
change, run **50026028884**.

### Verification (hosted run 50026028884)

`ROUTE_DECISION backend=github kind=full` (GitHub primary, no override; the route printed GH core
96%). Legs, from the mirrored logs:

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **28 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0` |
| native build | in the run | `native-7ec3f5b-… built and selected for its instance.` |
| package build (in workflow) | `package-build.log` | `890391 bytes, SHA-256 be2f7ebe…`, `EXIT:0` |
| e2e (default) | `e2e-human.log` | **PASS** + `EXIT:0` |
| e2e (inverted SELFTEST=1) | `e2e-selftest-1.log` | **FAIL** + `EXIT:1` |

The placement leg, verbatim:

```
== placement: the furniture never faces up or down ==
  placer: {"position":[0.5,100.0,0.5],"eye":[0.5,101.62000000476836,0.5],"yaw":-90.0,"pitch":20.540346145629883}
  after the click: {"yaw":-90.0,"pitch":58.39249801635742}
  ok   vanilla barrel, up face: facing=up
  ok   storagedelight:oak_drawer, up face: facing=west (horizontal)
  ok   storagedelight:oak_drawer, side face: facing=west (the clicked face)
```

and the inversion:

```
the drawer's facing is west; this run asserts it is up
FAIL: selftest-place: the flipped facing assertion (the drawer faces up) failed the run, as required (selftest, must fail)
FAIL: SELFTEST run: the flipped screen, OPEN_BARREL and facing assertions failed the run, as required (selftest, must fail)
EXIT:1
```

The vanilla barrel is the differential (the same click leaves it `facing=up`, so the leg really is
a vertical click), the side click is the second control (a horizontal click keeps its face), and
`SELFTEST=1` inverts the facing assertion. Two harness defects were found and fixed on the way,
kept because each would have been misread as a port defect:

1. **The GUI origin search was ambiguous.** A +/-2 offset window on a near-uniform panel scores
   within a few texels at several offsets; each frame picked its own and the drawer-vs-chest
   comparison read a 1-pixel misalignment as 161 differing panel texels (run 50004672002). The
   origin is now the exact centred one (`(size - 176*scale) / 2`).
2. **The player inventory differs between the two frames** (engine-drawn item icons and the
   selected-slot highlight, measured at the exact origin: 167 panel-texel diffs below the label
   band). The differential now masks below the label band; the texture-parity check stays unmasked.
3. **An aim and a click in one `ctl` command are one tick apart**: the click reads the rotation of
   the tick it runs on, so the steep down-aim still placed the barrel facing west. The harness aims
   with `look-at-block`, waits two ticks, then places (pitch 58.39249801635742 at the click,
   quoted above).

### Vision (read-open)

Visual: screenshots read-open 6 frame(s), sha256 c8c0090a3ab97183bc2237dbc06c7597ca790dcdcb51873e056a705fcce58e8a, cc02e624e575bd61d7f0f45b1f29c4e5fed22f56f9b02c94d75b394e03cf58ac, c9f6549fe22a50ebabd399cda6cb8f6f7ffbf942112a76509f721bb563e61705, 547ba3a918b3db36d7c05791f4dc08f9b272aaa4d3a0f1f84604fb56ede2594f, 16526e598e7a662325785c1f568d6723666c068bd04c327808cac2576c10f74c, 98be84f5555b16a05214485e683be8d84f6fabaf6822dd0cedd35af55c1e44f9, verdict recorded, PNGs deleted

Read open against the parsed assertions (verdicts in
`ports/_shared/evidence/storagedelight/shots-50026028884/VISION-VERDICTS.txt`): the drawer
frames show the `generic_54` panel with the mod-drawn "Drawer" title and "Inventory" label; the
chest controls show the same panel titled "Chest"; the open-menu frames show the 27-slot drawer
menu. No frame contradicted the parsed values. The PNGs were deleted; their hashes are in
`ports/_shared/evidence/SCREENSHOT-HASHES.txt`.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-checked at 7ec3f5b: the anger hooks are `enderman_anger` only; `is_piglin_currency`/`makes_piglins_neutral` are item behaviour |
| vertical placement | **tested** | `check_placement`: vanilla barrel on the up face reads `facing=up`; the drawer on the same click reads `facing=west` (horizontal); a side click keeps `west`; `SELFTEST=1` inverts the facing assertion and fails |

### Deviations

- Upstream is horizontal-only; the port now is too. No upstream defect was found in this family
  (the template's vertical placement was the deviation, not an upstream bug).

### Package (0.2.5)

| step | command | result |
|---|---|---|
| package A | `rm -f Cargo.lock && cargo horizon-mod build` | exit 0, `SDK 7ec3f5b …`, 890,391 B |
| package B | the same again | **`cmp`-identical** to A: SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` |
| delivered | `storagedelight.hmod` at the port root | **890,391 B**, same SHA-256, version inside `0.2.5` |
| check | `cargo horizon-mod check storagedelight.hmod` | exit 0: `storagedelight 0.2.5 (native-mod, format native-1/7ec3f5b…/e59da909…)` |
| check (json) | `… --json` | `"ok":true`, `"size":890391`, `"version":"0.2.5"` |
| fits (pin) | `… fits storagedelight.hmod --build 7ec3f5b` | `7ec3f5b  made for`, exit 0 |
| gate | `python3 ports/tools/verify-sdk-package.py storagedelight` | **1/1**, exit 0 |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

## Next slice

The only family without a target is **piglin anger** - `blocked(no piglin-anger surface) | the pin
has no piglin anger helper or hook (only enderman_anger); upstream PiglinAi.angerNearbyPiglins has
no port target`. Next slice: the re-check at the next pin (`grep -rn piglin` and `anger` over the
new SDK's `api-source`/`hooks`): if an anger hook appears, prove it in game by opening a
`storagedelight:oak_drawer` beside a piglin and reading its anger/attack target from `ctl entities`
(type-filtered), with a vanilla barrel as the differential. If none appears, the remaining
recorded deviation is `ctl screen`'s `.title` (the server menu title is the block's name; the pin
exposes no menu-title setter) - re-check the pin's menu/screen API for a title setter and, if one
exists, assert it by opening the drawer and reading `ctl screen | .title` as
`container.storagedelight.drawer`.

## Slice 7 - piglin anger and menu-title re-check (evidence-only, 0.2.5 kept, 2026-12-18)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: both re-checks found no new
surface, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).

### Gate

- **Scoped goal.** The previous section's `## Next slice`, both halves: the piglin anger
  re-check (`grep piglin`/`anger` over the SDK) and, if none, the `ctl screen` `.title` setter
  re-check.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `gh api .../contents/mods/storagedelight.toml`: `main` carries **0.2.5**
  (published 2026-12-17), 0.2.2, 0.2.1, 0.2.0; PR **#2652** (`Update storagedelight 0.2.5`)
  **MERGED** 2026-12-17T18:40:36Z; `gh pr list --state open --search storagedelight` -> **no open
  request**; 0.2.6 is unused.
- **Manifest/package re-measured:** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085`
  (the registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md` ->
  `SKILLS GATE: PASS`.

### Piglin anger re-check at the pin (no new surface)

`ls .../horizon-mod-vocab/src/hooks | grep -i "anger|piglin"` -> `enderman_anger.rs`,
`is_piglin_currency.rs`, `makes_piglins_neutral.rs`; the hook-id catalog's only anger entry is
`EndermanAnger`. The closest mob primitive is `mob_set_brain_target`
(`Brain.setMemory(ATTACK_TARGET, ...)`), and its own contract says *"none of a species' own
setter effects run"* - it does not reproduce `PiglinAi.angerNearbyPiglins` (the engine's
`anger_piglins`, `game/mobs/piglins.rs:286`, is internal `Game` state: range, visibility,
baby/idle checks, the universal-anger rule, the target choice and the anger sound). No piglin
anger hook or helper exists at this pin: **`blocked(no piglin-anger surface)` stays**,
re-measured, not assumed.

### Menu title re-check at the pin (no setter for the block-owned menu)

The pin's own notes say *"A title changes only this way"* about
`host.open_menu(uuid, rows, title, items, replace)` (`hooks/notes.rs:1320`) - and that call opens
a fresh vanilla chest menu *in place of* the open one with items the mod supplies, so the slots
would no longer be the block entity's. `player_open_mod_menu(menu, title, extra, pos, replace)`
takes a title too, but only for a **blockless** content menu ("Its container slots show empty and
their clicks go to the mods"), and `player_back_mod_menu_slots` backs slots with storage that is
**not a block entity**. `MenuPart` has no title method. `block_entity_set_name` writes the same
`world.block_names` the title is built from, but a content mod's block *"keeps no block entity
until its menu is first opened"* (the pin's comment in `open_mod_menu`) and no hook runs between
that creation and the title read - it could only rename later opens, leaving the first open (and
the e2e's) the block's name. `ScreenView.title` is a read-only view field. **The deviation
stands**: `ctl screen`'s `.title` is the block's name; the drawn title is already upstream's
`container.storagedelight.*` (Slice 5).

Evidence with the exact commands: `ports/_shared/evidence/storagedelight/recheck-7ec3f5b-piglin-title.txt`.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-checked at 7ec3f5b: only `EndermanAnger` in the catalog; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu (`host.open_menu` is the only title change and replaces the menu); the drawn title is upstream's |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only slice: no game leg ran, both re-checks blocked at the pin with no product change), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; no other backend tried)

## Next slice

No port-able family remains at this pin: piglin anger is `blocked(no piglin-anger surface)` and
the menu-title deviation has no setter. The next slice is a re-check when the pin moves: run
`grep -rn piglin` / `anger` over the new SDK and the title search again; if an anger hook lands
(or `mob_set_brain_target` gains a species setter-effect contract), prove it in game by opening
a `storagedelight:oak_drawer` beside a piglin and reading its attack target from `ctl entities`
(type-filtered) with a vanilla barrel as the differential; if a title setter appears for a
block-owned menu, assert `ctl screen | .title` as the `container.storagedelight.*` name.

## Slice 8 - piglin anger and menu-title re-check, re-run at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-18)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: the pin has not moved since
Slice 7 and both re-checks still find no surface, so the delivered 0.2.5 bytes are kept (an
evidence-only slice is not a version). Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-piglin-title-rerun-2026-12-18.txt`.

### Gate

- **Scoped goal.** The previous section's `## Next slice`, both halves: the piglin anger re-check
  and, if none, the `ctl screen` `.title` setter re-check.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `597550f30fe2e65856dc98c4cd141cf74e6d7b4b` (2026-12-18T12:55:05Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; PR **#2652** (`Update storagedelight 0.2.5`) **MERGED**
  2026-12-16T18:54:56Z; **0.2.6 is unused**.
- **Manifest/package re-measured:** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085`
  (the registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md` ->
  `SKILLS GATE: PASS`.

### Piglin anger re-check at the pin (no new surface)

`surface.json` (854 hook entries) has exactly three anger/piglin ids: `enderman_anger`,
`is_piglin_currency`, `makes_piglins_neutral`. `hooks/` has the same three files and **no
anger or piglin host function exists**. The 59 non-generated piglin mentions are item
behaviour, skull/sound ids, dimension flags, conversion, prose and tests. The closest mob
primitives do not reproduce `PiglinAi.angerNearbyPiglins`: `mob_set_brain_target` still says
*"none of a species' own setter effects run"*, `mob_set_target` lists species side effects for
fox/enderman/zombified piglin only, and `mob_set_aggressive` is `Mob.setAggressive`. The engine's
`anger_piglins` (`game/mobs/piglins.rs:286`) is internal `Game` state. **`blocked(no
piglin-anger surface)` stays**, re-measured, not assumed.

### Menu title re-check at the pin (no setter for the block-owned menu)

`hooks/notes.rs:1320` still says of `host.open_menu(uuid, rows, title, items, replace)`: *"A
title changes only this way."* That call opens a fresh vanilla chest menu in place of the open
one with items the mod supplies, so the slots would no longer be the block entity's. The
`MenuPart` trait has no title/name method (`menu_slot_rules`, `blockless_menu_still_valid`,
`menu_screen`, `menu_slot_pickup`, `menu_still_valid`); `player_open_mod_menu` takes a title
but is blockless only; `ScreenView.title` is a borrowed read-only view field; and
`block_entity_set_name` needs an existing block entity, which a content mod's block keeps only
from its first menu open. **The deviation stands**: `ctl screen`'s `.title` is the block's
name; the drawn title is already upstream's `container.storagedelight.*` (Slice 5).

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b: the only anger hook is `enderman_anger`; the piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu (`host.open_menu` is the only title change and replaces the menu); the drawn title is upstream's |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged pin: both families blocked/unchanged and no product change, so no game leg ran; the last hosted frame evidence is run 50026028884), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50026028884, stands; no other backend tried)

## Next slice

No port-able family remains at this pin: piglin anger is `blocked(no piglin-anger surface)` and
the menu-title deviation has no setter. The next slice is a re-check when the pin moves: run
`grep -rn piglin` / `anger` over the new SDK and the title search again; if an anger hook lands
(or `mob_set_brain_target` gains a species setter-effect contract), prove it in game by opening
a `storagedelight:oak_drawer` beside a piglin and reading its attack target from `ctl entities`
(type-filtered) with a vanilla barrel as the differential; if a title setter appears for a
block-owned menu, assert `ctl screen | .title` as the `container.storagedelight.*` name. The one
carried-but-unasserted family left in the coverage table is the creative tab; it needs a ctl
path that selects a creative tab before an in-game readback can be claimed.

## Slice 9 - piglin anger, menu-title and creative-tab re-check (evidence-only, 0.2.5 kept, 2026-12-18)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: the pin has not moved since
slices 7-8 and the re-check finds no new surface, so the delivered 0.2.5 bytes are kept (an
evidence-only slice is not a version). Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-piglin-title-creative-2026-12-18.txt`.

### Gate

- **Scoped goal.** The previous section's `## Next slice`, all of it: the piglin anger re-check,
  the `ctl screen` `.title` setter re-check, and the creative tab's ctl path.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `597550f30fe2e65856dc98c4cd141cf74e6d7b4b` (2026-12-18T12:55:05Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; **0.2.6 is unused**.
- **Manifest/package re-measured:** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085`
  (the registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md` ->
  `SKILLS GATE: PASS`.

### Piglin anger re-check at the pin (no new surface)

`surface.json` (854 hook entries) has exactly three anger/piglin ids: `enderman_anger`,
`is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three files
and **no anger or piglin host function exists**. The 59 piglin mentions are item behaviour,
skull/sound ids, dimension flags, conversion, prose and tests. The closest mob primitives still
do not reproduce `PiglinAi.angerNearbyPiglins`: `mob_set_brain_target` says *"none of a
species' own setter effects run"*, `mob_set_target` lists species side effects for
fox/enderman/zombified piglin only, and `mob_set_aggressive` is `Mob.setAggressive`. The
engine's `anger_piglins` (`game/mobs/piglins.rs:286`) is internal `Game` state.
**`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.

### Menu title re-check at the pin (no setter for the block-owned menu)

`hooks/notes.rs:1320` still says of `host.open_menu(uuid, rows, title, items, replace)`: *"A
title changes only this way."* That call opens a fresh vanilla chest menu in place of the open
one with items the mod supplies, so the slots would no longer be the block entity's. `MenuPart`
has no title/name method (`menu_subscribed`, `menu_slot_rules`, `blockless_menu_still_valid`,
`menu_screen`, `menu_slot_pickup`, `menu_still_valid`, `menu_transfer`);
`player_open_mod_menu` takes a title but is blockless only; `ScreenView.title` is a borrowed
read-only view field; and `block_entity_set_name` needs an existing block entity, which a
content mod's block keeps only from its first menu open. **The deviation stands**: `ctl screen`'s
`.title` is the block's name; the drawn title is already upstream's
`container.storagedelight.*` (Slice 5).

### Creative tab (still carried-but-unasserted; the ctl route mapped)

No ctl command selects a creative tab and no ctl readback names the selected tab. The pin's
source does carry the pieces of a route: creative mode + `open-inventory` shows the creative
screen (`benchmark/autotune.rs:268`), a `click-at` on a tab rectangle selects it
(`creative_screen.rs` `click_creative`, `Creative::tab_position`), and `ctl menu` then lists the
tab's visible slots because `slots()` returns `Creative::tab_slots()` (45 display + 9 hotbar a
page; `inventory_slots.rs:707`, `station_control.rs:191`). What is missing for a harness is a
tab readback: the tabs are drawn, not registered widgets, so `ctl screen`'s `buttons` (from
`widgets::last()`) never name them, and `ctl screen` reports slots only for
`Screen::Inventory`, not `Screen::Creative`. A harness would have to click every candidate tab
position and match `ctl menu` against the carried JSON
(`data/storagedelight/horizon/creative_tab/storagedelight.json`: 169 items, "Storage Delight",
first `storagedelight:oak_drawer`, 4 pages of 45). That is unbuilt; the family stays carried,
not asserted.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b: the only anger hook is `enderman_anger`; the piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu (`host.open_menu` is the only title change and replaces the menu); the drawn title is upstream's |
| creative tab (169 items) | carried, not asserted | no ctl tab-selection command and no tab readback; the click-at + `ctl menu` trial route is mapped above, unbuilt |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged pin: the re-checked families are blocked/unchanged and the creative tab has no ctl tab-selection command, so no game leg ran; the last hosted frame evidence is run 50026028884), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50026028884, stands; no other backend tried)

## Next slice

No port-able family remains at this pin: piglin anger is `blocked(no piglin-anger surface)` and
the menu-title deviation has no setter. The next slice is a re-check when the pin moves
(`grep -rn piglin` / `anger` over the new SDK, the title search again). The one workable slice
left is the **creative tab**: build `check_creative_tab` in `tools/e2e.sh` (hosted) -
`gamemode creative`, `open-inventory`, locate the exact GUI origin from one creative-screen
screenshot against `gui/container/creative_inventory/tab_items.png`, click each candidate tab
rectangle until `ctl menu`'s first slot is `storagedelight:oak_drawer`, then assert the first
page's 45 ids in upstream order against
`data/storagedelight/horizon/creative_tab/storagedelight.json` (and page through all 169), with
`SELFTEST=1` inverting the first-id assertion; if `ctl menu` does not list creative tab slots
in game, record `blocked(no creative-tab readback)` with the run id instead.

## Slice 10 - the creative tab asserted in game (evidence-only, 0.2.5 kept, 2026-12-18)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: the slice is the
harness phase that reads the carried creative tab back in game, so the delivered
0.2.5 bytes are kept (an evidence-only slice is not a version).

### Gate

- **Scoped goal.** The previous section's `## Next slice`, quoted: *"The one workable
  slice left is the **creative tab**: build `check_creative_tab` in `tools/e2e.sh`
  (hosted) - `gamemode creative`, `open-inventory`, locate the exact GUI origin from one
  creative-screen screenshot against `gui/container/creative_inventory/tab_items.png`,
  click each candidate tab rectangle until `ctl menu`'s first slot is
  `storagedelight:oak_drawer`, then assert the first page's 45 ids in upstream order
  against `data/storagedelight/horizon/creative_tab/storagedelight.json` (and page
  through all 169), with `SELFTEST=1` inverting the first-id assertion; if `ctl menu`
  does not list creative tab slots in game, record `blocked(no creative-tab readback)`
  with the run id instead."*
- **Licence.** `licence-gate.py storagedelight` -> exit **0**:
  `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `597550f30fe2e65856dc98c4cd141cf74e6d7b4b`
  (2026-12-18T12:55:05Z); `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5**
  (newest first: 0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods
  --state open --search storagedelight` -> **no open request**; 0.2.6 is unused (no
  product change, so it is not spent).
- **Manifest/package re-measured:** `version = "0.2.5"`, pin `7ec3f5b`;
  `storagedelight.hmod` **890,391 B**, SHA-256
  `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the registry's 0.2.5
  record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Jar census (re-derived).** The carried jar
  (`licence-cache/storagedelight-26.09.17-1.21-neoforge.jar`, 837,755 B) disassembled
  (`javap -c CreativeTabRegistry`) lists **154** tab accepts in `BlockRegistry` supplier
  order. The port's `creative_tab` JSON has **169**: those 154 in the same relative
  order plus pale oak's 15, which that jar build does not list (the port's provenance is
  the recorded upstream source `6969cdc`, 1.21.11-neoforge, which registers all 169).

### The readback route (measured, not assumed)

- **`ctl menu` cannot list the creative display slots at this pin.** An item tab's
  `slots()` is `900..944` + `0..9` (`Creative::tab_slots`), but `slot_mut` routes `900+`
  to the mount menu's scratch slot (`mount_menu.rs` `SADDLE = 700`), so the menu reply
  prints none of them: `ctl menu slot ids on the tab: []` (run `50310279532`).
- **The harness reads each display slot instead:** `click-slot 900+i` puts the shown
  stack on the carried stack (`creative::click_display`), `ctl inventory`'s `.carried`
  names it, and a right click on the same slot clears it (the display slot cannot hold a
  stack; the carried one loses one and at zero is cleared).
- **The GUI origin comes from one creative-screen frame.** The panel is centred
  (`centered_origin`: trunc of `ceil(framebuffer / scale)`), so the frame is matched
  against `tab_items.png` at every GUI scale 1..6 with a +/-2 window around that origin;
  the best match is the origin. Final run: `frame 1280x720: GUI scale 3, origin 116,52
  (3933/5301 sampled texels match tab_items)`.
- **The mods' tabs start on page 1.** Vanilla's export fills page 0's fourteen tab slots
  (`creative-inventory.json`); the content loader appends mod tabs as `slot i%10`,
  `page 1 + i/10` (`mod_content.rs` `creative_tabs`). The page buttons are 20x20 at
  `(ox, oy-50)` and `(ox+175, oy-50)`; this port's tab is the first mod tab (top row,
  column 0), found by trial-clicking the ten page-1 rectangles.

### Red -> green (TDD, hosted)

Red, run **50307348847**: `tools/e2e.sh: line 881: ONLY: unbound variable`, `EXIT:1`
(the new phase's dev-scoping line under `set -u`). Red, run **50310279532** after the fix:
the phase reached the game and printed `frame 1280x720: GUI scale 3, origin 116,52`,
`ctl menu slot ids on the tab: []` and `tab top,0 at 129,40: first display slot =
storagedelight:oak_drawer`, then `tools/e2e.sh: line 851: total: unbound variable`,
`EXIT:1` (one `local` declaration referencing a variable set in the same declaration).
Both reds were in the harness, not the port. Green (dev scope `ONLY=creative`, no
recorded-run value): run **50312104361** - `PASS: ONLY=creative development run`,
`EXIT:0`, its SELFTEST leg `FAIL` + `EXIT:1`. Acceptance run **50313949203** (full
harness): default leg `PASS` + `EXIT:0`, inverted SELFTEST leg `FAIL` + `EXIT:1`.

### Verification (hosted run 50313949203)

`ROUTE_DECISION backend=github kind=full override=--backend (route said sengi)` - the
managed-runner route was overridden because a full e2e does not fit the managed
runners' caps; only GitHub ran. Branch `test/github-actions-storagedelight` at the exact
slice bytes (+ the port README, below), logs mirrored under
`ports/_shared/evidence/github-actions-probes/storagedelight/run-50313949203/`.

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **28 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0`, 0 warnings |
| native build | `native-build.log` | `EXIT:0` |
| package build x2 | `package-build.log`, `package-2.log` | `890391 bytes, SHA-256 be2f7ebe…`, `BUILD_CMP=identical` |
| package check/fits | `package-check.log`, `package-fits.log` | `CHECK_EXIT=0`, `FITS_EXIT=0` |
| e2e (default) | `e2e-human.log` | **PASS** + `EXIT:0` |
| e2e (inverted SELFTEST=1) | `e2e-selftest.log` | **FAIL** + `EXIT:1` |

The creative-tab phase, verbatim from the default leg:

```
== creative tab: the carried 169 ids, in upstream order, read back in game ==
  frame 1280x720: GUI scale 3, origin 116,52 (3933/5301 sampled texels match tab_items)
  ctl menu slot ids on the tab: []
  tab top,0 at 129,40: first display slot = storagedelight:oak_drawer
  ok   page 1: first row 0, display slots = items 0..44 of the carried order
  ok   page 2: first row 5, display slots = items 45..89 of the carried order
  ok   page 3: first row 10, display slots = items 90..134 of the carried order
  ok   page 4: first row 14, display slots = items 126..168 of the carried order
  ok   the creative tab shows all 169 carried ids in upstream order
```

and the inversion:

```
the first creative-tab slot is storagedelight:oak_drawer; this run asserts it is not storagedelight:oak_drawer
FAIL: selftest-creative: the flipped first-id assertion failed the run, as required (selftest: must fail)
FAIL: SELFTEST run: the flipped screen, OPEN_BARREL, facing and creative-tab assertions failed the run, as required (selftest, must fail)
EXIT:1
```

Page 4 starts at row 14, not 15: the scrollbar clamps at `hidden_rows` (14), so the
last page overlaps page 3's last nine items - the assertion follows `first_row` (the
pin's own `getRowIndexForScroll`), not a fixed 45-item chunk.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| creative tab (169 items, upstream order) | **tested** | `check_creative_tab`: the tab is found by trial clicks on page 1, every display slot of every page is read back through the carried stack, and the ids equal `creative_tab/storagedelight.json` in order (4 pages, rows 0/5/10/14); `SELFTEST=1` inverts the first-id assertion and fails |

This supersedes the slice-2 row *"creative tab ... carried, not asserted"*.

### Harness findings

1. **`ctl menu` does not list the creative display slots** (the `slot_mut` routing
   above); the carried stack is the readout. If a later pin gives the display slots a
   `slot_mut` branch, the menu list becomes the simpler readback.
2. **README drift: `gh-slice.sh prepare` copies `Cargo.toml`, `horizon-mod.toml`, `src/`,
   `assets/`, `data/`, `tools/`, `.cargo/` - not `README.md`/`LICENSE`.** The first
   hosted package was therefore built with the author repo's README: 890,289 B,
   `a9c34ff2…`. Committing the port's README to the test branch made the hosted build
   reproduce the delivered bytes exactly (890,391 B, `be2f7ebe…`, run `50310279532`).
   A hosted package is only the port's package when the branch carries the port's
   README.

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 8 frame(s), sha256 2cd098a2ec14848398060bdd7a1d93b82cff677eab2cae19689cdfe7c791f1ea, 58c0692e30416e57abb73a7cdde0ec83016bb8c895b071c99c007fc207c612c3, 3c80dca3da7424ce66e4ea0be7eab88e801497485fee1f8766a4959e915e82b2, 19f4c48a1023a52224f2461429295c33727514f8e09e87758a4d2991aa8b7944, c44761dc7af7ddde3f9794ab72c7b1a63498dc92f5216b9e012e6285d432ed5c, 72124b37bebc5de2f3f597060542d7cba92c0c3120f7eb16592f6a2ec6bb9f85, 18c240c0386a14495d2aecc10fcd5db9b4b162ddac0fb2900a8af1b732233941, 49c79c56bd2aec465fcf1a86f3aae4cf2f4d87543bf63c9727b2edca3e0b63fd, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend (route said sengi; the managed runners cannot hold a full e2e)); single backend: no other backend tried

## Next slice

The creative tab is now tested; piglin anger stays `blocked(no piglin-anger surface)` and
the `ctl screen` `.title` deviation has no setter. The next workable family is the
**creative search tab**: the port's items join it under their English names
(`mod_content.rs` writes them into the search tab's items and lines), and the same
carried-stack readback can assert it. The in-game assertion: open the creative screen,
click the search tab (top row, column 5), click its search field at `(ox+82, oy+6)`,
`ctl type oak drawer`, and read the displayed slots - the first must be
`storagedelight:oak_drawer` and every shown id must be a storagedelight id whose name
contains the query, with a `SELFTEST=1` inversion of the first-id assertion; a vanilla
item's name as the counterfactual query must return no storagedelight id.

## Slice 11 - the creative search tab asserted in game (evidence-only, 0.2.5 kept, 2026-12-19)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: the slice is the
harness phase that reads the creative search tab back in game, so the delivered
0.2.5 bytes are kept (an evidence-only slice is not a version).

### Gate

- **Scoped goal.** The previous section's `## Next slice`, quoted: *"The creative tab
  is now tested; piglin anger stays `blocked(no piglin-anger surface)` and the `ctl
  screen` `.title` deviation has no setter. The next workable family is the
  **creative search tab**: the port's items join it under their English names
  (`mod_content.rs` writes them into the search tab's items and lines), and the same
  carried-stack readback can assert it."*
- **Licence.** `licence-gate.py storagedelight` -> exit **0**:
  `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `d2ae91e5bf7fa4f8dc09690a9c113ecd52f55cec`;
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first:
  0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open
  --search storagedelight` -> **no open request**; **0.2.6 is unused** (no product
  change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`;
  `storagedelight.hmod` **890,391 B**, SHA-256
  `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the registry's
  0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Jar census (re-derived).** The carried jar
  (`licence-cache/storagedelight-26.09.17-1.21-neoforge.jar`, 1,586 entries) carries
  **168** `block.storagedelight.*` English names (the documented `pale_oak_cabinet`
  defect); the port's `en_us.json` carries **169**. The search tab's index is the
  package's own items: `mod_content.rs` appends them to the SEARCH tab's `items`,
  `lines` (one English name each) and empty `tags`.

### Two brief corrections (the artefact wins)

1. **The search tab is TOP column 6, not 5.** `creative-inventory.json` (the 26.3
   resources): `HOTBAR TOP 5`, `SEARCH TOP 6`, `INVENTORY BOTTOM 6`; `Creative::tab_position`
   right-aligns columns >= 5 to `x = 195 - 27 * (7 - column) + 1`, so the search tab's
   button is at `(169, -28)`. The harness clicks `(ox + 182, oy - 12)`.
2. **The first result for "oak drawer" is `storagedelight:dark_oak_drawer`, not
   `oak_drawer`.** The mod's items join the search index in item-id order
   (`mod_content.rs` sorts `items` by id before they join the tab, and the vanilla
   `FullTextSearchTree` keeps that order), and "Dark Oak Drawer" contains "oak
   drawer" as a substring - vanilla's matching is a lowercased `contains`. Measured
   in every hosted run; the harness asserts the id-sorted expected list (the first
   is dark_oak, `oak_drawer` is the fourth of 12).

### What changed

| area | 0.2.5 | this slice |
|---|---|---|
| `src/runtime.rs`, `src/support.rs` | 28 tests total | unchanged (the search index, its matching and the tab are engine code; the port contributes carried names only, so there is no port-owned runtime rule to unit-test - the harness is the family's test) |
| `tools/e2e.sh` | creative tab, screen, stat, placement, comparator, fuel, recipes | `check_creative_search` (search tab at column 6, field at `(82, 6)`, `ctl type "oak drawer"`, the 45 display slots read through the carried stack, the expected list computed from the shipped lang in id order, then the vanilla counterfactual `"apple"`), the `ONLY=search` dev scope and a `SELFTEST=1` search inversion |
| package | 0.2.5 | **unchanged** (`tools/` is not packed) |

### Red -> green (TDD, hosted)

- Red, run **50417157586** (`ONLY=search`): the oak-drawer readback passed (12 shown,
  first `dark_oak_drawer`) but the counterfactual failed - `ctl type '\b'` does not
  delete in the creative search box (`type_into_screen` reads `\b` only on some
  screens): `FAIL: the counterfactual query 'apple' shows nothing, so it proves
  nothing`, `EXIT:1`. Its `creative-search-results-0.png` frame (sha256 `d7723720…`,
  read-open: the search tab with "oak drawer" and 12 furniture results) matched the
  parsed readback.
- Red, run **50418243452**: the branch got an unadapted harness copy (the prepared
  branch's `CLONE`/`PORT` rewrite lost) - `missing package content:
  /home/adlf/.../ports/storagedelight/data/storagedelight/horizon/block`, `EXIT:1`.
- Green dev run **50419250437** (`ONLY=search`): `PASS: ONLY=search development
  run`, `EXIT:0`; the query is now cleared by a tab switch (`Creative::select`
  empties the box on a tab change), and the same run's `SELFTEST=1` leg failed as
  required (`EXIT:1`).

### Verification (hosted run 50427810882, the acceptance run)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (recorded for the
same branch by `gh-slice.sh dispatch` on run 50421715965: GitHub primary, GH active
15/20, GH core 82%). The acceptance run itself is the push run of the README commit
on `test/github-actions-storagedelight` (exact slice bytes + the port README), logs
mirrored under
`ports/_shared/evidence/github-actions-probes/storagedelight/run-50427810882/` and
copied into `ports/_shared/evidence/storagedelight/search-7ec3f5b/`.

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **28 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0`, 0 warnings |
| native build | `native-build.log` | `EXIT:0` |
| package build x2 | `package-build.log`, `package-2.log` | `BUILD_CMP=identical`, both `be2f7ebe…` |
| package check/fits | `package-check.log`, `package-fits.log` | `CHECK_EXIT=0`, `FITS_EXIT=0` (`7ec3f5b  made for`) |
| e2e (default) | `e2e-human.log` | **PASS** + `EXIT:0` |
| e2e (inverted SELFTEST=1) | `e2e-selftest.log` | **FAIL** + `EXIT:1` |
| package deployed | `package-deployed.txt` | 890,391 B, `be2f7ebe…` == the delivered 0.2.5 |

The search phase, verbatim from the default leg:

```
== creative search: a typed query filters the port's items by name ==
  frame 1280x720: GUI scale 3, origin 116,52 (3933/5301 sampled texels match tab_items)
  query 'oak drawer': 12 shown, first storagedelight:dark_oak_drawer; expected 12, first storagedelight:dark_oak_drawer
  ok   every shown id is the port's and its name contains the query
  counterfactual: 'apple' shows 3 vanilla ids, no storagedelight id (first minecraft:apple)
```

and the inversion:

```
the first creative-search slot is storagedelight:dark_oak_drawer; this run asserts it is not storagedelight:dark_oak_drawer
FAIL: selftest-search: the flipped first-id assertion failed the run, as required (selftest: must fail)
FAIL: SELFTEST run: the flipped screen, OPEN_BARREL, facing, creative-tab and search assertions failed the run, as required (selftest, must fail)
EXIT:1
```

### The README drift, re-measured (run 50421715965)

The first full run (50421715965, dispatched) was green but its mirrored package was
**890,289 B, SHA-256 `a9c34ff2…`** - the author repo's README, not the port's
(`gh-slice.sh prepare` copies the source subset, not `README.md`; slice 10's finding
repeated). The delivered package was restored from the author repo's 0.2.5 release
(verified `be2f7ebe…`), the port README was committed to the test branch, and the
acceptance run 50427810882 rebuilt and re-deployed the exact delivered bytes. The
rule stands: a hosted package is the port's package only when the branch carries the
port's README.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| creative search tab (the port's 169 items under their English names) | **tested** | `check_creative_search`: "oak drawer" shows exactly the 12 port blocks whose English name contains it, in id order (first `dark_oak_drawer`, every shown id the port's); "apple" shows 3 vanilla ids and no storagedelight id; `SELFTEST=1` inverts the first-id assertion and fails |

This supersedes the slice-10 row *"creative tab ... carried, not asserted"* for the
search half; the search's `#tag` branch stays a pin shortcut for mod items
(`mod_content.rs`: *"a mod item's tags aren't searched by (#tag) yet"*).

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 12 frame(s), sha256 fffd6a91915c7198e03d370ae0ef3e57b70512154031ef4bc8b12ca807385167, 6abbea4f1aff647b81a6830d2390f5a9e8a0bd1ea135eb0284fe831cfc673d4a, f76fe8522ebeac8e954b4f9ad95a9281d7c2611ca3bfb8e37f9dea66a437002f, b31833a9b195834da5bc26a8c5271bf82d92f80400e6425083b4de83e1d9a3ad, 619cce7cf4fd0c11772b7c60bdc1410e46132a58f7b9e916ec3e9bce17eee4fb, 483c242eddf02ea7d8e6d4a631eb19040454d42d21bf86573104590aeded4665, 8989c6a29457d73597f4fd9b67f81bee234066c12a023e500cfd8e913dc16f8b, c7f9c7137b65d31caa6e06384c107696cf8786b5b7bf9ac2fa262a0d5d59bb40, 9cf764e791dfd642c58d430c9805ff7b4766fb081a001561742588e903650aea, 746bd10867666ebf733d162306d8c196ea5ebba77a394ac8f5f829b2da30b4b8, 5c7dbc8a142756a6160c608777a8d05a869b87334867748e44721e7006e76f9f, 0ee8a9eabbb7bf0d3ba9b81a13b6ba8fcc25b9dbc02b1885079e249fd926c3bb, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full); single backend: no other backend tried

## Next slice

No port-able family remains at this pin: piglin anger is `blocked(no piglin-anger surface)`,
the `ctl screen` `.title` deviation has no setter, and the creative tab and its search tab
are now asserted. The next slice is the re-check when the pin moves: `grep -rn piglin` /
`anger` over the new SDK, the block-menu title search, and `mod_content.rs`'s tag shortcut
for the search index (*"a mod item's tags aren't searched by (#tag) yet"*). If the tag
shortcut lands, the in-game assertion is: open the creative search tab, `ctl type
"#storagedelight:glass_panes"`, and read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id (all glass-cabinet recipes name that tag), with
`SELFTEST=1` inverting the first-id assertion and a `#minecraft:planks` query as the
vanilla differential (it must show vanilla planks, no storagedelight id).

## Slice 12 - piglin anger, menu-title and #tag search re-check (evidence-only, 0.2.5 kept, 2026-12-19)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: the pin has not moved in the
campaign since slices 7-11 and every re-check finds the same absent surface, so the delivered
0.2.5 bytes are kept (an evidence-only slice is not a version). Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-tagsearch-2026-12-19.txt`.

### Gate

- **Scoped goal.** The previous section's `## Next slice`, quoted: *"No port-able family remains
  at this pin: piglin anger is `blocked(no piglin-anger surface)`, the `ctl screen` `.title`
  deviation has no setter, and the creative tab and its search tab are now asserted. The next
  slice is the re-check when the pin moves: `grep -rn piglin` / `anger` over the new SDK, the
  block-menu title search, and `mod_content.rs`'s tag shortcut for the search index (*"a mod
  item's tags aren't searched by (#tag) yet"*)."*
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `5910fa099767caca8b78cabbda8e741db642e4c8` (2026-12-19T02:41:19Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; **0.2.6 is unused** (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md` ->
  `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 1663 commit(s) ahead*
  (horizon latest `d9b585a84601`, mixins latest `4b21053b4915`), *hook/worldgen files changed -
  run the repin audit before dispatching*. The campaign pin stays `7ec3f5b` until the
  orchestrator re-pins; this slice re-checks the pin it is on and records the move.

### Piglin anger re-check at the pin (no new surface)

`surface.json` (854 hook entries) has exactly three anger/piglin ids: `enderman_anger`,
`is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three files
and **no anger or piglin host function exists**. The closest mob primitive still does not
reproduce `PiglinAi.angerNearbyPiglins`: `mob_set_brain_target` writes the attack-target memory
and its own contract says *"none of a species' own setter effects run"*
(`horizon-mod-vocab/src/host/mobs.rs:580`). The engine's `anger_piglins`
(`game/mobs/piglins.rs:286`) is internal `Game` state. **`blocked(no piglin-anger surface)`
stays**, re-measured, not assumed.

### Menu title re-check at the pin (no setter for the block-owned menu)

`hooks/notes.rs:1320` still says of `host.open_menu(uuid, rows, title, items, replace)`:
*"A title changes only this way."* That call opens a fresh vanilla chest menu in place of the
open one with items the mod supplies, so the slots would no longer be the block entity's. The
generated `MenuPart` trait carries only `menu_subscribed` plus the catalog's menu hook methods
(`menu_slot_rules`, `menu_screen`, `menu_transfer`, `menu_still_valid`, `menu_slot_pickup`,
`blockless_menu_still_valid`, …) - **no title/name method**; `player_open_mod_menu` takes a
title but is blockless only; `ScreenView.title` is a read-only view field; and
`block_entity_set_name` needs an existing block entity, which a content mod's block keeps only
from its first menu open. **The deviation stands**: `ctl screen`'s `.title` is the block's name;
the drawn title is already upstream's `container.storagedelight.*` (Slice 5).

### #tag search re-check at the pin (blocked: mod items join the search index with no tags)

`mod_content.rs:2576-2577` still writes the SEARCH tab's per-item tags as empty arrays with its
own comment: *"shortcut: a mod item's tags aren't searched by (#tag) yet."* The search matches a
`#tag` query only against those tags (`creative.rs:820-831`, `IdSearchTree` over
`search_index[i].tags`, which are read from the tab JSON at `creative.rs:380`), so
`ctl type "#storagedelight:glass_panes"` cannot show a `storagedelight:glass_*_cabinet` at this
pin, and the planned assertion (first id a glass cabinet, `SELFTEST=1` inverting it,
`#minecraft:planks` as the vanilla differential) is **not built**: an assertion that the query
shows nothing would pin the limitation as if it were the behaviour. Census for when it lands:
**24** glass-cabinet recipes name `storagedelight:glass_panes`, and the tag has **17** vanilla
panes. **`blocked(no mod-item tag search)`** stays.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b: the only anger hook is `enderman_anger`; the piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu (`host.open_menu` is the only title change and replaces the menu); the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | `mod_content.rs:2576-2577` gives mod items empty tags; `creative.rs:820-831` matches `#tag` only against those tags |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged pin: every re-checked family is blocked or unchanged and no game leg ran; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

The pin has moved upstream (check-pin-updates: 1663 commits ahead, latest `d9b585a84601`), so the
next slice is the repin audit and re-cut at the new pin, then this same re-check against the new
SDK: `grep -rn piglin` / `anger`, the block-menu title search, and `mod_content.rs`'s tag
shortcut. If the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, and read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential.

## Slice 13 - pin-move re-check and upstream snapshot audit (evidence-only, 0.2.5 kept, 2026-12-21)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: the campaign pin did not
move in this tree, every re-check finds the same absent surface, and the upstream snapshot
shows the same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a
version). Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-repin-audit-2026-12-21.txt`.

### Gate

- **Scoped goal.** The previous section's `## Next slice`: the repin audit and re-cut at the
  new pin, then the re-check against the new SDK (`grep -rn piglin` / `anger`, the block-menu
  title search, `mod_content.rs`'s tag shortcut).
- **Licence.** `licence-gate.py storagedelight` -> exit **0**:
  `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `8c6445957e0632da0963ebb82331846840ee5b24` (2026-12-20T19:42:35Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --state open --search storagedelight` -> **no open request**;
  0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`;
  `storagedelight.hmod` **890,391 B**, SHA-256
  `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the registry's 0.2.5
  record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 1753 commit(s) ahead*
  (horizon latest `7bb1dbb16cee`, mixins latest `4b21053b4915`; an earlier run the same day
  read 1663 ahead / `d9b585a84601`). No newer pin is staged in this tree
  (`ports/_shared/sdk/` has only `0a875da`, `0b14f8a`, `11cd443`, `7ec3f5b`), so the full
  repin audit (surface diff, breaking items, re-cut) is the orchestrator's step after staging
  the new pin; this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hooks) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; no anger or piglin host function exists;
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*, and the
   engine's `anger_piglins` is internal `Game` state. **`blocked(no piglin-anger surface)`
   stays**, re-measured.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which replaces the menu (its slots would no longer be the block
   entity's); the generated `MenuPart` has no title/name method, `player_open_mod_menu` is
   blockless only, `ScreenView.title` is read-only, and `block_entity_set_name` needs an
   existing block entity. **The deviation stands** (`ctl screen .title` = block name; the
   drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576-2577`: *"shortcut: a mod item's
   tags aren't searched by (#tag) yet"*; `creative.rs:820-831` matches a `#tag` term only
   against those tags (read from the tab JSON at `creative.rs:380`). The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`**.

### Upstream snapshot audit (read-only, no clone)

Single raw-file fetches at upstream HEAD `44d14cd07af50b91064c13dcd98b5ab86f6cfe88` (never a
pin clone; scratch under `/tmp/opencode/storagedelight-upstream-audit/`): the tag shortcut is
still at `mod_content.rs:2801`, the title note at `notes.rs:1324`, the brain-target contract
at `host/mobs.rs:588`, and the 912 hook files still contain only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** (it may still carry other API
deltas; the full audit needs the new SDK staged).

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and at upstream HEAD: the only anger hook is `enderman_anger`; the piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu (`host.open_menu` is the only title change and replaces the menu); the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | `mod_content.rs` gives mod items empty tags; `creative.rs` matches `#tag` only against those tags |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at `44d14cd0` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight
id).

## Slice 14 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-21)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands: `ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-21.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `71d0f82a7eea0c1d65f72717904c3df00f15a294` (2026-12-21T05:58:12Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 1826 commit(s) ahead*
  (horizon latest `7081b952ab7a`, mixins latest `4b21053b4915`; the first 120 s run timed out on
  the network, exit 124, and the 300 s retry completed; an earlier run the same day read 1753
  ahead / `7bb1dbb16cee`). No newer pin is staged in this tree, so the campaign pin stays
  `7ec3f5b` until the orchestrator re-pins; this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three files
   and no anger or piglin host function exists (`fn enderman_anger()` is the only anger method).
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs`), and the engine's `anger_piglins` is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would no
   longer be the block entity's). The generated `MenuPart` trait has no title/name method
   (`menu_subscribed`, `menu_slot_rules`, `blockless_menu_still_valid`, `menu_screen`,
   `menu_slot_pickup`, `menu_still_valid`); `player_open_mod_menu` takes a title but is blockless
   only; `ScreenView.title` is a read-only view field; `block_entity_set_name` needs an existing
   block entity, which a content mod's block keeps only from its first menu open. **The
   deviation stands** (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty arrays;
   `creative.rs:820-831` matches a `#tag` term only against those tags (read from the tab JSON at
   `creative.rs:380`). The planned `ctl type "#storagedelight:glass_panes"` assertion is not
   built (asserting the limitation would pin it as behaviour). **`blocked(no mod-item tag
   search)`.** Census re-derived: **24** glass-cabinet recipes name `storagedelight:glass_panes`;
   the tag has **17** vanilla panes.

### Upstream snapshot audit (read-only, no clone)

Single raw-file fetches at Horizon upstream `main` (never a pin clone; scratch
`/tmp/opencode/storagedelight-upstream-audit/`): the tag shortcut is still at
`mod_content.rs:2801`, the title note at `notes.rs:1324`, the brain-target contract at
`host/mobs.rs:589`, and the hooks directory still carries only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** - it may still carry other API
deltas, and the full repin audit (surface diff, breaking items, re-cut) is the orchestrator's
step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 15 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands: `ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `ccb15f94776802d07f15a0579b18689d42e5d621` (2026-12-22T02:14:29Z;
  the registry is active - an earlier read the same minute saw `18bcbfb6` 02:07:40Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2075 commit(s) ahead*
  (horizon latest `62dc1587b490`, mixins latest `4b21053b4915`; yesterday's runs read 1826
  ahead / `7081b952ab7a`). No newer pin is staged in this tree, so the campaign pin stays
  `7ec3f5b` until the orchestrator re-pins; this slice re-checks the pin it is on and records
  the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and no anger or piglin host function exists. `mob_set_brain_target` still says
   *"none of a species' own setter effects run"* (`host/mobs.rs`), and the engine's
   `anger_piglins` is internal `Game` state. **`blocked(no piglin-anger surface)` stays**,
   re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). The generated `MenuPart` trait has no title/name method
   (`menu_subscribed`, `menu_slot_rules`, `blockless_menu_still_valid`, `menu_screen`,
   `menu_slot_pickup`, `menu_still_valid`, `menu_transfer`); `player_open_mod_menu` takes a
   title but is blockless only; `ScreenView.title` is a read-only view field;
   `block_entity_set_name` needs an existing block entity, which a content mod's block keeps
   only from its first menu open. **The deviation stands** (`ctl screen .title` = block name;
   the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:820-831` matches a `#tag` term only against those tags. The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag has **17** vanilla
   panes; the jar carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Single raw-file fetches at Horizon upstream `main` HEAD `4ad050b91e8a94594d31176cdc5277e58581bf6d`
(never a pin clone; scratch `/tmp/opencode/storagedelight-upstream-audit/`): the tag shortcut is
still at `mod_content.rs:2801`, the title note at `notes.rs:1326`, the brain-target contract at
`host/mobs.rs:588-589`, and the hooks directory still carries only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** - it may still carry other API
deltas, and the full repin audit (surface diff, breaking items, re-cut) is the orchestrator's
step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 16 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice16.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `b16f3bfa6f53968112ab1a903d965682fd79fe00` (2026-12-22T02:20:11Z;
  slice 15 read `ccb15f94` at 02:14:29Z - the registry is active);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2105 commit(s) ahead*
  (horizon latest `c4a2a7ab2a9b`, mixins latest `4b21053b4915`; slice 15 read 2075 ahead /
  `62dc1587b490`). No newer pin is staged in this tree, so the campaign pin stays `7ec3f5b`
  until the orchestrator re-pins; this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` is the only anger method. `mob_set_brain_target` still
   says *"none of a species' own setter effects run"* (`host/mobs.rs:580`), and the engine's
   `anger_piglins` (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). The generated `MenuPart` trait has no title/name method
   (`menu_subscribed`, `menu_slot_rules`, `blockless_menu_still_valid`, `menu_screen`,
   `menu_slot_pickup`, `menu_still_valid`, `menu_transfer`); `player_open_mod_menu`
   (`host/players.rs:1204`) takes a title but is blockless only; `ScreenView.title`
   (`built.rs:134`) is a read-only view field; `block_entity_set_name`
   (`host/block_entities.rs:146`) needs an existing block entity, which a content mod's block
   keeps only from its first menu open. **The deviation stands** (`ctl screen .title` = block
   name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty arrays;
   `creative.rs:821-831` matches a `#tag` term only against `search_index[i].tags`, read from
   the tab JSON at `creative.rs:380`. The planned `ctl type "#storagedelight:glass_panes"`
   assertion is not built (asserting the limitation would pin it as behaviour). **`blocked(no
   mod-item tag search)`.** Census re-derived: **24** glass-cabinet recipes name
   `storagedelight:glass_panes`; the tag has **17** vanilla panes; the jar carries **168**
   `block.storagedelight.*` English names against the port's **169** (the pale_oak_cabinet
   defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Single raw-file fetches at Horizon upstream `main` HEAD `4ad050b91e8a94594d31176cdc5277e58581bf6d`
(never a pin clone; scratch `/tmp/opencode/storagedelight-upstream-audit/`): the tag shortcut is
still at `mod_content.rs:2801`, the title note at `notes.rs:1326`, the brain-target contract at
`host/mobs.rs:588`, and the hooks directory (923 files) still carries only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** - it may still carry other API
deltas, and the full repin audit (surface diff, breaking items, re-cut) is the orchestrator's
step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 17 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice17.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `bdb64e84ced9dd05f20a587d4aaba2520d5ddd31` (2026-12-22T02:30:11Z;
  slice 16 read `b16f3bfa` at 02:20:11Z - the registry is active);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2106 commit(s) ahead*
  (horizon latest `ac2a72197a65`, mixins latest `4b21053b4915`; slice 16 read 2105 ahead /
  `c4a2a7ab2a9b`). No newer pin is staged in this tree, so the campaign pin stays `7ec3f5b`
  until the orchestrator re-pins; this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` is the only anger method. `mob_set_brain_target` still
   says *"none of a species' own setter effects run"* (`host/mobs.rs`), and the engine's
   `anger_piglins` (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). The menu surface (`parts/menus.rs`: `menu`,
   `menu_listens`, `menu_part`, `menu_recipe_book`, `attach_menu_part`) has no title/name
   method; `player_open_mod_menu` takes a title but is blockless only; `ScreenView.title` is
   a read-only view field; `block_entity_set_name` needs an existing block entity, which a
   content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:821-831` matches a `#tag` term only against `search_index[i].tags`,
   read from the tab JSON at `creative.rs:380`. The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag has **17** vanilla
   panes; the jar carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`ac2a72197a65adf16f6546f63d778495ec1ebbfc` (2026-12-22T02:16:55Z; never a pin clone;
scratch `/tmp/opencode/storagedelight-upstream-audit/`): the tag shortcut is still at
`mod_content.rs:2801`, the title note at `notes.rs:1326`, the brain-target contract at
`host/mobs.rs:589`, and the hooks directory (923 files) still carries only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** - it may still carry other API
deltas, and the full repin audit (surface diff, breaking items, re-cut) is the orchestrator's
step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 18 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice18.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `c5f6faceb2d98664ae79c9bb2b851b17c57a6d7c` (2026-12-22T02:36:27Z;
  slice 17 read `bdb64e84` at 02:30:11Z - the registry is active);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> *PIN MOVED: 2115 commit(s) ahead* (horizon latest
  `de5e3036e65a`, mixins latest `4b21053b4915`; slice 17 read 2106 ahead / `ac2a72197a65`; the
  tool prints the move as exit 2, masked by the tail in this capture and recorded in the
  evidence file). No newer pin is staged in this tree, so the campaign pin stays `7ec3f5b`
  until the orchestrator re-pins; this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` (`enderman_anger.rs:18`) is the only anger method.
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs:581-590`), and the engine's `anger_piglins`
   (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (`menu`,
   `menu_listens`, `menu_part`, `menu_recipe_book`, `attach_menu_part`);
   `player_open_mod_menu` (`host/players.rs:1204`) takes a title but opens the mod's own
   menu; `ScreenView.title` (`built.rs:134`) is a read-only view field;
   `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block entity,
   which a content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:825` matches a `#tag` term only against `search_index[i].tags`, read
   from the tab JSON at `creative.rs:380`. The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run minutes
earlier read latest `de5e3036e65a` - the repository is very active; never a pin clone; scratch
`/tmp/opencode/storagedelight-upstream-audit/`): the tag shortcut is still at
`mod_content.rs:2801`, the title note at `notes.rs:1326`, the brain-target contract at
`host/mobs.rs:588-589`, the tag matching at `creative.rs:1312`, and the hooks directory (923
files) still carries only `enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs`
for anger/piglin. **A repin would not unlock any of these three families** - it may still carry
other API deltas, and the full repin audit (surface diff, breaking items, re-cut) is the
orchestrator's step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 19 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice19.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `c5f6faceb2d98664ae79c9bb2b851b17c57a6d7c` (2026-12-22T02:36:27Z,
  unchanged since slice 18); `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5**
  (newest first: 0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods
  --state open --search storagedelight` -> **no open request**; 0.2.6 is unused (no product
  change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> *PIN MOVED: 2118 commit(s) ahead* (horizon latest
  `652d41260c04`, mixins latest `4b21053b4915`; slice 18 read 2115 ahead / `de5e3036e65a`; the
  tool prints the move as exit 2). No newer pin is staged in this tree, so the campaign pin
  stays `7ec3f5b` until the orchestrator re-pins; this slice re-checks the pin it is on and
  records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` (`enderman_anger.rs:18`) is the only anger method.
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs:581-582`), and the engine's `anger_piglins`
   (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (`menu`,
   `menu_listens`, `menu_part`, `menu_recipe_book`, `attach_menu_part`);
   `player_open_mod_menu` (`host/players.rs:1204`) takes a title but opens the mod's own
   menu; `ScreenView.title` (`built.rs:134`) is a read-only view field;
   `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block entity,
   which a content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:820-830` matches a `#tag` term only against `search_index[i].tags`,
   read from the tab JSON at `creative.rs:380`. The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run reads
the same head - never a pin clone; scratch `/tmp/opencode/storagedelight-upstream-audit/`):
the tag shortcut is still at `mod_content.rs:2801`, the title note at `notes.rs:1326`, the
brain-target contract at `host/mobs.rs:587-591`, the tag matching at `creative.rs:1312`, and
the hooks directory (923 files) still carries only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** - it may still carry other API
deltas, and the full repin audit (surface diff, breaking items, re-cut) is the orchestrator's
step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 20 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice20.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `be445772e2f623e2b8dce89d2dc1decb581fd601` (2026-12-22T03:01:47Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2118 commit(s) ahead*
  (horizon latest `652d41260c04`, mixins latest `4b21053b4915`; slice 19 read the same 2118
  ahead / `652d41260c04` - the upstream tip did not move between the runs). No newer pin is
  staged in this tree, so the campaign pin stays `7ec3f5b` until the orchestrator re-pins; this
  slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` (`enderman_anger.rs:18`) is the only anger method.
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs:580-582`), and the engine's `anger_piglins`
   (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (`menu`,
   `menu_listens`, `menu_part`, `menu_recipe_book`, `attach_menu_part`);
   `player_open_mod_menu` (`host/players.rs:1204`) takes a title but opens the mod's own
   menu; `ScreenView.title` (`built.rs:134`) is a read-only view field;
   `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block entity,
   which a content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:820-825` matches a `#tag` term only against `search_index[i].tags`,
   read from the tab JSON at `creative.rs:380`. The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run reads
the same head; scratch `/tmp/opencode/storagedelight-upstream-audit/`, never a pin clone):
the tag shortcut is still at `mod_content.rs:2801`, the title note at `notes.rs:1326`, the
brain-target contract at `host/mobs.rs:587-591`, the tag matching at `creative.rs:1312`, and
the hooks directory (923 files) still carries only
`enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for anger/piglin.
**A repin would not unlock any of these three families** - it may still carry other API
deltas, and the full repin audit (surface diff, breaking items, re-cut) is the orchestrator's
step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 21 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice21.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `e4a748219e08dd255c9250c5f96133b57d39ad89` (2026-12-22T03:05:57Z;
  slice 20 read `be445772` at 03:01:47Z - the registry is active);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2118 commit(s) ahead*
  (horizon latest `652d41260c04`, mixins latest `4b21053b4915`; slices 19 and 20 read the same
  2118 ahead / `652d41260c04` - the upstream tip did not move between the runs). No newer pin is
  staged in this tree, so the campaign pin stays `7ec3f5b` until the orchestrator re-pins; this
  slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` (`enderman_anger.rs:18`) is the only anger method.
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs:579-582`), and the engine's `anger_piglins`
   (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (`menu`,
   `menu_listens`, `menu_part`, `menu_recipe_book`, `attach_menu_part`; the title/name grep
   exits 1); `player_open_mod_menu` (`host/players.rs:1204`) takes a title but opens the mod's
   own menu; `ScreenView.title` (`built.rs:134`) is a read-only view field;
   `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block entity,
   which a content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:380` reads each item's tags from the tab JSON, and `creative.rs:820`
   matches a `#tag` term only against `search_index[i].tags` (`:825`). The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run reads the
same head; scratch `/tmp/opencode/storagedelight-slice21/`, never a pin clone): the tag shortcut
is still at `mod_content.rs:2801`, the title note at `notes.rs:1326`, the brain-target contract
at `host/mobs.rs:587-591`, the tag matching at `creative.rs:1312`, and the hooks directory
(923 files) still carries only `enderman_anger.rs`/`is_piglin_currency.rs`/
`makes_piglins_neutral.rs` for anger/piglin. **A repin would not unlock any of these three
families** - it may still carry other API deltas, and the full repin audit (surface diff,
breaking items, re-cut) is the orchestrator's step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 22 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice22.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `e4a748219e08dd255c9250c5f96133b57d39ad89` (2026-12-22T03:05:57Z,
  unchanged since slice 21); `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5**
  (newest first: 0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods
  --state open --search storagedelight` -> **no open request**; 0.2.6 is unused (no product
  change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2118 commit(s) ahead*
  (horizon latest `652d41260c04`, mixins latest `4b21053b4915`; slices 19-21 read the same
  2118 ahead / `652d41260c04` - the upstream tip did not move between the runs). No newer pin
  is staged in this tree, so the campaign pin stays `7ec3f5b` until the orchestrator re-pins;
  this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` (`enderman_anger.rs:18`) is the only anger method.
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs:580-582`), and the engine's `anger_piglins`
   (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (`menu`,
   `menu_listens`, `menu_part`, `menu_recipe_book`, `attach_menu_part`; the title/name grep
   exits 1); `player_open_mod_menu` (`host/players.rs:1204`) takes a title but opens the mod's
   own menu; `ScreenView.title` (`built.rs:134`) is a read-only view field;
   `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block entity,
   which a content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:380` reads each item's tags from the tab JSON, and `creative.rs:820`
   matches a `#tag` term only against `search_index[i].tags` (`:825`). The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run reads the
same head; scratch `/tmp/opencode/storagedelight-slice22/`, never a pin clone): the tag shortcut
is still at `mod_content.rs:2801`, the title note at `notes.rs:1326`, the brain-target contract
at `host/mobs.rs:587-591`, the tag matching at `creative.rs:1312`, and the hooks directory
(923 files) still carries only `enderman_anger.rs`/`is_piglin_currency.rs`/
`makes_piglins_neutral.rs` for anger/piglin. **A repin would not unlock any of these three
families** - it may still carry other API deltas, and the full repin audit (surface diff,
breaking items, re-cut) is the orchestrator's step once the new pin is staged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 23 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice23.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin …
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `e4a748219e08dd255c9250c5f96133b57d39ad89` (2026-12-22T03:05:57Z,
  unchanged since slice 21); `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5**
  (newest first: 0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods
  --state open --search storagedelight` -> **no open request**; 0.2.6 is unused (no product
  change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> *PIN MOVED: 2118 commit(s) ahead* (horizon latest
  `652d41260c04`, mixins latest `4b21053b4915`; slices 19-22 read the same 2118 ahead /
  `652d41260c04` - the upstream tip did not move between the runs; the tool prints the move as
  exit 2). No newer pin is staged in this tree, so the campaign pin stays `7ec3f5b` until the
  orchestrator re-pins; this slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - `surface.json` (854 hook entries) has exactly `enderman_anger`,
   `is_piglin_currency`, `makes_piglins_neutral`; the `hooks/` directory has the same three
   files and `fn enderman_anger()` (`enderman_anger.rs:18`) is the only anger method.
   `mob_set_brain_target` still says *"none of a species' own setter effects run"*
   (`host/mobs.rs:589`), and the engine's `anger_piglins`
   (`game/mobs/piglins.rs:286`) is internal `Game` state.
   **`blocked(no piglin-anger surface)` stays**, re-measured, not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (the
   title/name grep exits 1); `player_open_mod_menu` (`host/players.rs:1204`) takes a title but
   opens the mod's own menu; `ScreenView.title` (`built.rs:134`) is a read-only view field;
   `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block entity,
   which a content mod's block keeps only from its first menu open. **The deviation stands**
   (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays (`:2577`); `creative.rs:380` reads each item's tags from the tab JSON, and
   `creative.rs:820` matches a `#tag` term only against `search_index[i].tags` (`:825`). The
   planned `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the
   limitation would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census
   re-derived: **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run reads the
same head; scratch `/tmp/opencode/storagedelight-slice23/`, never a pin clone): the tag shortcut
is still at `mod_content.rs:2801`, the tag matching at `creative.rs:1312`, the title note at
`notes.rs:1326`, the brain-target contract at `host/mobs.rs:588`, and the hooks directory
(923 files) still carries only `enderman_anger.rs`/`is_piglin_currency.rs`/
`makes_piglins_neutral.rs` for anger/piglin. **A repin would not unlock any of these three
families** - it may still carry other API deltas, and the full repin audit (surface diff,
breaking items, re-cut) is the orchestrator's step once the new pin is staged.

### Harness inspection (pre-edit check)

`ports/storagedelight/tools/e2e.sh` launches `--offscreen` (line 153), defines `SHOT_DIR`
(line 63) and captures `ctl screenshot` frames (lines 347, 495, 505, 816, 940, 950). No port
file was edited this slice (no product change), so the capture set is unchanged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 24 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice24.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin ...
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `e4a748219e08dd255c9250c5f96133b57d39ad89` (2026-12-22T03:05:57Z,
  unchanged since slice 21); `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5**
  (newest first: 0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods
  --state open --search storagedelight` -> **no open request**; 0.2.6 is unused (no product
  change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2118 commit(s) ahead*
  (horizon latest `652d41260c04`, mixins latest `4b21053b4915`; slices 19-23 read the same 2118
  ahead / `652d41260c04` - the upstream tip did not move between the runs; the first 120 s run
  timed out on the network, exit 124, and the 300 s retry completed). No newer pin is staged in
  this tree, so the campaign pin stays `7ec3f5b` until the orchestrator re-pins; this slice
  re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - the pin's `hooks/` directory has exactly `enderman_anger.rs`,
   `is_piglin_currency.rs`, `makes_piglins_neutral.rs`, and `fn enderman_anger()`
   (`enderman_anger.rs:18`) is the only anger method. `mob_set_brain_target` still says
   *"none of a species' own setter effects run"* (`host/mobs.rs:580-582`), and the engine's
   `anger_piglins` (`game/mobs/piglins.rs:286`) is internal `Game` state. The 99 piglin
   mentions across the SDK crates are item behaviour, skull/sound ids, dimension flags,
   conversion, prose and tests. **`blocked(no piglin-anger surface)` stays**, re-measured,
   not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (the only
   `name` hit is `type_name::<P>()`); `player_open_mod_menu` (`host/players.rs:1204`) takes a
   title but opens the mod's own menu; `ScreenView.title` (`built.rs:134`) is a read-only view
   field; `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block
   entity, which a content mod's block keeps only from its first menu open. **The deviation
   stands** (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:380` reads each item's tags from the tab JSON, and `creative.rs:821`
   matches a `#tag` term only against `search_index[i].tags` (`:825`). The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   (1,586 files) carries **168** `block.storagedelight.*` English names against the port's
   **169** (the pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`652d41260c0466f75584d5dab87d351e5862e8a7` (`gh api` at audit time; the pin-watch run reads the
same head; scratch `/tmp/opencode/storagedelight-slice24/`, never a pin clone): the hooks
directory (923 files) still carries only `enderman_anger.rs`/`is_piglin_currency.rs`/
`makes_piglins_neutral.rs` for anger/piglin, the tag shortcut is still at
`mod_content.rs:2801`, the tag matching at `creative.rs:1312`, the title note at
`notes.rs:1326`, and the brain-target contract at `host/mobs.rs:588`. **A repin would not
unlock any of these three families** - it may still carry other API deltas, and the full
repin audit (surface diff, breaking items, re-cut) is the orchestrator's step once the new pin
is staged.

### Harness inspection (pre-edit check)

`ports/storagedelight/tools/e2e.sh` launches `--offscreen` (line 153), defines `SHOT_DIR`
(line 63) and captures `ctl screenshot` frames (lines 347, 495, 505, 816, 940, 950). No port
file was edited this slice (no product change), so the capture set is unchanged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 25 - top-up re-check at the unchanged pin (evidence-only, 0.2.5 kept, 2026-12-22)

Pin **`7ec3f5b46c2cd06bff377e8080bffef3e7edff19`** (Horizon) + mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`; game 26.3; launcher 0.2.110. Class
**integration**, tier **machines** (unchanged). No product change: no newer pin is staged in
this tree, every re-check finds the same absent surface, and the upstream snapshot shows the
same, so the delivered 0.2.5 bytes are kept (an evidence-only slice is not a version).
Evidence with the exact commands:
`ports/_shared/evidence/storagedelight/recheck-7ec3f5b-topup-2026-12-22-slice25.txt`.

### Gate

- **Scoped goal.** The brief's own task, quoted: *"No port-able family remains at this pin ...
  The next real step is the orchestrator's repin decision: stage the new pin, run the full
  repin audit and re-cut. If the campaign repins, re-run this check against the new SDK."*
  No newer pin is staged (`ports/_shared/sdk/` has 0a875da, 0b14f8a, 11cd443, 7ec3f5b only;
  `ports/_shared/pins/` has no newer horizon checkout), so this slice re-checks the pin it is on.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**: `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `main` head `596bc2778d1eed79e770ce1d7c78e138ebab6153` (2026-12-22T03:59:52Z);
  `mods/storagedelight.toml` (blob `f9038156…`) carries **0.2.5** (newest first: 0.2.5, 0.2.2,
  0.2.1, 0.2.0); `gh pr list --repo horizon-rust/horizon-mods --state open --search storagedelight`
  -> **no open request**; 0.2.6 is unused (no product change, so it is not spent).
- **Manifest/package re-measured.** `version = "0.2.5"`, pin `7ec3f5b`; `storagedelight.hmod`
  **890,391 B**, SHA-256 `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the
  registry's 0.2.5 record).
- **Brief gate.** `check-skills.py --brief var/migration/brief-slice-storagedelight-topup.md`
  -> `SKILLS GATE: PASS`.
- **Pin watch.** `check-pin-updates.py` -> exit **2**: *PIN MOVED: 2132 commit(s) ahead*
  (horizon latest `dcc5048599cf`, mixins latest `4b21053b4915`; the catalog is not measurable
  at one end, so the tool prints the worldgen warning instead of a hook delta). No newer pin is
  staged in this tree, so the campaign pin stays `7ec3f5b` until the orchestrator re-pins; this
  slice re-checks the pin it is on and records the move.

### Re-checks at the pin (no product change)

1. **Piglin anger** - the pin's `hooks/` directory has exactly `enderman_anger.rs`,
   `is_piglin_currency.rs`, `makes_piglins_neutral.rs`, and `fn enderman_anger()`
   (`enderman_anger.rs:18`) is the only anger method. `mob_set_brain_target` still says
   *"none of a species' own setter effects run"* (`host/mobs.rs:580-582`), and the engine's
   `anger_piglins` (`game/mobs/piglins.rs:286`) is internal `Game` state. The 99 piglin
   mentions across the SDK crates are item behaviour, skull/sound ids, dimension flags,
   conversion, prose and tests. **`blocked(no piglin-anger surface)` stays**, re-measured,
   not assumed.
2. **Menu title** - `hooks/notes.rs:1320` still says *"A title changes only this way"* about
   `host.open_menu`, which opens a fresh chest menu in place of the open one (its slots would
   no longer be the block entity's). `parts/menus.rs` has no title/name method (the only
   `name` hit is `type_name::<P>()`); `player_open_mod_menu` (`host/players.rs:1204`) takes a
   title but opens the mod's own menu; `ScreenView.title` (`built.rs:134`) is a read-only view
   field; `block_entity_set_name` (`host/block_entities.rs:146`) needs an existing block
   entity, which a content mod's block keeps only from its first menu open. **The deviation
   stands** (`ctl screen .title` = block name; the drawn title is upstream's).
3. **`#tag` search for mod items** - `mod_content.rs:2576` still carries *"shortcut: a mod
   item's tags aren't searched by (#tag) yet"* and writes the SEARCH tab's tags as empty
   arrays; `creative.rs:380` reads each item's tags from the tab JSON, and `creative.rs:821`
   matches a `#tag` term only against `search_index[i].tags` (`:825`). The planned
   `ctl type "#storagedelight:glass_panes"` assertion is not built (asserting the limitation
   would pin it as behaviour). **`blocked(no mod-item tag search)`.** Census re-derived:
   **24** glass-cabinet recipes name `storagedelight:glass_panes`; the tag
   (`data/storagedelight/tags/item/glass_panes.json`) has **17** vanilla panes; the jar
   carries **168** `block.storagedelight.*` English names against the port's **169** (the
   pale_oak_cabinet defect the port fixes).

### Upstream snapshot audit (read-only, no clone)

Raw-file fetches at Horizon upstream `main` HEAD
`5e653b623b6c82ded75dc6fd7f7b7319121815f3` (`gh api` at audit time, every file fetched with
`?ref=5e653b623b6c` so the snapshot is one commit; the tip moves fast - the pin-watch run
minutes later read `dcc5048599cf`, slice 24 read `652d41260c04`): the hooks directory still
carries only `enderman_anger.rs`/`is_piglin_currency.rs`/`makes_piglins_neutral.rs` for
anger/piglin, the tag shortcut is still at `mod_content.rs:2801`, the tag matching at
`creative.rs:1785`, the title note at `notes.rs:1326`, and the brain-target contract at
`host/mobs.rs:588`. **A repin would not unlock any of these three families** - it may still
carry other API deltas, and the full repin audit (surface diff, breaking items, re-cut) is the
orchestrator's step once the new pin is staged.

### Harness inspection (pre-edit check)

`ports/storagedelight/tools/e2e.sh` launches `--offscreen` (line 153), defines `SHOT_DIR`
(line 63) and captures `ctl screenshot` frames (lines 347, 495, 505, 816, 940, 950). No port
file was edited this slice (no product change), so the capture set is unchanged.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| piglin anger | **blocked(no piglin-anger surface)** | re-measured at 7ec3f5b and upstream main: only `enderman_anger` is an anger hook; piglin hooks are item behaviour; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | mod items join the search index with empty tags; 24 glass-cabinet recipes name the tag, 17 vanilla panes |

Skills: superpowers/using-superpowers,writing-plans,verification-before-completion; BeautifulRust/rust-best-practices

Visual: headless (evidence-only re-check at the unchanged campaign pin: no game leg ran - every re-checked family is blocked or an unchanged deviation and there is no product change to prove in game; the last hosted frame evidence is run 50427810882), no frames, no visual claim

CI: backend=none (no CI dispatch: evidence-only re-check at the unchanged 0.2.5 bytes, no product change and no pipeline run; the last hosted run at this pin, 50427810882, stands; no other backend tried)

## Next slice

No port-able family remains at this pin, and the upstream snapshot at Horizon `main` shows none of
the three re-checked families would land at a repin either. The next real step is the
orchestrator's repin decision: stage the new pin, run the full repin audit (surface.json diff,
breaking items) and re-cut. If the campaign repins, re-run this check against the new SDK
(`grep -rn piglin` / `anger`, the block-menu title search, `mod_content.rs`'s tag shortcut); if
the tag shortcut lands, the in-game assertion is: open the creative search tab,
`ctl type "#storagedelight:glass_panes"`, read the display slots - the first must be a
`storagedelight:glass_*_cabinet` id, with `SELFTEST=1` inverting the first-id assertion and a
`#minecraft:planks` query as the vanilla differential (vanilla planks shown, no storagedelight id).

## Slice 26 - c666da0 re-cut and the creative catalog readback (0.2.6, 2026-12-23)

Pin **`c666da0ce8ba97d5542e9d321d40f9df10455e29`** (Horizon) + mixins
`4b21053b491513f3991272cca1898e39889de06c`; game 26.3; launcher 0.2.114. Class
**integration**, tier **machines** (unchanged).

### Gate

- **Scoped goal.** The c666da0 repin wave's newly-unblocked slice
  (`var/migration/repin-execution-c666da0-unblocks.md` §1): the creative catalog readback
  through the new `ItemsHost::creative_tabs` / `built_creative_tabs`,
  `ItemsClientHost::creative_search_items`, `CreativeModeTabs::tabs_showing` and
  `hook:edit_creative_mode_tab_contents`. The earlier rows read "carried, not asserted" /
  `blocked(no creative-tab readback)` at the old pin.
- **Licence.** `licence-gate.py storagedelight` -> exit **0**:
  `storagedelight: MIT  status=ported -> dispatchable`.
- **Registry route.** `dispatch-gate.py storagedelight` -> exit **0**:
  `registry -> OURS on main (status=ported): publish an Update, never an Add`.
- **Merge state.** `mods/storagedelight.toml` on `main` carries **0.2.5** (newest first:
  0.2.5, 0.2.2, 0.2.1, 0.2.0); `gh pr list --state open --search storagedelight` -> **no
  open request**; **0.2.6 was unused** and this slice spends it.
- **Manifest/package re-measured at the gate.** `version = "0.2.5"`, pin `7ec3f5b`;
  `storagedelight.hmod` **890,391 B**, SHA-256
  `be2f7ebec31a677038b628e2ebcf16c1c863dbfc2ba5c66873f0bd2b87f29085` (the registry's
  0.2.5 record).

### Re-cut

`ports/tools/repin-port.sh storagedelight --bump patch --apply` -> exit 0:
`version = "0.2.6"`, `[native] horizon = "c666da0ce8..."`, `mixins = "4b21053b49..."`,
SDK staged from `ports/_shared/sdk/c666da0/`; `tools/e2e.sh`'s `CTL` default re-pointed
to `ports/_shared/bin/horizon-c666da0/horizon-ctl`.

### The new breaking surface fixed in the port (from the compile red 51373918858)

- `ModContainer` gained `facing: Option<String>` -> `facing: None` (every face reaches all
  27 slots; the faces are fixed to the world).
- `PlacementContext.yaw` moved into `source: PlacementSource::Player { yaw, .. }` ->
  matched; a non-player (directional) placement keeps vanilla's own rule.
- `KeysHost::item_key_id` retired -> `ItemKey::id(host)`.
- `Screen.slots` is `Vec<Option<ScreenSlot>>` (`ScreenSlot { position, no_item_icon }`)
  -> the runtime slot positions are mapped to `ScreenSlot`s with no empty-slot icon (the
  chest texture already draws every frame).

### What changed

| area | 0.2.5 | 0.2.6 |
|---|---|---|
| `src/runtime.rs` | 28 tests | `CREATIVE_TAB_ID`, `SEARCH_TAB_ID`, `TAB_PAGE`, `EDIT_BEFORE`/`EDIT_AFTER`, `EditMode`, `edit_tab`, `edit_applied`, `page_ids`, `join_first`, `mod_item_count`, `first_diff` + 6 tests (**34**) |
| `src/support.rs` | 5 glue tests | the client readback command (`/storagedelight client`: `creative_tabs`, the mod tab, `creative_search_items`), the server catalog command (`/storagedelight catalog [on|off]`: `creative_tabs` / `built_creative_tabs`, `tabs_showing`, the edit toggle), and `edit_creative_mode_tab_contents` (`InsertBefore` apple / `InsertAfter` stick around the tab's first item) |
| `src/lib.rs` | 3 hooks | + `register_client_commands`, `command`, `register_commands`, `run_mod_command`, `edit_creative_mode_tab_contents` |
| `tools/e2e.sh` | tab, search, screen, stat, placement, comparator, fuel, recipes | `check_creative_catalog` (both commands + the edit lane), `SELFTEST=creativetab`, `ONLY=creativetab`; `CTL` at c666da0 |
| `horizon-mod.toml`, `Cargo.toml`, `README.md` | 0.2.5 / 0.2.1 / old pin text | 0.2.6 / 0.2.6 / c666da0 + 4b21053b, the catalog commands documented |

### Red -> green (TDD, hosted)

- Red **51373918858** (after the two fmt-only reds **51359241369** and **51372208042**,
  the known trap): fmt `EXIT:0`; unit **`EXIT:101`** -
  `error[E0432]: unresolved imports crate::runtime::{CREATIVE_TAB_ID, EDIT_AFTER, EDIT_BEFORE, EditMode, TAB_PAGE, edit_tab, join_first, mod_item_count, page_ids}`
  plus the four breaking items above; e2e skipped by the `needs: ladder` gate.
- Green **51433729314** (full run; the dev-scoped run **51431410166** with
  `ONLY=creativetab` proved the phase first).

### Verification (hosted run 51433729314)

`ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04` (GitHub primary).
Branch `test/github-actions-storagedelight` at the exact slice bytes + the port README;
logs mirrored under
`ports/_shared/evidence/github-actions-probes/storagedelight/run-51433729314/`.

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **34 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0`, 0 warnings |
| package build x2 | `package-build.log`, `package-2.log` | `BUILD_CMP=identical`, both 899,551 B `0c8cdec5...` |
| package check/fits | `package-check.log`, `package-fits.log` | `CHECK_EXIT=0`, `FITS_EXIT=0` (`c666da0  made for`) |
| e2e (default) | `e2e-human.log` | **PASS** + `EXIT:0` |
| e2e (inverted SELFTEST=creativetab) | `e2e-selftest.log` | **FAIL** + `EXIT:1` |
| screenshot gate (in workflow) | `screenshot-gate.log` | `8 PNG frame(s) captured in the default e2e leg` |
| package deployed | `package-deployed.txt` | 899,551 B, `0c8cdec5...` |

The catalog phase, verbatim from the default leg:

```
== creative catalog: the tab, the search index and the edit lane read back ==
  ok   creative_search_items: 2169 stack(s), 169 the port's, first storagedelight:acacia_bookshelf_with_door
  ok   creative_tabs: 169 carried ids, page 1 = items 0..44 in the carried order
  ok   tabs_showing(storagedelight:oak_drawer): storagedelight:storagedelight
  ok   built_creative_tabs (no edit): starts storagedelight:oak_drawer,storagedelight:oak_drawer_with_door,storagedelight:oak_drawer_with_books
  built tab after the edit: minecraft:apple,storagedelight:oak_drawer,minecraft:stick (base tab still storagedelight:oak_drawer)
  edit hook: 1 call(s) for the mod tab, 1 with both edits
  ok   edit_creative_mode_tab_contents: InsertBefore/InsertAfter in the built tab only
  frame 1280x720: GUI scale 3, origin 116,52 (3530/5301 sampled texels match tab_items)
  ok   edit off: the built tab is the carried order again
```

and the inversion:

```
FAIL: selftest-creativetab: the flipped marker assertion failed the run, as required (selftest: must fail)
FAIL: SELFTEST run: the flipped screen, OPEN_BARREL, facing, creative-tab, search and catalog assertions failed the run, as required (selftest: must fail)
EXIT:1
```

### Harness findings (kept: each would be misread as a port defect)

1. **`ctl command` offers the line to client mod commands first**, and a client
   command's reply is the newest chat lines (`recent_lines(5)`): the client readback
   prints three fixed `SD|` lines, the server one four (its console feedback is not
   capped).
2. **The edit hook runs during the SERVER's catalog build** (`/reload` ->
   `refresh_creative_catalog`), not the client's: the built-tab readback is a server
   command, and the client's `built_creative_tabs` does not see those edits.
3. **`/reload` is the rebuild trigger**: it invalidates the catalog, so the hook is
   re-collected with the current mode. Re-opening the screen alone does not.
4. **Operator-only marker stacks are dropped** when the build runs without permissions
   (the server's): the markers are ordinary items (`minecraft:apple`,
   `minecraft:stick`), not bedrock/barrier.
5. **The mod tab's page-1 frame keeps a scroll position**, so the marker row is not in
   the frame: the marker order is proven by the parsed readback; the frame is read-open
   against the tab contents, not the markers.

### Coverage (family -> status)

| family (jar) | status | how |
|---|---|---|
| creative tab (169 items, upstream order) | **tested** | `check_creative_catalog`: `creative_tabs` item count, first five ids and full first page equal `creative_tab/storagedelight.json`; `tabs_showing(storagedelight:oak_drawer)` names the mod tab; `SELFTEST=creativetab` inverts the marker assertion |
| creative search index (the port's 169 items) | **tested** | the client command reads `creative_search_items`: 2,169 stacks, **169** the port's, first `storagedelight:acacia_bookshelf_with_door` |
| `edit_creative_mode_tab_contents` | **tested** | `catalog on` + reload: built tab starts `minecraft:apple,storagedelight:oak_drawer,minecraft:stick` while the base tab still starts with the drawer; `catalog off` + reload returns the carried order |
| piglin anger | **blocked(no piglin-anger surface)** | re-checked at c666da0: `hooks/` still carries only `enderman_anger.rs` / `is_piglin_currency.rs` / `makes_piglins_neutral.rs`; `mob_set_brain_target` disclaims species setter effects |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | `mod_content.rs:2787` still carries "a mod item's tags aren't searched by (#tag) yet" |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 14 frame(s), sha256 af96ff54489e83b27b137d3f129f7391e354d7c22e2d16811df984b467da38fb, 071d77fb54a1e85b49f7c00d64c19261b96e77793ae51a70a5e8c0cd72bd16cb, df8d0237a7b43407e68905909b570f2460920bd5714d7df945eb75264c6ef4eb, c58af550d487233674f8f084d8fcee9b32a560f4548a29e9b583a03df1881734, 50c7469ac6bbc1f194c602d2d288926d9c5cd7465f9140ebaccd19576758c278, 1db0e2db0d387a50bfd94ead2fa3b09c6fe8987de30e1685d8965953aa7f1483, 271d64ff2d6252a8e1569df489beba7a40edb875b74a9e2ef3fc040a50ce46ee, 8e5b4ea0ab8f48b147cde7cbe102b70f7a39ac6f063995a3ea99f9109fd442b8, 314b1b6abbf71f7935207efd74a864355da26a347fd81c2937eb4adf85bfe219, 94dac7e5f33344d2994dd44f9ccd990c03eb1856650f04d1c01d4b444206e12e, 0c31ac57c1da819cf7a9d4c3b9c088ee2aca9086df361607d74e235d19e58e56, d176c270c98695422cfb38f81f2e34339d2b3165f548ce92bd39ac3532da6cd4, a69d9858216bc31d793fd21d4023220de019cdf4343f27dfe7ba8aab39ca6f72, 8d0d5e686f85aeed4d43e5551bca0b4d0ac6736d06b8929bd7508bc2ea919e90, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full runner_label=ubuntu-24.04); single backend: no other backend tried

### Package (0.2.6)

| step | evidence | result |
|---|---|---|
| package A/B | the hosted workflow's two builds | **`BUILD_CMP=identical`**: SHA-256 `0c8cdec59c90cddc49ad12755d5bc97250f3826090761ca7d8b0655ba92c6291` |
| delivered | `storagedelight.hmod` at the port root (mirror-deployed) | **899,551 B**, same SHA-256, version inside `0.2.6` |
| check | the workflow | `CHECK_EXIT=0` |
| fits | the workflow | `FITS_EXIT=0` (`c666da0  made for`) |

The 0.2.5 package (890,391 B, `be2f7ebe…`) is superseded.

## Next slice

The creative catalog families are now asserted through the new host API. What this pin still
leaves unproven in the port:
- **the marker row on screen**: the mod tab's page-1 frame kept a scroll position, so the
  edited first row was not in the frame. Next slice: scroll the tab to row 0 before the
  screenshot (`ctl scroll-at` upward until the first display slot is the apple) and read-open
  a frame that shows `apple, oak_drawer, stick`; `SELFTEST=creativetab` keeps its parsed
  inversion.
- **the search `#tag` branch**: still `blocked(no mod-item tag search)` (`mod_content.rs`
  gives mod items empty tags); re-check when the pin's shortcut lands, then `ctl type
  "#storagedelight:glass_panes"` must show a glass cabinet first, with `#minecraft:planks`
  as the vanilla differential.
- **piglin anger**: still `blocked(no piglin-anger surface)`; re-check each pin.

## Slice 27 - ee172b7 re-cut + row-0 scroll (the on-screen marker row is pin-blocked; 0.2.7, 2026-12-24/25)

Pin **`ee172b7b26ebc080a62d0914363e5e3c4de68c84`** (Horizon) + mixins
`4b21053b491513f3991272cca1898e39889de06c`; game **26.4.1**; launcher **0.2.123**.
Class **integration**, tier **machines** (unchanged). Re-cut with
`ports/tools/repin-port.sh storagedelight --bump patch --apply` -> **0.2.7**
(the registry `main` carried 0.2.6 and no open MR existed at the gate).

### Gate

- **Scoped goal.** The previous `## Next slice`'s marker row on screen: scroll the mod tab to
  row 0 before the screenshot and read-open a frame showing `apple, oak_drawer, stick`, with
  `SELFTEST=creativetab`'s parsed inversion intact.
- **Licence.** `licence-gate.py storagedelight` -> exit **0** (`MIT status=ported`);
  `dispatch-gate.py storagedelight` -> exit **0** (`OURS on main: Update`).
- **Registry state.** `mods/storagedelight.toml` on `main` carried **0.2.6**
  (sha `0c8cdec5…`, hosted green 51433729314, PR #3849 merged 2026-12-23T22:07:33Z);
  `gh pr list --state open --search storagedelight` -> `[]`; **0.2.7 unused**.
- **Author repo.** `AdLf0208/storage_delight`, branch `test/github-actions-storagedelight`.

### ee172b7 breaking items fixed (TDD red 51653660604)

`ports/tools/repin-port.sh` staged `.horizon/sdk/` from `ports/_shared/sdk/ee172b7/`; the
hosted ladder red (`unit.log` **EXIT:101**, 2 errors) named the ee172b7 breaking changes:
`error[E0432]: no ScreenSlot in the root` and `error[E0560]: ModContainer has no field named
facing`. `src/support.rs`: dropped `facing: None` (faces fixed to the world) and mapped
`screen_slots()` directly to ee172b7's `Screen.slots: Vec<Option<[f32; 2]>>` (empty-slot icons
moved to `ScreenExtras`); `the_screen_is_upstreams_own_chest_screen` updated accordingly.
A rustfmt-only red **51654427585** (`fmt.log` EXIT:1) was fixed by re-wrapping the import list.
Green ladder **51654998935** (34 passed, 0 failed; fmt/clippy EXIT:0; package
**899,493 B** sha `78d97eb4fc5cc91c9cad4d8a219481801d6f339e3ce526a61c29a743a662f5a8`,
two builds `BUILD_CMP=identical`, `CHECK_EXIT=0`, `FITS_EXIT=0`, `ee172b7  made for`).
`tools/e2e.sh` default `CTL`/`RES` re-pointed to the ee172b7 shared ctl and 26.4.1 resources.

### The marker row on screen: `blocked(no-client-catalog-rebuild)`

The harness was taken through five hosted red legs before the pin gap was isolated:

1. **51454050656 / 51654998935** (`mod tab` clicked, page-4 scroll retained):
   `marker row on screen: storagedelight:oak_drawer,storagedelight:oak_drawer_with_door,storagedelight:oak_drawer_with_books` —
   `Creative::build_catalog` restores `row = first_row` across a rebuild, so the scroll
   position survives `/reload`.
2. **51659589240** (clicked an empty page-1 neighbour tab at column 1, then the mod tab):
   same base row — page 1 carries one mod tab only, so column 1 had no tab to select.
3. **51667064303** (`ctl scroll-at 20`, mod-tab click omitted in that iteration):
   `marker row on screen: minecraft:oak_log,minecraft:oak_wood,minecraft:stripped_oak_log`
   — row 0 of the *Search Items* tab, still selected from `check_creative_search`.
4. **51668896627** (`operatorItemsTab true` + mod-tab click + `scroll-at 20`, with the
   earlier search-tab state carried in): base row again.
5. **51678531515** (clean dev-scoped `ONLY=creativetab`, `operatorItemsTab=true` printed
   by `ctl options-get`, server `built tab after the edit: minecraft:apple,storagedelight:oak_drawer,minecraft:stick`):
   `client row 0: storagedelight:oak_drawer,storagedelight:oak_drawer_with_door,storagedelight:oak_drawer_with_books`
   — the client screen still shows the unedited base catalog.

Root cause, from the pin's own source: `/reload` invalidates and rebuilds the creative
catalog **only on the logical server** (`crates/horizon-client/src/game/administration/functions.rs:726`,
`if self.is_logical_server()`). The client screen's `Creative` catalog is invalidated only by
`update_catalog_permissions` (`creative_screen.rs:130`), which needs `can_use_game_master_blocks()`
(`command_blocks.rs:294-295`: `instabuild() && ui.registries.permission >= 2`); in a
survival-launched world (`options.commands(*creative)` = false, `owner_permission(false)` = 0,
`chat.rs:2856-2858`) that is false whatever `operatorItemsTab` is set to. No `ctl` command
invalidates the client catalog while `EDIT_MODE` is on. So the edited marker row cannot be
shown on the screen in the same default e2e leg that proves the survival break/recipe families.
The scroll-to-row-0 wheel step **does** work (`creative-catalog-0.png` shows the Storage
Delight tab scrolled to row 0), and the server's built-catalog marker order is asserted and
inverted by `SELFTEST=creativetab`; the on-screen marker row is recorded as
**`blocked(no-client-catalog-rebuild)`** rather than faked.

### Verification (hosted green run 51682717876)

`ROUTE_DECISION backend=github kind=full override=--backend (route said github)` on the same
branch; push run 51682717876 at head `2b7de50c02f65fa7a6760e92d90f6e27d511b9b3` ran the
full ladder + default e2e + inverted SELFTEST on GitHub Actions `ubuntu-24.04`, logs mirrored
to `ports/_shared/evidence/github-actions-probes/storagedelight/run-51682717876/` and copied
to `ports/_shared/evidence/storagedelight/ee172b7/`.

| leg | evidence | result |
|---|---|---|
| fmt | `fmt.log` | `EXIT:0` |
| unit | `unit.log` | **34 passed, 0 failed**, `EXIT:0` |
| clippy | `clippy.log` | `EXIT:0`, 0 warnings |
| package build x2 | `package-manifest.txt` | `BUILD_CMP=identical`, 899,493 B `78d97eb4…`, `SDK_PIN=ee172b7…` |
| package check/fits | `package-check.log`, `package-fits.log` | `CHECK_EXIT=0`, `FITS_EXIT=0` (`ee172b7  made for`) |
| e2e (default) | `e2e-human.log` | **PASS** + `EXIT:0` (169/169 blocks, fuel, comparator, all 169 recipes, catalog) |
| e2e (inverted SELFTEST) | `e2e-selftest.log` | **FAIL** + `EXIT:1` (`selftest-creativetab` among the flipped assertions) |
| screenshot gate | `shot-gate.txt`, `screenshot-gate.log` | `SHOT_GATE=PASS`, 14 frames; 8 PNGs in the default leg |

The catalog phase, verbatim:

```
  built tab after the edit: minecraft:apple,storagedelight:oak_drawer,minecraft:stick (base tab still storagedelight:oak_drawer)
  edit hook: 1 call(s) for the mod tab, 1 with both edits
  ok   edit_creative_mode_tab_contents: InsertBefore/InsertAfter in the built tab only
  frame 1280x720: GUI scale 3, origin 116,52 (3530/5301 sampled texels match tab_items)
  client row 0: storagedelight:oak_drawer,storagedelight:oak_drawer_with_door,storagedelight:oak_drawer_with_books (blocked(no-client-catalog-rebuild): the edited marker row is server-only at ee172b7)
  ok   edit off: the built tab is the carried order again
```

### Coverage (family -> status)

| family (jar / pin) | status | how |
|---|---|---|
| `edit_creative_mode_tab_contents` (server built catalog) | **tested** | `/storagedelight catalog on` + reload: `minecraft:apple,storagedelight:oak_drawer,minecraft:stick`, base tab unchanged; `SELFTEST=creativetab` flips the marker assertion and fails `EXIT:1` |
| marker row on the client screen at row 0 | **blocked(no-client-catalog-rebuild)** | `/reload` rebuilds only the logical server's catalog (`functions.rs:726`); client `update_catalog_permissions` needs permission >= 2 (`command_blocks.rs:294`), 0 in survival launch (`chat.rs:2856`); `operatorItemsTab` toggle measured inert in 51668896627 and 51678531515; row-0 scroll itself works (`creative-catalog-0.png` read-open) |
| piglin anger | **blocked(no piglin-anger surface)** | re-checked at ee172b7: no piglin-anger hook in the SDK |
| `ctl screen` `.title` | **deviation** | no title setter for the block-owned menu; the drawn title is upstream's |
| creative search `#tag` for mod items | **blocked(no mod-item tag search)** | `mod_content.rs` gives mod items empty tags |

Skills: superpowers/using-superpowers,writing-plans,test-driven-development,systematic-debugging,verification-before-completion; BeautifulRust/rust-best-practices

Visual: screenshots read-open 14 frame(s), sha256 82a9cda29e62586334f20f4311efb8f5e4d78e51e52b978ec03ff0c1f167dba1, bc60032d6483a6b15279b3296c0d19227bed4e85ba7f35db667dcd1b5b8705e4, 166f5d3e5e230a1bb928b3a3c288ddc867490c961dd2c7a82cebc2048d8f6b86, d637441220110ebcdb89006b017e8cdd24fefa3600df05ee33ce084dd36bc7c6, 31bdea889b8105965a11ff3f4c81cef581f1d25e3a50114f014e599cba01cc41, c20d34a96369e37939d19ace802659f08de160a5cb454021ad09a708498b8191, b35030a63cedf14fc73c8195519517e345b2e5b838c48d3fb5e00afb116e1503, 24ac3cc2ab82542077de68b826ca7a079202e859714700d6714d312a7a416c11, e5cdba6a7d9bf7a1d09bdbd050c5624de51dba8ebb6dc8599f18723ebe89ab5c, 89bad8288108453780af7214f357b48de1395c4a767d5e5ec86003333b08f202, 78ebad04a418ca2506f8c9c59cc597c108a32962205517c2aabad93df73d6892, 93ffd28cb997c2878449c0629d3536725dd8fe949dc8b45787830e28fae44319, 8036298f859917901b9537374eacae9ca877cf0746356abcbbced3e3f124bc80, e78f7c3e1c52e7b80edb9155cd985f4d5020d9af8cc3d5bd174dc12edb3d05b2, verdict recorded, PNGs deleted

CI: backend=github (ROUTE_DECISION backend=github kind=full override=--backend (route said github)); single backend: no other backend tried

CF: not-applicable (slice brief forbids publishing and registry PRs/releases; the orchestrator owns publication and cf-slice.sh validate-release)

### Package (0.2.7)

| file | size | SHA-256 |
|---|---:|---|
| `storagedelight.hmod` | **899,493 B** | `78d97eb4fc5cc91c9cad4d8a219481801d6f339e3ce526a61c29a743a662f5a8` |

The 0.2.6 package (899,551 B, `0c8cdec5…`) is superseded.

## Next slice

At ee172b7 the on-screen marker row stays `blocked(no-client-catalog-rebuild)` and the three
earlier gaps (`no piglin-anger surface`, `no mod-item tag search`, menu-title setter) remain.
The next useful work is a re-check at the next pin for a client-side creative-catalog
invalidation hook or a permission setter (`set_allow_commands`-equivalent) usable from a
survival-launched game; the concrete assertion is unchanged: scroll the mod tab to row 0,
turn `catalog on` + reload, and read-open a frame whose first three display slots are
`minecraft:apple,storagedelight:oak_drawer,minecraft:stick` while the base tab still starts
with `storagedelight:oak_drawer`, with `SELFTEST=creativetab` inverting the parsed marker order.
