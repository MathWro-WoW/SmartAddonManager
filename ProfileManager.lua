local _, ns = ...
local dirtyDialog = "SMARTADDONMANAGER_MANAGER_EDITS"
local nameDialog = "SMARTADDONMANAGER_MANAGER_NAME"
local replaceDialog = "SMARTADDONMANAGER_REPLACE_SHARED"
local deleteDialog = "SMARTADDONMANAGER_DELETE"
local sources = { base = "Shared", class = "Class", character = "Personal" }

local function dismissDialogs()
    StaticPopup_Hide(dirtyDialog)
    StaticPopup_Hide(nameDialog)
    StaticPopup_Hide(replaceDialog)
    StaticPopup_Hide(deleteDialog)
end

local function label(parent, font)
    local text = parent:CreateFontString(nil, "ARTWORK", font)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    return text
end

local function scrollList(parent, top, height, initialize)
    local list = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    list:SetPoint("TOPLEFT", 0, -top)
    list:SetPoint("BOTTOMRIGHT", -20, 58)
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", list, "TOPRIGHT", 4, -2)
    bar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 4, 2)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(height)
    view:SetElementInitializer("Frame", initialize)
    ScrollUtil.InitScrollBoxListWithScrollBar(list, bar, view)
    return list, bar
end

local function characterCount(count)
    return count .. (count == 1 and " character" or " characters")
end

local function byName(a, b) return a.name < b.name end

function ns.CreateManager(parent, back)
    local frame = CreateFrame("Frame", nil, parent)
    frame:Hide()
    frame:SetPoint("TOPLEFT", 20, -38)
    frame:SetPoint("BOTTOMRIGHT", -20, 15)
    local sidebar = CreateFrame("Frame", nil, frame)
    sidebar:SetPoint("TOPLEFT")
    sidebar:SetPoint("BOTTOMLEFT")
    sidebar:SetWidth(204)
    local editor = CreateFrame("Frame", nil, frame)
    editor:SetPoint("TOPLEFT", 222, 0)
    editor:SetPoint("BOTTOMRIGHT")

    local db, assignments, characters, player, catalog, skin
    local name, profile, usage, scope, key, targets, rows
    local selectedClass, selectedClassName
    local edits = {}
    local heading = label(editor, "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 0, -2)
    heading:SetPoint("TOPRIGHT", 0, -2)
    local summary = label(editor, "GameFontHighlightSmall")
    summary:SetPoint("TOPLEFT", 0, -24)
    local tabs = CreateFrame("Frame", nil, editor, "TabSystemTemplate")
    tabs:SetPoint("TOPLEFT", 0, -41)
    tabs.minTabWidth = 160
    local tabIDs = { base = tabs:AddTab("Shared"), class = tabs:AddTab("Classes"), character = tabs:AddTab("Characters") }
    local picker = CreateFrame("DropdownButton", nil, editor, "WowStyle1DropdownTemplate")
    picker:SetPoint("TOPLEFT", 0, -80)
    picker:SetWidth(300)
    local themedPicker, pickerMenu, pickerLabel
    local function updatePicker()
        picker:SetShown(pickerLabel ~= nil and not themedPicker)
        if themedPicker then
            themedPicker:SetShown(pickerLabel ~= nil)
            if pickerLabel then themedPicker:SetText(pickerLabel) end
        elseif pickerLabel then
            picker:GenerateMenu()
        end
    end
    local shared = label(editor, "GameFontNormal")
    shared:SetPoint("TOPLEFT", 2, -87)
    shared:SetText("Defaults for everyone using this profile")
    local search = CreateFrame("EditBox", nil, editor, "SearchBoxTemplate")
    search:SetPoint("TOPRIGHT", -2, -81)
    search:SetSize(182, 23)
    local help = label(editor, "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", 2, -115)
    help:SetPoint("TOPRIGHT", 0, -115)
    local status = label(editor, "GameFontNormalSmall")
    status:SetPoint("BOTTOMLEFT", 0, 38)
    local empty = label(frame, "GameFontHighlight")
    empty:SetPoint("CENTER", editor, "CENTER", 0, -38)
    local save, discard, review

    local function footer(message)
        local dirty = next(edits) ~= nil
        save:SetEnabled(dirty)
        discard:SetEnabled(dirty)
        review:Hide()
        status:SetText(dirty and "* Unsaved changes. Saving won't change enabled addons." or message or "")
        local active = assignments[player]
        if message and active and active.name == name then
            local _, class = UnitClass("player")
            local classKey, guid = ns.VariantLayers(active.variant, class, player)
            local plan = ns.Plan(profile, classKey, guid, catalog)
            review:SetShown(#plan.enable + #plan.disable > 0)
        end
    end

    local function tintSelection(row)
        local r, g, b = skin.GetAccentColor()
        row.selection:SetColorTexture(r, g, b, 0.16)
        row.stripe:SetColorTexture(r, g, b, 1)
    end

    local function syncTabs()
        if skin and skin.SetTabSelection then
            for id, tab in ipairs(tabs.tabs) do
                skin.SetTabSelection(tab, id == tabIDs[scope])
            end
        end
    end

    local function skinRow(row)
        if not skin or row.skinned then return end
        row.skinned = true
        skin.Font(row.title)
        skin.Font(row.state)
        if row.check then
            skin.Checkbox(row.check)
            ns.SkinButton(skin, row.reset)
        else
            row.pick:UnlockHighlight()
            row.pick:GetHighlightTexture():SetColorTexture(1, 1, 1, 0.06)
            row.selection = row.pick:CreateTexture(nil, "BACKGROUND")
            row.selection:SetAllPoints()
            row.stripe = row.pick:CreateTexture(nil, "ARTWORK")
            row.stripe:SetPoint("TOPLEFT")
            row.stripe:SetPoint("BOTTOMLEFT")
            row.stripe:SetWidth(2)
            tintSelection(row)
        end
    end

    local function renderChoice(row, entry)
        local choice = edits[entry.name]
        local pending = choice ~= nil
        if not pending then choice = entry.saved end
        local own = choice ~= nil and choice ~= ns.INHERIT
        if not own then choice = entry.inherited end
        row.check:SetChecked(choice == true)
        row.reset:SetShown(scope ~= "base" and own)
        row.reset:SetText("Reset to " .. entry.source)
        local source = own and sources[scope] or entry.source
        row.state:SetText((pending and "* " or "") .. (entry.info and "" or "Missing · ") .. source)
    end

    local function stage(row, choice)
        dismissDialogs()
        local entry = row:GetElementData()
        if scope == "base" and choice == false then choice = nil end
        if entry.saved == choice then
            edits[entry.name] = nil
        else
            edits[entry.name] = choice == nil and ns.INHERIT or choice
        end
        renderChoice(row, entry)
        footer()
    end

    local list, scrollBar = scrollList(editor, 136, 32, function(row, entry)
        if not row.check then
            row.check = CreateFrame("CheckButton", nil, row, "MinimalCheckboxTemplate")
            row.check:SetPoint("LEFT")
            row.check:SetScript("OnClick", function(self) stage(row, not not self:GetChecked()) end)
            row.reset = ns.Button(row, "", 126, function() stage(row, nil) end)
            row.reset:SetPoint("RIGHT")
            row.state = label(row, "GameFontHighlightSmall")
            row.title = label(row, "GameFontHighlight")
            row.title:SetPoint("LEFT", row.check, "RIGHT", 3, 0)
            row.title:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
            row:EnableMouse(true)
            row.check.addonRow = row
            ns.BindAddonTooltip(row)
            ns.BindAddonTooltip(row.check)
        end
        skinRow(row)
        row.title:SetText(entry.info and entry.info.title or entry.name)
        row.state:SetPoint("RIGHT", scope == "base" and -4 or -134, 0)
        renderChoice(row, entry)
    end)

    local function filter(keepScroll)
        local query = search:GetText():lower()
        local matches = rows
        if query ~= "" then
            matches = {}
            for _, entry in ipairs(rows) do
                if entry.sortKey:find(query, 1, true) or entry.name:lower():find(query, 1, true) then
                    matches[#matches + 1] = entry
                end
            end
        end
        empty:SetShown(#matches == 0)
        empty:SetText(query == "" and "No addons to show." or "No matching addons.")
        list:SetDataProvider(CreateDataProvider(matches), keepScroll)
    end
    search:HookScript("OnTextChanged", function() if profile then filter() end end)

    local function loadRows(keepScroll)
        local layer = ns.Layer(profile, scope, key)
        local character = scope == "character" and characters[key]
        local class = character and character.class
        local classChoices = class and profile.class[class]
        local inherited = scope == "character" and ns.Resolve(profile, class) or profile.base
        rows = {}
        local seen = {}
        local function include(choices)
            if not choices then return end
            for addon in pairs(choices) do
                if not seen[addon] then
                    seen[addon] = true
                    local info = catalog[addon]
                    local title = info and info.title or addon
                    rows[#rows + 1] = {
                        name = addon, info = info, saved = layer and layer[addon],
                        sortKey = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", ""):lower(),
                        inherited = scope ~= "base" and inherited[addon],
                        source = classChoices and classChoices[addon] ~= nil and "Class" or "Shared",
                    }
                end
            end
        end
        include(catalog)
        include(profile.base)
        include(classChoices)
        if scope ~= "base" then include(layer) end
        table.sort(rows, function(a, b)
            if scope ~= "base" and (a.saved ~= nil) ~= (b.saved ~= nil) then return a.saved ~= nil end
            if a.sortKey == b.sortKey then return byName(a, b) end
            return a.sortKey < b.sortKey
        end)
        filter(keepScroll)
    end

    local function classTargets()
        local choices, counts = {}, {}
        for guid, tracked in pairs(assignments) do
            local class = characters[guid] and characters[guid].class
            if class and tracked.name == name and tracked.variant ~= "base" then
                counts[class] = (counts[class] or 0) + 1
            end
        end
        for _, id in ipairs(C_SpecializationInfo.GetAllClassIDs()) do
            local title, token = GetClassInfo(id)
            if token and title then
                choices[#choices + 1] = { key = token, name = title, detail = characterCount(counts[token] or 0) }
            end
        end
        table.sort(choices, byName)
        return choices
    end

    local function characterTargets()
        local choices = {}
        local function add(guid, info)
            local tracked = assignments[guid]
            local title = info.name
            if info.realm and info.realm ~= "" then title = title .. "-" .. info.realm end
            local assigned = tracked and tracked.name == name
            local personal = profile.character[guid] and next(profile.character[guid]) ~= nil
            local detail = assigned and ns.VariantLabel(tracked.variant) or "Not assigned here"
            if personal then detail = detail .. " · Personal choices" end
            if assigned and (tracked.variant == "base" or tracked.variant == "class") then
                detail = detail .. " · Personal not in use"
            end
            choices[#choices + 1] = { key = guid, name = title, detail = detail, group = assigned and 1 or personal and 2 or 3 }
        end
        for guid, info in pairs(characters) do
            if info.class == selectedClass then add(guid, info) end
        end
        table.sort(choices, function(a, b)
            if a.group ~= b.group then return a.group < b.group end
            return byName(a, b)
        end)
        return choices
    end

    local function showTarget(layer, target, message, keepScroll)
        scope, key, pickerLabel = layer, target, nil
        tabs:SetTabVisuallySelected(tabIDs[layer])
        syncTabs()
        shared:SetText("Defaults for everyone using this profile")
        shared:SetShown(layer == "base")
        local count = 0
        for _ in pairs(profile.base) do count = count + 1 end
        summary:SetText(("Used by %s · %d shared addons"):format(characterCount(usage), count))
        if layer == "base" then
            help:SetText("Class and personal choices take priority over Shared.")
        else
            targets = layer == "class" and classTargets() or characterTargets()
            local selected = targets[1]
            for _, choice in ipairs(targets) do
                if choice.key == target then selected = choice; break end
            end
            if not selected then
                updatePicker()
                shared:SetText(selectedClassName .. " characters")
                shared:Show()
                help:SetText("No known characters. Log in on this class or choose another under Classes.")
                rows = {}
                filter()
                footer()
                return
            end
            key, pickerLabel = selected.key, selected.name
            if layer == "class" then
                selectedClass, selectedClassName = key, selected.name
                help:SetText("Known users: " .. selected.detail .. ". Personal choices take priority.")
            else
                help:SetText(selectedClassName .. " · " .. selected.detail .. " · Change class under Classes")
            end
        end
        updatePicker()
        loadRows(keepScroll)
        footer(message)
    end

    local function finish(saveEdits, after)
        if saveEdits then
            for addon, choice in pairs(edits) do
                if choice == ns.INHERIT then choice = nil end
                ns.SetChoice(profile, scope, key, addon, choice)
            end
        end
        edits = {}
        showTarget(scope, key, saveEdits and "Saved. Enabled addons haven't changed." or nil, ScrollBoxConstants.RetainScrollPosition)
        if after then after() end
    end

    StaticPopupDialogs[dirtyDialog] = {
        text = 'Save your changes to "%s" before leaving?', button1 = "Save", button2 = CANCEL, button3 = "Discard",
        timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(_, after) finish(true, after) end,
        OnAlt = function(_, after) finish(false, after) end,
    }
    local function guard(after)
        dismissDialogs()
        if next(edits) then StaticPopup_Show(dirtyDialog, name, nil, after) else after() end
    end
    function frame:RequestClose() guard(back) end
    tabs:SetTabSelectedCallback(function(id)
        local layer = id == tabIDs.base and "base" or id == tabIDs.class and "class" or "character"
        guard(function() showTarget(layer, layer == "class" and selectedClass or nil) end)
        return true -- Select only after the previous draft is resolved.
    end)
    pickerMenu = function(_, menu)
        if scope == "base" or not targets then return end
        menu:SetScrollMode(320)
        local function selected(value) return value == key end
        local function pick(value)
            if value ~= key then guard(function() showTarget(scope, value) end) end
        end
        for _, choice in ipairs(targets) do
            local text = scope == "class" and (choice.name .. " · " .. choice.detail) or choice.name
            menu:CreateRadio(text, selected, pick, choice.key)
        end
    end
    picker:SetupMenu(pickerMenu)

    local function selectProfile(item)
        profile = nil
        search:SetText("")
        name, profile, usage = item.name, db.profiles[item.name], item.count
        editor:Show()
        heading:SetText(name)
        showTarget("base")
    end
    local function markSelection(row)
        local selected = row:GetElementData().name == name
        if row.selection then
            row.selection:SetShown(selected)
            row.stripe:SetShown(selected)
        elseif selected then
            row.pick:LockHighlight()
        else
            row.pick:UnlockHighlight()
        end
    end
    local profiles, profileBar
    profiles, profileBar = scrollList(sidebar, 68, 46, function(row, item)
        if not row.pick then
            row.pick = CreateFrame("Button", nil, row)
            row.pick:SetAllPoints()
            row.pick:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
            row.title = label(row.pick, "GameFontNormal")
            row.title:SetPoint("TOPLEFT", 7, -6)
            row.title:SetPoint("TOPRIGHT", -6, -6)
            row.state = label(row.pick, "GameFontHighlightSmall")
            row.state:SetPoint("TOPLEFT", 7, -24)
            row.pick:SetScript("OnClick", function()
                local selected = row:GetElementData()
                if selected.name == name then return end
                guard(function()
                    selectProfile(selected)
                    profiles:ForEachFrame(markSelection)
                end)
            end)
            row.pick:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(row:GetElementData().name)
                GameTooltip:Show()
            end)
            row.pick:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        row.title:SetText(item.name)
        local count = item.count == 0 and "Not in use" or characterCount(item.count)
        row.state:SetText(item.active and count .. " · Active" or count)
        skinRow(row)
        markSelection(row)
    end)

    local moreMenu
    local more = ns.Button(sidebar, "More", 98, function(self)
        MenuUtil.CreateContextMenu(self, moreMenu)
    end)
    more:SetPoint("BOTTOMRIGHT")
    local nativeArrow = more:CreateTexture(nil, "OVERLAY")
    nativeArrow:SetAtlas(picker:GetArrowAtlas())
    nativeArrow:SetSize(18, 18)
    nativeArrow:SetPoint("RIGHT", -6, 0)
    local function loadProfiles(selected)
        local active = assignments[player] and assignments[player].name
        if not db.profiles[selected] then selected = active end
        local counts, items, current = {}, {}
        for _, tracked in pairs(assignments) do counts[tracked.name] = (counts[tracked.name] or 0) + 1 end
        for title in pairs(db.profiles) do
            local item = { name = title, count = counts[title] or 0, active = title == active }
            items[#items + 1] = item
            if title == selected then current = item end
        end
        table.sort(items, byName)
        more:SetEnabled(#items > 0)
        if #items > 0 then
            selectProfile(current or items[1])
        else
            name, profile = nil, nil
            editor:Hide()
            empty:SetText("Create a profile to start sharing addon choices.")
            empty:Show()
        end
        profiles:SetDataProvider(CreateDataProvider(items), ScrollBoxConstants.RetainScrollPosition)
    end
    function frame:Open(selected)
        guard(function()
            db = SmartAddonManagerDB
            player = UnitGUID("player")
            assignments, characters = db.appliedProfiles or {}, db.characters
            selectedClassName, selectedClass = UnitClass("player")
            catalog = ns.ReadCatalog(player)
            loadProfiles(selected)
            self:Show()
        end)
    end

    local function validName(input, duplicate)
        local result = ns.ProfileName(db.profiles, input)
        if not result and not duplicate then
            local original = ns.ProfileName({}, input)
            if original and original ~= name and original:lower() == name:lower() then return original end
        end
        return result
    end
    StaticPopupDialogs[nameDialog] = {
        text = "%s\n\nChoose a unique profile name.", button1 = "Save", button2 = CANCEL,
        hasEditBox = true, maxLetters = 40, timeout = 0, whileDead = true, hideOnEscape = true,
        OnShow = function(self)
            self:GetEditBox():SetText("")
            self:GetEditBox():SetFocus()
            self:GetButton1():Disable()
        end,
        EditBoxOnTextChanged = function(edit, duplicate)
            edit:GetParent():GetButton1():SetEnabled(validName(edit:GetText(), duplicate) ~= nil)
        end,
        EditBoxOnEnterPressed = function(edit)
            local button = edit:GetParent():GetButton1()
            if button:IsEnabled() then button:Click() end
        end,
        EditBoxOnEscapePressed = function() StaticPopup_Hide(nameDialog) end,
        OnAccept = function(self, duplicate)
            local newName = validName(self:GetEditBox():GetText(), duplicate)
            if not newName then return true end
            if duplicate then
                ns.CopyProfile(db.profiles, newName, profile)
            else
                db.profiles[newName], db.profiles[name] = profile, nil
                for _, tracked in pairs(assignments) do
                    if tracked.name == name then tracked.name = newName end
                end
            end
            loadProfiles(newName)
        end,
    }
    StaticPopupDialogs[replaceDialog] = {
        text = "%s", button1 = "Replace Shared", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function()
            catalog = ns.ReadCatalog(player)
            ns.UpdateBaseline(profile, catalog)
            showTarget("base", nil, "Shared updated. Enabled addons haven't changed.")
        end,
    }
    StaticPopupDialogs[deleteDialog] = {
        text = "%s", button1 = "Delete", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function()
            for guid, tracked in pairs(assignments) do
                if tracked.name == name then ns.TrackProfile(db, guid) end
            end
            db.profiles[name] = nil
            loadProfiles()
        end,
    }
    moreMenu = function(_, menu)
        if not profile then return end
        local function rename() StaticPopup_Show(nameDialog, ('Rename "%s".'):format(name)) end
        local function duplicate()
            StaticPopup_Show(nameDialog, ('Duplicate "%s" without assigning any characters.'):format(name), nil, true)
        end
        local function replace()
            local text = ('Replace Shared in "%s" with %s’s currently enabled addons?\n\nUsed by %s. Class and personal choices and settings for unavailable addons will be kept.'):format(name, UnitName("player"), characterCount(usage))
            StaticPopup_Show(replaceDialog, text)
        end
        local function delete()
            local text = ('Delete "%s" and all its settings?\n\nThis unlinks %s. Enabled addons will not change.'):format(name, characterCount(usage))
            StaticPopup_Show(deleteDialog, text)
        end
        menu:CreateButton("Rename…", guard, rename)
        menu:CreateButton("Duplicate…", guard, duplicate)
        menu:CreateButton("Replace Shared from Current Character…", guard, replace)
        menu:CreateButton("Delete…", guard, delete)
    end

    local title = label(sidebar, "GameFontNormal")
    title:SetPoint("TOPLEFT", 3, -41)
    title:SetText("Profiles")
    local divider = sidebar:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 0, -60)
    divider:SetPoint("TOPRIGHT", -20, -60)
    divider:SetHeight(1)
    divider:SetColorTexture(1, 1, 1, 0.18)
    local goBack = ns.Button(sidebar, "Back to Addons", 150, frame.RequestClose)
    goBack:SetPoint("TOPLEFT")
    local create = ns.Button(sidebar, "Create…", 100, function() guard(ns.OpenCreate) end)
    create:SetPoint("BOTTOMLEFT")
    save = ns.Button(editor, "Save Changes", 140, function() dismissDialogs(); finish(true) end)
    save:SetPoint("BOTTOMRIGHT")
    discard = ns.Button(editor, "Discard", 94, function() dismissDialogs(); finish(false) end)
    discard:SetPoint("RIGHT", save, "LEFT", -6, 0)
    review = ns.Button(editor, "Review Changes", 154, function() back(); ns.StageRestore() end)
    review:SetPoint("BOTTOMLEFT")
    frame:SetScript("OnHide", function()
        search:ClearFocus()
        dismissDialogs()
    end)
    function frame:Skin(theme)
        skin = theme
        nativeArrow:Hide()
        for _, control in ipairs({ goBack, create, more, save, discard, review }) do
            ns.SkinButton(skin, control, control == more)
        end
        for _, tab in ipairs(tabs.tabs) do skin.Tab(tab) end
        syncTabs()
        skin.OnLooksChanged(function() profiles:ForEachFrame(tintSelection) end)
        for _, text in ipairs({ title, heading, summary, shared, help, status, empty }) do skin.Font(text) end
        themedPicker = ns.Button(editor, "", 300, function(self)
            MenuUtil.CreateContextMenu(self, pickerMenu)
        end)
        themedPicker:SetPoint("TOPLEFT", 0, -80)
        ns.SkinButton(skin, themedPicker, true)
        updatePicker()
        skin.EditBox(search)
        skin.ScrollBar(scrollBar)
        skin.ScrollBar(profileBar)
        profiles:ForEachFrame(function(row)
            skinRow(row)
            markSelection(row)
        end)
        list:ForEachFrame(skinRow)
    end
    return frame
end
