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
| redstone comparator output | **not ported** | `analog_output`/`has_analog_output` exist at this pin; the container's fill would be read from the block entity |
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
