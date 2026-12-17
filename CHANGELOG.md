# Smart Addon Manager changelog

## 2.0.1 — 2026-12-17

- **Keep Disabled** no longer asks each character on the same profile to review the same disabled installation. It doesn't turn off addons on other characters.

## 2.0.0 — 2026-12-16

**You can now turn off an addon for one character without disconnecting from your profile.** Open **Esc → AddOns** or `/sam`, uncheck it and choose **Apply & Reload**. Your saved setup stays intact.

### What's changed since 1.1.2

- **The main window opens on this character's addons.** See which choices come from your profile and preview what will change. **Restore** now updates the checkboxes so you can adjust them before applying.
- **Switch Profile previews in place.** Hover over a profile to choose which settings to include. Browse without activating, and get a warning before replacing manual edits.
- **Save individual changes.** Choose who gets each change, including edits to a profile you're previewing. Save without switching or save and activate together.
- **Manage Profiles shows who uses each setup.** Edit class and personal choices for offline alts, reset exceptions, or rename and duplicate profiles.
- **Login reviews separate new addons, profile updates and temporary changes.** Review enabled and disabled installations independently, including optional modules. Deliberate temporary changes won't trigger a restore prompt right after a reload.
- **Clearer recovery when WoW refuses changes.** Review an updated preview if addon states change. Successful temporary changes stay temporary when you retry. If WoW blocks a reload, follow the prompt to finish with `/reload`.

### For existing users

Your existing profiles and assignments carry over. **Baseline** is now called **Shared**. Choose **Shared + Class + Personal** to include all three settings. Characters from older saves may need to log in once before they appear by name.
