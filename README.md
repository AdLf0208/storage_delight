# Storage Delight — a Horizon port

**Storage Delight** is a Minecraft mod. Adds more aesthetic storage options to the game. This repository is a **port of it to [Horizon](https://github.com/horizon-rust/horizon)**, the Rust engine for Minecraft Java 26.3. It carries the complete source of the port plus the content files it ships, and installs as a single `.hmod` package.

Upstream: [axperty/storagedelight](https://github.com/axperty/storagedelight) — licence **MIT**.

| | |
|---|---|
| Upstream mod | Storage Delight ([source](https://github.com/axperty/storagedelight)) |
| Ported to | Horizon 0b14f8a, Minecraft Java 26.3, mod API `0.2` |
| Package | `storagedelight.hmod` (install it with the Horizon launcher) |
| Licence | **MIT** — the upstream mod's licence; see [Licence and credit](#licence-and-credit) |

## What this port implements

The port's behaviour is recorded in the repository's `notes.md` (the campaign's per-mod record); this slice ships what that file describes.

## Not yet ported

- **Menu title.** API 17 opens one of vanilla's `MOD_MENUS`; the three-row
- **Vertical placement.** The `minecraft:barrel` template's
- **Menu is the vanilla chest layout**, not upstream's per-block GUI texture
- **No piglin anger / `OPEN_BARREL` stat.** Upstream's `useWithoutItem` awards
- **Other wood families** (birch, spruce, jungle, acacia, dark oak, mangrove,
- **No in-game run of 0.2.0.** `horizon-launcher` is not installed on this machine, so nothing here
- **Menu title and background.** The screen keeps `own_labels = false` and `own_background = false`:
- **`OPEN_BARREL` stat, piglin anger, open/close sound.** The barrel template's `Class::Barrel`

## Installing

1. Install the [Horizon launcher](https://github.com/horizon-rust/horizon/releases) (0.2.70 or newer).
2. Add `storagedelight.hmod` to the instance's mods.
3. The package is pinned to a specific Horizon build; the launcher checks that pin.

## Licence and credit

Storage Delight was created by its upstream authors; the code, models and assets in the original mod
remain theirs and are used here under **MIT**. The Rust in this repository is a clean-room
rewrite for Horizon, not a translation of the original source.

- `LICENSE` — the upstream licence text.
- `LICENSE-NOTICE.md` — what this port carries and where it came from.
- The upstream project: https://github.com/axperty/storagedelight

## Technical details

```
horizon-mod.toml   package manifest (id, version, api, [native] pin)
Cargo.toml         the crate; depends on `horizon-mod-api` from the fetched SDK
src/               lib.rs (the one `impl Hooks`), runtime.rs (pure logic + tests), glue
assets/ data/      the content the package ships
tools/             content generators and the e2e scenario
```

- Build: `cargo horizon-mod build` (packages; it does not compile against the game).
- Test: `cargo test`, `cargo clippy --all-targets -- -D warnings`.
- In-game: `ports/tools/launcher-game.sh run storagedelight` in the campaign tree, or install the
  `.hmod` and play; the harness scenario is `tools/e2e.sh`.

This repository is generated from the campaign's port at `ports/storagedelight/`; the port's own
`notes.md` is the full record (decisions, traps, evidence).
