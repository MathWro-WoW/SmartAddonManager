local addonName, ns = ...
local title = "Smart Addon Manager"
local shell, frame, manager, loginChanges, skin, db, catalog, character, class
local edits, installed = {}, {}
local previewName, previewVariant, restoring, manualEdits
local changeRowHeight, footerHeight = 20, 72
local confirmDialog = "SMARTADDONMANAGER_CONFIRM"
local function appliedProfile()
    local applied = db.appliedProfiles and db.appliedProfiles[character]
    if applied and db.profiles[applied.name] then return applied end
end

function ns.Button(parent, text, width, onClick)
    local widget = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    widget:SetSize(width, 24)
    widget:SetText(text)
    widget:SetScript("OnClick", onClick)
    return widget
end

function ns.Dropdown(parent, width, generate, label)
    local control = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    control:SetSize(width, 24)
    if label then control:OverrideText(label) end
    control:SetupMenu(generate)
    return control
end

function ns.SkinButton(theme, control, keepKeys)
    theme.Button(control, keepKeys)
    theme.StateButtonLabel(control)
end

local dropdownKeepKeys = { "menuArrow" }

function ns.SkinDropdown(theme, control)
    if control.menuArrow then return end
    -- EUI snapshots the textures to preserve on future skin refreshes at setup.
    local arrow = control:CreateTexture(nil, "OVERLAY")
    control.menuArrow = arrow
    ns.SkinButton(theme, control, dropdownKeepKeys)
    local text = control.Text
    text:ClearAllPoints()
    text:SetPoint("LEFT", 10, 0)
    text:SetPoint("RIGHT", -28, 0)
    text:SetJustifyH("CENTER")
    arrow:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-down3.png")
    arrow:SetSize(16, 14)
    arrow:SetPoint("RIGHT", -9, 0)
    local function tint()
        arrow:SetVertexColor(theme.GetAccentColor())
    end
    tint()
    theme.OnLooksChanged(tint)
end

local function readInstalled()
    catalog = ns.ReadCatalog(character)
    installed = {}
    for name, info in pairs(catalog) do
        installed[#installed+1] = {
            name = name, info = info, sortKey = ns.PlainTitle(info.title):lower(), searchName = name:lower(),
        }
    end
    table.sort(installed, function(a, b)
        if a.sortKey == b.sortKey then return a.name < b.name end
        return a.sortKey < b.sortKey
    end)
end

local function showAddonTooltip(widget)
    local row = widget.addonRow or widget
    local entry = row:GetElementData()
    local info = entry.info
    GameTooltip:SetOwner(row, "ANCHOR_CURSOR_RIGHT", 8, 0)
    GameTooltip:SetText(info and info.title or entry.name)
    if info then
        if info.notes and info.notes ~= "" then
            GameTooltip:AddLine(info.notes, 1, 1, 1, true)
        end
        if info.title ~= entry.name then GameTooltip:AddLine(entry.name) end
    else
        GameTooltip:AddLine("Not installed. The saved choice is kept.", 1, 0.82, 0, true)
    end
    GameTooltip:Show()
end

local function hideAddonTooltip(widget)
    if GameTooltip:IsOwned(widget.addonRow or widget) then GameTooltip:Hide() end
end

function ns.BindAddonTooltip(widget)
    widget:SetScript("OnEnter", showAddonTooltip)
    widget:SetScript("OnLeave", hideAddonTooltip)
    widget:SetScript("OnHide", hideAddonTooltip)
end

local function skinRow(row)
    if not skin or row.skinned then return end
    row.skinned = true
    skin.Checkbox(row.check)
    skin.Font(row.title)
    skin.Font(row.state)
end

local function skinChangeRow(row)
    if not skin or row.skinned then return end
    row.skinned = true
    skin.Font(row.label)
end

local function skinChanges(panel)
    if not skin or not panel or panel.skinned then return end
    panel.skinned = true
    skin.Inset(panel)
    skin.Panel(panel, { inset = true })
    skin.Font(panel.heading)
    local function accentHeading()
        panel.heading:SetTextColor(skin.GetAccentColor())
    end
    accentHeading()
    skin.OnLooksChanged(accentHeading)
    skin.ScrollBar(panel.scrollBar)
    panel.list:ForEachFrame(skinChangeRow)
end

local function skinWindow()
    skin.Shell(shell, { bottomBar = footerHeight })
    skin.Inset(shell.Inset)
    skin.CloseButton(shell.CloseButton)
    skin.EditBox(frame.search)
    skin.ScrollBar(frame.scrollBar)
    for _, widget in ipairs(frame.buttons) do ns.SkinButton(skin, widget) end
    ns.SkinDropdown(skin, frame.profile)
    skin.Font(shell.TitleText)
    if manager then manager:Skin(skin) end
    skin.Font(frame.activeProfileLabel)
    skin.Font(frame.help)
    skin.Font(frame.empty)
    skin.Font(frame.summary)
    local function accentHeading()
        local r, g, b = skin.GetAccentColor()
        frame.activeProfileLabel:SetTextColor(r, g, b)
        frame.heading:SetTextColor(r, g, b)
    end
    skin.Font(frame.heading)
    accentHeading()
    skin.OnLooksChanged(accentHeading)
    frame.list:ForEachFrame(skinRow)
    skinChanges(frame.changes)
end

local function createChangesPanel(parent, width)
    local panel = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
    panel:SetWidth(width)
    panel.heading = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    panel.heading:SetPoint("TOPLEFT", 12, -10)
    panel.heading:SetText("Changes if applied")

    panel.list = CreateFrame("Frame", nil, panel, "WowScrollBoxList")
    panel.list:SetPoint("TOPLEFT", 10, -28)
    panel.list:SetPoint("BOTTOMRIGHT", -24, 9)
    panel.scrollBar = CreateFrame("EventFrame", nil, panel, "MinimalScrollBar")
    panel.scrollBar:SetPoint("TOPLEFT", panel.list, "TOPRIGHT", 3, 0)
    panel.scrollBar:SetPoint("BOTTOMLEFT", panel.list, "BOTTOMRIGHT", 3, 0)

    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(changeRowHeight)
    view:SetElementInitializer("Frame", function(row, entry)
        if not row.label then
            row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT")
            row.label:SetPoint("RIGHT")
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            row:EnableMouse(true)
            ns.BindAddonTooltip(row)
        end
        skinChangeRow(row)
        row.label:SetText((entry.added and "+ " or "- ") .. entry.label)
        local color = entry.added and GREEN_FONT_COLOR or RED_FONT_COLOR
        row.label:SetTextColor(color:GetRGB())
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(panel.list, panel.scrollBar, view)
    skinChanges(panel)
    return panel
end

local function positionChanges()
    local panel = frame.changes
    if not panel or not panel:IsShown() then return end
    panel:ClearAllPoints()
    local right = shell:GetRight()
    local rightRoom = right and UIParent:GetWidth() - right
    if rightRoom and rightRoom < panel:GetWidth() + 8 and frame:GetLeft() > rightRoom then
        panel:SetPoint("TOPRIGHT", frame, "TOPLEFT", -8, -24)
    else
        panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, -24)
    end
end

local function updateChangesPanel(panel, plan, source, keepScroll)
    local entries = {}
    local function addGroup(names, added)
        for _, name in ipairs(names) do
            local info = source[name]
            local label = ns.PlainTitle(info.title)
            entries[#entries + 1] = { name = name, info = info, label = label, sortKey = label:lower(), added = added }
        end
    end
    addGroup(plan.disable, false)
    addGroup(plan.enable, true)
    table.sort(entries, function(a, b)
        if a.added ~= b.added then return not a.added end
        if a.sortKey == b.sortKey then return a.name < b.name end
        return a.sortKey < b.sortKey
    end)

    local height = 37 + math.min(#entries, 10) * changeRowHeight
    panel:SetHeight(height)
    panel.list:SetDataProvider(CreateDataProvider(entries), keepScroll)
    return height
end

function ns.PrepareLoginChanges(plan, source)
    if not loginChanges then
        local width = 300
        loginChanges = CreateFrame("Frame", nil, UIParent)
        loginChanges:Hide()
        loginChanges:SetWidth(width)
        loginChanges.panel = createChangesPanel(loginChanges, width)
        loginChanges.panel:SetPoint("BOTTOM")
    end
    local height = updateChangesPanel(loginChanges.panel, plan, source)
    loginChanges:SetHeight(height + 8)
    return loginChanges
end

local function refreshChanges(plan)
    if db.hideChanges or #plan.enable + #plan.disable == 0 then
        if frame.changes then frame.changes:Hide() end
        return
    end
    if not frame.changes then
        frame.changes = createChangesPanel(frame, 232)
        frame.changes:SetClampedToScreen(true)
    end
    updateChangesPanel(frame.changes, plan, catalog, ScrollBoxConstants.RetainScrollPosition)
    frame.changes:Show()
    positionChanges()
end

StaticPopupDialogs[confirmDialog] = {
    text = "%s", button1 = "Continue", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, action) action() end,
}

local function confirm(text, action)
    StaticPopup_Show(confirmDialog, text, nil, action)
end

local refresh
local function initializeRow(row, entry)
    if not row.check then
        row.check = CreateFrame("CheckButton", nil, row, "MinimalCheckboxTemplate")
        row.check:SetPoint("LEFT", 5, 0)
        row.check:SetScript("OnClick", function(self)
            local data = row:GetElementData()
            local value = not not self:GetChecked()
            if value == data.info.enabled then edits[data.name] = nil else edits[data.name] = value end
            refresh(true)
        end)
        row.state = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.state:SetTextColor(0.8, 0.8, 0.8)
        row.state:SetPoint("RIGHT", -8, 0)
        row.title = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.title:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
        row.title:SetPoint("RIGHT", row.state, "LEFT", -12, 0)
        row.title:SetJustifyH("LEFT")
        row.title:SetWordWrap(false)
        row:EnableMouse(true)
        row.check.addonRow = row
        ns.BindAddonTooltip(row)
        ns.BindAddonTooltip(row.check)
    end
    skinRow(row)
    row.title:SetText(entry.info.title)
    row.check:SetChecked(entry.enabled)
    row.state:SetText(entry.state)
end

local function sourceLabel(profile, classKey, characterKey, name, className)
    local personal = profile.character[characterKey]
    if personal and personal[name] ~= nil then return "Personal" end
    local group = profile.class[classKey]
    if group and group[name] ~= nil then return className end
    return profile.base[name] and "Shared" or "Off by default"
end

local function filterInstalled(keepScroll)
    local query = frame.search:GetText():lower()
    local entries = installed
    if query ~= "" then
        entries = {}
        for _, item in ipairs(installed) do
            if item.sortKey:find(query, 1, true) or item.searchName:find(query, 1, true) then
                entries[#entries+1] = item
            end
        end
    end
    frame.list:SetDataProvider(CreateDataProvider(entries), keepScroll and ScrollBoxConstants.RetainScrollPosition or nil)
    frame.empty:SetShown(#entries == 0)
    frame.empty:SetText(query == "" and "No addons to show." or "No matching addons.")
end

refresh = function(keepScroll)
    local assigned = appliedProfile()
    local target = previewName or (assigned and assigned.name)
    local profile = db.profiles[target]
    local classKey, characterKey, saved
    local className = UnitClass("player")
    local status = "No active profile"
    if profile then
        classKey, characterKey = ns.VariantLayers(previewVariant or assigned.variant, class, character)
        saved = ns.Resolve(profile, classKey, characterKey)
        status = (previewName and "Preview: " or "Using ") .. target .. "  ·  Shared" .. (classKey and " + " .. className or "")
            .. (characterKey and " + Personal" or "")
    end
    local count, differences, localCount = 0, 0, 0
    local canRestore = false
    for _, item in ipairs(installed) do
        local name, info = item.name, item.info
        local enabled = edits[name]
        if enabled == nil then enabled = info.enabled end
        if enabled then count = count + 1 end
        local different = saved and (saved[name] == true) ~= info.enabled
        if saved and (saved[name] == true) ~= enabled then canRestore = true end
        local deliberate = different and not previewName and assigned.localChanges and assigned.localChanges[name] == info.enabled
        if different then differences = differences + 1 end
        if deliberate then localCount = localCount + 1 end
        item.enabled = enabled
        if edits[name] ~= nil then
            item.state = enabled and "Will be enabled" or "Will be disabled"
        elseif different then
            item.state = deliberate and (enabled and "Temporarily enabled" or "Temporarily disabled")
                or (enabled and "Off in profile" or "On in profile")
        elseif profile then
            item.state = sourceLabel(profile, classKey, characterKey, name, className)
        else
            item.state = ""
        end
    end
    filterInstalled(keepScroll)
    frame.heading:SetText(("Installed Addons    %d of %d selected"):format(count, #installed))
    frame.activeProfileLabel:SetText(UnitName("player") .. " — " .. className .. "    " .. status)
    local first = not next(db.profiles)
    local intro = first and not db.dismissedIntro
    frame.dismiss:SetShown(intro)
    frame.restore:SetShown(profile ~= nil)
    frame.restore:SetEnabled(canRestore)
    frame.profile:SetShown(not first)
    frame.manage:SetShown(not first)
    frame.create:SetShown(first)
    if previewName then
        local missing = 0
        for name in pairs(saved) do if not catalog[name] then missing = missing + 1 end end
        local current = assigned and ("Still using " .. assigned.name) or "No active profile"
        frame.help:SetText(current .. " until activation." .. (missing > 0 and (" Not installed: " .. missing) or ""))
    elseif intro then
        frame.help:SetText("Share an addon list across alts, then customise it by class or character.")
    elseif not assigned then
        frame.help:SetText(first and "Profiles are optional." or "Choose a saved profile or manage this character independently.")
    elseif differences == 0 then
        frame.help:SetText("Installed addons match your profile.")
    else
        local other = differences - localCount
        local localText = localCount == 1 and "1 temporary change" or localCount .. " temporary changes"
        local otherText = other == 1 and "1 other difference" or other .. " other differences"
        if localCount == 0 then
            frame.help:SetText(other == 1 and "1 difference from your profile" or other .. " differences from your profile")
        else
            frame.help:SetText(localText .. (other > 0 and "  ·  " .. otherText or ""))
        end
    end
    local plan = ns.PlanChanges(catalog, edits)
    local pending = #plan.enable + #plan.disable > 0
    if not pending and not previewName then restoring = nil end
    if previewName or restoring then manualEdits = canRestore else manualEdits = pending end
    local combat = InCombatLockdown()
    frame.apply:SetText(previewName and (pending and "Activate & Reload" or "Activate Profile") or "Apply & Reload")
    frame.apply:SetEnabled((pending and not combat) or (not pending and previewName ~= nil))
    frame.save:SetShown(not first)
    frame.save:SetEnabled(canRestore or (not previewName and (pending or differences > 0)))
    frame.discard:SetShown(pending or previewName ~= nil)
    frame.showChanges:SetText(db.hideChanges and "Show Changes" or "Hide Changes")
    if frame.appearance then frame.appearance:SetEnabled(not combat) end
    local summary = previewName and ("Activate " .. previewName .. ". ") or ""
    if pending then
        summary = summary .. ("Enable %d, disable %d. %s"):format(#plan.enable, #plan.disable,
            combat and "Unavailable in combat." or "This character only.")
    elseif previewName then
        summary = summary .. "No reload needed."
    end
    if previewName and canRestore then summary = summary .. " Edits won't change the profile." end
    frame.summary:SetText(summary)
    refreshChanges(plan)
end

function ns.RefreshMain(clearEdits)
    if clearEdits then edits, previewName, previewVariant, restoring = {}, nil, nil, nil end
    if manager then manager:Hide() end
    frame:Show()
    local previous = catalog
    readInstalled()
    -- A preview represents a complete selection, even for rows that matched live flags.
    if previewName or restoring then
        for name, info in pairs(previous) do
            if edits[name] == nil and catalog[name] and info.enabled ~= catalog[name].enabled then
                edits[name] = info.enabled
            end
        end
    end
    for name, value in pairs(edits) do
        if not catalog[name] or catalog[name].enabled == value then edits[name] = nil end
    end
    refresh()
end

local function refreshIfChanged()
    if not ns.FlagsChanged(catalog, character) then return false end
    ns.RefreshMain(false)
    frame.summary:SetText("Your addons changed. Review the updated selection.")
    return true
end

function ns.OpenCreate()
    if not refreshIfChanged() then ns.ShowCreate(edits) end
end

function ns.StageRestore()
    local assigned = appliedProfile()
    local target = previewName or assigned.name
    local saved = ns.Resolve(db.profiles[target], ns.VariantLayers(previewVariant or assigned.variant, class, character))
    restoring = not previewName
    edits = {}
    for name, info in pairs(catalog) do
        local enabled = saved[name] == true
        if enabled ~= info.enabled then edits[name] = enabled end
    end
    refresh(true)
end

local function applySelection()
    if refreshIfChanged() then return end
    local plan = ns.PlanChanges(catalog, edits)
    local reload = #plan.enable + #plan.disable > 0
    if reload then
        if InCombatLockdown() then return end
        local ok, message
        if previewName then
            ok, message = ns.Apply(plan, character)
        else
            ok, message = ns.ApplyLocal(db, character, plan)
        end
        if not ok then
            ns.RefreshMain(false)
            frame.summary:SetText(message)
            return
        end
    end
    if previewName then
        ns.TrackProfile(db, character, previewName, catalog, previewVariant)
        local tracked = db.appliedProfiles[character]
        for name, info in pairs(catalog) do
            local value = edits[name]
            if value == nil then value = info.enabled end
            if value ~= tracked.expected[name] then
                tracked.localChanges = tracked.localChanges or {}
                tracked.localChanges[name] = value
            end
        end
    end
    if not reload or not ns.RequestReload() then ns.RefreshMain(true) end
end

local function stageProfile(name, variant)
    local function stage()
        local assigned = appliedProfile()
        if assigned and assigned.name == name and (assigned.variant or "character") == variant then
            previewName, previewVariant = nil, nil
        else
            previewName, previewVariant = name, variant
        end
        ns.StageRestore()
    end
    if manualEdits then
        confirm(('Discard your pending edits and preview "%s" (%s)?'):format(name, ns.VariantLabel(variant)), stage)
    else
        stage()
    end
end

local function bulk(value)
    confirm((value and "Enable" or "Disable") .. " all managed addons, including hidden results? This replaces pending choices.", function()
        edits, restoring = {}, nil
        for name, info in pairs(catalog) do
            if info.enabled ~= value then edits[name] = value end
        end
        refresh()
    end)
end

local function manage()
    local function open()
        edits, previewName, previewVariant, restoring = {}, nil, nil, nil
        local assigned = appliedProfile()
        if not manager then
            manager = ns.CreateManager(shell, function() ns.RefreshMain(false) end)
            if skin then manager:Skin(skin) end
        end
        frame:Hide()
        manager:Open(assigned and assigned.name)
    end
    if previewName or next(edits) then confirm("Discard pending changes and manage profiles?", open) else open() end
end

local function profileMenu(_, menu)
    menu:SetScrollMode(320)
    local assigned = appliedProfile()
    local selectedName = previewName or (assigned and assigned.name)
    local selectedVariant = previewVariant or (assigned and assigned.variant) or "character"
    local names = {}
    for name in pairs(db.profiles) do names[#names+1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local selected = name == selectedName
        local submenu = menu:CreateCheckbox(name, function() return selected end, function()
            local variant = assigned and assigned.name == name and assigned.variant or "character"
            stageProfile(name, selected and selectedVariant or variant)
            return MenuResponse.CloseAll
        end)
        for _, variant in ipairs({ "base", "class", "character" }) do
            submenu:CreateCheckbox(ns.VariantLabel(variant), function()
                return selected and selectedVariant == variant
            end, function()
                stageProfile(name, variant)
                return MenuResponse.CloseAll
            end)
        end
    end
    menu:CreateDivider()
    if previewName then
        menu:CreateButton("Cancel Preview", function()
            local function cancel() ns.RefreshMain(true) end
            if manualEdits then confirm("Discard your pending edits and cancel the preview?", cancel) else cancel() end
        end)
        return
    end
    menu:CreateButton("Create Profile…", ns.OpenCreate)
    if assigned then
        menu:CreateButton("Stop Using Profile", function()
            confirm("Stop using " .. assigned.name .. "? Enabled addons will stay unchanged.", function()
                ns.TrackProfile(db, character)
                restoring = nil
                refresh(true)
            end)
        end)
    end
end

local function createWindow()
    shell = CreateFrame("Frame", "SmartAddonManagerWindow", UIParent, "BasicFrameTemplateWithInset")
    shell:Hide()
    shell:SetSize(760,560)
    shell:SetPoint("CENTER")
    shell:SetFrameStrata("HIGH")
    shell:SetClampedToScreen(true)
    shell:EnableMouse(true)
    shell:SetMovable(true)
    shell:RegisterForDrag("LeftButton")
    shell:SetScript("OnDragStart", shell.StartMoving)
    shell:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); positionChanges() end)
    shell.TitleText:SetText(title)
    tinsert(UISpecialFrames, shell:GetName())
    frame = CreateFrame("Frame", nil, shell)
    frame:SetAllPoints(shell)
    frame.buttons = {}
    local function action(label, width, anchor, x, y, callback)
        local widget = ns.Button(frame, label, width, callback)
        widget:SetPoint(anchor, x, y)
        frame.buttons[#frame.buttons+1] = widget
        return widget
    end
    local function label(font, y, right)
        local widget = frame:CreateFontString(nil, "ARTWORK", font)
        widget:SetPoint("TOPLEFT", 23, y)
        widget:SetPoint("TOPRIGHT", right, y)
        widget:SetJustifyH("LEFT")
        widget:SetWordWrap(false)
        return widget
    end
    frame.activeProfileLabel = label("GameFontNormal", -42, -322)
    frame.help = label("GameFontHighlightSmall", -68, -322)
    frame.profile = ns.Dropdown(frame, 142, profileMenu, "Switch Profile")
    frame.profile:SetPoint("TOPRIGHT", -170, -40)
    frame.manage = action("Manage Profiles", 142, "TOPRIGHT",-22,-40,manage)
    frame.create = action("Create Profile…", 142, "TOPRIGHT",-22,-40,ns.OpenCreate)
    frame.dismiss = action("Not Now", 96, "TOPRIGHT",-170,-40,function() db.dismissedIntro = true; refresh(true) end)
    frame.restore = action("Restore",142,"TOPRIGHT",-22,-70,ns.StageRestore)
    frame.heading = label("GameFontNormal",-108,-480)
    frame.showChanges = action("Show Changes",122,"TOPRIGHT",-230,-102,function()
        db.hideChanges = not db.hideChanges or nil
        refresh(true)
    end)
    if EllesmereUI and EllesmereUI.NavigateToElementSettings and C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin") then
        frame.appearance = action("Skin Settings…",119,"TOPRIGHT",-364,-102,function()
            if InCombatLockdown() then return end
            shell:Hide()
            EllesmereUI:NavigateToElementSettings("EllesmereUIBlizzardSkin", "Blizzard Window Skins", "THIRD-PARTY ADDONS", nil, addonName)
        end)
    end
    frame.search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    frame.search:SetSize(200,23)
    frame.search:SetPoint("TOPRIGHT",-22,-102)
    frame.search:HookScript("OnTextChanged",function() if shell:IsShown() then filterInstalled() end end)
    frame.empty = frame:CreateFontString(nil,"ARTWORK","GameFontHighlight")
    frame.empty:SetPoint("CENTER")
    frame.list = CreateFrame("Frame",nil,frame,"WowScrollBoxList")
    frame.list:SetPoint("TOPLEFT",20,-137)
    frame.list:SetPoint("BOTTOMRIGHT",-38,footerHeight+8)
    frame.scrollBar = CreateFrame("EventFrame",nil,frame,"MinimalScrollBar")
    frame.scrollBar:SetPoint("TOPLEFT",frame.list,"TOPRIGHT",5,-2)
    frame.scrollBar:SetPoint("BOTTOMLEFT",frame.list,"BOTTOMRIGHT",5,2)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(32)
    view:SetElementInitializer("Frame",initializeRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(frame.list, frame.scrollBar, view)
    frame.summary = label("GameFontHighlightSmall",-494,-22)
    action("Disable All",96,"BOTTOMLEFT",22,16,function() bulk(false) end)
    action("Enable All",96,"BOTTOMLEFT",124,16,function() bulk(true) end)
    frame.discard = action("Discard",85,"BOTTOMLEFT",226,16,function() ns.RefreshMain(true) end)
    frame.save = action("Save to Profile…",150,"BOTTOMRIGHT",-190,16,function()
        if not refreshIfChanged() then ns.ShowSave(edits, previewName, previewVariant) end
    end)
    frame.apply = action("Apply & Reload",160,"BOTTOMRIGHT",-22,16,applySelection)
    shell:RegisterEvent("PLAYER_REGEN_DISABLED")
    shell:RegisterEvent("PLAYER_REGEN_ENABLED")
    shell:RegisterEvent("DISPLAY_SIZE_CHANGED")
    shell:SetScript("OnEvent",function(self,event)
        if not self:IsShown() or not frame:IsShown() then return end
        if event == "DISPLAY_SIZE_CHANGED" then positionChanges() else refresh(true) end
    end)
    shell:SetScript("OnHide",function()
        frame.search:ClearFocus()
        StaticPopup_Hide(confirmDialog)
        ns.CloseDialogs()
        if manager and manager:IsShown() then
            shell:Show()
            manager:RequestClose()
        end
    end)
    if skin then skinWindow() end
end

if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(addonName, function(theme)
        skin = theme
        ns.skin = theme
        if frame then skinWindow() end
        if loginChanges then skinChanges(loginChanges.panel) end
        if ns.newAddons then ns.newAddons:Skin(skin) end
    end)
end

local function openWindow()
    character = UnitGUID("player")
    if not character then return end
    ns.DismissLoginPrompt()
    local _, token = UnitClass("player")
    class = token
    SmartAddonManagerDB = SmartAddonManagerDB or { profiles = {} }
    db = SmartAddonManagerDB
    if not shell then createWindow() end
    frame.search:SetText("")
    ns.RefreshMain(true)
    shell:Show()
    positionChanges()
end

SLASH_SMARTADDONMANAGER1 = "/sam"
SLASH_SMARTADDONMANAGER2 = "/smartaddonmanager"
SlashCmdList.SMARTADDONMANAGER = function()
    if shell and shell:IsShown() then shell:Hide(); return end
    openWindow()
end

if GameMenuFrame and GameMenuFrame.InitButtons then
    local function openFromGameMenu()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        HideUIPanel(GameMenuFrame)
        openWindow()
    end

    -- The game rebuilds and reuses these buttons whenever the pause menu opens.
    hooksecurefunc(GameMenuFrame, "InitButtons", function(menu)
        for _, item in ipairs(menu.buttons) do
            if item:GetText() == ADDONS then
                item:SetScript("OnClick", openFromGameMenu)
                return
            end
        end
    end)
end
