# Profile behavior contract

## Ownership

- WoW's enabled flags belong to one character. Exclude the manager, Blizzard addons and secure or banned entries. Never enable dependencies implicitly. Search filters rows, not actions.
- Saved profiles are shared within the client. `base` stores enabled choices. Class tokens and character GUIDs index exceptions: true enables, false disables, absent inherits. Reset removes the exception. Later settings win.
- An assignment is a profile name and included settings per GUID: `base` (Shared), `class` (Shared + Class), `character` (all three). Legacy assignments without a variant include all settings. Never infer assignment from a remembered editor view or identical enabled flags.
- Character names are for display, not identity. Retain assignments and personal choices for unknown GUIDs. Keep saved choices for unavailable addons.

## Installed addons

Esc → AddOns and /sam open live selections. Pending changes and applied local differences are separate. Search never limits bulk actions. Confirm bulk replacement of pending choices. Ordinary Apply & Reload commits only pending choices to the current GUID without changing saved profiles or assignments. Discard affects pending choices only. Local changes can be saved later or restored from the assigned profile.

The first-profile invitation is dismissible. Never auto-assign an alt. Restore stages the assigned choices, replacing pending selections even outside the search results. It never writes flags or settings until the player takes a separate action.

## Profile actions

- Switching previews the target against live flags. Confirm before replacing manual edits, including hidden rows, but allow browsing untouched previews without confirmation. Activation updates assignment only on success. A matching selection requires no reload. Stop Using Profile removes the assignment, not enabled addons.
- Create captures installed choices plus pending edits. Activation is explicit. Profile names are trimmed, nonempty, free of pipe/control characters and unique ignoring case.
- Targeted saves write selected choices to the selected audience only. Do not preselect changes that only restore the saved choice. Saving alone never changes live flags or assignment. Save and apply must communicate what will actually change. A more specific exception can mask a saved choice.
- During a switch, the menu marks the preview while the header distinguishes it from the assignment. Offer only edits relative to the preview for saving. Save Only keeps the preview open. Save & Activate uses the saved result, dropping unchecked edits. Activation without saving keeps adjustments temporary.
- Management edits saved choices, not live flags. Resolve drafts before changing targets. Offline edits only touch saved settings. Rename keeps assignments, duplication copies saved settings without assignments, deletion clears all matching assignments without changing live flags. Shared replacement retains unavailable entries and exceptions.
- Block live writes in combat. Recheck live flags before committing; show an updated preview instead of applying stale choices. On partial failure retain successful temporary choices, report failure and do not reload or advance assignment.

## Login review

Compare installed choices with the assigned configuration. Unassigned characters and missing-only differences do not prompt. Intentional local changes survive reload without an immediate restore prompt. Offer review at character login. Do not mask unrelated differences or new enabled installations. Restoring applies only the previewed changes and preserves the assignment. Saving a new addon must not silently switch configurations.

Review newly installed, enabled addons first, with one checkbox per folder. Add to Profile and Keep Enabled apply only to checked entries. Disable & Reload applies only to unchecked entries. Preserve unchecked rows for separate review after saving or keeping the others. Closing or pressing Escape postpones remaining installations until character login. Review profile updates, other differences and temporary changes separately; none of those actions may undo a new-addon decision.

Review disabled installations after enabled ones. Keep Disabled acknowledges unchecked folders for the profile, including pending reviews on other characters. It never writes addon flags or creates class or personal exceptions. Only skip the installation prompt when the addon is off and the character's saved setup also wants it off. Forget the acknowledgement when the profile sees the addon missing. Enabling checked entries requires a successful apply before saving or reloading. A recorded absence makes a reinstall new; saved enabled choices take the normal restore path.

Default to the most specific included setting and retain the chosen destination for remaining entries while valid, including across reloads. Saving to an unused setting leaves the addon temporarily enabled until the next character login review.

## Development and release

Run `lua tests/profiles.lua`, `lua tests/login.lua`, `lua tests/dialogs.lua` and `lua tests/window.lua` with Lua 5.1. The window test includes the manager. Exercise both clients, native controls and EllesmereUI Blizzard Skins+ third-party skinning. Check search, bulk, long lists, character identity, dirty navigation, combat, reload and relog. To return to native styling disable SmartAddonManager under **Skin Settings… → Third-Party Addons** and reload.

Use [the first-use playtest](first-use-playtest.md) for new players. Check same-named characters across realms, legacy assignments, repeated reloads versus relogging, mixed installation states and partial failures. If WoW blocks a reload, show manual `/reload` instructions rather than retrying automatically.

Keep the [illustrated guide](../../README.md), [CurseForge copy](../curseforge.md) and [release notes](../../CHANGELOG.md) aligned. BigWigsMods/packager excludes the illustrated README, docs, screenshots and tests. A new stable TOC version pushed to main creates a version tag and dispatches packaging. Packaging can also run for a pushed tag or manually for an existing tag.
