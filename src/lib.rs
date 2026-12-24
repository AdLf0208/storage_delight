//! Storage Delight for Horizon — barrel-like storage furniture in twelve wood
//! families.
//!
//! Ported from Storage Delight (`axperty/storagedelight`, MIT). [`runtime`] is
//! the pure truth — the twelve families, the 169 registered ids, the 27-slot
//! container shape, the screen geometry and the viewer-count rule, with its
//! tests. [`support`] is the glue: the block entity declarations, the container,
//! the screen and the `open` state. This file is the one `impl Hooks`; the
//! retired hooks' destinations are tabulated on [`support`].
//!
//! `notes.md` carries the file map, the helper→hook table, the traps and the
//! gaps.
pub mod runtime;
pub mod support;

use mod_api::{
    self, ClientHost, CommandEvent, EditCreativeModeTabContentsEvent, Flow, Hooks, Host,
    ModContainerViewersEvent, RegisterClientCommandsEvent, RegisterCommandsEvent, Registrar,
    RegistrationContext, RunModCommandEvent, ServerHost,
};

/// The mod keeps no state of its own: every drawer is an ordinary container
/// block entity, and `open` lives in the block state.
#[derive(Default)]
struct Mod;

#[mod_api::horizon_mod]
impl Hooks for Mod {
    /// Declare what the game answers for every block (`EntityBlock` plus
    /// NeoForge's `RegisterCapabilitiesEvent`): a block entity type each, its
    /// 27-slot container with the three-row chest menu, and the Part that answers
    /// the empty compound and the screen.
    fn register(&self, registrar: &mut dyn Registrar, context: &RegistrationContext) {
        support::declare(registrar, context);
    }

    /// The port's diagnostic commands: the client readback
    /// (`/storagedelight client`) and the server catalog readback with its
    /// edit-mode word (`/storagedelight catalog [edit on|off]`).
    fn register_client_commands(
        &self,
        host: &mut dyn ClientHost,
        event: &mut RegisterClientCommandsEvent<'_>,
    ) {
        support::register_client_commands(host, event);
    }

    fn register_commands(&self, host: &mut dyn ServerHost, event: &mut RegisterCommandsEvent<'_>) {
        support::register_commands(host, event);
    }

    /// Run the client readback command where the creative catalog lives.
    fn command(&self, host: &mut dyn ClientHost, event: &mut CommandEvent<'_>) -> Flow {
        support::command(host, event)
    }

    /// Run the server catalog command.
    fn run_mod_command(
        &self,
        host: &mut dyn ServerHost,
        event: &mut RunModCommandEvent<'_>,
    ) -> Flow {
        support::run_command(host, event)
    }

    /// The richer creative catalog edit lane: the command's `edit on` mode
    /// inserts two markers into the mod's own tab, so the built catalog's order
    /// can be read back against the base one.
    fn edit_creative_mode_tab_contents(
        &self,
        host: &dyn Host,
        event: &mut EditCreativeModeTabContentsEvent<'_>,
    ) {
        support::edit_contents(host, event);
    }

    /// The furniture's `open` state, as vanilla's `ContainerOpenersCounter`
    /// keeps a barrel's: more than 0 viewers opens, back to 0 closes.
    fn mod_container_viewers(
        &self,
        host: &mut dyn ServerHost,
        event: &mut ModContainerViewersEvent<'_>,
    ) {
        support::viewers(host, event);
    }
}
