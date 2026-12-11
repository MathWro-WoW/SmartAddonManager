local addonName, ns = ...
local title = "Smart Addon Manager"
local captureDialog = "SMARTADDONMANAGER_CAPTURE"
local updateDialog = "SMARTADDONMANAGER_UPDATE_BASELINE"
local deleteDialog = "SMARTADDONMANAGER_DELETE"
local applyDialog = "SMARTADDONMANAGER_APPLY"
local discardDialog = "SMARTADDONMANAGER_DISCARD_EDITS"
local frame, skin, db, catalog, character, class, scope, profileName, currentEdits
local profileEdits = {}
local inheritChoice = ns.INHERIT
local scopeLabels = { base = "Baseline", class = "Class Overrides", character = "Character Overrides" }

local function hasEdits()
    return next(profileEdits) ~= nil
end

local function activeProfile()
    return db.profiles[profileName]
end

local function profileNames()
    local names = {}
    for name in pairs(db.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end

local function layerKey()
    if scope == "class" then return class end
    if scope == "character" then return character end
end

local function button(parent, text, width, onClick)
    local widget = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    widget:SetSize(width, 24)
    widget:SetText(text)
    widget:SetScript("OnClick", onClick)
    return widget
end

local function skinRow(row)
    if not skin or row.skinned then return end
    row.skinned = true
    skin.Checkbox(row.check)
    skin.Button(row.inherit)
    skin.Font(row.title)
    skin.Font(row.state)
end

local function skinWindow()
    skin.Shell(frame, { bottomBar = 45 })
    skin.Inset(frame.Inset)
    skin.CloseButton(frame.CloseButton)
    skin.Dropdown(frame.profile)
    skin.Dropdown(frame.scope)
    skin.EditBox(frame.search)
    skin.ScrollBar(frame.scrollBar)
    skin.Dropdown(frame.save)
    skin.Button(frame.delete)
    skin.Button(frame.apply)
    if frame.appearance then skin.Button(frame.appearance) end
    skin.Font(frame.TitleText)
    skin.Font(frame.help)
    skin.Font(frame.empty)
    skin.Font(frame.summary)
    local function accentHeading() frame.heading:SetTextColor(skin.GetAccentColor()) end
    skin.Font(frame.heading)
    accentHeading()
    skin.OnLooksChanged(accentHeading)
    frame.list:ForEachFrame(skinRow)
end

local function planMessage(plan)
    if #plan.enable == 0 and #plan.disable == 0 then
        return "No changes to installed addons."
    end
    return ("Enable %d, disable %d."):format(#plan.enable, #plan.disable)
end

local function resolveSelection(profile)
    local classLayer = scope ~= "base" and class or nil
    local characterLayer = scope == "character" and character or nil
    return ns.Resolve(profile, classLayer, characterLayer, scope, hasEdits() and profileEdits or nil), classLayer, characterLayer
end

local function refreshSummary(message, effective)
    local inCombat = InCombatLockdown()
    if frame.appearance then frame.appearance:SetEnabled(not inCombat) end
    local profile = activeProfile()
    local edited = hasEdits()
    local plan
    if edited then
        local selected = effective or resolveSelection(profile)
        plan = ns.PlanChanges(catalog, profileEdits, selected)
    elseif profile then
        plan = ns.Plan(profile, class, character, catalog)
    else
        plan = ns.PlanChanges(catalog, currentEdits)
    end
    local changes = #plan.enable + #plan.disable > 0
    local handoff = edited and not changes
    frame.apply:SetText(handoff and "Use Current Character" or "Apply & Reload")
    frame.apply:SetEnabled(handoff or (changes and not inCombat))
    if not message then
        message = "This character: " .. planMessage(plan)
        if #plan.missing > 0 then message = message .. (" Missing: %d."):format(#plan.missing) end
        if edited then message = message .. " Unsaved profile edits." end
        if changes and inCombat then message = message .. " Unavailable in combat." end
    end
    frame.summary:SetText(message)
    return plan, changes
end

local function refreshRows(keepScroll)
    local profile = activeProfile()
    local entries, seen = {}, {}
    local effective, classLayer, characterLayer
    if profile then effective, classLayer, characterLayer = resolveSelection(profile) end
    local layer = profile and ns.Layer(profile, scope, layerKey())
    local query = frame.search:GetText():lower()
    local function add(name, info)
        if seen[name] then return end
        seen[name] = true
        local label = info and info.title or name
        local sortKey = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
        if sortKey:find(query, 1, true) or name:lower():find(query, 1, true) then
            local enabled, override
            if profile then
                local choice = profileEdits[name]
                enabled = effective[name]
                override = scope ~= "base" and choice ~= inheritChoice and (choice ~= nil or layer and layer[name] ~= nil)
            else
                enabled = currentEdits[name]
                if enabled == nil then enabled = info.enabled end
            end
            entries[#entries + 1] = { name = name, label = label, sortKey = sortKey, enabled = enabled,
                override = override, missing = not info }
        end
    end
    for name, info in pairs(catalog) do add(name, info) end
    if profile then
        local function addSaved(saved)
            if saved then
                for name in pairs(saved) do add(name, catalog[name]) end
            end
        end
        addSaved(profile.base)
        addSaved(profile.class[classLayer])
        addSaved(profile.character[characterLayer])
    end
    table.sort(entries, function(a, b)
        if a.sortKey == b.sortKey then return a.name < b.name end
        return a.sortKey < b.sortKey
    end)
    frame.empty:SetShown(#entries == 0)
    frame.empty:SetText(query == "" and "No addons to show." or "No matching addons.")
    frame.list:SetDataProvider(CreateDataProvider(entries), keepScroll)
    return effective
end

local function dismissDialogs()
    StaticPopup_Hide(captureDialog)
    StaticPopup_Hide(updateDialog)
    StaticPopup_Hide(deleteDialog)
    StaticPopup_Hide(applyDialog)
    StaticPopup_Hide(discardDialog)
end

local function showSelection()
    dismissDialogs()
    local selected = activeProfile() ~= nil
    frame.profile:SetEnabled(next(db.profiles) ~= nil)
    frame.scope:SetShown(selected)
    frame.delete:SetShown(selected)
    frame.save:GenerateMenu()
    frame.help:SetText(selected and "Apply edits to this character without saving, or use Save… to update the profile."
        or "Save this character's list to a profile, or apply these changes directly.")
    frame.heading:SetText(selected and "Addons in this layer" or "Installed addons")
    refreshSummary(nil, refreshRows())
end

local function selectProfile(name, layer)
    db.selected = name
    profileName = name
    scope = layer or "base"
    frame.profile:GenerateMenu()
    frame.scope:GenerateMenu()
    showSelection()
end

local function requestSelection(name, layer)
    if name == profileName and layer == scope then return end
    if hasEdits() then
        StaticPopup_Show(discardDialog, nil, nil, { name = name, layer = layer })
    else
        selectProfile(name, layer)
    end
end

local function commitEdits(profile)
    local key = layerKey()
    for name, choice in pairs(profileEdits) do
        if choice == inheritChoice then choice = nil end
        ns.SetChoice(profile, scope, key, name, choice)
    end
end

local function discardEdits()
    profileEdits = {}
    frame.save:GenerateMenu()
    refreshRows(ScrollBoxConstants.RetainScrollPosition)
    refreshSummary()
end

local function saveEdits()
    if not hasEdits() then return end
    commitEdits(activeProfile())
    discardEdits()
end

local function stageChoice(row, choice)
    StaticPopup_Hide(applyDialog)
    local profile, name = activeProfile(), row:GetElementData().name
    if profile then
        local hadEdits = hasEdits()
        local layer = ns.Layer(profile, scope, layerKey())
        if scope == "base" and choice == false then choice = nil end
        if (layer and layer[name]) == choice then
            profileEdits[name] = nil
        else
            profileEdits[name] = choice == nil and inheritChoice or choice
        end
        if hadEdits ~= hasEdits() then frame.save:GenerateMenu() end
    elseif choice == catalog[name].enabled then
        currentEdits[name] = nil
    else
        currentEdits[name] = choice
    end
    refreshSummary(nil, refreshRows(ScrollBoxConstants.RetainScrollPosition))
end

local function initializeRow(row, entry)
    if not row.check then
        row.check = CreateFrame("CheckButton", nil, row, "MinimalCheckboxTemplate")
        row.check:SetPoint("LEFT", 5, 0)
        row.check:SetScript("OnClick", function(self) stageChoice(row, not not self:GetChecked()) end)
        row.inherit = button(row, "Inherit", 74, function() stageChoice(row, nil) end)
        row.inherit:SetPoint("RIGHT", -3, 0)
        row.state = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        row.state:SetPoint("RIGHT", -88, 0)
        row.title = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.title:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
        row.title:SetPoint("RIGHT", row.state, "LEFT", -12, 0)
        row.title:SetJustifyH("LEFT")
        row.title:SetWordWrap(false)
        row:EnableMouse(true)
        row:SetScript("OnEnter", function(self)
            local data = self:GetElementData()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(data.label)
            if data.label ~= data.name then GameTooltip:AddLine(data.name) end
            if data.missing then GameTooltip:AddLine("Not installed. The saved choice is kept.", 1, 0.82, 0, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
        row:SetScript("OnHide", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    end
    skinRow(row)
    row.title:SetText(entry.label)
    row.check:SetChecked(entry.enabled == true)
    row.check:SetEnabled(not entry.missing or entry.enabled == true)
    row.inherit:SetShown(entry.override == true)
    row.state:SetText(entry.missing and "Not installed" or (scope ~= "base" and not entry.override and "Inherited" or ""))
end

StaticPopupDialogs[discardDialog] = {
    text = "Discard unsaved edits to this layer and switch?",
    button1 = "Discard Edits", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, target)
        profileEdits = {}
        selectProfile(target.name, target.layer)
    end,
}

local function confirmSaveAs()
    local text = activeProfile() and "Save a new copy of this profile, including your edits to the selected layer:"
        or "Save the Current Character list, including unapplied checkbox changes, as a new profile:"
    StaticPopup_Show(captureDialog, text)
end

StaticPopupDialogs[captureDialog] = {
    text = "%s",
    button1 = SAVE, button2 = CANCEL, hasEditBox = true, maxLetters = 40,
    timeout = 0, whileDead = true, hideOnEscape = true,
    OnShow = function(self)
        self:GetEditBox():SetText("")
        self:GetEditBox():SetFocus()
        self:GetButton1():Disable()
    end,
    EditBoxOnTextChanged = function(edit)
        edit:GetParent():GetButton1():SetEnabled(ns.ProfileName(db.profiles, edit:GetText()) ~= nil)
    end,
    EditBoxOnEnterPressed = function(edit)
        local save = edit:GetParent():GetButton1()
        if save:IsEnabled() then save:Click() end
    end,
    EditBoxOnEscapePressed = function() StaticPopup_Hide(captureDialog) end,
    OnAccept = function(self)
        local profile = activeProfile()
        local input = self:GetEditBox():GetText()
        local name
        if profile then
            name = ns.CopyProfile(db.profiles, input, profile)
            if name then commitEdits(db.profiles[name]) end
        else
            catalog = ns.ReadCatalog(character)
            name = ns.Capture(db.profiles, input, catalog, currentEdits)
        end
        if name then
            profileEdits = {}
            selectProfile(name, scope)
        end
    end,
}

StaticPopupDialogs[updateDialog] = {
    text = 'Replace the installed addon choices in "%s" with the Current Character list, including unapplied checkbox changes?\n\nClass and character overrides and choices for unavailable addons will be kept.',
    button1 = "Replace Baseline", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, target)
        local profile = db.profiles[target.name]
        if not profile or profile ~= target.profile then return end
        catalog = ns.ReadCatalog(character)
        ns.UpdateBaseline(profile, catalog, currentEdits)
        selectProfile(target.name)
    end,
}

StaticPopupDialogs[deleteDialog] = {
    text = 'Delete "%s" and all of its class and character overrides? This will not change enabled addons.',
    button1 = DELETE, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, name)
        db.profiles[name] = nil
        profileEdits = {}
        selectProfile(nil)
    end,
}

StaticPopupDialogs[applyDialog] = {
    text = "%s", button1 = "Apply & Reload", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, request)
        local ok, message = ns.Apply(request.plan, character)
        if ok then
            if request.oneOff then db.selected = nil end
            ReloadUI()
        else
            catalog = ns.ReadCatalog(character)
            refreshSummary(message)
        end
    end,
}

local function confirmApply()
    catalog = ns.ReadCatalog(character)
    local plan, changes = refreshSummary()
    if not changes then
        if hasEdits() then
            profileEdits, currentEdits = {}, {}
            selectProfile(nil)
        end
        return
    end
    if InCombatLockdown() then return end

    local oneOff = hasEdits() or not profileName
    local target = oneOff and "these addon changes" or ('profile "%s"'):format(profileName)
    local text = ("Apply %s to this character and reload the UI?\n\n%s"):format(target, planMessage(plan))
    if oneOff then
        text = text .. "\n\nThe manager will return to Current Character. Saved profiles won't change."
    else
        text = text .. " Required dependencies can override an exclusion."
    end
    if #plan.missing > 0 then
        local list = table.concat(plan.missing, ", ", 1, math.min(5, #plan.missing))
        if #plan.missing > 5 then list = list .. (" and %d more"):format(#plan.missing - 5) end
        text = text .. "\n\nNot installed (saved choices are kept): " .. list
    end
    StaticPopup_Show(applyDialog, text, nil, { plan = plan, oneOff = oneOff })
end

local function createWindow()
    frame = CreateFrame("Frame", "SmartAddonManagerWindow", UIParent, "BasicFrameTemplateWithInset")
    frame:Hide()
    frame:SetSize(650, 540)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.TitleText:SetText(title)
    tinsert(UISpecialFrames, frame:GetName())

    local function dropdown(x, y, width, generate)
        local control = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
        control:SetPoint("TOPLEFT", x, y)
        control:SetWidth(width)
        control:SetupMenu(generate)
        return control
    end
    frame.profile = dropdown(22, -42, 225, function(_, menu)
        menu:SetScrollMode(320)
        local function selected(value) return value == profileName end
        local function pickProfile(value) requestSelection(value, "base") end
        menu:CreateRadio("Current Character", selected, pickProfile)
        for _, name in ipairs(profileNames()) do
            menu:CreateRadio(name, selected, pickProfile, name)
        end
    end)
    frame.profile:SetDefaultText("Current Character")
    frame.save = dropdown(257, -42, 155, function(_, menu)
        menu:SetScrollMode(320)
        if profileName then
            menu:CreateButton("Save " .. scopeLabels[scope], saveEdits):SetEnabled(hasEdits())
            menu:CreateButton("Save as New Profile…", confirmSaveAs)
            menu:CreateButton("Discard Unsaved Edits", discardEdits):SetEnabled(hasEdits())
            return
        end
        menu:CreateButton("Save as New Profile…", confirmSaveAs)
        if next(db.profiles) then
            menu:CreateTitle("Replace Baseline")
            local function confirmUpdate(name)
                StaticPopup_Show(updateDialog, name, nil, { name = name, profile = db.profiles[name] })
            end
            for _, name in ipairs(profileNames()) do menu:CreateButton(name, confirmUpdate, name) end
        end
    end)
    frame.save:SetDefaultText("Save…")
    frame.delete = button(frame, DELETE, 76, function() StaticPopup_Show(deleteDialog, profileName, nil, profileName) end)
    frame.delete:SetPoint("LEFT", frame.save, "RIGHT", 6, 0)
    if EllesmereUI and EllesmereUI.RegisterSkin and EllesmereUI.NavigateToElementSettings
        and C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin") then
        frame.appearance = button(frame, "Skin Settings…", 119, function()
            if InCombatLockdown() then return end
            frame:Hide()
            EllesmereUI:NavigateToElementSettings("EllesmereUIBlizzardSkin", "Blizzard Window Skins", "THIRD-PARTY ADDONS", nil, addonName)
        end)
        frame.appearance:SetPoint("TOPRIGHT", -22, -42)
    end
    frame.scope = dropdown(22, -77, 225, function(_, menu)
        local function selected(value) return scope == value end
        local function selectLayer(value) requestSelection(profileName, value) end
        menu:CreateRadio("Baseline", selected, selectLayer, "base")
        menu:CreateRadio("Class: " .. UnitClass("player"), selected, selectLayer, "class")
        menu:CreateRadio("Character: " .. UnitName("player"), selected, selectLayer, "character")
    end)
    frame.search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    frame.search:SetSize(183, 23)
    frame.search:SetPoint("TOPRIGHT", -22, -77)
    frame.search:HookScript("OnTextChanged", function()
        if frame:IsShown() then refreshRows() end
    end)

    frame.help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    frame.help:SetPoint("TOPLEFT", 22, -110)
    frame.heading = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.heading:SetPoint("TOPLEFT", 25, -140)
    frame.empty = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.empty:SetPoint("CENTER")
    frame.list = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    frame.list:SetPoint("TOPLEFT", 20, -159)
    frame.list:SetPoint("BOTTOMRIGHT", -38, 53)
    frame.scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    frame.scrollBar:SetPoint("TOPLEFT", frame.list, "TOPRIGHT", 5, -2)
    frame.scrollBar:SetPoint("BOTTOMLEFT", frame.list, "BOTTOMRIGHT", 5, 2)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(28)
    view:SetElementInitializer("Frame", initializeRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(frame.list, frame.scrollBar, view)

    frame.apply = button(frame, "Apply & Reload", 155, confirmApply)
    frame.apply:SetPoint("BOTTOMRIGHT", -22, 16)
    frame.summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    frame.summary:SetPoint("LEFT", frame, "BOTTOMLEFT", 22, 28)
    frame.summary:SetPoint("RIGHT", frame.apply, "LEFT", -8, 0)
    frame.summary:SetJustifyH("LEFT")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent", function(self)
        if self:IsShown() then refreshSummary() end
    end)
    frame:SetScript("OnHide", function()
        frame.search:ClearFocus()
        dismissDialogs()
    end)
    if skin then skinWindow() end
end

if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(addonName, function(theme)
        skin = theme
        if frame then skinWindow() end
    end)
end

local function openWindow(fromGameMenu)
    character = UnitGUID("player")
    if not character then return end
    class = select(2, UnitClass("player"))
    SmartAddonManagerDB = SmartAddonManagerDB or { profiles = {} }
    db = SmartAddonManagerDB
    catalog = ns.ReadCatalog(character)
    if not hasEdits() then
        profileName = not fromGameMenu and db.selected or nil
        scope = "base"
        currentEdits = {}
    end
    if not frame then createWindow() end
    frame.search:SetText("")
    frame:Show()
    frame.profile:GenerateMenu()
    frame.scope:GenerateMenu()
    showSelection()
end

SLASH_SMARTADDONMANAGER1 = "/sam"
SLASH_SMARTADDONMANAGER2 = "/smartaddonmanager"
SlashCmdList.SMARTADDONMANAGER = function()
    if frame and frame:IsShown() then frame:Hide(); return end
    openWindow(false)
end

if GameMenuFrame and GameMenuFrame.InitButtons then
    local function openFromGameMenu()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        HideUIPanel(GameMenuFrame)
        openWindow(true)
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
