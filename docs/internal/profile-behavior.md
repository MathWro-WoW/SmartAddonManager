# Profile behavior contract

## Ownership

- WoW's enabled flags belong to one character. Exclude the manager, Blizzard addons and secure or banned entries. Never enable dependencies implicitly. Search filters rows, not actions.
- Saved profiles are shared within the client. `base` stores enabled choices. Class tokens and character GUIDs index exceptions: true enables, false disables, absent inherits. Reset removes the exception. Later settings win.
- An assignment is a profile name and included settings per GUID: `base` (Shared), `class` (Shared + Class), `character` (all three). Legacy assignments without a variant include all settings. Never infer assignment from a remembered editor view or identical enabled flags.
- Character names are for display, not identity. Retain assignments and personal choices for unknown GUIDs. Keep saved choices for unavailable addons.

## Installed addons

Esc → AddOns and /sam open live selections. Pending changes and applied local differences are separate. Search never limits bulk actions. Confirm bulk replacement of pending choices. Ordinary Apply & Reload commits only pending choices to the current GUID without changing saved profiles or assignments. Discard affects pending choices only. Local changes can be saved later or restored from the assigned profile.

## Profile actions

- Switching previews the target against live flags. Activation updates assignment only on success. A matching selection requires no reload. Stop Using Profile removes the assignment, not enabled addons.
- Create captures installed choices plus pending edits. Activation is explicit. Profile names are trimmed, nonempty, free of pipe/control characters and unique ignoring case.
- Targeted saves write selected choices to the selected audience only. Saving alone never changes live flags or assignment. Save and apply must communicate what will actually change. A more specific exception can mask a saved choice.
- Management edits saved choices, not live flags. Resolve drafts before changing targets. Offline edits only touch saved settings. Rename keeps assignments, duplication copies saved settings without assignments, deletion clears all matching assignments without changing live flags. Shared replacement retains unavailable entries and exceptions.
- Block live writes in combat. Refresh before applying. Partial successes can persist in WoW; report failure and do not reload or advance assignment.

## Login review

Compare installed choices with the assigned configuration. Unassigned characters and missing-only differences do not prompt. Intentional local changes survive reload without an immediate restore prompt. Offer review at character login. Do not mask unrelated differences or new enabled installations. Restoring applies only the previewed changes and preserves the assignment. Saving a new addon must not silently switch configurations.

Review newly installed, enabled addons first, with one checkbox per folder. Adding, keeping locally or disabling applies only to checked entries. Leave the remainder for separate review. Not Now postpones remaining installations until character login. Review profile updates, other differences and local changes separately; none of those actions may undo a new-addon decision.

## Development and release

Run `lua tests/profiles.lua`, `lua tests/login.lua`, `lua tests/dialogs.lua` and `lua tests/window.lua` with Lua 5.1. The window test includes the manager. Exercise both clients, native controls and EllesmereUI Blizzard Skins+ third-party skinning. Check search, bulk, long lists, character identity, dirty navigation, combat, reload and relog. To return to native styling disable SmartAddonManager under **Skin Settings… → Third-Party Addons** and reload.

BigWigsMods/packager excludes `docs/internal` and tests. A new stable TOC version pushed to main creates a version tag and dispatches packaging. Packaging can also run for a pushed tag or manually for an existing tag.
