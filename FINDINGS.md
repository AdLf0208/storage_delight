# Storage Delight — upstream findings (probe before porting)

## Provenance

| | |
|---|---|
| Repository | <https://github.com/axperty/storagedelight> |
| Branch | `1.21.11-neoforge` |
| Commit | `6969cdc777c3544f0374053188af9d5b0d46ce82` (2026-06-18) |
| Version | `26.07.01-1.21.11-neoforge` (`gradle.properties`) |
| Game / loader | Minecraft 1.21.11, NeoForge `21.11.0-beta` |
| Licence | MIT (`LICENSE`, “Copyright (c) 2024 Axperty”) — local-only until the maintainer approves publishing (ARCHITECTURE.md §8) |
| Source map row | `ports/_shared/source-map/atm10-sources.csv` (`storagedelight`, integration, MIT) |
| Clone | `ports/_shared/upstream/storagedelight` (analysis only; deleted after this file was written) |

## What the mod is

Storage Delight adds barrel-like storage furniture in twelve wood families:
drawers, drawers with doors, drawers with books, small drawers, bookshelves
with doors, glass cabinets, cabinets with glass doors, single-door cabinets and
six countertop cabinets per wood. It is a Farmer's Delight add-on in spirit but
has no dependency on it for the storage blocks.

## Behaviour extracted (source read)

Files read: `StorageDelight.java`, `registry/{BlockRegistry,ItemRegistry,CreativeTabRegistry,EntityTypesRegistry}.java`,
`block/{BookshelfDoorBlock,CabinetBlock,CabinetCountertopBlock,CabinetVariantBlock,DrawerBlock,DrawerBooksBlock,DrawerDoorBlock,GlassCabinetBlock,SmallDrawersBlock}.java`,
`block/entity/{BookshelfDoorBlockEntity,CabinetBlockEntity,CabinetCountertopBlockEntity,CabinetVariantBlockEntity,DrawerBlockEntity,DrawerBooksBlockEntity,DrawerDoorBlockEntity,GlassCabinetBlockEntity,SmallDrawersBlockEntity}.java`,
and the resource tree (`src/main/resources/assets/storagedelight/**`, `src/main/resources/data/storagedelight/**`).

- **169 registered blocks** (`BlockRegistry`), in twelve wood families. Every
  block is `BlockBehaviour.Properties.ofFullCopy(Blocks.BARREL)` (hardness 2.5,
  blast resistance 2.5, wooden sounds), with cherry/bamboo/crimson/warped
  overriding the sound only.
- Every block is a `BaseEntityBlock` with `HORIZONTAL_FACING` and `OPEN`
  state properties, a `newBlockEntity` and `useWithoutItem` that calls
  `player.openMenu(blockEntity)`, awards `Stats.OPEN_BARREL` and angers
  nearby piglins. `getStateForPlacement` uses the horizontal direction
  opposite the player; `rotate`/`mirror` rotate `FACING`.
- Every block entity is a `RandomizableContainerBlockEntity` with
  `NonNullList.withSize(27, ItemStack.EMPTY)`, `ChestMenu.threeRows(id,
  inventory, this)`, `ContainerHelper.saveAllItems`/`loadAllItems`, and a
  `ContainerOpenersCounter` that plays a barrel/trapdoor open/close sound and
  sets `OPEN` while viewed. `getAnalogOutputSignal` is
  `AbstractContainerMenu.getRedstoneSignalFromBlockEntity`.
- Block entity types are shared per furniture kind across woods (`drawer`,
  `drawer_door`, `drawer_books`, `glass_cabinet`, `cabinet_variant`,
  `bookshelf_door`, `small_drawers`, `countertop`, plus the pale-oak-only
  `cabinet`); all are 27-slot containers.
- Data: one self-drop loot table per block, one shaped recipe and recipe
  advancement per block, and `minecraft:mineable/axe` membership for all
  blocks. The two glass recipes use the convention ingredient
  `#c:glass_panes`.
- Assets: 1.21.11 `blockstates` (4 horizontal facings × `open`), block models
  (`minecraft:block/cube_bottom_top`, a `_front`/`_side`/`_top` texture set and
  an `_open` variant), item models and item definitions, and per-wood
  textures. `oak_pantry_cabinet` has assets but is **not registered**; it is
  excluded from the port.

## Pin probe (c9d474d, 108 hooks)

The storage furniture **fits the pin**; it is a plain-content + API 15/16/17/19
slice:

| Need | Pin API | Verdict |
|---|---|---|
| A mod block entity | `block_entity` (v1, API 15), `native_block_entity` | ✅ needs a template with `facts.block_entity`; `minecraft:barrel` qualifies |
| 27 item slots, hopper/comparator/break use | `block_entity_container` (v1, API 16), `native_block_entity_container` | ✅ `ModContainer { slots: 27, faces/inputs/outputs, menu }` |
| A menu on use | API 17 (`native_block_entity_container.menu`), `MOD_MENUS` | ✅ `minecraft:generic_9x3` = 27 slots; the template barrel's class emits `PlayerEffect::OpenMenu` |
| Client slot layout | `screen` (v1, API 19), `native_screen` | ✅ `NativeScreen { width, height, slots, inventory_y, inventory_x }` |
| Content blocks from vanilla behaviour | `.hmod` block declarations (`template`) | ✅ `template: minecraft:barrel` copies class, states (`facing`, `open`), shapes and block entity |
| Open-state animation | `native_mod_container_viewers` | ❌ **not in the pin's 108 hooks** (it is API 124 in a later checkout; the pin's docs top out at API 80). `open` stays `false`; recorded deviation. |
| Custom per-block menu title | API 17 uses vanilla `MOD_MENUS` | ❌ the menu is the vanilla three-row chest menu, not `container.storagedelight.*`; recorded deviation |

The template/API contract was checked in the pin source:
`crates/horizon-client/src/game/native_hooks.rs` (`native_block_entity`,
`native_block_entity_container`, `open_mod_menu`, `native_screen`,
`MOD_MENUS`), `crates/horizon-client-render/src/chunk/block_entity.rs`
(`ModBlockEntity`, `ModContainer`, `MOD_MENUS`),
`crates/horizon-world/src/level/interact.rs` (`Class::Barrel` →
`PlayerEffect::OpenMenu`), and `crates/horizon-client/src/mod_content.rs`
(template state/row rename). No missing capability blocks the slice.

## Port decision

Proceed with **slice 1: the oak family** (14 registered blocks). Content:
upstream MIT assets rewritten to 26.3; native: one block-entity declaration,
one 27-slot container declaration and one screen layout, shared by all 14
blocks. The remaining eleven wood families are a mechanical content extension
of the same slice (same template, container and screen).
