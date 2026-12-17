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
    f:SetSize(540, 262)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    table.insert(UISpecialFrames, name)
    local target, skin

    local function label(anchor, y, font)
        local text = f:CreateFontString(nil, "ARTWORK", font)
        text:SetPoint(anchor .. "LEFT", 22, y)
        text:SetPoint(anchor .. "RIGHT", -22, y)
        text:SetJustifyH("LEFT")
        return text
    end
    f.summary = label("TOP", -40, "GameFontHighlight")
    f.destinationLabel = label("BOTTOM", 126, "GameFontNormal")
    f.destinationLabel:SetText("Add to profile for:")
    local note = label("BOTTOM", 56, "GameFontHighlightSmall")

    local function scopeMenu(_, menu)
        if not target then return end
        local player = target.player
        local class, guid = ns.VariantLayers(target.tracked.variant, player.class, target.character)
        local function selected(value) return target.scope == value end
        local function choose(value)
            if not target or not allowed(target, value) then return end
            target.scope = value
            f:UpdateActions()
        end
        menu:CreateRadio("Shared — Everyone using " .. target.tracked.name, selected, choose, "base"):SetEnabled(allowed(target, "base"))
        menu:CreateRadio("Class: " .. player.className .. (class and "" or " (not included)"), selected, choose, "class"):SetEnabled(allowed(target, "class"))
        menu:CreateRadio("Personal: " .. player.name .. (guid and "" or " (not included)"), selected, choose, "character")
    end
    f.scope = ns.Dropdown(f, 496, scopeMenu)
    f.scope:SetPoint("BOTTOMLEFT", 22, 94)

    function f:UpdateActions(message)
        if not target then return end
        local checked, unchecked = false, false
        for _, entry in ipairs(target.entries) do
            if entry.checked then checked = true else unchecked = true end
        end
        local canSave = checked and allowed(target, target.scope)
        self.scope:SetEnabled(checked)
        self.destinationLabel:SetAlpha(checked and 1 or 0.5)
        local combat = InCombatLockdown()
        local blocked = target.disabled and combat
        self.add:SetEnabled(canSave and not blocked)
        self.keep:SetEnabled(checked and not blocked)
        self.disable:SetEnabled(unchecked and (target.disabled or not combat))
        if not message then
            if checked and blocked then
                message = "You can enable checked addons after combat."
            elseif unchecked and combat and not target.disabled then
                message = "You can disable unchecked addons after combat."
            elseif checked and not canSave then
                message = "A more specific setting turns off a checked addon. Choose another destination."
            elseif target.disabled then
                message = unchecked and "Keep Disabled remembers unchecked addons for this profile."
                    or "Enable & Reload turns on checked addons without changing your profile."
            elseif not checked then
                message = "Disable & Reload turns off the unchecked addons on " .. target.player.name .. " only."
            elseif unchecked then
                message = "Keep or save the checked addons, or disable only the unchecked ones."
            else
                message = "Keep Enabled won't change your saved profile."
            end
        end
        note:SetText(message)
    end

    local function submit(action)
        if not target then return end
        if action == "add" then
            action = target.scope
            if not allowed(target, action) then return end
        end
        local names = {}
        for _, entry in ipairs(target.entries) do
            if (not entry.checked) == (action == "disable") then names[#names+1] = entry.name end
        end
        if #names > 0 then respond(target, action, names) end
    end
    f.disable = ns.Button(f, "Disable & Reload", 156, function() submit("disable") end)
    f.disable:SetPoint("BOTTOMLEFT", 22, 16)
    f.keep = ns.Button(f, "Keep Enabled", 148, function() submit("local") end)
    f.keep:SetPoint("BOTTOMLEFT", 186, 16)
    f.add = ns.Button(f, "Add to Profile", 176, function() submit("add") end)
    f.add:SetPoint("BOTTOMRIGHT", -22, 16)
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
                row:GetElementData().checked = not not self:GetChecked()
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
    f.list:SetPoint("BOTTOMRIGHT", -40, 150)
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
        skin.Shell(self, { bottomBar = 50 })
        skin.Inset(self.Inset)
        skin.CloseButton(self.CloseButton)
        skin.ScrollBar(bar)
        ns.SkinDropdown(skin, self.scope)
        for _, button in ipairs({ self.add, self.keep, self.disable }) do ns.SkinButton(skin, button) end
        for _, text in ipairs({ self.TitleText, self.summary, self.destinationLabel, note }) do skin.Font(text) end
        self.list:ForEachFrame(skinRow)
    end

    function f:Open(request, message, choices)
        target = request
        target.entries = {}
        for _, addon in ipairs(target.addons) do
            local checked = not target.disabled
            if choices and choices[addon] ~= nil then checked = choices[addon] end
            target.entries[#target.entries+1] = { name = addon, info = target.catalog[addon], checked = checked }
        end
        local tracked = target.tracked
        target.scope = tracked.pendingScope
        if not target.scope or not allowed(target, target.scope) then
            target.scope = tracked.variant or "character"
        end
        self:SetSize(540, 230 + math.min(8, #target.entries) * 32)
        local single = #target.entries == 1
        self.TitleText:SetText(single and "New addon detected" or "New addons detected")
        local summary = single and 'This addon is enabled but not in your "%s" profile:'
            or 'These addons are enabled but not in your "%s" profile:'
        if target.disabled then
            summary = single and 'This addon is disabled and not in your "%s" profile:'
                or 'These addons are disabled and not in your "%s" profile:'
        end
        self.disable:SetText(target.disabled and "Keep Disabled" or "Disable & Reload")
        self.keep:SetText(target.disabled and "Enable & Reload" or "Keep Enabled")
        self.add:SetText(target.disabled and "Add to Profile & Reload" or "Add to Profile")
        self.summary:SetText(summary:format(target.tracked.name))
        if ns.skin then self:Skin(ns.skin) end
        self.list:SetDataProvider(CreateDataProvider(target.entries))
        self.scope:GenerateMenu()
        self:UpdateActions(message)
        self:Show()
    end
    return f
end
