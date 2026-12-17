local addonName, ns = ...
local dialog = "SMARTADDONMANAGER_PROFILE_DRIFT"
local current, dismissed, isReload
local categories = { "Profile updates", "Other differences", "Temporary changes" }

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
    local tracked = db.appliedProfiles and db.appliedProfiles[character]
    if tracked and db.profiles[tracked.name] then
        local saved = savedChoices(db.profiles[tracked.name], tracked.variant, character)
        local changes = tracked.localChanges or {}
        -- WoW can accept part of a batch. A retry only contains the outstanding flags.
        local function record(names, enabled)
            for _, name in ipairs(names) do
                if ok or (C_AddOns.GetAddOnEnableState(name, character) > 0) == enabled then
                    if (saved[name] == true) == enabled then changes[name] = nil else changes[name] = enabled end
                end
            end
        end
        record(plan.enable, true)
        record(plan.disable, false)
        tracked.localChanges = next(changes) and changes or nil
    end
    return ok, message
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
    for name in pairs(target.tracked.pending or {}) do deferred[name] = target.catalog[name].enabled end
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
    if ns.newAddons then ns.newAddons:Hide() end
    StaticPopup_Hide(dialog)
end

local function prune(choices, catalog, saved, pending)
    if not choices then return end
    for name, enabled in pairs(choices) do
        if not catalog[name] or catalog[name].enabled ~= enabled
            or ((saved[name] == true) == enabled and not (pending and pending[name] ~= nil)) then
            choices[name] = nil
        end
    end
    return next(choices) and choices or nil
end

local function collectChanges(target)
    local tracked, catalog = target.tracked, target.catalog
    local saved = savedChoices(target.profile, tracked.variant, target.character)
    -- Acknowledgements belong to this installation, not to the profile's enabled choices.
    local keptDisabled = target.profile.keptDisabled
    if keptDisabled then
        for name in pairs(keptDisabled) do
            if not catalog[name] then keptDisabled[name] = nil end
        end
        if not next(keptDisabled) then target.profile.keptDisabled = nil end
    end
    local inventory = tracked.expected or tracked.seen
    local expected, pending = tracked.expected or {}, tracked.pending or {}
    if not next(pending) then tracked.pendingScope = nil end
    for name in pairs(pending) do
        if not catalog[name] or saved[name] then pending[name] = nil end
    end
    local disabled = {}
    tracked.localChanges = prune(tracked.localChanges, catalog, saved)
    tracked.deferred = prune(tracked.deferred, catalog, saved, pending)
    for name in pairs(expected) do
        if not catalog[name] then expected[name] = nil end
    end
    for name, info in pairs(catalog) do
        local want = saved[name] == true
        local differs = want ~= info.enabled
        local intentional = tracked.localChanges and tracked.localChanges[name] ~= nil
        local updated = differs and not intentional and expected[name] ~= nil and expected[name] ~= want
        local new = not want and not intentional
            and ((inventory and inventory[name] == nil) or pending[name] == info.enabled)
            and (info.enabled or not (keptDisabled and keptDisabled[name]))
        -- Keep evidence of an unaccepted update through deferral. False means known and off.
        if not updated then expected[name] = want end
        if new then pending[name] = info.enabled else pending[name] = nil end
        local deferred = tracked.deferred and tracked.deferred[name] ~= nil
        if new and not deferred then
            local list = info.enabled and target.addons or disabled
            list[#list + 1] = name
        elseif differs and not (intentional and isReload) and not deferred then
            local category = intentional and "Temporary changes" or updated and "Profile updates" or "Other differences"
            local plan = target.plans[category]
            if not plan then
                plan = { enable = {}, disable = {}, missing = {} }
                target.plans[category] = plan
                target.groups = target.groups + 1
            end
            local list = want and plan.enable or plan.disable
            list[#list + 1] = name
        end
    end
    tracked.seen, tracked.expected = nil, expected
    tracked.pending = next(pending) and pending or nil
    if not tracked.pending then tracked.pendingScope = nil end
    if #target.addons == 0 and #disabled > 0 then
        target.addons, target.disabled = disabled, true
    end
    table.sort(target.addons)
end

local handleInstall

local function showPrompt(category, message, choices)
    if dismissed then return end
    local db = SmartAddonManagerDB
    local character = UnitGUID("player")
    local tracked = db.appliedProfiles and db.appliedProfiles[character]
    local profile = tracked and db.profiles[tracked.name]
    if not profile then return end

    local target = { character = character, tracked = tracked, profile = profile, catalog = ns.ReadCatalog(character),
        plans = {}, groups = 0, addons = {} }
    collectChanges(target)
    if #target.addons > 0 then
        current = target
        target.player = db.characters[character]
        if not ns.newAddons then ns.newAddons = ns.CreateAddonReview(handleInstall) end
        ns.newAddons:Open(target, message, choices)
        return
    end
    if target.groups == 0 then return end
    if not target.plans[category] then
        for _, group in ipairs(categories) do
            if target.plans[group] then category = group; break end
        end
    end
    target.category, target.plan = category, target.plans[category]
    local title = ('"%s" (%s)'):format(tracked.name, ns.VariantLabel(tracked.variant))
    local text = "Your enabled addons differ from " .. title .. "."
    if category == "Profile updates" then
        text = title .. " has been updated. Apply these changes to this character?"
    elseif category == "Temporary changes" then
        text = "You have temporary changes on " .. UnitName("player") .. ". Restore the settings from " .. title .. "?"
    end
    if target.groups > 1 then
        text = text .. "\n\nOnly the changes below will apply. Choose Review to see other differences."
    end
    if message then text = message .. "\n\n" .. text end
    current = target
    StaticPopup_Show(dialog, text, nil, target, ns.PrepareLoginChanges(target.plan, target.catalog))
end

local function refresh(category, message, choices)
    current = nil
    if ns.newAddons then ns.newAddons:Hide() end
    StaticPopup_Hide(dialog)
    C_Timer.After(0, function() showPrompt(category, message, choices) end)
end

local function reviewChoices(target)
    local choices = {}
    for _, entry in ipairs(target.entries) do choices[entry.name] = entry.checked end
    return choices
end

local function refreshIfChanged(target)
    if not ns.FlagsChanged(target.catalog, target.character) then return false end
    local choices = target.entries and reviewChoices(target)
    for name, enabled in pairs(target.tracked.pending or {}) do
        local live = C_AddOns.GetAddOnEnableState(name, target.character) > 0
        if live ~= enabled then
            target.tracked.pending[name] = live
            if choices then choices[name] = nil end
        end
    end
    refresh(target.category, "Your addons changed. Review the updated list.", choices)
    return true
end

handleInstall = function(target, action, names)
    if not active(target) then return end
    local tracked = target.tracked
    tracked.pendingScope = target.scope
    if action ~= "later" and refreshIfChanged(target) then return end
    if target.disabled and action == "disable" then
        local profile = target.profile
        profile.keptDisabled = profile.keptDisabled or {}
        for _, name in ipairs(names) do
            profile.keptDisabled[name] = true
            tracked.pending[name] = nil
        end
        refresh(nil, nil, reviewChoices(target))
        return
    end
    local enabling = target.disabled and action ~= "later"
    if enabling then
        if InCombatLockdown() then return end
        local ok, message = ns.Apply({ enable = names, disable = {} }, target.character)
        if not ok then
            local partial = false
            for _, name in ipairs(names) do
                if C_AddOns.GetAddOnEnableState(name, target.character) > 0 then
                    tracked.pending[name], partial = true, true
                end
            end
            if partial then refresh(nil, message, reviewChoices(target))
            else ns.newAddons:UpdateActions(message) end
            return
        end
    elseif action == "disable" then
        if InCombatLockdown() then return end
        local ok, message = ns.Apply({ enable = {}, disable = names }, target.character)
        if not ok then
            refresh(nil, message, reviewChoices(target))
            return
        end
        for _, name in ipairs(names) do tracked.pending[name] = nil end
        current = nil
        ns.RequestReload()
        ns.newAddons:Hide()
        return
    end

    local key = action == "class" and target.player.class or action == "character" and target.character or nil
    local class, guid = ns.VariantLayers(tracked.variant, target.player.class, target.character)
    local temporary = action == "local" or (action == "class" and not class) or (action == "character" and not guid)
    for _, name in ipairs(names) do
        if action ~= "local" and action ~= "later" then
            ns.SetChoice(target.profile, action, key, name, true)
        end
        if action == "later" or temporary then
            tracked.deferred = tracked.deferred or {}
            tracked.deferred[name] = temporary or target.catalog[name].enabled
            if temporary then
                tracked.localChanges = tracked.localChanges or {}
                tracked.localChanges[name] = true
            end
        end
        if action ~= "later" then tracked.pending[name] = nil end
    end
    if enabling then
        current = nil
        ns.RequestReload()
        ns.newAddons:Hide()
    else
        refresh(nil, nil, #names < #target.entries and reviewChoices(target) or nil)
    end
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
    end)
end

local function updateRestoreButton(popup)
    popup:GetButton1():SetEnabled(not InCombatLockdown())
end

StaticPopupDialogs[dialog] = {
    text = "%s",
    button1 = "Restore & Reload", button2 = "Leave for Now", button3 = "Review…",
    DisplayButton3 = function(_, target) return target.groups > 1 end,
    timeout = 0, whileDead = true, hideOnEscape = true, noCloseOnAlt = true,
    OnShow = updateRestoreButton,
    OnCancel = deferReview,
    OnAlt = review,
    OnAccept = function(_, target)
        if not active(target) then return end
        if InCombatLockdown() then return true end
        if refreshIfChanged(target) then return end
        local ok, message = ns.Apply(target.plan, target.character)
        if not ok then
            refresh(target.category, message)
            return
        end
        local tracked = target.tracked
        for _, name in ipairs(target.plan.enable) do tracked.expected[name] = true end
        for _, name in ipairs(target.plan.disable) do
            tracked.expected[name] = false
        end
        target.plans[target.category] = nil
        deferReview(nil, target)
        ns.RequestReload()
    end,
}

local manualReload = "SMARTADDONMANAGER_MANUAL_RELOAD"
StaticPopupDialogs[manualReload] = {
    text = "Your changes were saved, but WoW blocked the reload. Type /reload to finish applying them.",
    button1 = OKAY, timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Restriction events fire synchronously. Keep the reload on the original click.
local reloadEvents = CreateFrame("Frame")
local blocked
reloadEvents:SetScript("OnEvent", function(_, _, source, operation)
    if source == addonName and (operation == "Reload()" or operation == "Reload" or operation == "C_UI.Reload") then
        blocked = true
    end
end)

function ns.RequestReload()
    blocked = false
    reloadEvents:RegisterEvent("ADDON_ACTION_BLOCKED")
    reloadEvents:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    ReloadUI()
    reloadEvents:UnregisterEvent("ADDON_ACTION_BLOCKED")
    reloadEvents:UnregisterEvent("ADDON_ACTION_FORBIDDEN")
    if blocked then StaticPopup_Show(manualReload) end
    return not blocked
end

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
        if tracked and not reloading then tracked.deferred, tracked.pendingScope = nil, nil end
        showPrompt()
    else
        if ns.newAddons and ns.newAddons:IsShown() then ns.newAddons:UpdateActions() end
        local popup = StaticPopup_FindVisible(dialog)
        if popup then updateRestoreButton(popup) end
    end
end)
