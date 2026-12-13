local _, ns = ...
local dialog = "SMARTADDONMANAGER_PROFILE_DRIFT"
local dismissed

function ns.TrackProfile(db, character, name, catalog, variant)
    if not name then
        if db.appliedProfiles then db.appliedProfiles[character] = nil end
        return
    end
    local seen = {}
    for addon in pairs(catalog) do seen[addon] = true end
    db.appliedProfiles = db.appliedProfiles or {}
    db.appliedProfiles[character] = { name = name, seen = seen, variant = variant, viewLayer = variant }
end

function ns.DismissLoginPrompt()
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
    local classLayer, characterLayer = ns.VariantLayers(tracked.variant, class, character)
    local plan = ns.Plan(profile, classLayer, characterLayer, catalog)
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

    if #plan.enable + #plan.disable == 0 then return end
    local text = ('Your enabled addons differ from "%s" (%s).'):format(tracked.name, ns.VariantLabel(tracked.variant))
    if addon then text = text .. ("\n\nNew addon enabled: %s"):format(catalog[addon].title) end
    StaticPopup_Show(dialog, text, nil, {
        addon = addon, character = character, class = class, className = className, tracked = tracked, plan = plan,
    }, ns.PrepareLoginChanges(plan, catalog))
end

local function updateRestoreButton(popup)
    popup:GetButton1():SetEnabled(not InCombatLockdown())
end

StaticPopupDialogs[dialog] = {
    text = "%s",
    button1 = "Restore & Reload", button2 = "Leave for Now", button3 = "Add to Profile…",
    DisplayButton3 = function(_, target) return target.addon ~= nil end,
    timeout = 0, whileDead = true, hideOnEscape = true, noCloseOnAlt = true,
    OnShow = updateRestoreButton,
    OnAccept = function(_, target)
        if not activeProfile(target) then return end
        if not ns.Apply(target.plan, target.character) then return true end
        target.tracked.pending = nil
        ReloadUI()
    end,
    OnAlt = function(popup, target)
        local profile = activeProfile(target)
        if not profile or not target.addon then return end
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
            local classLayer, characterLayer = ns.VariantLayers(target.tracked.variant, target.class, target.character)
            local classExcludes = classLayer and excludes("class", classLayer)
            local characterExcludes = characterLayer and excludes("character", characterLayer)
            menu:CreateButton("Baseline", save, "base"):SetEnabled(not characterExcludes and not classExcludes)
            local classLabel = "Class: " .. target.className .. (classLayer and "" or " (other variant)")
            local characterLabel = "Character: " .. UnitName("player") .. (characterLayer and "" or " (other variant)")
            menu:CreateButton(classLabel, save, "class"):SetEnabled(not characterExcludes)
            menu:CreateButton(characterLabel, save, "character")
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
