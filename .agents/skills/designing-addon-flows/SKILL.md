---
name: designing-addon-flows
description: Use when planning or reviewing World of Warcraft addon UX, first-run onboarding, player-facing descriptions, confusing navigation, temporary changes, shared settings, or what selecting, saving, restoring and applying should do.
---

# Designing addon flows

**Design for the player who never learns the advanced feature.** A player should be able to finish the everyday task without understanding how the addon stores its settings. Keep the power; change when the player needs to think about it.

## Find the task before proposing screens

1. Finish this sentence in player language: “When ___ happens, I want to ___ without ___.” Use an actual situation, not a feature inventory. If the request starts with managing presets, ask what someone wants to do **once**, without a preset. Infer it from the request and current entry points where possible.
2. Trace the existing clicks, writes and visible result from a familiar entry point. Identify the first decision that requires developer knowledge. Quote the confusing label, describe what a newcomer might expect, then say what actually happens. Distinguish observed behavior from a proposed change.
3. Walk three paths: first use with nothing configured, a rushed player changing one thing during play, and a returning player maintaining a setup across alts. **If hiding the advanced editor makes the basic task impossible, revisit the landing screen.** Preserve familiar game shortcuts and muscle memory. Offer optional setup after the player can already do something useful.

For feedback, lead with the failing player journey and a shorter alternative. For implementation, check the connected handlers and saved-state contract before changing semantics. Use **designing-native-addon-ui** for controls, layout, skinning and Settings versus Edit Mode.

## Make each click predictable

Start with the smallest interaction that completes the task. A reversible toggle with immediate feedback can act directly. Use staged changes when the player needs to compare, batch, or commit something costly like a reload. Don't invent a Save step for a simple toggle.

| If the player wants to… | Interaction contract |
| --- | --- |
| Try another choice | Hover reveals options. Selection updates the existing surface. On reopening, the menu marks the selection; a separate status names what's still in use until committed. |
| Undo or restore | Discard returns to the pre-edit state. Restore names its source. If an editor already previews changes, populate it and let the player adjust or discard instead of opening a second preview. |
| Keep a change | Name the destination and who inherits it. Save updates that destination; Apply changes current behavior. Label combined effects explicitly. A checkbox edit must not silently change the meaning of the primary button. |
| Edit shared rules | Separate the editing target from what's in use. Show affected characters or groups, where a value came from, and what Reset falls back to. Filter dependent choices by their parent. Never expose an internal ID as a character name. |
| Replace, delete or leave unsaved work | Explain the exact loss and audience before commitment. Offer a safe way back. Reserve dialogs for a real choice, not a second acknowledgment of an already previewed action. |

## Test the boundaries, not just the happy path

For each consequential action, state **what changes now, what persists, who is affected, and how to undo it**. Include what stays untouched. The preview must match the eventual writes, including items hidden by search. Distinguish “already matches” from “already using”; avoid unnecessary reloads.

- Define when a temporary change ends in game terms. A UI reload isn't a new play session. Preserve session choices through `/reload` without immediately asking to reverse them. At the stated boundary, expire or offer review as promised. Keep unrelated updates visible.
- Check switching targets with pending edits, canceling, reopening, an empty list, combat and partial failure. Block the restricted action, not safe browsing. Don't claim success or change the active assignment on failure.
- Red flags: a developer term in the first decision, a checkmark that contradicts the preview, a shortcut that rewrites shared defaults, or a popup asking the player to undo their last deliberate action.

## Explain the benefit

Use the same words in the addon description, first screen and action labels. Lead with the chore removed, then one example, how to start, and any important limit. Keep the storage model out of the pitch.

**Example — raid reminders:** “Silence ready-check reminders for this raid without changing your team's schedule.” Put **Mute for this raid** beside the reminder, then show **Muted until you leave the raid · Unmute**. A reload keeps it muted; leaving ends it. Editing the recurring schedule is a separate task, with the recipients shown before saving. No setup wizard, preset or confirmation is needed to mute one reminder.
