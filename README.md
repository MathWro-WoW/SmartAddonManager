# Smart Addon Manager

**Set up your addons once. Customise them for each character.** Share one list across your alts, add PallyPower for your Paladins and keep GatherMate2 for your farming character.

Just want to turn something off? Open **Esc → AddOns** or type `/sam`, uncheck the addon and choose **Apply & Reload**. No profile required.

![The addon list shows that only TellMeWhen Options will be disabled on this Mage.](screenshots/01-addon-manager.png)

## Try a change without saving it

**Apply & Reload** changes only the character you're playing. If you're using a profile, you stay connected to it. Your saved list doesn't change. A reload won't ask you to undo the change. At your next character login, you can review it rather than having it reversed automatically.

- **Show Changes** previews what will turn on or off. **Discard** cancels pending choices.
- **Restore** replaces pending choices with your assigned profile's settings. Review or adjust the checkboxes, then apply or discard.
- Search by name and hover for a description. **Enable All**, **Disable All** and **Restore** include addons hidden by search.

## Share a setup across alts

1. Choose **Create Profile…**, name it **Everyday** and choose whether to use it on this character. The new profile includes your pending checkbox changes.
2. On an alt, open **Switch Profile** and hover over **Everyday**. Choose whether to include just Shared, add your class settings, or include personal settings too.
3. Review the checkboxes. **Discard** returns to your current setup. **Activate Profile** switches without a reload if the addons already match. Otherwise, choose **Activate & Reload**.

The menu checkmark follows your preview. The window tells you which profile you're still using until you activate the new one. **Switch Profile → Stop Using Profile** disconnects this character without changing any addons.

## Choose who gets a change

Use **Save to Profile…** to select individual changes and their destination. Choices that simply restore your saved setup start unchecked so they don't become permanent exceptions.

- **Save Only** updates the profile without changing enabled addons. Other characters can review relevant updates when they log in.
- **Save & Apply** also applies the selected changes to this character where its settings allow them.
- **While previewing a switch**, only edits you made to the preview are offered for saving. **Save Only** keeps the preview open. **Save & Activate** uses the saved result and drops unchecked edits. Activating without saving keeps adjustments on this character only. Discarding a preview doesn't undo a completed save.

### Class settings

In **Manage Profiles → Classes**, choose a class to customise its shared list. Here, Mages get TellMeWhen. **Reset to Shared** lets the shared list decide again.

![The Mage settings show two class choices alongside shared addons.](screenshots/02-class-settings.png)

### Personal settings

Under **Characters**, choose an individual alt. Personal choices take priority over class settings, which take priority over Shared. To find an alt of another class, select that class under **Classes** first. Returning characters appear by name after you log in on them.

![Valizer has a personal choice for Leatrix Maps and inherits Liminal Passage from Mage settings.](screenshots/03-character-settings.png)

You can edit saved choices for offline characters without changing their enabled addons. **Manage Profiles** also shows usage counts and lets you rename, duplicate or delete profiles. Deleting a profile leaves addons as they are. Replacing the shared list preserves class and personal exceptions and saved choices for missing addons.

## When you install an addon

If you're using a profile, Smart Addon Manager reviews new installations separately from profile updates and temporary changes. Each module has its own checkbox. Enabled addons appear first, then disabled ones.

![The new-addon prompt offers to save Decursive for Mages or keep it enabled without saving.](screenshots/04-new-addon.png)

| New addons | Checked entries | Unchecked entries |
| --- | --- | --- |
| Already enabled | **Add to Profile** saves them. **Keep Enabled** leaves them on temporarily. | **Disable & Reload** turns them off. |
| Currently disabled | **Enable & Reload** turns them on temporarily. **Add to Profile & Reload** also saves them. | **Keep Disabled** leaves them off without reloading. |

Each action handles only its group. Close the window or press **Escape** to postpone the rest until your next login. The destination starts at the most specific setting you're using and stays selected while valid. Saving to a setting marked **not included** leaves the addon on temporarily without switching your setup.

A reinstall counts as new if you logged into this character while the addon was missing. If the profile already expects it on, you'll get the usual restore option instead.

## Optional EllesmereUI appearance

Smart Addon Manager uses Blizzard controls by default. With EllesmereUI skinning enabled, the same controls follow your accent colour.

![EllesmereUI styling on the addon list and changes preview.](screenshots/05-ellesmereui-addon-manager.png)

![The Shared tab with EllesmereUI styling shows the defaults for five characters using Forever.](screenshots/06-ellesmereui-shared-profile.png)

## Compatibility and limits

- World of Warcraft Forever and Retail. Profiles are shared across characters on the same account and client. The character-selection AddOns menu stays unchanged.
- Smart Addon Manager controls which addons are enabled, not their internal settings. Enable required dependencies separately.
- You can't apply addon changes in combat. If another addon changes the selection, review the updated preview. If WoW accepts only some temporary changes, those stay temporary when you retry the rest.

[What's new in 2.0](CHANGELOG.md)
