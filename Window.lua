local addonName, ns = ...
local title = "Smart Addon Manager"
local captureDialog = "SMARTADDONMANAGER_CAPTURE"
local updateDialog = "SMARTADDONMANAGER_UPDATE_BASELINE"
local deleteDialog = "SMARTADDONMANAGER_DELETE"
local applyDialog = "SMARTADDONMANAGER_APPLY"
local discardDialog = "SMARTADDONMANAGER_DISCARD_EDITS"
local frame, loginChanges, skin, db, catalog, character, class, scope, profileName, currentEdits
local className, characterName, otherClass, otherClasses
local rowChoices, rowRequiredBy
local profileEdits = {}
local inheritChoice = ns.INHERIT
local changeRowHeight = 20
local footerHeight = 65

local function hasEdits()
    return next(profileEdits) ~= nil
end

local function viewedProfile()
    return db.profiles[profileName]
end

local function appliedProfile()
    local applied = db.appliedProfiles and db.appliedProfiles[character]
    if applied and db.profiles[applied.name] then return applied end
end

local function layerLabel(layer, selectedClass)
    if layer == "class" then return "Class: " .. (selectedClass and selectedClass.name or className) end
    if layer == "character" then return "Character: " .. characterName end
    return "Baseline"
end

local function changesInheritedChoices(layer, base, classOverrides)
    if not layer then return false end
    for addon, enabled in pairs(layer) do
        local inherited = classOverrides and classOverrides[addon]
        if inherited == nil then inherited = base[addon] end
        if enabled ~= (inherited == true) then return true end
    end
    return false
end

local function appliedProfileLabel(applied)
    if not applied then return "Active profile: None" end
    local profile = db.profiles[applied.name]
    local classLayer, characterLayer = ns.VariantLayers(applied.variant, class, character)
    local classOverrides = ns.Layer(profile, "class", classLayer)
    local characterOverrides = ns.Layer(profile, "character", characterLayer)
    local label = "Active profile: " .. applied.name .. " — " .. layerLabel("base")
    if changesInheritedChoices(classOverrides, profile.base) then label = label .. " + " .. layerLabel("class") end
    if changesInheritedChoices(characterOverrides, profile.base, classOverrides) then
        label = label .. " + " .. layerLabel("character")
    end
    return label
end

local function profileNames()
    local names = {}
    for name in pairs(db.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end

local function collectOtherClasses()
    local choices = {}
    for _, id in ipairs(C_SpecializationInfo.GetAllClassIDs()) do
        local name, token = GetClassInfo(id)
        if name and token and token ~= class then
            choices[#choices + 1] = { name = name, token = token }
        end
    end
    table.sort(choices, function(a, b) return a.name < b.name end)
    return choices
end

local function layerKey()
    if scope == "class" then return otherClass and otherClass.token or class end
    if scope == "character" then return character end
end

local function button(parent, text, width, onClick)
    local widget = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    widget:SetSize(width, 24)
    widget:SetText(text)
    widget:SetScript("OnClick", onClick)
    return widget
end

local function plainTitle(label)
    return label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", "")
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
        if entry.requiredBy then
            GameTooltip:AddLine(("Required by %s when applying this profile, even if its checkbox is off."):format(entry.requiredBy),
                1, 0.82, 0, true)
        end
    else
        GameTooltip:AddLine("Not installed. The saved choice is kept.", 1, 0.82, 0, true)
    end
    GameTooltip:Show()
end

local function hideAddonTooltip(widget)
    if GameTooltip:IsOwned(widget.addonRow or widget) then GameTooltip:Hide() end
end

local function bindAddonTooltip(widget)
    widget:SetScript("OnEnter", showAddonTooltip)
    widget:SetScript("OnLeave", hideAddonTooltip)
    widget:SetScript("OnHide", hideAddonTooltip)
end

local function skinRow(row)
    if not skin or row.skinned then return end
    row.skinned = true
    skin.Checkbox(row.check)
    skin.Button(row.inherit)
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
    skin.Shell(frame, { bottomBar = footerHeight })
    skin.Inset(frame.Inset)
    skin.CloseButton(frame.CloseButton)
    skin.Dropdown(frame.profile)
    skin.Dropdown(frame.scope)
    skin.EditBox(frame.search)
    skin.Checkbox(frame.showChanges)
    skin.Font(frame.showChanges.Text)
    skin.ScrollBar(frame.scrollBar)
    skin.Dropdown(frame.save)
    skin.Button(frame.delete)
    skin.Button(frame.disableAll)
    skin.Button(frame.enableAll)
    skin.Button(frame.apply)
    if frame.appearance then skin.Button(frame.appearance) end
    skin.Font(frame.TitleText)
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
            bindAddonTooltip(row)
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
    local right = frame:GetRight()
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
            local label = plainTitle(info.title)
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

    panel:SetHeight(37 + math.min(#entries, 10) * changeRowHeight)
    panel.list:SetDataProvider(CreateDataProvider(entries), keepScroll)
end

function ns.PrepareLoginChanges(plan, source)
    if not loginChanges then
        loginChanges = createChangesPanel(UIParent, 300)
        loginChanges:Hide()
    end
    updateChangesPanel(loginChanges, plan, source)
    return loginChanges
end

local function refreshChanges(plan, draft)
    if db.hideChanges or not plan or #plan.enable + #plan.disable == 0 then
        if frame.changes then frame.changes:Hide() end
        return
    end

    local panel = frame.changes
    local keepScroll = panel and panel:IsShown() and ScrollBoxConstants.RetainScrollPosition
    if not panel then
        panel = createChangesPanel(frame, 232)
        panel:SetClampedToScreen(true)
        frame.changes = panel
    end
    panel.heading:SetText(draft and "Profile draft preview" or "Changes if applied")
    updateChangesPanel(panel, plan, catalog, keepScroll)
    panel:Show()
    positionChanges()
end

local function planMessage(plan)
    if #plan.enable == 0 and #plan.disable == 0 then
        return "No changes to installed addons."
    end
    return ("Enable %d, disable %d."):format(#plan.enable, #plan.disable)
end

local function selectionLayers()
    return ns.VariantLayers(scope, otherClass and otherClass.token or class, character)
end

local function resolveSelection(profile)
    local classLayer, characterLayer = selectionLayers()
    return ns.Resolve(profile, classLayer, characterLayer, scope, hasEdits() and profileEdits or nil)
end

local function refreshSummary(message, effective, profilePlan)
    local inCombat = InCombatLockdown()
    if frame.appearance then frame.appearance:SetEnabled(not inCombat) end
    local profile = viewedProfile()
    local edited = hasEdits()
    local applied = appliedProfile()
    frame.activeProfileLabel:SetText(appliedProfileLabel(applied))
    if otherClass then
        frame.help:SetText("Use Save… to update this class without changing this character's addons.")
        frame.apply:SetText("Apply & Reload")
        frame.apply:SetEnabled(false)
        frame.summary:SetText(edited and "Unsaved class overrides." or "Editing a different class.")
        refreshChanges()
        return
    end

    local plan
    if edited then
        effective = effective or resolveSelection(profile)
        plan = ns.PlanChanges(catalog, profileEdits, effective)
    elseif profile then
        plan = profilePlan or ns.PlanResolved(resolveSelection(profile), catalog)
    else
        plan = ns.PlanChanges(catalog, currentEdits)
    end
    local changes = #plan.enable + #plan.disable > 0
    local handoff = edited and not changes
    local useProfile = profile and not edited and not changes
        and (not applied or applied.name ~= profileName or (applied.variant or "character") ~= scope)
    if profile then
        frame.help:SetText(edited and "Apply edits without saving, or use Save… to update this layer."
            or "Apply uses the selected variant. Save… updates only this layer.")
    else
        frame.help:SetText("Save this character's list to a profile, or apply these changes directly.")
    end
    frame.apply:SetText(handoff and "Use Current Character" or useProfile and "Use Profile" or "Apply & Reload")
    frame.apply:SetEnabled(handoff or useProfile or (changes and not inCombat))
    if not message then
        message = (edited and "One-off apply: " or "This character: ") .. planMessage(plan)
        if #plan.missing > 0 then message = message .. (" Missing: %d."):format(#plan.missing) end
        if edited then message = message .. " Unsaved profile edits." end
        if changes and inCombat then message = message .. " Unavailable in combat." end
    end
    frame.summary:SetText(message)
    local preview = edited and not db.hideChanges and (profilePlan or ns.PlanResolved(effective, catalog)) or plan
    refreshChanges(preview, edited)
    return plan, changes, useProfile
end

local function refreshRows(keepScroll)
    local profile = viewedProfile()
    local entries, seen = {}, {}
    local classLayer, characterLayer = selectionLayers()
    local layer = profile and ns.Layer(profile, scope, layerKey())
    local query = frame.search:GetText():lower()
    local function add(name, info)
        if seen[name] then return end
        seen[name] = true
        local label = info and info.title or name
        local sortKey = plainTitle(label):lower()
        if sortKey:find(query, 1, true) or name:lower():find(query, 1, true) then
            local enabled, override
            if profile then
                local choice = profileEdits[name]
                enabled = rowChoices[name]
                override = scope ~= "base" and choice ~= inheritChoice and (choice ~= nil or layer and layer[name] ~= nil)
            else
                enabled = currentEdits[name]
                if enabled == nil then enabled = info.enabled end
            end
            local requiredBy = rowRequiredBy and rowRequiredBy[name]
            entries[#entries + 1] = { name = name, info = info, label = label, sortKey = sortKey, enabled = enabled,
                override = override, missing = not info, requiredBy = requiredBy and catalog[requiredBy].title }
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
        local aOverride, bOverride = a.override == true, b.override == true
        if aOverride ~= bOverride then return aOverride end
        if a.sortKey == b.sortKey then return a.name < b.name end
        return a.sortKey < b.sortKey
    end)
    frame.empty:SetShown(#entries == 0)
    frame.empty:SetText(query == "" and "No addons to show." or "No matching addons.")
    frame.list:SetDataProvider(CreateDataProvider(entries), keepScroll)
end

local function refreshEditor(keepScroll, message)
    local profile = viewedProfile()
    local plan
    rowChoices, rowRequiredBy = nil, nil
    if profile then
        rowChoices = resolveSelection(profile)
        plan, rowRequiredBy = ns.PlanResolved(rowChoices, catalog, true)
    end
    refreshRows(keepScroll)
    refreshSummary(message, rowChoices, plan)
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
    local selected = viewedProfile() ~= nil
    frame.profile:SetEnabled(next(db.profiles) ~= nil)
    frame.scope:SetShown(selected)
    frame.delete:SetShown(selected)
    frame.save:GenerateMenu()
    frame.heading:SetText(selected and "Viewing layer: " .. layerLabel(scope, otherClass) or "Installed addons")
    refreshEditor()
end

local function selectProfile(name, layer, selectedClass)
    profileName = name
    scope = layer or "base"
    otherClass = selectedClass
    local applied = appliedProfile()
    if not otherClass and applied and applied.name == name then applied.viewLayer = scope end
    frame.profile:GenerateMenu()
    frame.scope:GenerateMenu()
    showSelection()
end

local function requestSelection(name, layer, selectedClass)
    if name == profileName and layer == scope and selectedClass == otherClass then return end
    if hasEdits() then
        StaticPopup_Show(discardDialog, nil, nil, { name = name, layer = layer, selectedClass = selectedClass })
    else
        selectProfile(name, layer, selectedClass)
    end
end

local function stageBulk(enabled)
    catalog = ns.ReadCatalog(character)
    for name in pairs(currentEdits) do currentEdits[name] = nil end
    for name, info in pairs(catalog) do
        if info.enabled ~= enabled then currentEdits[name] = enabled end
    end
    selectProfile(nil)
end

local function requestBulk(enabled)
    if hasEdits() then
        StaticPopup_Show(discardDialog, nil, nil, { bulkState = enabled })
    else
        stageBulk(enabled)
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
    refreshEditor(ScrollBoxConstants.RetainScrollPosition)
end

local function saveEdits()
    if not hasEdits() then return end
    commitEdits(viewedProfile())
    discardEdits()
end

local function saveCurrentClassEdits(name)
    local profile = db.profiles[name]
    if profileName or not profile or not next(currentEdits) then return end
    for addon, choice in pairs(currentEdits) do
        ns.SetChoice(profile, "class", class, addon, choice)
    end
    refreshSummary(("Saved edits to %s — %s."):format(name, layerLabel("class")))
end

local function stageChoice(row, choice)
    StaticPopup_Hide(applyDialog)
    local profile, name = viewedProfile(), row:GetElementData().name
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
    else
        local wasClean = next(currentEdits) == nil
        if choice == catalog[name].enabled then
            currentEdits[name] = nil
        else
            currentEdits[name] = choice
        end
        if wasClean ~= (next(currentEdits) == nil) then frame.save:GenerateMenu() end
    end
    refreshEditor(ScrollBoxConstants.RetainScrollPosition)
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
        row.check.addonRow = row
        bindAddonTooltip(row)
        bindAddonTooltip(row.check)
    end
    skinRow(row)
    row.title:SetText(entry.label)
    row.check:SetChecked(entry.enabled == true)
    row.check:SetEnabled(not entry.missing or entry.enabled == true)
    row.inherit:SetShown(entry.override == true)
    local state = ""
    if entry.missing then
        state = "Not installed"
    elseif entry.requiredBy then
        state = "Required on apply"
    elseif entry.override then
        state = entry.enabled and "Enabled here" or "Disabled here"
    elseif scope ~= "base" then
        state = "Inherited"
    end
    row.state:SetText(state)
end

StaticPopupDialogs[discardDialog] = {
    text = "Discard unsaved edits to this layer and switch?",
    button1 = "Discard Edits", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, target)
        profileEdits = {}
        if target.bulkState ~= nil then
            stageBulk(target.bulkState)
        else
            selectProfile(target.name, target.layer, target.selectedClass)
        end
    end,
}

local function confirmSaveAs()
    local text = viewedProfile() and "Save a new copy of this profile, including your edits to the selected layer:"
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
        local profile = viewedProfile()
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
            selectProfile(name, scope, otherClass)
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
        if db.appliedProfiles then
            for guid, tracked in pairs(db.appliedProfiles) do
                if tracked.name == name then ns.TrackProfile(db, guid) end
            end
        end
        profileEdits = {}
        selectProfile(nil)
    end,
}

StaticPopupDialogs[applyDialog] = {
    text = "%s", button1 = "Apply & Reload", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, request)
        if otherClass then return end
        local ok, message = ns.Apply(request.plan, character)
        if ok then
            ns.TrackProfile(db, character, request.name, catalog, request.variant)
            ReloadUI()
        else
            catalog = ns.ReadCatalog(character)
            refreshEditor(ScrollBoxConstants.RetainScrollPosition, message)
        end
    end,
}

local function confirmApply()
    if otherClass then return end
    catalog = ns.ReadCatalog(character)
    local plan, changes, useProfile = refreshSummary()
    if not changes then
        if hasEdits() then
            ns.TrackProfile(db, character)
            profileEdits, currentEdits = {}, {}
            selectProfile(nil)
        elseif useProfile then
            ns.TrackProfile(db, character, profileName, catalog, scope)
            refreshSummary(("Now using %s (%s)."):format(profileName, ns.VariantLabel(scope)))
        end
        return
    end
    if InCombatLockdown() then return end

    local oneOff = hasEdits() or not profileName
    local target = hasEdits() and "only your edited addon choices" or oneOff and "these addon changes"
        or ('profile "%s" (%s)'):format(profileName, ns.VariantLabel(scope))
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
    StaticPopup_Show(applyDialog, text, nil, { plan = plan, name = not oneOff and profileName or nil, variant = scope })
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
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        positionChanges()
    end)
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
        local function pickProfile(value)
            local applied = appliedProfile()
            local remembered = applied and applied.name == value and (applied.viewLayer or applied.variant)
            requestSelection(value, value and (remembered or "character") or "base")
        end
        menu:CreateRadio("Current Character", selected, pickProfile)
        for _, name in ipairs(profileNames()) do
            menu:CreateRadio(name, selected, pickProfile, name)
        end
    end)
    frame.profile:SetDefaultText("Current Character")
    frame.save = dropdown(257, -42, 155, function(_, menu)
        menu:SetScrollMode(320)
        if profileName then
            menu:CreateTitle(profileName)
            local target = scope == "class" and ((otherClass and otherClass.name or className) .. " Overrides")
                or scope == "character" and (characterName .. " Overrides") or "Baseline"
            menu:CreateButton("Save " .. target, saveEdits):SetEnabled(hasEdits())
            menu:CreateButton("Save as New Profile…", confirmSaveAs)
            menu:CreateButton("Discard Unsaved Edits", discardEdits):SetEnabled(hasEdits())
            return
        end
        menu:CreateTitle("Current Character")
        menu:CreateButton("Save as New Profile…", confirmSaveAs)
        if next(db.profiles) then
            local names = profileNames()
            local classMenu = menu:CreateButton("Save edits to " .. className .. " overrides")
            classMenu:SetEnabled(next(currentEdits) ~= nil)
            for _, name in ipairs(names) do classMenu:CreateButton(name, saveCurrentClassEdits, name) end
            menu:CreateTitle("Replace Baseline")
            local function confirmUpdate(name)
                StaticPopup_Show(updateDialog, name, nil, { name = name, profile = db.profiles[name] })
            end
            for _, name in ipairs(names) do menu:CreateButton(name, confirmUpdate, name) end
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
        local function selected(value) return not otherClass and scope == value end
        local function selectLayer(value) requestSelection(profileName, value) end
        menu:CreateRadio(layerLabel("base"), selected, selectLayer, "base")
        menu:CreateRadio(layerLabel("class"), selected, selectLayer, "class")
        menu:CreateRadio(layerLabel("character"), selected, selectLayer, "character")
        otherClasses = otherClasses or collectOtherClasses()
        if #otherClasses > 0 then
            local submenu = menu:CreateButton("Other Classes…")
            local function classSelected(value) return otherClass == value end
            local function selectClass(value) requestSelection(profileName, "class", value) end
            for _, choice in ipairs(otherClasses) do
                submenu:CreateRadio(layerLabel("class", choice), classSelected, selectClass, choice)
            end
        end
    end)
    frame.scope:EnableRegenerateOnResponse()
    frame.showChanges = CreateFrame("CheckButton", nil, frame, "CheckboxWithLabelTemplate")
    frame.showChanges:SetPoint("TOPLEFT", 257, -75)
    frame.showChanges.Text:SetText("Show changes")
    frame.showChanges:SetHitRectInsets(0, -90, 0, 0)
    frame.showChanges:SetChecked(not db.hideChanges)
    frame.showChanges:SetScript("OnClick", function(self)
        db.hideChanges = not self:GetChecked() or nil
        refreshSummary()
    end)
    frame.search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    frame.search:SetSize(183, 23)
    frame.search:SetPoint("TOPRIGHT", -22, -77)
    frame.search:HookScript("OnTextChanged", function()
        if frame:IsShown() then refreshRows() end
    end)

    frame.activeProfileLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.activeProfileLabel:SetPoint("TOPLEFT", 22, -110)
    frame.activeProfileLabel:SetPoint("TOPRIGHT", -22, -110)
    frame.activeProfileLabel:SetJustifyH("LEFT")
    frame.activeProfileLabel:SetWordWrap(false)
    frame.help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    frame.help:SetPoint("TOPLEFT", 22, -128)
    frame.heading = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    frame.heading:SetPoint("TOPLEFT", 25, -155)
    frame.empty = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    frame.empty:SetPoint("CENTER")
    frame.list = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    frame.list:SetPoint("TOPLEFT", 20, -174)
    frame.list:SetPoint("BOTTOMRIGHT", -38, footerHeight + 8)
    frame.scrollBar = CreateFrame("EventFrame", nil, frame, "MinimalScrollBar")
    frame.scrollBar:SetPoint("TOPLEFT", frame.list, "TOPRIGHT", 5, -2)
    frame.scrollBar:SetPoint("BOTTOMLEFT", frame.list, "BOTTOMRIGHT", 5, 2)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(32) -- Leave room around the 29-unit checkbox and its skinned border.
    view:SetElementInitializer("Frame", initializeRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(frame.list, frame.scrollBar, view)

    frame.disableAll = button(frame, "Disable All", 96, function() requestBulk(false) end)
    frame.disableAll:SetPoint("BOTTOMLEFT", 22, 16)
    frame.enableAll = button(frame, "Enable All", 96, function() requestBulk(true) end)
    frame.enableAll:SetPoint("LEFT", frame.disableAll, "RIGHT", 6, 0)
    frame.apply = button(frame, "Apply & Reload", 155, confirmApply)
    frame.apply:SetPoint("BOTTOMRIGHT", -22, 16)
    frame.summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    frame.summary:SetPoint("BOTTOMLEFT", 22, 46)
    frame.summary:SetPoint("BOTTOMRIGHT", -22, 46)
    frame.summary:SetJustifyH("LEFT")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    frame:SetScript("OnEvent", function(self, event)
        if not self:IsShown() then return end
        if event == "DISPLAY_SIZE_CHANGED" then
            positionChanges()
        else
            refreshSummary()
        end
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
        skinChanges(loginChanges)
    end)
end

local function openWindow()
    character = UnitGUID("player")
    if not character then return end
    ns.DismissLoginPrompt()
    className, class = UnitClass("player")
    characterName = UnitName("player")
    SmartAddonManagerDB = SmartAddonManagerDB or { profiles = {} }
    db = SmartAddonManagerDB
    if frame then frame.search:SetText("") end
    catalog = ns.ReadCatalog(character)
    if not hasEdits() then
        local applied = appliedProfile()
        profileName = applied and applied.name
        scope = applied and (applied.viewLayer or applied.variant or "character") or "base"
        otherClass = nil
        currentEdits = {}
    end
    if not frame then createWindow() end
    frame:Show()
    frame.profile:GenerateMenu()
    frame.scope:GenerateMenu()
    showSelection()
end

SLASH_SMARTADDONMANAGER1 = "/sam"
SLASH_SMARTADDONMANAGER2 = "/smartaddonmanager"
SlashCmdList.SMARTADDONMANAGER = function()
    if frame and frame:IsShown() then frame:Hide(); return end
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
