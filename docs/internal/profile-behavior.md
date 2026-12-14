# Profile behavior contract

Use this reference when changing profile selection, saves, apply/restore plans, or login prompts. It describes the behavior to preserve, including what each action is allowed to write.

## State and ownership

- **Live addon flags** belong to one character. The managed catalog excludes Smart Addon Manager itself, Blizzard addons, and entries marked secure or banned. Search filters rows, not the catalog or apply plan.
- **Saved profiles** are account-wide within the client. A profile stores a Baseline, class overrides keyed by class token, and character overrides keyed by GUID. Baseline stores enabled addons; absence means off. An override stores `true` (enable), `false` (exclude), or no entry (inherit). `Inherit` removes the entry; it does not save `false`.
- **Applied profile** is tracked per character GUID: a profile name and variant. Baseline uses only Baseline; Class adds the current class; Character adds the current class and GUID. Later layers win. Older assignments without a variant mean Character (all layers); the last viewed layer is not a migration source for the applied variant.
- **Editor view** is the selected profile, layer, and optional other class. Keep it separate from the applied assignment. **Active profile** displays the applied variant's contributing layers, omitting layers whose choices match what they inherit. **Viewing layer** names the editor target even when it has no overrides. Standalone **Current Character** edits live flags, not the profile's **Character** layer.
- **Drafts** are in memory. Keep the standalone draft separate from the profile draft, which belongs to one profile and layer/target. A profile draft survives closing and reopening the window; a standalone draft is cleared on reopening. Neither survives a UI reload unless saved or applied first.

## Switching and applying

| Action | Expected result |
| --- | --- |
| Open with **Esc → AddOns** or `/sam` | Show the applied profile and its remembered local view, or standalone **Current Character** if untracked. Preserve an open profile draft and its target. Opening the manager dismisses the login prompt for this UI session. |
| Pick a profile, layer, or other class | Update the editor and preview, not live flags or the applied assignment. Browsing the applied profile's local layers can update its remembered view. A profile other than the applied one defaults to the full Character variant. A switch away from dirty profile edits asks before discarding them; Cancel keeps the draft and view. |
| **Apply & Reload** with a clean local profile view | Apply the selected variant to the current GUID, then track the name and variant and reload. Saved layers stay unchanged. If live flags already match a different target profile/variant, **Use Profile** updates the assignment without a reload. |
| **Apply & Reload** in standalone **Current Character** or with an unsaved profile draft | Apply only staged addon changes to the current GUID, leave saved profiles unchanged, clear the assignment, and reload on success. A profile draft with no live flag changes offers **Use Current Character** to clear tracking without reloading. |
| **Disable All** / **Enable All** | Confirm before discarding a dirty profile draft. Switch to standalone **Current Character** and replace its draft with the net changes across the managed catalog, including rows hidden by search. Staging leaves live flags and tracking alone; a successful one-off apply clears tracking. |
| **Other Classes…** | Resolve the editor from Baseline plus the selected class, not the player's class or any character layer. Save affects that class of the selected profile. Keep the live apply action and its preview unavailable; do not overwrite the remembered local view. |

**Changes if applied** previews the saved variant when clean or staged standalone changes in **Current Character**. While editing a profile, **Profile draft preview** compares the full variant including the draft against live flags. An edit that already matches live flags must not hide another difference in the variant. The **One-off apply** summary and confirmation still describe only the staged addons; applying a draft must not apply the full variant. Hide the panel if the preview has no actionable changes or **Show changes** is off. Variant previews and saved-variant plans (including login restore) include required dependencies even when a layer excludes them; one-off plans cover only the staged choices. Report missing addons separately and keep the saved choices.

If a required dependency is off in the resolved layer choices but needed by the variant, leave its checkbox editable and show **Required on apply** with a requiring addon in the tooltip. Use the same dependency resolution for the row explanation and full-variant preview, independent of search and **Show changes**. Do not write dependencies into the profile just to match the plan.

Refresh the live catalog before confirming a manager apply. Combat blocks live writes, not browsing or saving a draft to a profile. Apply writes only to the current GUID. If WoW rejects some requested changes, successful writes remain saved and neither flow reloads or changes tracking. The manager reports the failure and refreshes the preview; a failed login restore leaves its dialog open.

## Saving and deleting

| Action | Saved result |
| --- | --- |
| **Save Baseline** / **Save [class or character] Overrides** | Name the selected profile and layer in the menu. Commit only the staged choices in that layer and clear the draft. No other layer, live flag, or applied assignment changes. |
| **Save edits to [class] overrides** from standalone **Current Character** | With pending checkbox edits, offer existing profiles as destinations. Write only the staged enables and disables to the chosen profile's current-class layer. Keep the standalone draft, live flags, and applied assignment unchanged. |
| **Save as New Profile…** from standalone **Current Character** | Capture the managed installed list plus the standalone draft as a new Baseline, with empty class/character layers. Open the new profile without applying it. |
| **Save as New Profile…** from a saved profile | Copy all layers, merge the staged choices only into the copy's selected layer, and open the copy without applying it. The source remains unchanged. |
| **Replace Baseline** from standalone **Current Character** | After confirmation, replace the target's installed Baseline choices from live flags plus the standalone draft. Retain its unavailable Baseline entries and all class/character overrides. Open the updated profile without applying it. |
| **Discard Unsaved Edits** | Clear the profile draft and redisplay the saved layer. |
| **Delete** | After confirmation, remove the profile with all layers and clear assignments referencing it for all characters. Do not toggle live addons. Return to standalone **Current Character**. |

Profile names are trimmed, nonempty, free of pipe/control characters, and unique regardless of case. Saving never activates a profile or silently switches variants, even if it updates an already applied profile.

## Login reconciliation

- Compare the current GUID's live flags against the latest saved choices for its applied variant. Untracked characters, missing profiles, and plans with no actionable enable/disable changes do not prompt. A missing-only plan does not prompt.
- Show the full, actionable restore plan in the popup, even when **Show changes** is off in the manager. Known-addon drift can prompt, but does not offer **Add to Profile…**. That option is for previously unseen, enabled addons the variant would disable, plus any such addons deferred earlier.
- **Restore & Reload** applies the displayed plan, keeps the assigned variant, and clears pending additions on success. **Leave for Now** keeps the live flags and saved profile; remaining differences can be offered at the next login or reload.
- **Add to Profile…** saves the highlighted addon to exactly one chosen layer, leaves live flags and assignment alone, then recomputes the preview. Disable choices overridden by a more specific exclusion within the active variant. A save to another variant is allowed and labeled; it does not remove a difference from the current variant's restore plan.

## Development and release

- Run `lua tests/profiles.lua` and `lua tests/login.lua` with Lua 5.1. When touching the UI flows, also exercise preview versus confirmed apply, save versus copy versus replace, discard/cancel across editor targets, and standalone bulk actions with a search filter.
- The default UI uses Blizzard controls. With EllesmereUI's Blizzard Skins+ enabled and third-party skinning enabled for SmartAddonManager, test the themed controls as well as the native ones. To return to native styling, disable SmartAddonManager under **Skin Settings… → Third-Party Addons** and reload.
- The release workflow packages the addon using BigWigsMods/packager; `.pkgmeta` excludes `docs/internal` and the tests. Keep the public README suitable for addon listings. A new stable `## Version:` in `SmartAddonManager.toc` pushed to `main` creates a version tag and dispatches packaging; the release workflow can also run for a pushed tag or manually for an existing tag.
