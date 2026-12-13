# Smart Addon Manager

Manage enabled addons in **World of Warcraft Forever** and **Retail**. Open **Esc → AddOns** or type `/sam` in game. The character-selection AddOns menu is unchanged.

## Install

Extract the `SmartAddonManager` folder from the release ZIP into your WoW client's `Interface/AddOns` folder, then enable **Smart Addon Manager**. Install it separately in each client you use.

## Change addons without a profile

In **Current Character**, search the installed addon list, check or uncheck addons, then choose **Apply & Reload**. This changes enabled addons for that character only. You never need to create a profile.

You can also make one-off changes while viewing a saved profile. **Apply & Reload** applies only the addons you changed, leaves the saved profile alone, and returns you to **Current Character** the next time you open the manager.

Hover an addon to see its description near the cursor. The side panel shows what **Apply & Reload** would change: green `+` for addons to enable and red `−` for addons to disable. It stays hidden when there are no changes. Turn **Show changes** off to hide it and keep that preference.

## Reuse addon profiles

Choose **Save… → Save as New Profile…** from **Current Character** to capture your list. Profiles are shared across your characters on the same client. Each profile is applied in this order:

1. **Baseline**: the addons shared by every character using that profile.
2. **Class**: additions or exclusions for every character of that class. For example, enable PallyPower for Paladins.
3. **Character**: additions or exclusions for one character. For example, enable gathering addons on your gatherer.

Select a profile and a layer to edit it. Class and character views list overrides first as **Enabled here** or **Disabled here**, followed by inherited choices. Use **Inherit** to remove an override. Edits are not saved automatically: **Save…** can save just the selected layer or save a copy as a new profile. To load the complete saved profile, select it and choose **Apply & Reload** without making edits. Required dependencies can be enabled when loading a saved profile, and missing addons remain recorded in it.

**Esc → AddOns** and `/sam` open on the profile applied to this character, or **Current Character** if none is applied. **Active profile** lists the baseline and any layers that change inherited addon choices for this class and character. **Viewing layer** names the layer you're editing, even if everything in it is inherited. The manager remembers that view without changing which layers are applied.

## Review profile differences at login

Apply a saved profile on each character you want to track. If the character already matches the profile, choose **Use Profile** instead. Browsing a profile does not make it active, and applying one-off changes switches that character back to untracked.

If a tracked character's enabled addons differ from its current saved profile, the login popup shows the same green `+` and red `−` changes list as the manager. This catches newly enabled addons and changes to a shared profile while an alt was away. It does not change anything until you make a choice:

- **Restore & Reload** applies the changes shown, using the current baseline, class, and character layers.
- **Add to Profile…** appears for a newly installed, enabled addon. It saves that addon to **Baseline**, **Class**, or **Character** without reloading and updates the preview. A layer that would be overridden by a more specific exclusion is unavailable.
- **Leave for Now** keeps the current enabled addons and shows any remaining differences again on the next login or reload.

## Appearance

The default look uses Blizzard controls. With EllesmereUI's Blizzard Skins+ enabled, Smart Addon Manager follows your existing theme and accent color when third-party skinning is enabled. To go back to Blizzard styling, open **Skin Settings…**, turn off **SmartAddonManager** under **Third-Party Addons**, and reload.

## Development

Run `lua tests/profiles.lua` and `lua tests/login.lua` with Lua 5.1. A new stable `## Version:` in `SmartAddonManager.toc` pushed to `main` creates a version tag and dispatches the GitHub release workflow. The release workflow can also run for a pushed tag or be started manually for an existing tag.
