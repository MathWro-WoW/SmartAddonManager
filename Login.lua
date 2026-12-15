local _, ns = ...
local dialog = "SMARTADDONMANAGER_PROFILE_DRIFT"
local current, dismissed, isReload
local categories = { "Profile updates", "Other differences", "Local changes" }

local function savedChoices(profile, variant, character)
    local _, class = UnitClass("player")
    return ns.Resolve(profile, ns.VariantLayers(variant, class, character))
end

function ns.TrackProfile(db, character, name, catalog, variant)
    if not name then
        if db.appliedProfiles then db.appliedProfiles[character] = nil end
        return
    end
    local saved = savedChoices(db.profiles[name], variant, character)
    local expected = {}
    for addon in pairs(catalog) do expected[addon] = saved[addon] == true end
    db.appliedProfiles = db.appliedProfiles or {}
    db.appliedProfiles[character] = { name = name, expected = expected, variant = variant }
end

function ns.ApplyLocal(db, character, plan)
    local ok, message = ns.Apply(plan, character)
    if not ok then return false, message end
    local tracked = db.appliedProfiles and db.appliedProfiles[character]
    if tracked and db.profiles[tracked.name] then
        local saved = savedChoices(db.profiles[tracked.name], tracked.variant, character)
        local changes = tracked.localChanges or {}
        for _, name in ipairs(plan.enable) do
            changes[name] = not saved[name] or nil
        end
        for _, name in ipairs(plan.disable) do
            if saved[name] then changes[name] = false else changes[name] = nil end
        end
        tracked.localChanges = next(changes) and changes or nil
    end
    return true
end

local function active(target)
    local db = SmartAddonManagerDB
    return current == target and db.appliedProfiles and db.appliedProfiles[target.character] == target.tracked
        and db.profiles[target.tracked.name] == target.profile
end

-- Defer only the exact differences reviewed, not later installations or changes.
local function deferReview(_, target)
    if not active(target) then return end
    local deferred = target.tracked.deferred or {}
    for _, plan in pairs(target.plans) do
        for _, name in ipairs(plan.enable) do deferred[name] = false end
        for _, name in ipairs(plan.disable) do deferred[name] = true end
    end
    target.tracked.deferred = next(deferred) and deferred or nil
    current = nil
end

function ns.DismissLoginPrompt()
    dismissed = true
    if current then deferReview(nil, current) end
    StaticPopup_Hide(dialog)
end

local function prune(choices, catalog, saved)
    if not choices then return end
    for name, enabled in pairs(choices) do
        if not catalog[name] or catalog[name].enabled ~= enabled or (saved[name] == true) == enabled then
            choices[name] = nil
        end
    end
    return next(choices) and choices or nil
end

local function collectChanges(target)
    local tracked, catalog = target.tracked, target.catalog
    local saved = savedChoices(target.profile, tracked.variant, target.character)
    local inventory = tracked.expected or tracked.seen
    local expected, pending = tracked.expected or {}, prune(tracked.pending, catalog, saved) or {}
    tracked.localChanges = prune(tracked.localChanges, catalog, saved)
    tracked.deferred = prune(tracked.deferred, catalog, saved)
    for name in pairs(expected) do
        if not catalog[name] then expected[name] = nil end
    end
    for name, info in pairs(catalog) do
        local want = saved[name] == true
        local differs = want ~= info.enabled
        local intentional = tracked.localChanges and tracked.localChanges[name] ~= nil
        local updated = differs and not intentional and expected[name] ~= nil and expected[name] ~= want
        local new = differs and info.enabled and not intentional
            and ((inventory and inventory[name] == nil) or pending[name])
        -- Keep evidence of an unaccepted update through deferral. False means known and off.
        if not updated then expected[name] = want end
        pending[name] = new or nil
        if differs and not (intentional and isReload) and not (tracked.deferred and tracked.deferred[name] ~= nil) then
            local category = intentional and "Local changes" or updated and "Profile updates" or "Other differences"
            local plan = target.plans[category]
            if not plan then
                plan = { enable = {}, disable = {}, missing = {} }
                target.plans[category] = plan
                target.groups = target.groups + 1
            end
            local list = want and plan.enable or plan.disable
            list[#list + 1] = name
            if new then target.addons[#target.addons + 1] = name end
        end
    end
    tracked.seen, tracked.expected = nil, expected
    tracked.pending = next(pending) and pending or nil
    table.sort(target.addons)
end

local function showPrompt(category, message)
    if dismissed then return end
    local db = SmartAddonManagerDB
    local character = UnitGUID("player")
    local tracked = db.appliedProfiles and db.appliedProfiles[character]
    local profile = tracked and db.profiles[tracked.name]
    if not profile then return end

    local target = { character = character, tracked = tracked, profile = profile, catalog = ns.ReadCatalog(character),
        plans = {}, groups = 0, addons = {} }
    collectChanges(target)
    if target.groups == 0 then return end
    if not target.plans[category] then
        for _, group in ipairs(categories) do
            if target.plans[group] then category = group; break end
        end
    end
    target.category, target.plan = category, target.plans[category]
    local title = ('"%s" (%s)'):format(tracked.name, ns.VariantLabel(tracked.variant))
    local text = "Your enabled addons differ from " .. title .. "."
    if category == "Profile updates" then text = title .. " has been updated."
    elseif category == "Local changes" then text = "Restore your local changes to match " .. title .. "?" end
    if #target.addons == 1 then
        text = text .. "\n\nNew addon enabled: " .. target.catalog[target.addons[1]].title
    elseif #target.addons > 1 then
        text = text .. ("\n\n%d new addons enabled."):format(#target.addons)
    end
    if #target.addons > 0 then
        text = text .. "\nChoose Review to save to the profile or keep locally."
    end
    if target.groups > 1 then
        text = text .. "\n\nOnly the changes below will apply. Choose Review to see other differences."
    end
    if message then text = message .. "\n\n" .. text end
    current = target
    StaticPopup_Show(dialog, text, nil, target, ns.PrepareLoginChanges(target.plan, target.catalog))
end

local function refresh(category, message)
    current = nil
    StaticPopup_Hide(dialog)
    C_Timer.After(0, function() showPrompt(category, message) end)
end

local function addChoices(menu, target, names)
    local tracked, profile = target.tracked, target.profile
    local player = SmartAddonManagerDB.characters[target.character]
    local class, character = ns.VariantLayers(tracked.variant, player.class, target.character)
    local function excludes(layer)
        if not layer then return false end
        for _, name in ipairs(names) do
            if layer[name] == false then return true end
        end
        return false
    end
    local function allowed(scope)
        if scope == "character" or scope == "local" then return true end
        if character and excludes(profile.character[character]) then return false end
        return scope ~= "base" or not class or not excludes(profile.class[class])
    end
    local function save(scope)
        if not active(target) or not allowed(scope) then return end
        local key = scope == "class" and player.class or scope == "character" and target.character or nil
        for _, name in ipairs(names) do
            if scope == "local" then
                tracked.localChanges = tracked.localChanges or {}
                tracked.deferred = tracked.deferred or {}
                tracked.localChanges[name], tracked.deferred[name] = true, true
            else
                ns.SetChoice(profile, scope, key, name, true)
            end
            tracked.pending[name] = nil
        end
        refresh(target.category)
    end
    menu:CreateButton("Shared", save, "base"):SetEnabled(allowed("base"))
    local classLabel = "Class: " .. player.className .. (class and "" or " (not included)")
    local personalLabel = "Personal: " .. player.name .. (character and "" or " (not included)")
    menu:CreateButton(classLabel, save, "class"):SetEnabled(allowed("class"))
    menu:CreateButton(personalLabel, save, "character")
    menu:CreateButton("Keep locally", save, "local")
end

local function review(popup, target)
    if not active(target) then return end
    MenuUtil.CreateContextMenu(popup:GetButton(3), function(_, menu)
        menu:SetScrollMode(320)
        for _, category in ipairs(categories) do
            if category ~= target.category and target.plans[category] then
                menu:CreateButton(category, function() if active(target) then refresh(category) end end)
            end
        end
        if #target.addons == 1 then
            menu:CreateTitle("New addon: " .. target.catalog[target.addons[1]].title)
            addChoices(menu, target, target.addons)
        elseif #target.addons > 1 then
            addChoices(menu:CreateButton("All new addons"), target, target.addons)
            for _, name in ipairs(target.addons) do
                local label = target.catalog[name].title
                if label ~= name then label = label .. " (" .. name .. ")" end
                addChoices(menu:CreateButton(label), target, { name })
            end
        end
    end)
end

local function updateRestoreButton(popup)
    popup:GetButton1():SetEnabled(not InCombatLockdown())
end

StaticPopupDialogs[dialog] = {
    text = "%s",
    button1 = "Restore & Reload", button2 = "Leave for Now", button3 = "Review…",
    DisplayButton3 = function(_, target) return #target.addons > 0 or target.groups > 1 end,
    timeout = 0, whileDead = true, hideOnEscape = true, noCloseOnAlt = true,
    OnShow = updateRestoreButton,
    OnCancel = deferReview,
    OnAlt = review,
    OnAccept = function(_, target)
        if not active(target) then return end
        if InCombatLockdown() then return true end
        local ok, message = ns.Apply(target.plan, target.character)
        if not ok then
            refresh(target.category, message)
            return
        end
        local tracked = target.tracked
        for _, name in ipairs(target.plan.enable) do tracked.expected[name] = true end
        for _, name in ipairs(target.plan.disable) do
            tracked.expected[name] = false
            if tracked.pending then tracked.pending[name] = nil end
        end
        target.plans[target.category] = nil
        deferReview(nil, target)
        ReloadUI()
    end,
}

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, _, reloading)
    if event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent(event)
        local character = UnitGUID("player")
        if not character then return end
        SmartAddonManagerDB = SmartAddonManagerDB or { profiles = {} }
        local db = SmartAddonManagerDB
        local className, class = UnitClass("player")
        db.characters = db.characters or {}
        db.characters[character] = { name = UnitName("player"), realm = GetRealmName(), class = class, className = className }
        local tracked = db.appliedProfiles and db.appliedProfiles[character]
        isReload = reloading
        if tracked and not reloading then tracked.deferred = nil end
        showPrompt()
    else
        local popup = StaticPopup_FindVisible(dialog)
        if popup then updateRestoreButton(popup) end
    end
end)
