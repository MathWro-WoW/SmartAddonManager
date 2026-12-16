local _, ns = ...

-- A settings module can be enabled independently of its parent. Use the folder
-- name as the identity everywhere, even when two rows have the same title.
local function allowed(target, scope)
    if scope == "character" then return true end
    local class, guid = ns.VariantLayers(target.tracked.variant, target.player.class, target.character)
    local personal = target.profile.character[guid]
    local group = scope == "base" and target.profile.class[class]
    for _, entry in ipairs(target.entries) do
        if entry.checked and ((personal and personal[entry.name] == false) or (group and group[entry.name] == false)) then
            return false
        end
    end
    return true
end

function ns.CreateAddonReview(respond)
    local name = "SmartAddonManagerNewAddons"
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:Hide()
    f:SetSize(540, 286)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    table.insert(UISpecialFrames, name)
    f.TitleText:SetText("New addons detected")
    local target, scope, skin

    local function label(anchor, y, font)
        local text = f:CreateFontString(nil, "ARTWORK", font)
        text:SetPoint(anchor .. "LEFT", 22, y)
        text:SetPoint(anchor .. "RIGHT", -22, y)
        text:SetJustifyH("LEFT")
        return text
    end
    f.summary = label("TOP", -40, "GameFontHighlight")
    local question = label("BOTTOM", 150, "GameFontNormal")
    question:SetText("Who should use the checked addons?")
    local note = label("BOTTOM", 79, "GameFontHighlightSmall")

    local function scopeMenu(_, menu)
        if not target then return end
        local player = target.player
        local class, guid = ns.VariantLayers(target.tracked.variant, player.class, target.character)
        local function selected(value) return scope == value end
        local function choose(value)
            if not target or not allowed(target, value) then return end
            scope = value
            f:UpdateActions()
        end
        menu:CreateRadio("Shared — Everyone using " .. target.tracked.name, selected, choose, "base"):SetEnabled(allowed(target, "base"))
        menu:CreateRadio("Class: " .. player.className .. (class and "" or " (not included)"), selected, choose, "class"):SetEnabled(allowed(target, "class"))
        menu:CreateRadio("Personal: " .. player.name .. (guid and "" or " (not included)"), selected, choose, "character")
    end
    f.scope = ns.Dropdown(f, 496, scopeMenu)
    f.scope:SetPoint("BOTTOMLEFT", 22, 118)

    function f:UpdateActions(message)
        if not target then return end
        local any = false
        for _, entry in ipairs(target.entries) do
            if entry.checked then any = true; break end
        end
        local canSave = any and allowed(target, scope)
        self.add:SetEnabled(canSave)
        self.keep:SetEnabled(any)
        self.disable:SetEnabled(any and not InCombatLockdown())
        if not any then message = "Check at least one addon to continue."
        elseif not canSave then message = "A more specific setting turns off a checked addon. Choose another destination."
        elseif InCombatLockdown() then message = "You can save choices in combat, but can't disable addons until combat ends." end
        note:SetText(message or "Keep Locally leaves checked addons on for this character without changing the profile.")
    end

    local function submit(action)
        if not target or (action == "disable" and InCombatLockdown()) then return end
        if action == "add" then
            if not allowed(target, scope) then return end
            action = scope
        end
        local names = {}
        for _, entry in ipairs(target.entries) do
            if entry.checked then names[#names+1] = entry.name end
        end
        if #names > 0 then respond(target, action, names) end
    end
    f.later = ns.Button(f, "Not Now", 110, function() f:Hide() end)
    f.later:SetPoint("BOTTOMLEFT", 22, 48)
    f.keep = ns.Button(f, "Keep Locally", 156, function() submit("local") end)
    f.keep:SetPoint("BOTTOMLEFT", 140, 48)
    f.add = ns.Button(f, "Add to Profile", 214, function() submit("add") end)
    f.add:SetPoint("BOTTOMRIGHT", -22, 48)
    f.disable = ns.Button(f, "Disable Checked & Reload", 230, function() submit("disable") end)
    f.disable:SetPoint("BOTTOM", 0, 16)
    f:SetScript("OnHide", function()
        local closing = target
        target = nil
        if closing then respond(closing, "later", closing.addons) end
    end)

    local function skinRow(row)
        if not skin or row.skinned then return end
        skin.Checkbox(row.check)
        skin.Font(row.label)
        row.skinned = true
    end
    local function bindRow(row, entry)
        if not row.check then
            row.check = CreateFrame("CheckButton", nil, row, "MinimalCheckboxTemplate")
            row.check:SetPoint("LEFT")
            row.check:SetScript("OnClick", function(self)
                row:GetElementData().checked = self:GetChecked()
                f.scope:GenerateMenu()
                f:UpdateActions()
            end)
            row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            row.label:SetPoint("LEFT", 32, 0)
            row.label:SetPoint("RIGHT", -4, 0)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            row:EnableMouse(true)
            row.check.addonRow = row
            ns.BindAddonTooltip(row)
            ns.BindAddonTooltip(row.check)
        end
        skinRow(row)
        local title = entry.info.title
        row.label:SetText(title == entry.name and title or title .. " (" .. entry.name .. ")")
        row.check:SetChecked(entry.checked)
    end
    f.list = CreateFrame("Frame", nil, f, "WowScrollBoxList")
    f.list:SetPoint("TOPLEFT", 22, -80)
    f.list:SetPoint("BOTTOMRIGHT", -40, 174)
    local bar = CreateFrame("EventFrame", nil, f, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 4, 0)
    bar:SetPoint("BOTTOMLEFT", f.list, "BOTTOMRIGHT", 4, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(32)
    view:SetElementInitializer("Frame", bindRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(f.list, bar, view)

    function f:Skin(theme)
        if skin then return end
        skin = theme
        skin.Shell(self, { bottomBar = 76 })
        skin.Inset(self.Inset)
        skin.CloseButton(self.CloseButton)
        skin.ScrollBar(bar)
        ns.SkinDropdown(skin, self.scope)
        for _, button in ipairs({ self.add, self.keep, self.later, self.disable }) do ns.SkinButton(skin, button) end
        for _, text in ipairs({ self.TitleText, self.summary, question, note }) do skin.Font(text) end
        self.list:ForEachFrame(skinRow)
    end

    function f:Open(request, message, skipped)
        target = request
        target.entries = {}
        for _, addon in ipairs(target.addons) do
            target.entries[#target.entries+1] = { name = addon, info = target.catalog[addon], checked = not (skipped and skipped[addon]) }
        end
        scope = allowed(target, "base") and "base" or allowed(target, "class") and "class" or "character"
        self:SetSize(540, 254 + math.min(8, #target.entries) * 32)
        self.summary:SetText(('Enabled addons not included in "%s":'):format(target.tracked.name))
        if ns.skin then self:Skin(ns.skin) end
        self.list:SetDataProvider(CreateDataProvider(target.entries))
        self.scope:GenerateMenu()
        self:UpdateActions(message)
        self:Show()
    end
    return f
end
