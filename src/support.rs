//! The Storage Delight glue: the block entity types, the 27-slot container, the
//! chest screen and the barrel's `open` state, for every block the mod registers
//! (twelve wood families, 169 blocks).
//!
//! Every rule lives in [`crate::runtime`] (the retired bundle's `runtime.rs`,
//! byte-identical); this file reads the game, calls it and writes the result
//! back. Its tests pin what it *declares*: one block entity type per slice
//! block, the 27-slot container with the vanilla three-row chest menu, the
//! chest panel's geometry, and the `open` write on the viewer-count edge only.
//!
//! # Where the retired container's hooks went
//!
//! The 2026-11-17 mod-API merge (#16941, launcher ≥ 0.2.70) retired `.hnmod`:
//! the plan, the injection points and the per-hook helper files are gone. A hook
//! is a typed method, and a moment that belongs to one block is a **Part**
//! attached to it.
//!
//! | `.hnmod` injection (hook, API) | here |
//! |---|---|
//! | `embedded-content` (`content_root` HEAD, the AE2 pattern) | gone: one flat `.hmod` carries `assets/` and `data/` itself |
//! | `block-entity` (`block_entity` 15) | the 169 block entity **types** declared in [`declare`], plus [`StoragePart::block_entity`] for the empty compound |
//! | `block-entity-container` (`block_entity_container` 16/17) | `Registrar::block_container` in [`declare`] with [`container`] |
//! | `screen` (`screen` 19) | [`StoragePart::screen`] returning [`screen`] |
//! | `screen_draw` (`screen_draw` 20) | [`StoragePart::screen_draw`] → [`draw_screen`] (the chest texture and the container title) |
//! | `container-viewers` (`mod_container_viewers` 124) | `Hooks::mod_container_viewers` → [`viewers`] (the `open` state and the open/close sound at the same edge) |
//! | `useWithoutItem` (`Stats.OPEN_BARREL`) | [`StoragePart::use_without_item`] → [`use_without_item`] |
use mod_api::{
    self, BlockEntityEvent, BlockEntityPart, BlockPart, BlockState, ClientHost, Command,
    CommandArgumentValue, CommandEvent, Compound, CreativeModeTabs, CreativeTabEdit, Direction,
    EditCreativeModeTabContentsEvent, Flow, Host, Identifier, InteractionResult, ItemStack,
    LevelHost, LevelSide, ModContainer, ModContainerViewersEvent, RegisterClientCommandsEvent,
    RegisterCommandsEvent, Registrar, RegistrationContext, RunModCommandEvent, Screen,
    ScreenDrawEvent, ScreenEvent, ServerHost, SoundSource, StatType, StateForPlacementEvent, Text,
    UseWithoutItemEvent,
};
use std::sync::atomic::{AtomicU8, AtomicU32, Ordering};

use mod_api::PlacementSource;

use crate::runtime::{
    BLOCKS, CONTAINER, CREATIVE_TAB_ID, EDIT_AFTER, EDIT_BEFORE, EditMode, GUI_TEXTURE,
    INVENTORY_LABEL, INVENTORY_LABEL_KEY, INVENTORY_TEXTURE_V, INVENTORY_X, INVENTORY_Y,
    LABEL_COLOR, MOD_ID, SCREEN_HEIGHT, SCREEN_WIDTH, SOUND_VOLUME, TITLE_AT, edit_applied,
    edit_tab, inventory_label_y, is_open, is_our_block, join_first, mod_item_count, open_stat,
    page_ids, placement_facing, screen_slots, screen_top_height, sound, sound_pitch,
    sound_position, title, title_key,
};

/// The block entity type path this mod declares for `block` (`"oak_drawer"`):
/// the block's own path, as the retired port named the type after its block, and
/// as a bare `.blocks` name is read in this mod's namespace. `None` for a block
/// outside the port.
pub(crate) fn type_path(block: &str) -> Option<&str> {
    is_our_block(block).then(|| &block[MOD_ID.len() + 1..])
}

/// The 27-slot container: every face reaches every slot and both inserts and
/// extracts, as a barrel's `WorldlyContainer` does, shown in the vanilla
/// three-row chest menu.
pub(crate) fn container() -> ModContainer {
    let all: Vec<usize> = (0..CONTAINER.slots).collect();
    ModContainer {
        slots: CONTAINER.slots,
        faces: std::array::from_fn(|_| all.clone()),
        inputs: all.clone(),
        outputs: all,
        menu: Some(CONTAINER.menu.to_owned()),
    }
}

/// The screen: upstream's own - the three-row chest texture, its title from the
/// block entity's `container.storagedelight.*` name, and the inventory label.
/// The slots are at vanilla chest positions, so the texture's frames line up.
pub(crate) fn screen() -> Screen {
    Screen {
        width: SCREEN_WIDTH,
        height: SCREEN_HEIGHT,
        slots: screen_slots(),
        inventory_y: INVENTORY_Y,
        inventory_x: INVENTORY_X,
        own_labels: true,
        own_background: true,
        ..Screen::default()
    }
}

/// Draw upstream's chest screen: the two `generic_54` blits its vanilla
/// `ContainerScreen` makes, then the container title and the inventory label
/// it would have drawn. `own_background`/`own_labels` turned Horizon's own panel
/// and labels off, so this is the whole background of the screen.
pub(crate) fn draw_screen(host: &dyn ClientHost, event: &mut ScreenDrawEvent<'_>) {
    let [ox, oy] = event.origin;
    let block = event.block;
    let draw = &mut *event.draw;
    let top = screen_top_height();
    // `ContainerScreen.extractBackground`: the container's rows and title
    // strip, then the inventory's part of the same texture from v = 126.
    let _ = draw.sprite(
        GUI_TEXTURE,
        [0.0, 0.0, SCREEN_WIDTH, top],
        [ox, oy, SCREEN_WIDTH, top],
        None,
    );
    let _ = draw.sprite(
        GUI_TEXTURE,
        [0.0, INVENTORY_TEXTURE_V, SCREEN_WIDTH, 96.0],
        [ox, oy + top, SCREEN_WIDTH, 96.0],
        None,
    );
    let title = title_key(block)
        .and_then(|key| host.translate(key))
        .or_else(|| title(block).map(str::to_owned))
        .unwrap_or_default();
    draw.text(
        &title,
        [ox + TITLE_AT[0], oy + TITLE_AT[1]],
        LABEL_COLOR,
        false,
    );
    let inventory = host
        .translate(INVENTORY_LABEL_KEY)
        .unwrap_or_else(|| INVENTORY_LABEL.to_owned());
    draw.text(
        &inventory,
        [ox + TITLE_AT[0], oy + inventory_label_y()],
        LABEL_COLOR,
        false,
    );
}

/// The `open` block property's value for a viewer count: vanilla's `OPEN`.
pub(crate) fn open_state(open: bool) -> &'static str {
    if open { "true" } else { "false" }
}

/// Whether the viewer count changed the open state, and so needs a write: only
/// the 0 <-> more-than-0 edge changes `open`, as vanilla's
/// `ContainerOpenersCounter` writes it.
pub(crate) fn should_write(previous: u32, viewers: u32) -> bool {
    is_open(previous) != is_open(viewers)
}

/// Declare what the game answers for every block: a block entity type each, its
/// 27-slot container, and [`StoragePart`] for the type's compound and screen.
pub(crate) fn declare(registrar: &mut dyn Registrar, context: &RegistrationContext) {
    for block in BLOCKS {
        let Some(path) = type_path(block) else {
            context.refuse(&format!("{block} is not a Storage Delight furniture id"));
            continue;
        };
        let kind = registrar.block_entity_type(path).blocks(&[path]).build();
        if let Err(error) = registrar.block_entity_part(&kind, StoragePart) {
            context.refuse(&error.to_string());
        }
        let key = registrar.block_key(block);
        registrar.block_container(&key, container());
    }
}

/// A drawer/cabinet's viewer count changed: show the block open while somebody
/// has its menu open, as vanilla's `ContainerOpenersCounter` does
/// (`BarrelBlockEntity.startOpen`/`stopOpen`), and play the open/close sound of
/// the same edge. The hook counts the host player too, so a singleplayer drawer
/// opens.
pub(crate) fn viewers(host: &mut dyn ServerHost, event: &ModContainerViewersEvent<'_>) {
    if !should_write(event.previous, event.viewers) {
        return;
    }
    let Some(level) = host.level(event.dimension) else {
        return;
    };
    let Some(block) = level.block(host, event.pos) else {
        return;
    };
    let block = block.id(host);
    // Only this mod's furniture carries the state: a vanilla barrel at the same
    // coordinates in another level must not be opened from here.
    if !is_our_block(&block) {
        return;
    }
    let open = is_open(event.viewers);
    let _ = host.set_block_property(event.pos, "open", open_state(open));
    // `ContainerOpenersCounter.onOpen`/`onClose`: the block entity's own sound,
    // at the block centre, volume 0.5 and upstream's 0.9..1.0 pitch. The pitch
    // is fixed at the middle of that range: the host's random is a
    // `horizon_core` type whose draw method the mod API does not re-export.
    if let Some(sound) = sound(&block, open) {
        level.play_sound(
            host,
            sound,
            sound_position(event.pos),
            SoundSource::Blocks,
            SOUND_VOLUME,
            sound_pitch(0.5),
        );
    }
}

/// `Stats.OPEN_BARREL`: the empty-hand open of our furniture awards it, as
/// upstream's `useWithoutItem` does. The pin runs this Part method at exactly
/// that point (server, main hand, after the item phase), so the only rule left
/// is the block's.
pub(crate) fn use_without_item(host: &mut dyn ServerHost, event: &UseWithoutItemEvent<'_>) {
    let block = event.state.block().id(host);
    let Some(stat) = open_stat(&block) else {
        return;
    };
    let Some(player) = host.player(event.click.player) else {
        return;
    };
    let _ = player.award_stat(host, StatType::Custom, stat, 1);
}

/// A vanilla direction as the `facing` property's name.
fn direction_name(direction: Direction) -> &'static str {
    match direction {
        Direction::Down => "down",
        Direction::Up => "up",
        Direction::North => "north",
        Direction::South => "south",
        Direction::West => "west",
        Direction::East => "east",
    }
}

/// `Block.getStateForPlacement` for our furniture: it only ever faces
/// horizontally, as upstream's `HORIZONTAL_FACING` does, where the barrel
/// template faces the clicked face (up when the block is clicked on the up
/// face). A horizontal click keeps its face; a vertical one takes the
/// placer's horizontal facing. `None` for a block that is not ours, and for a
/// state without the property (then vanilla's own placement runs).
pub(crate) fn state_for_placement(
    level: &dyn LevelHost,
    event: &StateForPlacementEvent<'_>,
) -> Option<Option<BlockState>> {
    let block = level.state_block(event.state)?;
    if !is_our_block(block) {
        return None;
    }
    // Only a player placement has a view angle to face; a directional placer
    // keeps vanilla's own rule.
    let yaw = match &event.context.source {
        PlacementSource::Player { yaw, .. } => *yaw,
        _ => return None,
    };
    let clicked = direction_name(event.context.face);
    let facing = placement_facing(clicked, yaw);
    level
        .state_with_property(event.state, "facing", facing)
        .map(Some)
}

/// The edit mode the diagnostic command chose, shared between the command and
/// the edit hook (the game may run the hook on another thread).
static EDIT_MODE: AtomicU8 = AtomicU8::new(0);

/// How many times the edit hook was entered for the mod tab, and how many of
/// those supplied both edits; the command reply prints them, so a build that
/// ran the hook is told apart from one that never did.
static EDIT_CALLS: AtomicU32 = AtomicU32::new(0);
static EDIT_RUNS: AtomicU32 = AtomicU32::new(0);

/// The edit mode the command set.
fn edit_mode() -> EditMode {
    match EDIT_MODE.load(Ordering::Relaxed) {
        1 => EditMode::On,
        _ => EditMode::Off,
    }
}

/// Set the edit mode the hook reads.
fn set_edit_mode(mode: EditMode) {
    let value = match mode {
        EditMode::On => 1,
        EditMode::Off => 0,
    };
    EDIT_MODE.store(value, Ordering::Relaxed);
}

/// Resolve `id` to a nonempty stack, or `None` for an id this world lacks.
fn stack(host: &dyn Host, id: &str) -> Option<ItemStack> {
    let id = Identifier::parse(id).ok()?;
    Some(ItemStack::of(host.item_key(&id)?))
}

/// A stack's item id (`minecraft:stone`).
fn item_id(host: &dyn Host, stack: &ItemStack) -> String {
    stack.item().id(host)
}

/// A tab's display item ids, in order, or `None` when the catalog has no such tab.
fn tab_items(host: &dyn Host, tabs: &CreativeModeTabs, id: &str) -> Option<Vec<String>> {
    let id = Identifier::parse(id).ok()?;
    let tab = tabs.tab(&id)?;
    Some(
        tab.display_items
            .iter()
            .map(|stack| item_id(host, stack))
            .collect(),
    )
}

/// The ids of the tabs that show `id`, in tab order.
fn tabs_showing(host: &dyn Host, tabs: &CreativeModeTabs, id: &str) -> Vec<String> {
    let Some(stack) = stack(host, id) else {
        return Vec::new();
    };
    tabs.tabs_showing(&stack)
        .map(|tab| tab.id.to_string())
        .collect()
}

/// Add one client chat line: the client command's reply, which the e2e reads
/// back from the `ctl command` result.
fn reply(host: &mut dyn ClientHost, line: String) {
    let _ = host.chat_line(Text::literal(line));
}

/// Send one server command feedback line, which `ctl command` returns.
fn feedback(host: &mut dyn ServerHost, line: String) {
    let _ = host.commands().feedback(Text::literal(line));
}

/// The client command's readback: the client's own creative catalog and search
/// index, three `SD|` lines. The search index only exists on the client.
fn read_client_catalog(host: &mut dyn ClientHost) {
    match host.creative_tabs() {
        Ok(tabs) => {
            let ids: Vec<String> = tabs.tabs.iter().map(|tab| tab.id.to_string()).collect();
            reply(host, format!("SD|tabs|{}|{}", ids.len(), ids.join(",")));
            match tab_items(host, &tabs, CREATIVE_TAB_ID) {
                Some(items) => reply(
                    host,
                    format!("SD|tab|{}|{}", items.len(), join_first(&items, 5)),
                ),
                None => reply(host, format!("SD|tab|missing|{CREATIVE_TAB_ID}")),
            }
        }
        Err(error) => {
            reply(host, format!("SD|tabs|error|{error:?}"));
            reply(host, "SD|tab|error".to_owned());
        }
    }
    let search = host.creative_search_items();
    let search: Vec<String> = search.iter().map(|stack| item_id(host, stack)).collect();
    let first_mod = search.iter().find(|id| is_our_block(id));
    reply(
        host,
        format!(
            "SD|search|{}|{}|{}",
            search.len(),
            mod_item_count(&search),
            first_mod.map_or("-", String::as_str)
        ),
    );
}

/// The server command's readback: this game's base and built creative catalogs,
/// five `SD|` lines. The edit hook runs during the server's catalog build, so
/// its effect is read here, not on the client.
fn read_server_catalog(host: &mut dyn ServerHost) {
    let base = host.creative_tabs();
    let built = host.built_creative_tabs();
    match &base {
        Ok(tabs) => {
            let ids: Vec<String> = tabs.tabs.iter().map(|tab| tab.id.to_string()).collect();
            feedback(host, format!("SD|tabs|{}|{}", ids.len(), ids.join(",")));
        }
        Err(error) => feedback(host, format!("SD|tabs|error|{error:?}")),
    }
    let tab = base
        .as_ref()
        .ok()
        .and_then(|tabs| tab_items(host, tabs, CREATIVE_TAB_ID));
    match &tab {
        Some(items) => feedback(
            host,
            format!(
                "SD|tab|{}|{}|{}",
                items.len(),
                join_first(items, 5),
                page_ids(items, 0).join(",")
            ),
        ),
        None => feedback(host, format!("SD|tab|missing|{CREATIVE_TAB_ID}|-")),
    }
    let showing = base
        .as_ref()
        .map(|tabs| tabs_showing(host, tabs, BLOCKS[0]).join(","))
        .unwrap_or_else(|_| "error".to_owned());
    let built_tab = built
        .as_ref()
        .ok()
        .and_then(|tabs| tab_items(host, tabs, CREATIVE_TAB_ID));
    match &built_tab {
        Some(items) => feedback(
            host,
            format!(
                "SD|built|{}|{}|{showing}",
                items.len(),
                join_first(items, 5)
            ),
        ),
        None => feedback(
            host,
            format!("SD|built|missing|{CREATIVE_TAB_ID}|{showing}"),
        ),
    }
    let built_first: Vec<String> = built_tab.unwrap_or_default().into_iter().take(3).collect();
    let mode = edit_mode();
    let applied = edit_applied(mode, &built_first);
    feedback(
        host,
        format!(
            "SD|edit|{}|{}|{}|{}|{}",
            mode.name(),
            if applied { "yes" } else { "no" },
            join_first(&built_first, 3),
            EDIT_CALLS.load(Ordering::Relaxed),
            EDIT_RUNS.load(Ordering::Relaxed)
        ),
    );
}

/// Register the client readback command.
pub(crate) fn register_client_commands(
    _host: &mut dyn ClientHost,
    event: &mut RegisterClientCommandsEvent<'_>,
) {
    event.commands.push(Command::new("storagedelight client"));
}

/// Run `/storagedelight client` from the client `command` hook: the catalog and
/// search index this client shows, read back in chat lines.
pub(crate) fn command(host: &mut dyn ClientHost, event: &mut CommandEvent<'_>) -> Flow {
    let words: Vec<&str> = event.command.split_whitespace().collect();
    if words.as_slice() != ["storagedelight", "client"] {
        return Flow::Continue;
    }
    read_client_catalog(host);
    Flow::Cancel
}

/// Register the server catalog command and its edit-mode word.
pub(crate) fn register_commands(_host: &mut dyn ServerHost, event: &mut RegisterCommandsEvent<'_>) {
    event
        .commands
        .push(Command::new("storagedelight catalog [edit:word]"));
}

/// Run `/storagedelight catalog [edit on|off]` from `run_mod_command`: the
/// `edit` word sets the mode the edit hook reads, then the catalog is read
/// back. A reload after the edit is what rebuilds the catalog.
pub(crate) fn run_command(host: &mut dyn ServerHost, event: &mut RunModCommandEvent<'_>) -> Flow {
    let literals = &event.command.literals;
    if literals.first().map(String::as_str) != Some("storagedelight")
        || literals.get(1).map(String::as_str) != Some("catalog")
    {
        return Flow::Continue;
    }
    if let Some(CommandArgumentValue::String(word)) = event.command.argument("edit") {
        match EditMode::parse(word) {
            Some(mode) => set_edit_mode(mode),
            None => feedback(host, format!("SD|edit|unknown|{word}")),
        }
    }
    read_server_catalog(host);
    Flow::Cancel
}

/// The creative-tab edit lane: when the command turned it on, insert the two
/// marker stacks around the mod tab's first item, so a readback of the built
/// catalog differs from the base one in a known order.
pub(crate) fn edit_contents(host: &dyn Host, event: &mut EditCreativeModeTabContentsEvent<'_>) {
    if !edit_tab(edit_mode(), &event.tab.to_string()) {
        return;
    }
    EDIT_CALLS.fetch_add(1, Ordering::Relaxed);
    let Some(anchor) = stack(host, BLOCKS[0]) else {
        return;
    };
    if let Some(before) = stack(host, EDIT_BEFORE) {
        event.edits.push(CreativeTabEdit::InsertBefore {
            anchor: anchor.clone(),
            stack: before,
        });
    }
    if let Some(after) = stack(host, EDIT_AFTER) {
        event.edits.push(CreativeTabEdit::InsertAfter {
            anchor,
            stack: after,
        });
    }
    EDIT_RUNS.fetch_add(1, Ordering::Relaxed);
}

/// The storage furniture's behaviour: a block entity each, with its container
/// and screen. It never ticks (upstream's container block entity does not), so
/// [`BlockEntityPart::block_entity_ticks`] is left at the SDK's default.
pub(crate) struct StoragePart;

#[mod_api::horizon_part]
impl BlockPart for StoragePart {
    /// `BlockBehaviour.useWithoutItem` on the server, main hand, after the item
    /// phase: award `Stats.OPEN_BARREL`, then `None` lets the barrel template
    /// open the menu.
    fn use_without_item(
        &self,
        host: &mut dyn ServerHost,
        event: &mut UseWithoutItemEvent<'_>,
    ) -> Option<InteractionResult> {
        use_without_item(host, event);
        None
    }

    /// `Block.getStateForPlacement`: a vertical click still places our
    /// furniture on a horizontal facing, as upstream's `HORIZONTAL_FACING`.
    fn state_for_placement(
        &self,
        level: &dyn LevelHost,
        event: &mut StateForPlacementEvent<'_>,
    ) -> Option<Option<BlockState>> {
        state_for_placement(level, event)
    }
}

#[mod_api::horizon_part]
impl BlockEntityPart for StoragePart {
    /// `EntityBlock.newBlockEntity`: an empty saved compound; the container
    /// declaration reads the item slots, not this.
    fn block_entity(
        &self,
        _level: LevelSide,
        _event: &mut BlockEntityEvent<'_>,
    ) -> Option<Compound> {
        Some(Compound::new())
    }

    /// `EntityBlock.getMenuProvider` at the screen layer: upstream's chest
    /// screen (its own background and labels).
    fn screen(&self, _host: &dyn Host, _event: &mut ScreenEvent<'_>) -> Option<Screen> {
        Some(screen())
    }

    /// `ContainerScreen.renderBg` + its label drawing, for our blocks: the
    /// chest texture and the block entity's own container title.
    fn screen_draw(&self, host: &dyn ClientHost, event: &mut ScreenDrawEvent<'_>) {
        draw_screen(host, event);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_type_path_is_the_blocks_own_path() {
        for block in BLOCKS {
            let path = type_path(block).unwrap_or_else(|| panic!("{block} has no type path"));
            assert!(!path.contains(':'), "{path} still carries a namespace");
            assert_eq!(format!("{MOD_ID}:{path}"), *block);
        }
        assert_eq!(type_path("minecraft:barrel"), None);
        assert_eq!(type_path("storagedelight:oak_pantry_cabinet"), None);
    }

    #[test]
    fn every_block_declares_its_own_type_path() {
        let paths: Vec<&str> = BLOCKS.iter().filter_map(|block| type_path(block)).collect();
        assert_eq!(paths.len(), BLOCKS.len(), "a block has no type path");
        let mut unique = paths.clone();
        unique.sort_unstable();
        unique.dedup();
        assert_eq!(unique.len(), paths.len(), "two blocks share a type path");
    }

    #[test]
    fn the_container_is_27_slots_reached_from_every_face() {
        let container = container();
        let all: Vec<usize> = (0..27).collect();
        assert_eq!(container.slots, 27);
        for face in &container.faces {
            assert_eq!(*face, all, "a face must reach all 27 slots");
        }
        assert_eq!(container.inputs, all);
        assert_eq!(container.outputs, all);
        assert_eq!(container.menu.as_deref(), Some("minecraft:generic_9x3"));
    }

    #[test]
    fn the_screen_is_upstreams_own_chest_screen() {
        let screen = screen();
        assert_eq!((screen.width, screen.height), (176.0, 168.0));
        assert_eq!((screen.inventory_x, screen.inventory_y), (8.0, 84.0));
        assert_eq!(screen.slots.len(), 27);
        let first = screen.slots.first().copied().flatten();
        assert_eq!(first, Some([8.0, 18.0]));
        let last = screen.slots.last().copied().flatten();
        assert_eq!(last, Some([152.0, 54.0]));
        assert!(
            screen.slots.iter().all(Option::is_some),
            "every chest slot is shown; the chest texture draws the frame"
        );
        assert!(
            screen.own_labels,
            "the mod draws the container title and the inventory label"
        );
        assert!(
            screen.own_background,
            "the mod draws upstream's chest texture"
        );
        assert!(screen.recipe_book.is_none());
    }

    #[test]
    fn the_open_property_takes_vanillas_values() {
        assert_eq!(open_state(true), "true");
        assert_eq!(open_state(false), "false");
    }

    #[test]
    fn only_the_zero_to_non_zero_edge_writes_the_open_state() {
        assert!(should_write(0, 1));
        assert!(should_write(1, 0));
        assert!(should_write(0, 3));
        assert!(!should_write(0, 0));
        assert!(!should_write(1, 2), "still open: no write");
        assert!(!should_write(3, 1), "still open: no write");
    }
}
