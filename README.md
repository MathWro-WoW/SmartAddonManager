# Smart Addon Manager

Manage enabled addons in **World of Warcraft Forever** and **Retail**. Open **Esc → AddOns** or type `/sam` in game. The character-selection AddOns menu is unchanged.

## Install

Extract the `SmartAddonManager` folder from the release ZIP into your WoW client's `Interface/AddOns` folder, then enable **Smart Addon Manager**. Install it separately in each client you use.

## Change addons without a profile

In **Current Character**, search the installed addon list, check or uncheck addons, then choose **Apply & Reload**. This changes enabled addons for that character only. You never need to create a profile.

**Disable All** and **Enable All** switch to **Current Character** and stage changes for all manageable addons, including ones hidden by search. Choose **Apply & Reload** to apply the changes to that character without editing any saved profile.

You can also make one-off changes while viewing a saved profile. **Apply & Reload** applies only the addons you changed, leaves the saved profile alone, and returns you to **Current Character** the next time you open the manager.

Hover an addon to see its description near the cursor. The side panel shows what **Apply & Reload** would change: green `+` for addons to enable and red `−` for addons to disable. It stays hidden when there are no changes. Turn **Show changes** off to hide it and keep that preference.

## Reuse addon profiles

Choose **Save… → Save as New Profile…** from **Current Character** to capture your list. Profiles are shared across characters on the same client. Select a layer to preview and apply that variant:

1. **Baseline** uses only the shared addon choices.
2. **Class** uses Baseline plus that class's overrides.
3. **Character** uses Baseline, Class, and that character's overrides.

The same **Changes** panel previews the selected variant. **Apply & Reload** switches to it without editing the saved layers. If the live addon flags already match, **Use Profile** switches variants without reloading. Required dependencies can still be enabled, and missing addons remain saved in the profile.

The layer picker also selects what you're editing. Class and character views list overrides first, followed by inherited choices. Use **Inherit** to remove an override and **Save…** to save changes to that layer. Applying unsaved edits is still a one-off change, not a variant switch.

Open **Other Classes…** in the layer picker to edit another class's overrides for the selected profile. Use **Save… → Save Class Overrides** to save them. Editing another class never applies changes to the character you're playing.

**Esc → AddOns** and `/sam` open on the profile applied to this character, or **Current Character** if none is applied. **Active profile** shows the layers that contribute to the applied variant; **Viewing layer** shows what you're browsing. Previously applied profiles keep all three layers until you switch variants.

## Review profile differences at login

Apply a saved profile on each character you want to track. If the character already matches the profile, choose **Use Profile** instead. Browsing a profile does not make it active, and applying one-off changes switches that character back to untracked.

If a tracked character's enabled addons differ from its current saved profile, the login popup shows the same green `+` and red `−` changes list as the manager. This catches newly enabled addons and changes to a shared profile while an alt was away. It does not change anything until you make a choice:

- **Restore & Reload** applies the changes shown for the character's last applied variant.
- **Add to Profile…** appears for a newly installed, enabled addon. It saves that addon to **Baseline**, **Class**, or **Character** without reloading or switching variants. A choice blocked by a more specific exclusion in the active variant is unavailable.
- **Leave for Now** keeps the current enabled addons and shows any remaining differences again on the next login or reload.

## Appearance

The default look uses Blizzard controls. With EllesmereUI's Blizzard Skins+ enabled, Smart Addon Manager follows your existing theme and accent color when third-party skinning is enabled. To go back to Blizzard styling, open **Skin Settings…**, turn off **SmartAddonManager** under **Third-Party Addons**, and reload.

## Development

Run `lua tests/profiles.lua` and `lua tests/login.lua` with Lua 5.1. A new stable `## Version:` in `SmartAddonManager.toc` pushed to `main` creates a version tag and dispatches the GitHub release workflow. The release workflow can also run for a pushed tag or be started manually for an existing tag.
