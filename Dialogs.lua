local _, ns = ...
local dialog, request

local function active()
    return request.tracked and request.tracked.name == request.name
end

local function defaultScope()
    return active() and request.tracked.variant or "character"
end

local function source(name)
    local r = request
    if r.edits[name] ~= nil then return "Pending" end
    local live = r.catalog[name].enabled
    if r.saved and (r.saved[name] == true) ~= live then
        local changes = r.tracked.localChanges
        return changes and changes[name] == live and "Local" or "Different"
    end
end

local function targetKey()
    if request.scope == "class" then return request.class end
    if request.scope == "character" then return request.guid end
end

local function prepareSave()
    local r = request
    r.rows, r.selected = {}, {}
    local pending = next(r.edits) ~= nil
    for name, info in pairs(r.catalog) do
        local origin = source(name)
        if origin then
            local value = r.edits[name]
            if value == nil then value = info.enabled end
            r.rows[#r.rows + 1] = { name = name, value = value, origin = origin }
            if origin == "Pending" or (not pending and origin == "Local") then r.selected[name] = value end
        end
    end
    table.sort(r.rows, function(a, b) return a.name < b.name end)
end

local function previewSave()
    local r = request
    local class, guid = ns.VariantLayers(defaultScope(), r.class, r.guid)
    local included = r.scope == "base" or (r.scope == "class" and class) or (r.scope == "character" and guid)
    local applicable = active() and included
    local profile = r.db.profiles[r.name]
    local effective = ns.Resolve(profile, class, guid, r.scope, r.selected)
    local changes, count, skipped = {}, 0, 0
    for _, row in ipairs(r.rows) do
        local name = row.name
        row.result = ""
        if r.selected[name] ~= nil then
            count = count + 1
            local enabled = effective[name] == true
            if applicable then
                changes[name] = enabled
                if enabled ~= r.catalog[name].enabled then
                    row.result = enabled and "Enable" or "Disable"
                else
                    row.result = enabled and "Stays on" or "Stays off"
                end
            end
            if included and enabled ~= row.value then
                local personal = guid and profile.character[guid]
                local owner = personal and personal[name] ~= nil and "Personal" or "Class"
                row.result = owner .. ": " .. (applicable and row.result or (enabled and "On" or "Off"))
            end
        elseif row.origin == "Pending" then
            skipped = skipped + 1
        end
    end
    r.plan = ns.PlanChanges(r.catalog, changes)
    local reload = #r.plan.enable + #r.plan.disable > 0
    dialog.save:SetEnabled(count > 0)
    local audience = r.scope == "base" and "everyone using this profile"
        or r.scope == "class" and ("characters using " .. r.className .. " settings")
        or (UnitName("player") .. " only")
    dialog.summary:SetText(("Save %d checked choices for %s."):format(count, audience))
    if not applicable then
        dialog.note:SetText("Save Only: this character isn't using those settings. More specific settings take priority.")
    elseif reload then
        local text = ("Save & Apply: enable %d, disable %d, then reload."):format(#r.plan.enable, #r.plan.disable)
        if skipped > 0 then
            text = text .. (" Reload discards %d unchecked pending edits."):format(skipped)
        else
            text = text .. " More specific settings take priority."
        end
        dialog.note:SetText(text)
    else
        dialog.note:SetText("No live changes to apply. Personal settings take priority over class, then Shared.")
    end
    dialog.action:SetText("Save & Apply")
    return r.rows
end

local function previewSwitch()
    local r = request
    local class, guid = ns.VariantLayers(r.scope, r.class, r.guid)
    local resolved = ns.Resolve(r.db.profiles[r.name], class, guid)
    local plan = ns.PlanResolved(resolved, r.catalog)
    r.plan = plan
    local restore = active() and r.scope == defaultScope()
    local changed = #plan.enable + #plan.disable > 0
    local rows, pending, localCount = {}, 0, 0
    local function add(names, result)
        for _, name in ipairs(names) do
            local origin = r.catalog[name] and source(name)
            if origin == "Local" or origin == "Different" then localCount = localCount + 1 end
            rows[#rows + 1] = { name = name, origin = origin, result = result }
        end
    end
    add(plan.disable, "Disable")
    add(plan.enable, "Enable")
    for name, edit in pairs(r.edits) do
        if (resolved[name] == true) ~= edit then
            pending = pending + 1
            if r.catalog[name] and r.catalog[name].enabled ~= edit then
                rows[#rows + 1] = { name = name, origin = "Discard edit", result = edit and "Stays off" or "Stays on" }
            end
        end
    end
    add(plan.missing, "Not installed")
    dialog.summary:SetText(("For %s only: enable %d, disable %d."):format(UnitName("player"), #plan.enable, #plan.disable))
    if pending + localCount > 0 then
        dialog.note:SetText(("This replaces %d pending edits and %d existing differences on this character."):format(pending, localCount))
    elseif #plan.missing > 0 then
        dialog.note:SetText("Unavailable addons are skipped. Their saved choices are kept.")
    else
        dialog.note:SetText(changed and "Your saved settings won't change." or "Your addons already match. No reload needed.")
    end
    dialog.action:SetText(changed and (restore and "Restore & Reload" or "Activate & Reload") or "Activate Profile")
    return rows
end

local function previewCreate()
    local r = request
    local enabled, rows = 0, {}
    for name, info in pairs(r.catalog) do
        local value = r.edits[name]
        if value == nil then value = info.enabled end
        if value then enabled = enabled + 1 end
    end
    r.plan = ns.PlanChanges(r.catalog, r.edits)
    local activate = dialog.use:GetChecked()
    for _, name in ipairs(r.plan.disable) do rows[#rows + 1] = { name = name, result = activate and "Disable" or "Save off" } end
    for _, name in ipairs(r.plan.enable) do rows[#rows + 1] = { name = name, result = activate and "Enable" or "Save on" } end
    dialog.summary:SetText(("Save your current selection as Shared: %d enabled, including pending edits."):format(enabled))
    local reload = activate and #rows > 0
    dialog.action:SetText(reload and "Create & Reload" or "Create Profile")
    if not activate then
        dialog.note:SetText("Your active profile and enabled addons won't change.")
    elseif reload then
        dialog.note:SetText("Activate the new profile, apply the changes below and reload.")
    else
        dialog.note:SetText("Activate the new profile without reloading.")
    end
    return rows
end

local function updateAction()
    local r = request
    if not r or not r.plan then return end
    local changes = #r.plan.enable + #r.plan.disable > 0
    local message
    if r.kind == "create" and not ns.ProfileName(r.db.profiles, dialog.input:GetText()) then
        message = "Enter a unique profile name without control characters or pipes."
    elseif changes and InCombatLockdown() and (r.kind ~= "create" or dialog.use:GetChecked()) then
        message = "You can't apply addon changes in combat."
    end
    dialog.status:SetText(message or "")
    dialog.action:SetEnabled(not message and (r.kind ~= "save" or changes))
end

local function preview(keepScroll)
    local rows
    if request.kind == "save" then rows = previewSave()
    elseif request.kind == "switch" then rows = previewSwitch()
    else rows = previewCreate() end
    for _, row in ipairs(rows) do
        row.info = request.catalog[row.name]
        row.checked = row.value ~= nil and request.selected[row.name] ~= nil
    end
    dialog:SetHeight(#rows == 0 and 254 or 440)
    dialog.list:SetDataProvider(CreateDataProvider(rows), keepScroll)
    updateAction()
end

function ns.CloseDialogs()
    if dialog then dialog:Hide() end
end

local function saveChoices(r, applied)
    local profile = r.db.profiles[r.name]
    local key = targetKey()
    local localChanges = active() and r.tracked.localChanges
    for name, value in pairs(r.selected) do ns.SetChoice(profile, r.scope, key, name, value) end
    if localChanges then
        local class, guid = ns.VariantLayers(defaultScope(), r.class, r.guid)
        local saved = ns.Resolve(profile, class, guid)
        for name in pairs(r.selected) do
            if applied or (saved[name] == true) == r.catalog[name].enabled then localChanges[name] = nil end
        end
        if not next(localChanges) then r.tracked.localChanges = nil end
    end
end

local function accept(saveOnly)
    local r = request
    if not r or UnitGUID("player") ~= r.guid then return end
    local target = r.db.profiles[r.name]
    if r.kind == "create" then
        r.name = ns.ProfileName(r.db.profiles, dialog.input:GetText())
        if not r.name then updateAction(); return end
        saveOnly = not dialog.use:GetChecked()
    elseif not target or target ~= r.profile then
        ns.CloseDialogs()
        ns.RefreshMain(false)
        return
    end
    local reload = not saveOnly and #r.plan.enable + #r.plan.disable > 0
    if r.kind == "save" and (not next(r.selected) or not (saveOnly or reload)) then return end
    if reload then
        if InCombatLockdown() then updateAction(); return end
        local ok, message
        if r.kind == "save" then
            ok, message = ns.ApplyLocal(r.db, r.guid, r.plan)
        else
            ok, message = ns.Apply(r.plan, r.guid)
        end
        if not ok then
            r.catalog = ns.ReadCatalog(r.guid)
            preview()
            dialog.status:SetText(message)
            ns.RefreshMain(false)
            return
        end
    end
    if r.kind == "save" then
        saveChoices(r, reload)
    else
        if r.kind == "create" then ns.Capture(r.db.profiles, r.name, r.catalog, r.edits) end
        if not saveOnly then ns.TrackProfile(r.db, r.guid, r.name, r.catalog, r.scope) end
    end
    ns.CloseDialogs()
    ns.RefreshMain(not saveOnly)
    if reload then ReloadUI() end
end

local function bindRow(row, entry)
    if not row.check then
        row.check = CreateFrame("CheckButton", nil, row, "MinimalCheckboxTemplate")
        row.check:SetPoint("LEFT")
        row.check:SetScript("OnClick", function(self)
            local item = row:GetElementData()
            if self:GetChecked() then request.selected[item.name] = item.value else request.selected[item.name] = nil end
            preview(ScrollBoxConstants.RetainScrollPosition)
        end)
        row.title = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.title:SetPoint("LEFT", 32, 0)
        row.title:SetPoint("RIGHT", -235, 0)
        row.title:SetJustifyH("LEFT")
        row.title:SetWordWrap(false)
        row.origin = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        row.origin:SetPoint("RIGHT", -138, 0)
        row.result = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.result:SetPoint("RIGHT", -4, 0)
        row:EnableMouse(true)
        row.check.addonRow = row
        ns.BindAddonTooltip(row)
        ns.BindAddonTooltip(row.check)
    end
    local skin = ns.skin
    if skin and not row.skinned then
        row.skinned = true
        skin.Checkbox(row.check)
        skin.Font(row.title)
        skin.Font(row.origin)
        skin.Font(row.result)
    end
    local prefix = entry.value == nil and "" or (entry.value and "+ " or "- ")
    row.title:SetText(prefix .. (entry.info and entry.info.title or entry.name))
    row.check:SetShown(entry.value ~= nil)
    row.check:SetChecked(entry.checked)
    row.origin:SetText(entry.origin or "")
    row.result:SetText(entry.result)
end

local function profileMenu(_, menu)
    menu:SetScrollMode(320)
    local names = {}
    for name in pairs(request.db.profiles) do names[#names + 1] = name end
    table.sort(names)
    local function selected(name) return request.name == name end
    local function pick(name)
        request.name, request.profile = name, request.db.profiles[name]
        request.scope = defaultScope()
        dialog.scope:GenerateMenu()
        preview()
    end
    for _, name in ipairs(names) do menu:CreateRadio(name, selected, pick, name) end
end

local function scopeMenu(_, menu)
    local saving = request.kind == "save"
    local function selected(scope) return request.scope == scope end
    local function pick(scope) request.scope = scope; preview() end
    menu:CreateRadio(saving and "Shared" or "Shared only", selected, pick, "base")
    menu:CreateRadio(saving and ("Class: " .. request.className) or ns.VariantLabel("class"), selected, pick, "class")
    menu:CreateRadio(saving and ("Personal: " .. UnitName("player")) or ns.VariantLabel("character"), selected, pick, "character")
end

local function createDialog()
    local blocker = CreateFrame("Frame", nil, SmartAddonManagerWindow)
    blocker:SetAllPoints(SmartAddonManagerWindow)
    blocker:SetFrameStrata("DIALOG")
    blocker:EnableMouse(true)
    local f = CreateFrame("Frame", nil, blocker, "BasicFrameTemplateWithInset")
    f:SetPoint("CENTER")
    f:SetSize(550, 440)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetScript("OnHide", function()
        request = nil
        f.input:ClearFocus()
        blocker:Hide()
    end)
    f.blocker = blocker
    local function label(y, font)
        local text = f:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
        text:SetPoint("TOPLEFT", 20, -y)
        text:SetPoint("TOPRIGHT", -20, -y)
        text:SetJustifyH("LEFT")
        return text
    end
    f.heading = label(37)
    f.destination = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    f.destination:SetPoint("TOPLEFT", 285, -37)
    f.summary = label(95, "GameFontHighlight")
    f.note = label(118, "GameFontHighlightSmall")
    f.status = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    f.status:SetPoint("BOTTOMLEFT", 20, 52)
    f.status:SetPoint("BOTTOMRIGHT", -20, 52)
    f.status:SetJustifyH("LEFT")

    local function dropdown(x, menu)
        local control = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
        control:SetPoint("TOPLEFT", x, -54)
        control:SetWidth(245)
        control:SetupMenu(menu)
        return control
    end
    f.profile = dropdown(20, profileMenu)
    f.scope = dropdown(285, scopeMenu)
    f.input = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.input:SetPoint("TOPLEFT", 27, -54)
    f.input:SetSize(230, 26)
    f.input:SetAutoFocus(false)
    f.input:SetMaxLetters(40)
    f.input:SetScript("OnTextChanged", updateAction)
    f.input:SetScript("OnEscapePressed", ns.CloseDialogs)
    f.input:SetScript("OnEnterPressed", function() if f.action:IsEnabled() then accept(false) end end)
    f.use = CreateFrame("CheckButton", nil, f, "CheckboxWithLabelTemplate")
    f.use:SetPoint("TOPLEFT", 278, -52)
    f.use.Text:SetText("Use this profile on " .. UnitName("player"))
    f.use:SetHitRectInsets(0, -205, 0, 0)
    f.use:SetScript("OnClick", function() preview() end)

    f.list = CreateFrame("Frame", nil, f, "WowScrollBoxList")
    f.list:SetPoint("TOPLEFT", 18, -154)
    f.list:SetPoint("BOTTOMRIGHT", -36, 80)
    f.scrollBar = CreateFrame("EventFrame", nil, f, "MinimalScrollBar")
    f.scrollBar:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 4, 0)
    f.scrollBar:SetPoint("BOTTOMLEFT", f.list, "BOTTOMRIGHT", 4, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(32)
    view:SetElementInitializer("Frame", bindRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(f.list, f.scrollBar, view)

    local function button(text, width, x, callback)
        local control = ns.Button(f, text, width, callback)
        control:SetPoint("BOTTOMLEFT", x, 16)
        return control
    end
    f.cancel = button(CANCEL, 95, 20, ns.CloseDialogs)
    f.save = button("Save Only", 116, 227, function() accept(true) end)
    f.action = button("", 180, 350, function() accept(false) end)
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", updateAction)
    return f
end

local function skinDialog(f, skin)
    f.skinned = true
    skin.Shell(f, { bottomBar = 70 })
    skin.Inset(f.Inset)
    skin.CloseButton(f.CloseButton)
    skin.Dropdown(f.profile)
    skin.Dropdown(f.scope)
    skin.EditBox(f.input)
    skin.Checkbox(f.use)
    skin.ScrollBar(f.scrollBar)
    skin.Button(f.cancel)
    skin.Button(f.save)
    skin.Button(f.action)
    for _, label in ipairs({ f.TitleText, f.heading, f.destination, f.summary, f.note, f.status, f.use.Text }) do
        skin.Font(label)
    end
end

local function show(kind, edits, name, scope)
    local db = SmartAddonManagerDB
    local guid = UnitGUID("player")
    local tracked = db.appliedProfiles and db.appliedProfiles[guid]
    local className, class = UnitClass("player")
    local r = { db = db, kind = kind, guid = guid, class = class, className = className,
        edits = edits, catalog = ns.ReadCatalog(guid) }
    if tracked and db.profiles[tracked.name] then
        r.tracked = tracked
        r.saved = ns.Resolve(db.profiles[tracked.name], ns.VariantLayers(tracked.variant, class, guid))
    end
    if kind == "save" then
        name = r.tracked and r.tracked.name or next(db.profiles)
        if not name then kind, r.kind = "create", "create" end
    end
    r.name, r.profile = name, db.profiles[name]
    request = r
    r.scope = scope or defaultScope()
    if kind == "save" then prepareSave() end
    if not dialog then dialog = createDialog() end
    local f, creating = dialog, kind == "create"
    if ns.skin and not f.skinned then skinDialog(f, ns.skin) end
    f.TitleText:SetText(creating and "Create Profile" or kind == "save" and "Save Changes to Profile" or "Choose Profile")
    f.heading:SetText(creating and "Profile name" or "Profile")
    f.destination:SetText(kind == "save" and "Save checked choices for" or "Settings to include")
    f.destination:SetShown(not creating)
    f.profile:SetShown(not creating)
    f.scope:SetShown(not creating)
    f.save:SetShown(kind == "save")
    f.input:SetShown(creating)
    f.use:SetShown(creating)
    f.blocker:Show()
    f:Show()
    if creating then
        f.use:SetChecked(next(db.profiles) == nil)
        preview()
        f.input:SetText("")
        f.input:SetFocus()
    else
        f.profile:GenerateMenu()
        f.scope:GenerateMenu()
        preview()
    end
end

function ns.ShowSwitch(name, variant, edits) show("switch", edits, name, variant) end
function ns.ShowCreate(edits) show("create", edits) end
function ns.ShowSave(edits) show("save", edits) end
