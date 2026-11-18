# Storage Delight — validation

## The SDK package 0.2.0 (2026-11-18, current)

Migrated from the retired `.hnmod` (Horizon's mod-API merge #16941, launcher ≥ 0.2.70) to one flat
`.hmod` at SDK nightly `0b14f8acfd97fa2c750e42795249dcc981178ca4`, mixins
`e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, game 26.3. First publication. Every compile ran through
`ports/tools/build-slot.sh run` with `BUILD_LOCAL=1`, `CARGO_INCREMENTAL=0`, no `--target-dir`; the
logs are in `../_shared/evidence/storagedelight/sdk-*.log`.

| Check | Command | Result |
|---|---|---|
| runtime before glue | `cargo test --offline` (`pub mod runtime;` only) | 6 passed, 0 failed |
| glue red first | same, with the five glue tests on `todo!()` | 6 passed, **5 failed** (`not yet implemented`) |
| tests | `cargo test --offline` | **11 passed, 0 failed** (6 `runtime::`, 5 `support::`) |
| lints | `cargo clippy --all-targets --offline -- -D warnings` | exit 0, **0 warnings** |
| format | `cargo fmt --check` (**not** `--all`) | clean |
| package | `rm -f Cargo.lock && cargo horizon-mod build` | exit 0, `target/horizon-mod/storagedelight.hmod` |
| package (2nd) | the same again | **byte-identical**: 85,606 B, sha256 `991ffada5cf8b646226b4cf9db74a336a72ae4b1967d692c1867db398737869d` |
| registry check | `cargo horizon-mod check storagedelight.hmod` | exit 0: `storagedelight 0.2.0 (native-mod, format native-1/0b14f8a…/e59da90…, for 26.3)` |
| fits | `cargo horizon-mod fits storagedelight.hmod --build nightly` | exit 0: `Storage Delight:` / `0b14f8a  made for` |
| entries | `unzip -l storagedelight.hmod` | 175 entries; manifest, `Cargo.toml`, `LICENSE`, `LICENSE-NOTICE.md`, `README.md`, `uses.json`, `src/` (3), `assets/` (107), `data/` (59); **no `Cargo.lock`** |
| runtime untouched | `unzip -p storagedelight.hmod src/runtime.rs \| sha256sum` | `ba9d98d5…c44c` = `src/runtime.rs` = the retired file |
| content carry | 166 `assets/`+`data/` files, size + sha256 against the 0.1.0 content package | **166 identical, 0 changed, 0 missing** |
| uses | `unzip -p storagedelight.hmod uses.json` | 122 entries: 11 hook, 14 method, 21 handle, 3 part, 15 trait, 55 type, 2 macro, 1 capability (`registries`) |
| in game | `tools/e2e.sh` | **not run**: `horizon-launcher` is not installed, so no `0b14f8a` client exists (see the gap below) |

The in-game script is updated for a launcher-built game (`GAME=`, optional `CONTROL_GAME=` for a
game built **without** the package, `NEGATIVE=1` and `SELFTEST=1` for the fail-capable proofs). The
0.1.0 runs below are **historical** and prove the retired `.hnmod` only.

## The retired `.hnmod` 0.1.0 (HISTORICAL)

### Campaign pin `1d63e0a5` and the one-file bundle (2026-11-10)

Migrated from `83ad384f` / mixins `e8cd0aa` to Horizon
`1d63e0a5a37a7a708eb0b32b49bf0dfeb28ed8a9` (mixins
`5a64af938ec86b00d53d16a408aabc0038fb3e57`). `tools/package.sh` builds
`content/storagedelight.hmod`, copies it to
`mixins/storagedelight/data/storagedelight-content.hmod`, then packages the
bundle, so one `.hnmod` installs both halves.

| Check | Result |
|---|---|
| `cargo fmt -- --check` | pass |
| `cargo clippy --all-targets --locked --offline -- -D warnings` | pass, 0 warnings |
| `cargo test --locked --offline` | 6 passed, 0 failed |
| `tools/horizon.py stage/check/test/build` at the pin | `cargo_exit: 0`, 0 warnings, 6 embedded tests (`game::storagedelight::tests`), fast build |
| `EMBEDDED=1 tools/e2e.sh` (barrel control + drawer, no `--dev-mod`) | **PASS**, `EXIT:0` |
| `NEGATIVE=1 tools/e2e.sh` | **FAIL** (barrel placed, drawer expected), `EXIT:1` |
| `content/storagedelight.hmod` | 71,196 B, SHA-256 `81305c26…d8cfff`, 167 entries |
| `storagedelight.hnmod` | 43,262 B, SHA-256 `2bee0721…42f613b`, 10 entries incl. the embedded content |

The superseded `storagedelight-26.7.1.hnmod` (6,702 B, no embedded content, from
the `83ad384f` pin) was removed; `storagedelight.hnmod` is the delivered file.
`upstream_ready.py storagedelight` reports the only remaining blocker as the
registry policy for add-ons: its required parent `farmersdelight` is
`ported-partial` but not yet published to `horizon-rust/horizon-mods`;
`--ignore-parents` is **READY**.

## Gap

**No 0.2.0 in-game run.** `horizon-launcher` is not installed, so the package cannot be compiled
into a game and there is no `0b14f8a` client to launch. The first task for this port on a machine
with the launcher is `tools/e2e.sh` (scenario), `CONTROL_GAME=<no-package game>` (the content
control), then `NEGATIVE=1` and `SELFTEST=1` (the two fail-capable proofs). No in-game claim is made
in these notes.
