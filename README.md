# Smart Addon Manager

Manage addon setups per character in **World of Warcraft Forever** and **Retail** with shared profiles and class or character overrides. Preview changes before switching profiles, and review addon differences at login.

Open **Esc → AddOns** or type `/sam` in game. The character-selection AddOns menu stays unchanged.

## Manage addons without a profile

- Search addons by name and hover over them to read their descriptions.
- Check or uncheck individual addons in **Current Character**, or use **Enable All** and **Disable All**. The bulk buttons switch to standalone **Current Character** and include addons hidden by search.
- The **Changes if applied** panel shows what will turn on (`+`) or off (`−`). Use **Show changes** to hide or restore the panel.
- **Apply & Reload** applies the changes to this character only. Saved profiles aren't changed.

## Switch between profile variants

Save a list with **Save… → Save as New Profile…** and reuse it across your characters on the same client. Choose which layers to use:

- **Baseline:** shared choices only.
- **Class:** Baseline plus your class's overrides.
- **Character:** Baseline plus your class's and character's overrides.

Selecting a variant previews it in **Changes if applied**. Choose **Apply & Reload** to switch, or **Use Profile** if the enabled addons already match. **Active profile** shows what you're using; **Viewing layer** shows what you're editing. Selecting a different layer doesn't apply it automatically.

## Edit, copy, or replace profiles

- **Save…** names the profile and layer you're editing and saves only that layer. Class and character overrides appear first; use **Inherit** to fall back to the setting from the lower layers.
- In **Current Character**, **Save edits to [class] overrides** saves only your pending checkbox edits to the chosen profile's class layer. It doesn't activate the profile or replace its baseline.
- **Other Classes…** lets you edit another class's overrides without logging into that class or changing the addons on your current character.
- **Save as New Profile…** captures your Current Character list or copies a saved profile with its layers. From **Current Character**, choose a profile under **Save… → Replace Baseline** to refresh its baseline while keeping its class and character overrides and choices for unavailable addons.
- While editing, **Profile draft preview** shows the full variant with your edits included. **Apply & Reload** still applies only the edited addons as a one-off change; use **Save…** to update the profile. Deleting a profile doesn't toggle any addons.
- Each addon follows its own checkbox. A profile won't turn on other addons automatically, even if a selected addon needs them to load.

## Review profile differences at login

When your enabled addons differ from your last applied variant, the login popup previews the difference. It catches newly enabled addons and changes to shared profiles while you were on another character.

- **Restore & Reload** reapplies your last variant with its latest saved choices.
- **Add to Profile…** saves a newly installed, enabled addon to Baseline, Class, or Character without switching variants.
- **Leave for Now** keeps your enabled addons as they are and offers to review the differences next time.
