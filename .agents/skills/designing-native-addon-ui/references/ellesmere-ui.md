# EllesmereUI integration for WoW addons

Here **EUI means EllesmereUI, not ElvUI**. Confirm the provider from the TOC and installed addons. Read the installed `EllesmereUI/SKINNING_API.md` first. Compare its public primitives with the rendered widget; EUI's own options panel is not the third-party API. Don't call private window-engine functions or read theme settings directly.

## Build native first, paint second

Append `EllesmereUI` to the TOC's `## OptionalDeps` without dropping other entries. Register once under the addon folder name. The callback may run before a lazy window exists or immediately on late registration. If skinning is absent or disabled for this addon, the same native controls and handlers must work without the callback.

```lua
local addonName, ns = ...
local skin, window

local function paint()
    if not skin or not window then return end
    skin.Shell(window)
    skin.CloseButton(window.CloseButton)
    skin.Button(window.apply)
    skin.StateButtonLabel(window.apply)
end

-- Call after the native window and its children are fully initialized.
function ns.WindowReady(frame)
    window = frame
    paint()
end

if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(addonName, function(S)
        skin = S
        paint()
    end)
end
```

Adapt the fields to the actual frame. Keep the provider in scope for later dialogs and row factories. Skin existing children when the callback arrives and new children as they are created. Don't force lazy views to open at login.

| Addon-owned surface | Use |
| --- | --- |
| Main window | `S.Shell(frame, { bottomBar = footerHeight })` for a real footer; `S.Inset` for template inset art, `S.CloseButton` for the X. |
| Secondary panel | `S.Panel(panel, { inset = true })` for a recessed group. Separate list headings with spacing or a quiet divider. Don't stack backdrops. |
| Actions and text | `S.Button` plus `S.StateButtonLabel` for enabled/disabled contrast. `S.Font` for static labels; use `S.White` for color only when preserving multilingual player-name fonts. |
| Input and scrolling | `S.EditBox`, `S.Checkbox`, `S.ScrollBar`. Keep filtering, scrolling and selection native. Leave shared Blizzard Settings rows and game-owned popup buttons alone. |
| Selectors | `S.Dropdown` by default. Check its actual arrow before assuming it matches EUI's options panel. |

## One dropdown treatment across views

Use one native `WowStyle1DropdownTemplate` constructor with `SetupMenu`. Use `OverrideText` for fixed action labels only; let value selectors reflect the chosen item. Keep native flyouts and checkmarks. Reopening should mark the previewed parent and child, falling back to the active choice after Discard.

If the stock skin gives a boxed gold arrow where the design calls for an accent chevron, use **one** alternate paint path, not `S.Dropdown` followed by `S.Button`. The following takes a verified white, downward-facing texture. `Interface/AddOns/EllesmereUI/media/icons/eui-arrow-down3.png` is an example from one installation, **not a public asset contract**. Pass nil if availability isn't established; never depend on that private path for basic functionality.

```lua
local keepKeys = { "menuArrow" }
local function paintDropdown(S, control, arrowPath)
    if control.menuArrow then return end
    if not arrowPath then return S.Dropdown(control) end
    local arrow = control:CreateTexture(nil, "OVERLAY")
    control.menuArrow = arrow
    S.Button(control, keepKeys)
    S.StateButtonLabel(control)
    local text = control.Text
    text:ClearAllPoints()
    text:SetPoint("LEFT", 10, 0)
    text:SetPoint("RIGHT", -28, 0)
    text:SetJustifyH("CENTER")
    arrow:SetTexture(arrowPath)
    arrow:SetSize(16, 14)
    arrow:SetPoint("RIGHT", -9, 0)
    local function tint()
        arrow:SetVertexColor(S.GetAccentColor())
    end
    tint()
    S.OnLooksChanged(tint)
end
```

Choose the path before first skinning. The named texture must exist **before** `S.Button` captures `keepKeys` or repainting can fade it. These dimensions are a starting point for a 24-high control, not universal constants. Check the visible glyph, transparent padding, long labels and disabled contrast at player scale. Register callbacks once per persistent control, never on every menu open.

## Tabs and recycled lists

Skin each actual tab button with `S.Tab`. For addon-managed navigation, update the native tab and content from the accepted target first. Then synchronize every underline, including on initial skinning, programmatic navigation and canceled transitions:

```lua
local function syncTabs(S, buttonsByID, acceptedID)
    if not S or not S.SetTabSelection then return end
    for id, button in pairs(buttonsByID) do
        S.SetTabSelection(button, id == acceptedID)
    end
end
```

Key the map by real tab IDs, not display order. `SetTabSelection` is visual only; `nil` as its second argument hands selection back to the native tab. Cancel keeps the old target and draft. Never drive navigation from the painted underline.

For rows, bind the name and secondary text before decoration. Reuse the existing hover texture with a faint neutral fill. Keep persistent selection separate: low-opacity accent background plus a solid leading stripe behind readable text. Reset both on every rebind, including unselected rows. Repaint visible accents from `S.GetAccentColor()` in one list-level `S.OnLooksChanged` callback; read the current accent on future binds. Don't capture a recycled row's old item in a theme callback. EUI already repaints its own primitives.

## In-game acceptance

- Compare EUI absent, installed but skinning disabled, and enabled. Reload between configurations. The same actions and selection must work in each.
- Exercise skin before first open and skin after construction. Open every lazy dialog, scroll past the first pool of rows, reopen and filter. For blank clickable rows, inspect the first Lua error and text binding before adjusting layout.
- Change accent live with the window open. Check one arrow per selector, readable labels, selected stripe, hover and active underline. Reopen a hidden view and check its colors too.
- Cancel a dirty tab change, then accept it. Check content, draft and underline together. Exercise disabled actions and long localized names. A Lua harness can verify callback order and state, not artwork, clipping or taint.
