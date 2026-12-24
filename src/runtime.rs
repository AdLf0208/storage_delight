// Storage Delight for Horizon — the storage-furniture model (pure).
//
// Ported from Storage Delight 26.07.01-1.21.11 (axperty/storagedelight, MIT)
// for Minecraft 26.4.1. Upstream source was read for behaviour only; this is a
// clean-room Rust rewrite. The model now covers every block upstream registers:
// twelve wood families of barrel-like 27-slot containers (drawers, drawers with
// doors/books, small drawers, bookshelves with doors, glass cabinets, cabinets
// with glass/single doors and six countertop cabinets per wood), plus the
// pale-oak-only `pale_oak_cabinet`. The ids, container shape and menu layout
// live here so the native glue and the content generator share one source of
// truth.
//
// Upstream `BlockRegistry` gives every one of these blocks
// `BlockBehaviour.Properties.ofFullCopy(Blocks.BARREL)` and a
// `RandomizableContainerBlockEntity` with 27 slots and `ChestMenu.threeRows`.
// `oak_pantry_cabinet` has assets upstream but is not registered; it is not
// part of the port.

/// The mod id.
pub const MOD_ID: &str = "storagedelight";

/// The twelve wood families, in upstream's `BlockRegistry` order.
pub const FAMILIES: &[&str] = &[
    "oak", "birch", "spruce", "jungle", "acacia", "dark_oak", "mangrove", "cherry", "pale_oak",
    "bamboo", "crimson", "warped",
];

/// Every block upstream registers, in `BlockRegistry` order: fourteen furniture
/// kinds per family, and pale oak's extra `pale_oak_cabinet` (169 in total).
pub const BLOCKS: &[&str] = &[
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
    "storagedelight:birch_drawer",
    "storagedelight:birch_drawer_with_door",
    "storagedelight:birch_drawer_with_books",
    "storagedelight:small_birch_drawers",
    "storagedelight:birch_bookshelf_with_door",
    "storagedelight:glass_birch_cabinet",
    "storagedelight:birch_cabinet_with_glass_doors",
    "storagedelight:birch_single_door_cabinet",
    "storagedelight:birch_cabinet_with_polished_deepslate_countertop",
    "storagedelight:birch_cabinet_with_polished_andesite_countertop",
    "storagedelight:birch_cabinet_with_polished_tuff_countertop",
    "storagedelight:birch_cabinet_with_polished_blackstone_countertop",
    "storagedelight:birch_cabinet_with_polished_diorite_countertop",
    "storagedelight:birch_cabinet_with_stone_bricks_countertop",
    "storagedelight:spruce_drawer",
    "storagedelight:spruce_drawer_with_door",
    "storagedelight:spruce_drawer_with_books",
    "storagedelight:small_spruce_drawers",
    "storagedelight:spruce_bookshelf_with_door",
    "storagedelight:glass_spruce_cabinet",
    "storagedelight:spruce_cabinet_with_glass_doors",
    "storagedelight:spruce_single_door_cabinet",
    "storagedelight:spruce_cabinet_with_polished_deepslate_countertop",
    "storagedelight:spruce_cabinet_with_polished_andesite_countertop",
    "storagedelight:spruce_cabinet_with_polished_tuff_countertop",
    "storagedelight:spruce_cabinet_with_polished_blackstone_countertop",
    "storagedelight:spruce_cabinet_with_polished_diorite_countertop",
    "storagedelight:spruce_cabinet_with_stone_bricks_countertop",
    "storagedelight:jungle_drawer",
    "storagedelight:jungle_drawer_with_door",
    "storagedelight:jungle_drawer_with_books",
    "storagedelight:small_jungle_drawers",
    "storagedelight:jungle_bookshelf_with_door",
    "storagedelight:glass_jungle_cabinet",
    "storagedelight:jungle_cabinet_with_glass_doors",
    "storagedelight:jungle_single_door_cabinet",
    "storagedelight:jungle_cabinet_with_polished_deepslate_countertop",
    "storagedelight:jungle_cabinet_with_polished_andesite_countertop",
    "storagedelight:jungle_cabinet_with_polished_tuff_countertop",
    "storagedelight:jungle_cabinet_with_polished_blackstone_countertop",
    "storagedelight:jungle_cabinet_with_polished_diorite_countertop",
    "storagedelight:jungle_cabinet_with_stone_bricks_countertop",
    "storagedelight:acacia_drawer",
    "storagedelight:acacia_drawer_with_door",
    "storagedelight:acacia_drawer_with_books",
    "storagedelight:small_acacia_drawers",
    "storagedelight:acacia_bookshelf_with_door",
    "storagedelight:glass_acacia_cabinet",
    "storagedelight:acacia_cabinet_with_glass_doors",
    "storagedelight:acacia_single_door_cabinet",
    "storagedelight:acacia_cabinet_with_polished_deepslate_countertop",
    "storagedelight:acacia_cabinet_with_polished_andesite_countertop",
    "storagedelight:acacia_cabinet_with_polished_tuff_countertop",
    "storagedelight:acacia_cabinet_with_polished_blackstone_countertop",
    "storagedelight:acacia_cabinet_with_polished_diorite_countertop",
    "storagedelight:acacia_cabinet_with_stone_bricks_countertop",
    "storagedelight:dark_oak_drawer",
    "storagedelight:dark_oak_drawer_with_door",
    "storagedelight:dark_oak_drawer_with_books",
    "storagedelight:small_dark_oak_drawers",
    "storagedelight:dark_oak_bookshelf_with_door",
    "storagedelight:glass_dark_oak_cabinet",
    "storagedelight:dark_oak_cabinet_with_glass_doors",
    "storagedelight:dark_oak_single_door_cabinet",
    "storagedelight:dark_oak_cabinet_with_polished_deepslate_countertop",
    "storagedelight:dark_oak_cabinet_with_polished_andesite_countertop",
    "storagedelight:dark_oak_cabinet_with_polished_tuff_countertop",
    "storagedelight:dark_oak_cabinet_with_polished_blackstone_countertop",
    "storagedelight:dark_oak_cabinet_with_polished_diorite_countertop",
    "storagedelight:dark_oak_cabinet_with_stone_bricks_countertop",
    "storagedelight:mangrove_drawer",
    "storagedelight:mangrove_drawer_with_door",
    "storagedelight:mangrove_drawer_with_books",
    "storagedelight:small_mangrove_drawers",
    "storagedelight:mangrove_bookshelf_with_door",
    "storagedelight:glass_mangrove_cabinet",
    "storagedelight:mangrove_cabinet_with_glass_doors",
    "storagedelight:mangrove_single_door_cabinet",
    "storagedelight:mangrove_cabinet_with_polished_deepslate_countertop",
    "storagedelight:mangrove_cabinet_with_polished_andesite_countertop",
    "storagedelight:mangrove_cabinet_with_polished_tuff_countertop",
    "storagedelight:mangrove_cabinet_with_polished_blackstone_countertop",
    "storagedelight:mangrove_cabinet_with_polished_diorite_countertop",
    "storagedelight:mangrove_cabinet_with_stone_bricks_countertop",
    "storagedelight:cherry_drawer",
    "storagedelight:cherry_drawer_with_door",
    "storagedelight:cherry_drawer_with_books",
    "storagedelight:small_cherry_drawers",
    "storagedelight:cherry_bookshelf_with_door",
    "storagedelight:glass_cherry_cabinet",
    "storagedelight:cherry_cabinet_with_glass_doors",
    "storagedelight:cherry_single_door_cabinet",
    "storagedelight:cherry_cabinet_with_polished_deepslate_countertop",
    "storagedelight:cherry_cabinet_with_polished_andesite_countertop",
    "storagedelight:cherry_cabinet_with_polished_tuff_countertop",
    "storagedelight:cherry_cabinet_with_polished_blackstone_countertop",
    "storagedelight:cherry_cabinet_with_polished_diorite_countertop",
    "storagedelight:cherry_cabinet_with_stone_bricks_countertop",
    "storagedelight:pale_oak_cabinet",
    "storagedelight:pale_oak_drawer",
    "storagedelight:pale_oak_drawer_with_door",
    "storagedelight:pale_oak_drawer_with_books",
    "storagedelight:small_pale_oak_drawers",
    "storagedelight:pale_oak_bookshelf_with_door",
    "storagedelight:glass_pale_oak_cabinet",
    "storagedelight:pale_oak_cabinet_with_glass_doors",
    "storagedelight:pale_oak_single_door_cabinet",
    "storagedelight:pale_oak_cabinet_with_polished_deepslate_countertop",
    "storagedelight:pale_oak_cabinet_with_polished_andesite_countertop",
    "storagedelight:pale_oak_cabinet_with_polished_tuff_countertop",
    "storagedelight:pale_oak_cabinet_with_polished_blackstone_countertop",
    "storagedelight:pale_oak_cabinet_with_polished_diorite_countertop",
    "storagedelight:pale_oak_cabinet_with_stone_bricks_countertop",
    "storagedelight:bamboo_drawer",
    "storagedelight:bamboo_drawer_with_door",
    "storagedelight:bamboo_drawer_with_books",
    "storagedelight:small_bamboo_drawers",
    "storagedelight:bamboo_bookshelf_with_door",
    "storagedelight:glass_bamboo_cabinet",
    "storagedelight:bamboo_cabinet_with_glass_doors",
    "storagedelight:bamboo_single_door_cabinet",
    "storagedelight:bamboo_cabinet_with_polished_deepslate_countertop",
    "storagedelight:bamboo_cabinet_with_polished_andesite_countertop",
    "storagedelight:bamboo_cabinet_with_polished_tuff_countertop",
    "storagedelight:bamboo_cabinet_with_polished_blackstone_countertop",
    "storagedelight:bamboo_cabinet_with_polished_diorite_countertop",
    "storagedelight:bamboo_cabinet_with_stone_bricks_countertop",
    "storagedelight:crimson_drawer",
    "storagedelight:crimson_drawer_with_door",
    "storagedelight:crimson_drawer_with_books",
    "storagedelight:small_crimson_drawers",
    "storagedelight:crimson_bookshelf_with_door",
    "storagedelight:glass_crimson_cabinet",
    "storagedelight:crimson_cabinet_with_glass_doors",
    "storagedelight:crimson_single_door_cabinet",
    "storagedelight:crimson_cabinet_with_polished_deepslate_countertop",
    "storagedelight:crimson_cabinet_with_polished_andesite_countertop",
    "storagedelight:crimson_cabinet_with_polished_tuff_countertop",
    "storagedelight:crimson_cabinet_with_polished_blackstone_countertop",
    "storagedelight:crimson_cabinet_with_polished_diorite_countertop",
    "storagedelight:crimson_cabinet_with_stone_bricks_countertop",
    "storagedelight:warped_drawer",
    "storagedelight:warped_drawer_with_door",
    "storagedelight:warped_drawer_with_books",
    "storagedelight:small_warped_drawers",
    "storagedelight:warped_bookshelf_with_door",
    "storagedelight:glass_warped_cabinet",
    "storagedelight:warped_cabinet_with_glass_doors",
    "storagedelight:warped_single_door_cabinet",
    "storagedelight:warped_cabinet_with_polished_deepslate_countertop",
    "storagedelight:warped_cabinet_with_polished_andesite_countertop",
    "storagedelight:warped_cabinet_with_polished_tuff_countertop",
    "storagedelight:warped_cabinet_with_polished_blackstone_countertop",
    "storagedelight:warped_cabinet_with_polished_diorite_countertop",
    "storagedelight:warped_cabinet_with_stone_bricks_countertop",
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

/// The one container shape every block in the port shares.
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

/// Whether `block` is one of this port's blocks.
pub fn is_our_block(block: &str) -> bool {
    block.starts_with(MOD_ID) && BLOCKS.contains(&block)
}

/// The wood family `block` belongs to, or `None` for a block of another mod (or
/// the unregistered pantry). Family names are upstream's, `dark_oak`/`pale_oak`
/// included.
#[must_use]
pub fn family_of(block: &str) -> Option<&'static str> {
    if !is_our_block(block) {
        return None;
    }
    // The id carries the family as a `_`-bounded word. The longest match wins,
    // so `dark_oak`/`pale_oak` are not read as `oak`.
    let name = &block[MOD_ID.len() + 1..];
    FAMILIES
        .iter()
        .copied()
        .filter(|family| {
            name == *family
                || name.starts_with(&format!("{family}_"))
                || name.ends_with(&format!("_{family}"))
                || name.contains(&format!("_{family}_"))
        })
        .max_by_key(|family| family.len())
}

/// The block entity type id for `block`: one per block, named after it as
/// API 45 asks. `None` for a block outside the port.
pub fn block_entity_id(block: &str) -> Option<&str> {
    is_our_block(block).then_some(block)
}

/// The screen upstream draws: vanilla's `ChestScreen` over a three-row chest
/// menu - 176 wide and `114 + rows * 18` high (168), not Horizon's 166 panel.
pub const SCREEN_WIDTH: f32 = 176.0;
pub const SCREEN_HEIGHT: f32 = 168.0;
/// The player inventory's first row and left column on a 3-row chest screen.
pub const INVENTORY_Y: f32 = 84.0;
pub const INVENTORY_X: f32 = 8.0;

/// The GUI texture upstream's vanilla `ContainerScreen` draws
/// (`ChestScreen.CONTAINER_BACKGROUND`). Upstream ships no `textures/gui` of
/// its own - the pack jar and the repository have only block textures - so the
/// chest texture *is* the upstream screen.
pub const GUI_TEXTURE: &str = "gui/container/generic_54";
/// The menu's container rows (`ChestMenu.threeRows`).
pub const CONTAINER_ROWS: usize = 3;
/// The top blit's height: the container's rows plus the title strip
/// (`rows * 18 + 17`); the inventory's part follows from v = 126.
pub fn screen_top_height() -> f32 {
    CONTAINER_ROWS as f32 * 18.0 + 17.0
}
/// The second blit's source v: the player inventory's part of the texture.
pub const INVENTORY_TEXTURE_V: f32 = 126.0;
/// The title's top left, from the screen's top left (`ContainerScreen`).
pub const TITLE_AT: [f32; 2] = [8.0, 6.0];
/// The title and inventory label's colour (`GuiGraphics`, `0xFF404040`).
pub const LABEL_COLOR: u32 = 0xFF40_4040;
/// The inventory label's y, from the screen's top left (`imageHeight - 94`,
/// as vanilla's `ContainerScreen` places it).
pub fn inventory_label_y() -> f32 {
    SCREEN_HEIGHT - 94.0
}
/// The inventory label's translation key and its English fallback.
pub const INVENTORY_LABEL_KEY: &str = "container.inventory";
pub const INVENTORY_LABEL: &str = "Inventory";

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

/// The custom stat a drawer or cabinet's open awards (`Stats.OPEN_BARREL`);
/// the scoreboard criterion that follows it is
/// `minecraft.custom:minecraft.open_barrel`.
pub const OPEN_BARREL_STAT: &str = "minecraft:open_barrel";

/// The volume every furniture open/close sound plays at (upstream's `0.5F`).
pub const SOUND_VOLUME: f32 = 0.5;

/// The vanilla sound set a furniture kind plays, as upstream's block entities
/// choose it: the barrel's for drawers, drawer-with-books, small drawers,
/// countertop cabinets and the pale-oak cabinet; the wooden trapdoor's for
/// drawer-with-door, bookshelf-with-door, glass cabinets, cabinet variants and
/// single-door cabinets.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SoundFamily {
    Barrel,
    Trapdoor,
}

/// A furniture kind: one upstream block-entity class, and so one container
/// title and one sound family. The wood never decides either.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Furniture {
    Drawer,
    DrawerDoor,
    DrawerBooks,
    SmallDrawers,
    BookshelfDoor,
    GlassCabinet,
    CabinetVariant,
    CabinetCountertop,
    Cabinet,
}

impl Furniture {
    /// The container title upstream's block entity gives this kind
    /// (`Component.translatable`), and its English text from the shipped lang.
    pub const fn title_key(self) -> &'static str {
        match self {
            Self::Drawer => "container.storagedelight.drawer",
            Self::DrawerDoor => "container.storagedelight.drawer_door",
            Self::DrawerBooks => "container.storagedelight.drawer_books",
            Self::SmallDrawers => "container.storagedelight.small_drawers",
            Self::BookshelfDoor => "container.storagedelight.bookshelf_door",
            Self::GlassCabinet => "container.storagedelight.glass_cabinet",
            Self::CabinetVariant => "container.storagedelight.cabinet_variant",
            Self::CabinetCountertop => "container.storagedelight.cabinet_countertop",
            Self::Cabinet => "container.storagedelight.cabinet",
        }
    }

    /// The English text of [`title_key`](Self::title_key) from the port's
    /// carried `en_us.json` (the fallback when no language layer answers).
    pub const fn title(self) -> &'static str {
        match self {
            Self::Drawer => "Drawer",
            Self::DrawerDoor => "Drawer with Door",
            Self::DrawerBooks => "Drawer with Books",
            Self::SmallDrawers => "Small Drawers",
            Self::BookshelfDoor => "Bookshelf with Door",
            Self::GlassCabinet => "Glass Cabinet",
            Self::CabinetVariant | Self::Cabinet => "Cabinet",
            Self::CabinetCountertop => "Cabinet with Countertop",
        }
    }

    /// The vanilla open/close sound set this kind's block entity plays.
    pub const fn sound_family(self) -> SoundFamily {
        match self {
            Self::Drawer
            | Self::DrawerBooks
            | Self::SmallDrawers
            | Self::CabinetCountertop
            | Self::Cabinet => SoundFamily::Barrel,
            Self::DrawerDoor | Self::BookshelfDoor | Self::GlassCabinet | Self::CabinetVariant => {
                SoundFamily::Trapdoor
            }
        }
    }
}

/// The furniture kind of a registered block, or `None` outside the port. It is
/// upstream's block class (and so its block entity), never the wood.
#[must_use]
pub fn furniture_of(block: &str) -> Option<Furniture> {
    if !is_our_block(block) {
        return None;
    }
    let path = &block[MOD_ID.len() + 1..];
    Some(if path == "pale_oak_cabinet" {
        Furniture::Cabinet
    } else if path.ends_with("_countertop") {
        Furniture::CabinetCountertop
    } else if path.ends_with("_drawer_with_books") {
        Furniture::DrawerBooks
    } else if path.ends_with("_drawer_with_door") {
        Furniture::DrawerDoor
    } else if path.ends_with("_drawer") {
        Furniture::Drawer
    } else if path.starts_with("small_") && path.ends_with("_drawers") {
        Furniture::SmallDrawers
    } else if path.ends_with("_bookshelf_with_door") {
        Furniture::BookshelfDoor
    } else if path.starts_with("glass_") && path.ends_with("_cabinet") {
        Furniture::GlassCabinet
    } else if path.ends_with("_cabinet_with_glass_doors") || path.ends_with("_single_door_cabinet")
    {
        Furniture::CabinetVariant
    } else {
        return None;
    })
}

/// The sound family of a registered block, or `None` outside the port.
pub fn sound_family(block: &str) -> Option<SoundFamily> {
    furniture_of(block).map(Furniture::sound_family)
}

/// The container title key of a registered block, or `None` outside the port.
pub fn title_key(block: &str) -> Option<&'static str> {
    furniture_of(block).map(Furniture::title_key)
}

/// The English container title of a registered block, or `None` outside the
/// port: the fallback when the client's language layer has no entry.
pub fn title(block: &str) -> Option<&'static str> {
    furniture_of(block).map(Furniture::title)
}

/// The sound a block plays when its first viewer opens it (`open`) or its last
/// one leaves: the family's `.open`/`.close` event, or `None` outside the port.
pub fn sound(block: &str, open: bool) -> Option<&'static str> {
    Some(match (sound_family(block)?, open) {
        (SoundFamily::Barrel, true) => "minecraft:block.barrel.open",
        (SoundFamily::Barrel, false) => "minecraft:block.barrel.close",
        (SoundFamily::Trapdoor, true) => "minecraft:block.wooden_trapdoor.open",
        (SoundFamily::Trapdoor, false) => "minecraft:block.wooden_trapdoor.close",
    })
}

/// The pitch of a furniture sound for a `[0, 1)` roll: upstream's
/// `random.nextFloat() * 0.1F + 0.9F`, clamped to the drawn range.
pub fn sound_pitch(roll: f32) -> f32 {
    0.9 + roll.clamp(0.0, 1.0) * 0.1
}

/// Where a block's sound plays: the centre of its cell (upstream's
/// `playSound(null, pos.getX() + 0.5, …)`).
pub fn sound_position(pos: [i32; 3]) -> [f64; 3] {
    [
        f64::from(pos[0]) + 0.5,
        f64::from(pos[1]) + 0.5,
        f64::from(pos[2]) + 0.5,
    ]
}

/// The custom stat opening `block` awards, or `None` outside the port:
/// upstream's every `useWithoutItem` awards `Stats.OPEN_BARREL`.
pub fn open_stat(block: &str) -> Option<&'static str> {
    is_our_block(block).then_some(OPEN_BARREL_STAT)
}

/// The four horizontal `facing` values, in vanilla `Direction` order
/// (`Direction.Plane.HORIZONTAL`: north, east, south, west).
pub const HORIZONTAL_FACINGS: [&str; 4] = ["north", "east", "south", "west"];

/// The horizontal step of each [`HORIZONTAL_FACINGS`] direction, in the same
/// order: `(x, z)` as vanilla's `Direction.getStepX()`/`getStepZ()`.
const HORIZONTAL_STEPS: [(f32, f32); 4] = [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)];

/// The `facing` a Storage Delight block takes from its placer's yaw, in
/// degrees: upstream's `HORIZONTAL_FACING` is
/// `getHorizontalDirection().getOpposite()`, so the block faces the placer.
/// The look direction is vanilla's `Direction.fromYRot` (yaw 0 looks south,
/// 90 west, 180 north, 270 east), argmax over the four horizontal steps in
/// `Direction.Plane.HORIZONTAL` order so an exact 45-degree tie resolves as
/// vanilla resolves it.
#[must_use]
pub fn horizontal_facing(yaw: f32) -> &'static str {
    let radians = yaw.to_radians();
    let (x, z) = (-radians.sin(), radians.cos());
    let mut best = 0;
    let mut best_dot = f32::MIN;
    for (index, (step_x, step_z)) in HORIZONTAL_STEPS.iter().enumerate() {
        let dot = step_x * x + step_z * z;
        if dot > best_dot {
            best = index;
            best_dot = dot;
        }
    }
    // The block faces the placer: two steps around the four-value plane.
    HORIZONTAL_FACINGS[(best + 2) % 4]
}

/// The `facing` a Storage Delight block takes when placed: a horizontal
/// clicked face is kept (the barrel's own side-click rule), and a vertical one
/// falls back to the placer's [`horizontal_facing`] - upstream's
/// `HORIZONTAL_FACING` never faces up or down. `clicked` is a vanilla direction
/// name (`up`, `down`, `north`, ...).
#[must_use]
pub fn placement_facing(clicked: &str, yaw: f32) -> &'static str {
    match clicked {
        "north" => "north",
        "south" => "south",
        "west" => "west",
        "east" => "east",
        _ => horizontal_facing(yaw),
    }
}

/// The creative tab the carried content declares: the content loader names a
/// tab `<namespace>:<file stem>`, and
/// `data/storagedelight/horizon/creative_tab/storagedelight.json` is this
/// mod's one tab.
pub const CREATIVE_TAB_ID: &str = "storagedelight:storagedelight";

/// The Search tab every item joins by its English name.
pub const SEARCH_TAB_ID: &str = "minecraft:search";

/// The display slots one creative page shows (9 columns by 5 rows).
pub const TAB_PAGE: usize = 45;

/// The marker stack the edit readback inserts before the mod tab's first
/// carried item: an ordinary item, because the catalog build drops
/// operator-only stacks when it runs without permissions.
pub const EDIT_BEFORE: &str = "minecraft:apple";

/// The marker stack the edit readback inserts after the mod tab's first
/// carried item.
pub const EDIT_AFTER: &str = "minecraft:stick";

/// The creative-tab edit the diagnostic command asks for: off (the shipped
/// catalog), or the two marker insertions that prove the
/// `edit_creative_mode_tab_contents` lane runs.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum EditMode {
    /// No edit: the built tab is the carried one.
    #[default]
    Off,
    /// `InsertBefore`/`InsertAfter` around the mod tab's first item.
    On,
}

impl EditMode {
    /// The mode a command word names, `None` for any other word.
    #[must_use]
    pub fn parse(word: &str) -> Option<Self> {
        match word {
            "off" => Some(Self::Off),
            "on" => Some(Self::On),
            _ => None,
        }
    }

    /// The word that names this mode (the inverse of [`EditMode::parse`]).
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Off => "off",
            Self::On => "on",
        }
    }
}

/// Whether the edit mode edits `tab`: only this mod's own tab, and only when
/// it is on.
#[must_use]
pub fn edit_tab(mode: EditMode, tab: &str) -> bool {
    mode == EditMode::On && tab == CREATIVE_TAB_ID
}

/// Whether a tab's first ids are the order `mode` produces: the carried first
/// item when off, the before-marker, that item and the after-marker when on.
#[must_use]
pub fn edit_applied(mode: EditMode, first_ids: &[String]) -> bool {
    let first = |index: usize| first_ids.get(index).map(String::as_str);
    match mode {
        EditMode::Off => first(0) == BLOCKS.first().copied(),
        EditMode::On => {
            first(0) == Some(EDIT_BEFORE)
                && first(1) == BLOCKS.first().copied()
                && first(2) == Some(EDIT_AFTER)
        }
    }
}

/// One page of a tab's display items ([`TAB_PAGE`] slots a page), empty past
/// the end.
#[must_use]
pub fn page_ids(items: &[String], page: usize) -> &[String] {
    let start = page.saturating_mul(TAB_PAGE);
    let end = (start + TAB_PAGE).min(items.len());
    items.get(start..end).unwrap_or(&[])
}

/// The first `count` ids as one comma list, `-` when there is none: the
/// command reply's compact form.
#[must_use]
pub fn join_first(items: &[String], count: usize) -> String {
    if items.is_empty() {
        return "-".to_owned();
    }
    let mut joined = String::new();
    for id in items.iter().take(count) {
        if !joined.is_empty() {
            joined.push(',');
        }
        joined.push_str(id);
    }
    joined
}

/// How many of `items` are this mod's, by exact namespace.
#[must_use]
pub fn mod_item_count(items: &[String]) -> usize {
    items.iter().filter(|id| is_our_block(id)).count()
}

/// The first index where two id lists differ, `None` when the lists are equal.
#[must_use]
pub fn first_diff(a: &[String], b: &[String]) -> Option<usize> {
    for (index, (left, right)) in a.iter().zip(b).enumerate() {
        if left != right {
            return Some(index);
        }
    }
    (a.len() != b.len()).then_some(a.len().min(b.len()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_port_carries_every_block_upstream_registers() {
        assert_eq!(BLOCKS.len(), 169);
        let mut ids = BLOCKS.to_vec();
        ids.sort_unstable();
        ids.dedup();
        assert_eq!(ids.len(), BLOCKS.len(), "block ids must be unique");
        for id in BLOCKS {
            assert!(id.starts_with("storagedelight:"), "{id}");
        }
    }

    #[test]
    fn every_family_contributes_its_furniture() {
        for family in FAMILIES {
            let of_family: Vec<&str> = BLOCKS
                .iter()
                .copied()
                .filter(|block| family_of(block) == Some(*family))
                .collect();
            let want = if *family == "pale_oak" { 15 } else { 14 };
            assert_eq!(of_family.len(), want, "{family} has {of_family:?}");
            for kind in [
                "_drawer",
                "_drawer_with_door",
                "_drawer_with_books",
                "_bookshelf_with_door",
                "_cabinet_with_glass_doors",
                "_single_door_cabinet",
            ] {
                let id = format!("storagedelight:{family}{kind}");
                assert!(is_our_block(&id), "{id}");
            }
            for kind in ["small_", "glass_"] {
                let suffixes = if kind == "small_" {
                    "_drawers"
                } else {
                    "_cabinet"
                };
                let id = format!("storagedelight:{kind}{family}{suffixes}");
                assert!(is_our_block(&id), "{id}");
            }
        }
        assert_eq!(FAMILIES.len(), 12);
        assert!(is_our_block("storagedelight:pale_oak_cabinet"));
    }

    #[test]
    fn the_other_eleven_families_are_ours() {
        for family in [
            "birch", "spruce", "jungle", "acacia", "dark_oak", "mangrove", "cherry", "pale_oak",
            "bamboo", "crimson", "warped",
        ] {
            let block = format!("storagedelight:{family}_drawer");
            assert!(
                is_our_block(&block),
                "{block} is registered upstream but is not ours"
            );
        }
        assert!(
            is_our_block("storagedelight:pale_oak_cabinet"),
            "the pale-oak-only cabinet is registered upstream"
        );
    }

    #[test]
    fn only_the_registered_blocks_are_ours() {
        for id in BLOCKS {
            assert!(is_our_block(id), "{id}");
        }
        for other in [
            "minecraft:barrel",
            "storagedelight:oak_pantry_cabinet",
            "storagedelight:acacia_pantry_cabinet",
            "storagedelight:oak_drawer_",
            "storagedelight:",
            "storagedelightland:oak_drawer",
            "",
        ] {
            assert!(!is_our_block(other), "{other}");
        }
    }

    #[test]
    fn every_block_names_its_wood_family() {
        assert_eq!(family_of("storagedelight:oak_drawer"), Some("oak"));
        assert_eq!(
            family_of("storagedelight:small_dark_oak_drawers"),
            Some("dark_oak")
        );
        assert_eq!(
            family_of("storagedelight:glass_pale_oak_cabinet"),
            Some("pale_oak")
        );
        assert_eq!(
            family_of("storagedelight:bamboo_cabinet_with_polished_tuff_countertop"),
            Some("bamboo")
        );
        assert_eq!(family_of("minecraft:barrel"), None);
        assert_eq!(family_of("storagedelight:oak_pantry_cabinet"), None);
        for id in BLOCKS {
            assert!(family_of(id).is_some(), "{id} names no family");
        }
    }

    #[test]
    fn every_block_gets_its_own_block_entity_id() {
        for id in BLOCKS {
            assert_eq!(block_entity_id(id), Some(*id));
        }
        assert_eq!(block_entity_id("minecraft:barrel"), None);
        assert_eq!(block_entity_id("storagedelight:oak_pantry_cabinet"), None);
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
        assert_eq!((SCREEN_WIDTH, SCREEN_HEIGHT), (176.0, 168.0));
        assert_eq!((INVENTORY_X, INVENTORY_Y), (8.0, 84.0));
    }

    #[test]
    fn the_sound_family_follows_upstreams_block_entities() {
        // Upstream's barrel-sounding block entities: DrawerBlockEntity,
        // DrawerBooksBlockEntity, SmallDrawersBlockEntity,
        // CabinetCountertopBlockEntity and the pale-oak CabinetBlockEntity.
        for block in [
            "storagedelight:oak_drawer",
            "storagedelight:birch_drawer_with_books",
            "storagedelight:small_oak_drawers",
            "storagedelight:oak_cabinet_with_polished_tuff_countertop",
            "storagedelight:pale_oak_cabinet",
        ] {
            assert_eq!(sound_family(block), Some(SoundFamily::Barrel), "{block}");
        }
        // The wooden-trapdoor ones: DrawerDoorBlockEntity,
        // BookshelfDoorBlockEntity, GlassCabinetBlockEntity,
        // CabinetVariantBlockEntity (cabinet with glass doors, single door).
        for block in [
            "storagedelight:oak_drawer_with_door",
            "storagedelight:oak_bookshelf_with_door",
            "storagedelight:glass_oak_cabinet",
            "storagedelight:oak_cabinet_with_glass_doors",
            "storagedelight:oak_single_door_cabinet",
        ] {
            assert_eq!(sound_family(block), Some(SoundFamily::Trapdoor), "{block}");
        }
        assert_eq!(sound_family("minecraft:barrel"), None);
        assert_eq!(sound_family("storagedelight:oak_pantry_cabinet"), None);
        for block in BLOCKS {
            assert!(sound_family(block).is_some(), "{block} has no sound family");
        }
    }

    #[test]
    fn every_block_plays_its_familys_open_or_close_sound() {
        assert_eq!(
            sound("storagedelight:oak_drawer", true),
            Some("minecraft:block.barrel.open")
        );
        assert_eq!(
            sound("storagedelight:oak_drawer", false),
            Some("minecraft:block.barrel.close")
        );
        assert_eq!(
            sound("storagedelight:oak_drawer_with_door", true),
            Some("minecraft:block.wooden_trapdoor.open")
        );
        assert_eq!(
            sound("storagedelight:oak_drawer_with_door", false),
            Some("minecraft:block.wooden_trapdoor.close")
        );
        assert_eq!(sound("minecraft:barrel", true), None);
        for block in BLOCKS {
            let open = sound(block, true).unwrap_or_else(|| panic!("{block} has no open sound"));
            let close = sound(block, false).unwrap_or_else(|| panic!("{block} has no close sound"));
            assert_ne!(open, close, "{block}");
            assert!(open.ends_with(".open"), "{block}: {open}");
            assert!(close.ends_with(".close"), "{block}: {close}");
        }
    }

    #[test]
    fn the_sound_pitch_is_upstreams_random_range() {
        assert_eq!(SOUND_VOLUME, 0.5);
        assert!((sound_pitch(0.0) - 0.9).abs() < f32::EPSILON);
        assert!((sound_pitch(0.5) - 0.95).abs() < 1e-6);
        assert!((sound_pitch(1.0) - 1.0).abs() < 1e-6);
        assert!(
            (sound_pitch(2.0) - 1.0).abs() < 1e-6,
            "clamped to the drawn range"
        );
        assert!(
            (sound_pitch(-1.0) - 0.9).abs() < 1e-6,
            "clamped to the drawn range"
        );
    }

    #[test]
    fn the_sound_plays_at_the_block_centre() {
        assert_eq!(sound_position([2, 100, 0]), [2.5, 100.5, 0.5]);
        assert_eq!(sound_position([-3, 64, 7]), [-2.5, 64.5, 7.5]);
    }

    #[test]
    fn our_furniture_awards_the_open_barrel_stat() {
        assert_eq!(OPEN_BARREL_STAT, "minecraft:open_barrel");
        for block in BLOCKS {
            assert_eq!(open_stat(block), Some(OPEN_BARREL_STAT), "{block}");
        }
        assert_eq!(open_stat("minecraft:barrel"), None);
        assert_eq!(open_stat("storagedelight:oak_pantry_cabinet"), None);
    }

    #[test]
    fn every_block_names_its_upstream_container_title() {
        // Upstream's block entities, one default name each (`getName`):
        // `container.storagedelight.<kind>`.
        assert_eq!(
            title_key("storagedelight:oak_drawer"),
            Some("container.storagedelight.drawer")
        );
        assert_eq!(
            title_key("storagedelight:oak_drawer_with_door"),
            Some("container.storagedelight.drawer_door")
        );
        assert_eq!(
            title_key("storagedelight:oak_drawer_with_books"),
            Some("container.storagedelight.drawer_books")
        );
        assert_eq!(
            title_key("storagedelight:small_oak_drawers"),
            Some("container.storagedelight.small_drawers")
        );
        assert_eq!(
            title_key("storagedelight:oak_bookshelf_with_door"),
            Some("container.storagedelight.bookshelf_door")
        );
        assert_eq!(
            title_key("storagedelight:glass_oak_cabinet"),
            Some("container.storagedelight.glass_cabinet")
        );
        assert_eq!(
            title_key("storagedelight:oak_cabinet_with_glass_doors"),
            Some("container.storagedelight.cabinet_variant")
        );
        assert_eq!(
            title_key("storagedelight:oak_single_door_cabinet"),
            Some("container.storagedelight.cabinet_variant")
        );
        assert_eq!(
            title_key("storagedelight:oak_cabinet_with_polished_tuff_countertop"),
            Some("container.storagedelight.cabinet_countertop")
        );
        assert_eq!(
            title_key("storagedelight:pale_oak_cabinet"),
            Some("container.storagedelight.cabinet")
        );
        assert_eq!(title_key("minecraft:barrel"), None);
        assert_eq!(title_key("storagedelight:oak_pantry_cabinet"), None);
        for block in BLOCKS {
            let key = title_key(block).unwrap_or_else(|| panic!("{block} has no title key"));
            assert!(
                key.starts_with("container.storagedelight."),
                "{block}: {key}"
            );
            assert!(title(block).is_some(), "{block} has no English fallback");
        }
    }

    #[test]
    fn the_title_fallback_is_the_shipped_english_name() {
        assert_eq!(title("storagedelight:oak_drawer"), Some("Drawer"));
        assert_eq!(
            title("storagedelight:oak_drawer_with_door"),
            Some("Drawer with Door")
        );
        assert_eq!(
            title("storagedelight:birch_drawer_with_books"),
            Some("Drawer with Books")
        );
        assert_eq!(
            title("storagedelight:small_oak_drawers"),
            Some("Small Drawers")
        );
        assert_eq!(
            title("storagedelight:oak_bookshelf_with_door"),
            Some("Bookshelf with Door")
        );
        assert_eq!(
            title("storagedelight:glass_oak_cabinet"),
            Some("Glass Cabinet")
        );
        assert_eq!(
            title("storagedelight:oak_cabinet_with_glass_doors"),
            Some("Cabinet")
        );
        assert_eq!(
            title("storagedelight:oak_cabinet_with_polished_tuff_countertop"),
            Some("Cabinet with Countertop")
        );
        assert_eq!(title("storagedelight:pale_oak_cabinet"), Some("Cabinet"));
        assert_eq!(title("minecraft:barrel"), None);
    }

    #[test]
    fn the_furniture_kind_decides_the_title_not_the_wood() {
        // Every block of one kind draws the same title, across all twelve woods.
        for family in FAMILIES {
            for (suffix, kind) in [
                ("_drawer", "drawer"),
                ("_drawer_with_door", "drawer_door"),
                ("_drawer_with_books", "drawer_books"),
                ("_bookshelf_with_door", "bookshelf_door"),
                ("_cabinet_with_glass_doors", "cabinet_variant"),
                ("_single_door_cabinet", "cabinet_variant"),
                (
                    "_cabinet_with_polished_tuff_countertop",
                    "cabinet_countertop",
                ),
            ] {
                let block = format!("storagedelight:{family}{suffix}");
                let want = format!("container.storagedelight.{kind}");
                assert_eq!(title_key(&block), Some(want.as_str()), "{block}");
            }
            let small = format!("storagedelight:small_{family}_drawers");
            assert_eq!(
                title_key(&small),
                Some("container.storagedelight.small_drawers"),
                "{small}"
            );
            let glass = format!("storagedelight:glass_{family}_cabinet");
            assert_eq!(
                title_key(&glass),
                Some("container.storagedelight.glass_cabinet"),
                "{glass}"
            );
        }
    }

    #[test]
    fn a_placer_faces_a_horizontal_direction() {
        // vanilla `Direction.fromYRot`: yaw 0 looks south, 90 west, 180 north, 270 east.
        assert_eq!(horizontal_facing(0.0), "north");
        assert_eq!(horizontal_facing(90.0), "east");
        assert_eq!(horizontal_facing(180.0), "south");
        assert_eq!(horizontal_facing(270.0), "west");
        assert_eq!(horizontal_facing(-90.0), "west", "yaw wraps");
        assert_eq!(horizontal_facing(360.0), "north", "a full turn is none");
    }

    #[test]
    fn the_placement_facing_is_never_vertical() {
        for step in -8..=8 {
            let yaw = step as f32 * 45.0;
            let facing = horizontal_facing(yaw);
            assert!(HORIZONTAL_FACINGS.contains(&facing), "{yaw}: {facing}");
        }
    }

    #[test]
    fn a_side_click_keeps_the_clicked_face() {
        for face in ["north", "south", "west", "east"] {
            assert_eq!(placement_facing(face, 0.0), face);
            assert_eq!(placement_facing(face, 137.0), face);
        }
    }

    #[test]
    fn an_up_or_down_click_takes_the_placers_horizontal_facing() {
        assert_eq!(placement_facing("up", 0.0), "north");
        assert_eq!(placement_facing("down", 90.0), "east");
        for face in ["up", "down"] {
            for step in -4..=4 {
                let yaw = step as f32 * 90.0;
                let facing = placement_facing(face, yaw);
                assert!(!["up", "down"].contains(&facing), "{face} {yaw}: {facing}");
            }
        }
    }

    #[test]
    fn the_screen_is_upstreams_three_row_chest_texture() {
        // Upstream's screen is vanilla's `ContainerScreen` over a three-row
        // `ChestMenu`: the `generic_54` texture, 176 wide and 114 + 3 * 18 high.
        assert_eq!(GUI_TEXTURE, "gui/container/generic_54");
        assert_eq!(CONTAINER_ROWS, 3);
        assert_eq!(SCREEN_HEIGHT, 168.0);
        assert_eq!(screen_top_height(), 71.0);
        assert_eq!(INVENTORY_TEXTURE_V, 126.0);
        assert_eq!(TITLE_AT, [8.0, 6.0]);
        assert_eq!(inventory_label_y(), 74.0);
        assert_eq!(INVENTORY_LABEL_KEY, "container.inventory");
        assert_eq!(INVENTORY_LABEL, "Inventory");
    }

    fn ids(list: &[&str]) -> Vec<String> {
        list.iter().map(|id| (*id).to_owned()).collect()
    }

    #[test]
    fn the_edit_mode_round_trips_through_its_word() {
        for mode in [EditMode::Off, EditMode::On] {
            assert_eq!(EditMode::parse(mode.name()), Some(mode));
        }
        assert_eq!(EditMode::parse("before"), None);
        assert_eq!(EditMode::default(), EditMode::Off);
    }

    #[test]
    fn the_edit_marks_the_mod_tab_only() {
        assert!(!edit_tab(EditMode::Off, CREATIVE_TAB_ID));
        assert!(edit_tab(EditMode::On, CREATIVE_TAB_ID));
        assert!(!edit_tab(EditMode::On, "minecraft:building_blocks"));
    }

    #[test]
    fn the_edit_order_is_the_two_markers_around_the_first_item() {
        let first = BLOCKS[0];
        assert_eq!(EDIT_BEFORE, "minecraft:apple");
        assert_eq!(EDIT_AFTER, "minecraft:stick");
        assert!(edit_applied(
            EditMode::Off,
            &ids(&[first, "minecraft:stone"])
        ));
        assert!(!edit_applied(
            EditMode::Off,
            &ids(&["minecraft:apple", first])
        ));
        assert!(edit_applied(
            EditMode::On,
            &ids(&[
                "minecraft:apple",
                first,
                "minecraft:stick",
                "minecraft:stone"
            ])
        ));
        assert!(!edit_applied(
            EditMode::On,
            &ids(&[first, "minecraft:apple"])
        ));
    }

    #[test]
    fn a_creative_page_is_45_display_slots() {
        let all: Vec<String> = (0..100).map(|i| format!("minecraft:i{i}")).collect();
        assert_eq!(TAB_PAGE, 45);
        assert_eq!(page_ids(&all, 0).len(), 45);
        assert_eq!(page_ids(&all, 1)[0], "minecraft:i45");
        assert_eq!(page_ids(&all, 2).len(), 10);
        assert!(page_ids(&all, 3).is_empty());
    }

    #[test]
    fn a_summary_lists_the_first_ids_and_counts_ours() {
        let all = ids(&[
            "storagedelight:oak_drawer",
            "minecraft:stone",
            "storagedelightx:not_ours",
            "storagedelight:birch_drawer",
        ]);
        assert_eq!(
            join_first(&all, 2),
            "storagedelight:oak_drawer,minecraft:stone"
        );
        assert_eq!(join_first(&all, 9), all.join(","));
        assert_eq!(join_first(&[], 3), "-");
        assert_eq!(mod_item_count(&all), 2);
    }

    #[test]
    fn the_first_difference_names_where_two_orders_part() {
        let a = ids(&["x", "y", "z"]);
        assert_eq!(first_diff(&a, &a), None);
        assert_eq!(first_diff(&a, &ids(&["x", "q"])), Some(1));
        assert_eq!(first_diff(&a, &ids(&["x", "y", "z", "w"])), Some(3));
        assert_eq!(first_diff(&[], &ids(&["x"])), Some(0));
    }
}
