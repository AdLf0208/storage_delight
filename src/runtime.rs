// Storage Delight for Horizon — the storage-furniture model (pure).
//
// Ported from Storage Delight 26.07.01-1.21.11 (axperty/storagedelight, MIT)
// for Minecraft 26.3. Upstream source was read for behaviour only; this is a
// clean-room Rust rewrite. Slice 1 is the oak family: fourteen barrel-like
// 27-slot containers (drawers, drawers with doors/books, small drawers,
// bookshelves with doors, glass cabinets, cabinets with glass/single doors and
// six countertop cabinets). The ids, container shape and menu layout live here
// so the native glue and the content generator share one source of truth.
//
// Upstream `BlockRegistry` gives every one of these blocks
// `BlockBehaviour.Properties.ofFullCopy(Blocks.BARREL)` and a
// `RandomizableContainerBlockEntity` with 27 slots and `ChestMenu.threeRows`.
// `oak_pantry_cabinet` has assets upstream but is not registered; it is not
// part of this slice.

/// The mod id.
pub const MOD_ID: &str = "storagedelight";

/// The fourteen oak-family blocks in upstream's `BlockRegistry` oak section.
pub const OAK_BLOCKS: &[&str] = &[
    "storagedelight:oak_drawer",
    "storagedelight:oak_drawer_with_door",
    "storagedelight:oak_drawer_with_books",
    "storagedelight:small_oak_drawers",
    "storagedelight:oak_bookshelf_with_door",
    "storagedelight:glass_oak_cabinet",
    "storagedelight:oak_cabinet_with_glass_doors",
    "storagedelight:oak_single_door_cabinet",
    "storagedelight:oak_cabinet_with_polished_deepslate_countertop",
    "storagedelight:oak_cabinet_with_polished_andesite_countertop",
    "storagedelight:oak_cabinet_with_polished_tuff_countertop",
    "storagedelight:oak_cabinet_with_polished_blackstone_countertop",
    "storagedelight:oak_cabinet_with_polished_diorite_countertop",
    "storagedelight:oak_cabinet_with_stone_bricks_countertop",
];

/// Slots in a drawer/cabinet (`RandomizableContainerBlockEntity` with
/// `NonNullList.withSize(27, …)` and `ChestMenu.threeRows`).
pub const SLOTS: usize = 27;

/// The vanilla menu that shows 27 slots (`ChestMenu.threeRows`; `MOD_MENUS`).
pub const MENU: &str = "minecraft:generic_9x3";

/// The container declaration the engine reads (`native_block_entity_container`,
/// API 16/17).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Container {
    pub slots: usize,
    pub menu: &'static str,
}

/// The one container shape every block in the slice shares.
pub const CONTAINER: Container = Container {
    slots: SLOTS,
    menu: MENU,
};

/// Whether a container with `viewers` open menus shows its `open` state, as
/// vanilla's `ContainerOpenersCounter` does (0 means closed).
#[must_use]
pub fn is_open(viewers: u32) -> bool {
    viewers > 0
}

/// Whether `block` is one of this slice's blocks.
pub fn is_our_block(block: &str) -> bool {
    block.starts_with(MOD_ID) && OAK_BLOCKS.contains(&block)
}

/// The block entity type id for `block`: one per block, named after it as
/// API 45 asks. `None` for a block outside the slice.
pub fn block_entity_id(block: &str) -> Option<&str> {
    is_our_block(block).then_some(block)
}

/// A vanilla chest panel is 176 wide and 166 high.
pub const SCREEN_WIDTH: f32 = 176.0;
pub const SCREEN_HEIGHT: f32 = 166.0;
/// The player inventory's first row and left column on a 3-row chest screen.
pub const INVENTORY_Y: f32 = 84.0;
pub const INVENTORY_X: f32 = 8.0;

/// Where container slot `index` sits on the screen: the 9x3 grid a
/// `ChestMenu` uses (`8 + 18 * column`, `18 + 18 * row`). `None` past 27.
pub fn slot_position(index: usize) -> Option<[f32; 2]> {
    (index < SLOTS).then_some([
        INVENTORY_X + (index % 9) as f32 * 18.0,
        18.0 + (index / 9) as f32 * 18.0,
    ])
}

/// The screen's slot list, in container-slot order.
pub fn screen_slots() -> Vec<Option<[f32; 2]>> {
    (0..SLOTS).map(slot_position).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_slice_has_fourteen_distinct_oak_blocks() {
        assert_eq!(OAK_BLOCKS.len(), 14);
        let mut ids = OAK_BLOCKS.to_vec();
        ids.sort_unstable();
        ids.dedup();
        assert_eq!(ids.len(), OAK_BLOCKS.len(), "block ids must be unique");
        for id in OAK_BLOCKS {
            assert!(
                id.starts_with("storagedelight:oak_")
                    || id.starts_with("storagedelight:small_oak_")
                    || id.starts_with("storagedelight:glass_oak_")
            );
        }
    }

    #[test]
    fn only_the_slice_blocks_are_ours() {
        for id in OAK_BLOCKS {
            assert!(is_our_block(id), "{id}");
        }
        for other in [
            "minecraft:barrel",
            "storagedelight:oak_pantry_cabinet",
            "storagedelight:spruce_drawer",
            "storagedelight:",
            "",
        ] {
            assert!(!is_our_block(other), "{other}");
        }
    }

    #[test]
    fn every_block_gets_its_own_block_entity_id() {
        for id in OAK_BLOCKS {
            assert_eq!(block_entity_id(id), Some(*id));
        }
        assert_eq!(block_entity_id("minecraft:barrel"), None);
    }

    #[test]
    fn the_open_state_follows_the_viewer_count() {
        assert!(!is_open(0));
        assert!(is_open(1));
        assert!(is_open(7));
    }

    #[test]
    fn the_container_is_27_slots_and_a_three_row_chest_menu() {
        assert_eq!(CONTAINER.slots, 27);
        assert_eq!(CONTAINER.menu, "minecraft:generic_9x3");
    }

    #[test]
    fn the_screen_places_all_27_slots_on_vanilla_chest_positions() {
        let slots = screen_slots();
        assert_eq!(slots.len(), SLOTS);
        assert!(slots.iter().all(Option::is_some));
        assert_eq!(slot_position(0), Some([8.0, 18.0]));
        assert_eq!(slot_position(8), Some([152.0, 18.0]));
        assert_eq!(slot_position(9), Some([8.0, 36.0]));
        assert_eq!(slot_position(26), Some([152.0, 54.0]));
        assert_eq!(slot_position(27), None);
        assert_eq!(slot_position(usize::MAX), None);
        assert_eq!((SCREEN_WIDTH, SCREEN_HEIGHT), (176.0, 166.0));
        assert_eq!((INVENTORY_X, INVENTORY_Y), (8.0, 84.0));
    }
}
