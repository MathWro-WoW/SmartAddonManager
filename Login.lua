local _, ns = ...
local dialog = "SMARTADDONMANAGER_NEW_ADDON"
local dismissed

function ns.TrackProfile(db, character, name, catalog)
    if not name then
        if db.appliedProfiles then db.appliedProfiles[character] = nil end
        return
    end
    local seen = {}
    for addon in pairs(catalog) do seen[addon] = true end
    db.appliedProfiles = db.appliedProfiles or {}
    db.appliedProfiles[character] = { name = name, seen = seen }
end

function ns.DismissNewAddonPrompt()
    dismissed = true
    StaticPopup_Hide(dialog)
end

local function activeProfile(target)
    local db = SmartAddonManagerDB
    if db.appliedProfiles[target.character] == target.tracked then
        return db.profiles[target.tracked.name]
    end
end

local function showPrompt()
    if dismissed then return end
    local db = SmartAddonManagerDB
    local character = UnitGUID("player")
    local tracked = db and db.appliedProfiles and db.appliedProfiles[character]
    local profile = tracked and db.profiles[tracked.name]
    if not profile then return end

    local className, class = UnitClass("player")
    local catalog = ns.ReadCatalog(character)
    local plan = ns.Plan(profile, class, character, catalog)
    local pending, addon
    for _, name in ipairs(plan.disable) do
        if not tracked.seen[name] or (tracked.pending and tracked.pending[name]) then
            pending = pending or {}
            pending[name] = true
            addon = addon or name
        end
    end
    for name in pairs(catalog) do tracked.seen[name] = true end
    tracked.pending = pending

    if addon then
        StaticPopup_Show(dialog, catalog[addon].title, tracked.name,
            { addon = addon, character = character, class = class, className = className, tracked = tracked })
    end
end

local function updateRestoreButton(popup)
    popup:GetButton1():SetEnabled(not InCombatLockdown())
end

StaticPopupDialogs[dialog] = {
    text = 'New addon enabled: %s\n\nRestore "%s" and reload, add this addon to a profile layer, or leave things as they are for now.',
    button1 = "Restore & Reload", button2 = "Leave for Now", button3 = "Add to Profile…",
    timeout = 0, whileDead = true, hideOnEscape = true, noCloseOnAlt = true,
    OnShow = updateRestoreButton,
    OnAccept = function(_, target)
        local profile = activeProfile(target)
        if not profile then return end
        if InCombatLockdown() then return true end
        local catalog = ns.ReadCatalog(target.character)
        local plan = ns.Plan(profile, target.class, target.character, catalog)
        local changes = #plan.enable + #plan.disable > 0
        if changes and not ns.Apply(plan, target.character) then return true end
        ns.TrackProfile(SmartAddonManagerDB, target.character, target.tracked.name, catalog)
        if changes then ReloadUI() end
    end,
    OnAlt = function(popup, target)
        local profile = activeProfile(target)
        if not profile then return end
        local function excludes(scope, key)
            local layer = ns.Layer(profile, scope, key)
            return layer and layer[target.addon] == false
        end
        local function save(scope)
            if activeProfile(target) ~= profile then return end
            local key = scope == "class" and target.class or scope == "character" and target.character or nil
            ns.SetChoice(profile, scope, key, target.addon, true)
            target.tracked.pending[target.addon] = nil
            StaticPopup_Hide(dialog)
            C_Timer.After(0, showPrompt)
        end
        MenuUtil.CreateContextMenu(popup:GetButton(3), function(_, menu)
            local characterExcludes = excludes("character", target.character)
            menu:CreateButton("Baseline", save, "base"):SetEnabled(not characterExcludes and not excludes("class", target.class))
            menu:CreateButton("Class: " .. target.className, save, "class"):SetEnabled(not characterExcludes)
            menu:CreateButton("Character: " .. UnitName("player"), save, "character")
        end)
    end,
}

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent(event)
        showPrompt()
    else
        local popup = StaticPopup_FindVisible(dialog)
        if popup then updateRestoreButton(popup) end
    end
end)
