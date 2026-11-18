# Storage Delight — re-pin audit (Horizon `83ad384f`)

**Read-only audit.** No port code, build, stage or e2e was run for this file.
Every claim below is a static reading of the new pin; a realizable verdict still
needs the normal `stage → check → test → build → e2e` ladder to become evidence.

- Pin: `83ad384f48d0742746d518737511882680aab5b7` (427 hooks, 159 helpers),
  `ports/_shared/pins/horizon-83ad384f`.
- Mixins: `e8cd0aa38cffef49cb2e088ef716baa107148c02`,
  `ports/_shared/pins/horizon-mixins-e8cd0aa` (planner schema still **6**, so the
  existing `horizon-mixin.toml` schema does not need a bump).
- Port baseline: `c9d474dd…` / mixins `d9c83d70…` (`compatibility.json`, `notes.md`).
- Paths below are relative to the pin root unless they start with `ports/`.
- Staging note: both pin directories are real git checkouts of the exact
  commits (`git cat-file -e <sha>^{commit}` succeeds), so
  `--horizon <campaign>/ports/_shared/pins/horizon-83ad384f` and
  `HORIZON_MIXINS=<campaign>/ports/_shared/pins/horizon-mixins-e8cd0aa`
  satisfy `tools/horizon.py`'s checkout checks. `compatibility.json` must name
  both revisions before `stage`.

## Deferred features and what the new pin offers

| # | Deferred feature (`notes.md` "Deviations / gaps") | Needs | Available at `83ad384f` | Class | Verdict |
|---|---|---|---|---|---|
| 1 | `open` never becomes `true` (no `ContainerOpenersCounter`) | a viewer-count event + a block-state write | `native_mod_container_viewers` — `crates/horizon-client/src/game/native_hooks.rs:7025` (**API 124**, `listen`) + `native_set_block_property(pos, key, value)` — `native_hooks.rs:8634` (**API 18**, helper, `UPDATE_ALL`) | **usable** (listen + write) | **realizable now** |
| 2 | Menu title is vanilla's three-row chest title, not `container.storagedelight.*` | draw the title, or name the menu | `NativeScreen.own_labels` — `crates/horizon-client/src/mod_api.rs:291`; `native_screen_draw` — `native_hooks.rs:3331` (**API 19**); `native_text` — `native_hooks.rs:9101`; `native_screen_title` — `native_hooks.rs:9013` (**API 20**) | **usable** (helper) | **realizable now** |
| 3 | Vertical placement: the barrel template can face up/down | replace the placement state | `native_state_for_placement` — `native_hooks.rs:1727` (**API 76**, `replace`, `answer: Option<Option<BlockStateId>>`); `native_state_with_property` — `native_hooks.rs:8372`; `native_state_block` — `native_hooks.rs:8385` (**API 164**) | **usable** (replace) | **realizable now** |
| 4 | Menu is the plain chest panel; no upstream per-block GUI texture | own background + sprite draw | `NativeScreen.own_background` — `mod_api.rs:294`; `native_screen_draw` — `native_hooks.rs:3331`; `native_sprite` — `native_hooks.rs:8862` (accepts a content mod's `mymod:gui/...` texture); `native_sprite_size` — `native_hooks.rs:9096`; `native_fill` — `native_hooks.rs:8823` | **usable** (helper) | **realizable now** |
| 5 | No piglin anger / no `OPEN_BARREL` stat | anger the piglins + award a stat | no piglin/anger helper in the 159-helper catalog; `native_player_stat_award` — `native_hooks.rs:4597` (**API 321**) only *cancels* an award, it cannot make one | **absent** (stat veto only; anger none) | **still blocked** |
| 6 | The other 11 wood families | assets/data + the same id list | nothing hook-side is missing (`block_entity` 15, `block_entity_container` 17, `screen` 19 are unchanged) | **usable** (content-only) | **realizable now** (not pin-gated) |

Counts: deferred **6** · newly realizable **5** · still blocked **1**.

## Why each one is realizable

### 1. `open` state — `mod_container_viewers`

The hook is the vanilla `ContainerOpenersCounter` the note asked for, and it is
exactly the shape this port needs:

```rust
// native_hooks.rs:7025
pub(super) fn native_mod_container_viewers(
    &mut self,
    dimension: &str,
    pos: [i32; 3],
    viewers: u32,
    previous: u32,
)
```

Its doc says the count is taken "every tick from the players' open menus … a
player who leaves without closing … is heard too", and
`tick_mod_container_viewers` (`native_hooks.rs:9684`) counts the host's own
player (`self.container`) as well as LAN guests, so the singleplayer drawer
opens too. `native_set_block_property(pos, "open", …)` writes the
`open` property and syncs it to players. The content already declares
`facing=…,open=false|true` for all 14 blocks
(`ports/storagedelight/content/assets/storagedelight/blockstates/oak_drawer.json`).

**Next step (concrete).** Bump `compatibility.json` (`horizon_revision`
`83ad384f…`, `horizon_mixins_revision` `e8cd0aa…`), add a
`[[injection]] id = "container-viewers" hook = "mod_container_viewers"` with
bindings `dimension: &str`, `pos: [i32; 3]`, `viewers: u32`, `previous: u32`,
and in `support.rs`:

```rust
if is_our_block(/* block at pos via native_block */) {
    let _ = game.native_set_block_property(pos, "open", if viewers > 0 { "true" } else { "false" });
}
```

Unit-test the `viewers → state` decision in `runtime.rs`; prove it in the e2e by
opening the drawer, reading `open=true` with `ctl block`, closing, reading
`open=false`. The check is fail-capable by disabling the injection (the state
then stays `false`); a vanilla barrel is not a useful control here because
`is_our_block` leaves it alone and the engine's own barrel path already toggles
its `open`.

### 2. Menu title

`NativeScreen.own_labels` makes Horizon leave the title and the "Inventory"
label out; the mod then draws them in `native_screen_draw`. `native_text` takes
a `HudBatch`, a `&str`, a position and a colour. The per-block strings are
already shipped (`container.storagedelight.drawer` / `…cabinet`), so the title
can come from a constant in `runtime.rs` per block id — no lang lookup needed at
draw time.

**Next step.** Set `own_labels: true` in `on_screen`; add a `screen_draw`
injection (`block: &str`, `data: &[i32]`, `batch: &mut HudBatch`,
`origin: [f32; 2]`) that draws `container.storagedelight.*` at the vanilla title
position. This is also the injection that 3/4 reuse.

### 3. Vertical placement

The barrel template's `getStateForPlacement` can return `facing=up|down`;
upstream never does. `native_state_for_placement` is asked for every player
`BlockItem.place` with the `PlacementContext` (clicked face, placer rotation),
and answering `Some(Some(state))` with a horizontal `facing` fixes it.

**Next step.** Subscribe `state_for_placement`, answer only for our blocks
(`native_state_block(state)`), derive a horizontal `facing` from the context's
rotation and write it with `native_state_with_property`; return `None` for
everything else. Add a test that a click on a floor block produces a horizontal
state.

### 4. Custom GUI background

`own_background` is new in `NativeScreen` (`mod_api.rs:294`: "The mod draws its
own background … Horizon leaves out the plain panel and the slot frames").
`native_sprite` reads a content mod's GUI texture by id (`mymod:gui/...`), so the
upstream drawer/cabinet texture can be shipped in `content/assets/…/textures/gui/`
and drawn in `screen_draw`.

**Next step.** Carry the 14 upstream GUI textures in the content, set
`own_background: true`, draw the texture (and slot frames) in the `screen_draw`
injection added for 2. Keep `slots`/`inventory_x`/`inventory_y` as they are so
clicks still line up.

### 5. Piglin anger / `OPEN_BARREL` stat — blocked

The stat is awarded by the engine only for vanilla block ids
(`crates/horizon-client/src/game.rs:5889-5903`: the `match &*name` lists
`minecraft:barrel` but mod blocks fall through to `""`), and the mod block opens
through `open_mod_menu` (`game.rs:5909`, `native_hooks.rs:9661`). `native_player_stat_award` is told
when *some* stat is about to be awarded and can only set `cancel`; there is no
`award_stat` helper. `anger_piglins`/`guarded_by_piglins` are private Game
methods with no helper or hook.

**Next step.** None at this pin. Record it as a pin limitation (do not fake it:
`/stat set` cannot increment, and `native_run_command` is refused inside
`right_click_block`). Re-check when a `Game::award_stat`/`anger_piglins` helper
appears.

## Highest-value next step

**#1, the `open` state.** It is the only remaining *block-state* deviation of
slice 1, it is ~30 lines (one injection + one support branch + one runtime test)
and it is visible in every screenshot. Do #1 first, then #2+#4 together (one
`screen_draw` injection serves both), and leave #3 and the 11 wood families to a
content/placement slice. #5 stays recorded as a pin limitation.
