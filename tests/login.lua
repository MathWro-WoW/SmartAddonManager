local ns = {}
local guid = "paladin"
local enabled, installed, frames, timers, popup, menu, inCombat
local reloads, addonWrites, personal

function UnitGUID() return guid end
function UnitClass() return "Paladin", "PALADIN" end
function UnitName() return "Tester" end
function InCombatLockdown() return inCombat end
function ReloadUI() reloads = reloads + 1 end
function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(script, handler) self[script] = handler end
    frames[#frames + 1] = frame
    return frame
end

local function setEnabled(addon, character, state)
    assert(character == guid, "must only change the current character's addon flags")
    enabled[addon] = state
    addonWrites = addonWrites + 1
end
C_AddOns = {
    GetNumAddOns = function() return #installed end,
    GetAddOnInfo = function(index) return installed[index], installed[index], "Description", true, nil, "INSECURE" end,
    GetAddOnEnableState = function(addon, character)
        assert(character == guid)
        return enabled[addon] and 2 or 0
    end,
    GetAddOnDependencies = function(addon)
        if addon == "PallyPower" then return "PaladinLib" end
    end,
    EnableAddOn = function(addon, character) setEnabled(addon, character, true) end,
    DisableAddOn = function(addon, character) setEnabled(addon, character, false) end,
    SaveAddOns = function() end,
}

StaticPopupDialogs, SlashCmdList = {}, {}
function StaticPopup_Show(id, text, text2, data)
    assert(not popup, "must close the previous dialog before showing the next addon")
    local restore = { SetEnabled = function(self, state) self.enabled = state end }
    local definition = assert(StaticPopupDialogs[id])
    popup = { id = id, data = data, text = definition.text:format(text or "", text2 or ""), restore = restore, definition = definition }
    function popup:GetButton1() return self.restore end
    function popup:GetButton() return self end
    if popup.definition.OnShow then popup.definition.OnShow(popup, data) end
    return popup
end
function StaticPopup_FindVisible(id) return popup and popup.id == id and popup or nil end
function StaticPopup_Hide(id) if popup and popup.id == id then popup = nil end end
C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
MenuUtil = { CreateContextMenu = function(owner, generate)
    menu = {}
    generate(owner, { CreateButton = function(_, text, callback, data)
        local choice = { pick = function() callback(data) end, enabled = true }
        menu[text] = choice
        return { SetEnabled = function(_, state) choice.enabled = state end }
    end })
end }

local function event(name)
    for _, frame in ipairs(frames) do
        if frame.events[name] then frame:OnEvent(name) end
    end
end

local function flushTimers()
    local queued = timers
    timers = {}
    for _, run in ipairs(queued) do run() end
end

local function click(action)
    local dialog = assert(popup)
    local handler = dialog.definition[action]
    local keepOpen = handler and handler(dialog, dialog.data)
    if popup == dialog and not keepOpen and action ~= "OnAlt" then popup = nil end
    flushTimers()
end

local function loadAddon()
    ns, frames, timers, popup, menu = {}, {}, {}, nil, nil
    for path in io.lines("SmartAddonManager.toc") do
        if path:match("%.lua$") then assert(loadfile(path))("SmartAddonManager", ns) end
    end
end

local function login(character)
    guid = character or "paladin"
    loadAddon()
    event("PLAYER_LOGIN")
    flushTimers()
end

local function setup()
    personal = { base = { Bags = true }, class = { PALADIN = { PallyPower = true } },
        character = { paladin = { Gather = true } } }
    SmartAddonManagerDB = { selected = "Another", profiles = { Daily = personal, Another = { base = {}, class = {}, character = {} } },
        appliedProfiles = { paladin = { name = "Daily", seen = { Bags = true, PallyPower = true, Gather = true, Old = true } } } }
    enabled = { Bags = true, PallyPower = true, Gather = true, Old = true, MapPins = true, PaladinLib = true }
    installed = { "Bags", "PallyPower", "Gather", "Old", "MapPins", "PaladinLib", "DisabledNew" }
    reloads, addonWrites, inCombat = 0, 0, false
end

setup()
login("untracked")
assert(not popup, "another character's profile or the last browsed profile must not trigger a prompt")
login()
assert(popup and popup.text:find("MapPins", 1, true) and popup.text:find("Daily", 1, true),
    "login must prompt for the new enabled addon against the character's applied profile")
click("OnCancel")
assert(not popup and addonWrites == 0 and reloads == 0 and not personal.base.MapPins, "Leave for Now must not change flags or saved layers")
login()
assert(popup and popup.text:find("MapPins", 1, true), "Leave for Now must offer the addon again on the next login")
click("OnAccept")
assert(not enabled.MapPins and not enabled.Old and enabled.PallyPower and enabled.Gather and enabled.PaladinLib and reloads == 1,
    "restore must apply the baseline, Paladin layer, character layer, and dependencies together")
login()
assert(not popup, "restoring must not re-prompt for disabled addons or required libraries")
enabled.DisabledNew = true
login()
assert(not popup, "a previously installed disabled addon is not a new installation when manually enabled")

for layer, choice in pairs({ base = "Baseline", class = "Class: Paladin", character = "Character: Tester" }) do
    setup()
    login()
    click("OnAlt")
    assert(menu[choice] and menu[choice].enabled, "the layer must be selectable: " .. layer)
    menu[choice].pick()
    flushTimers()
    assert(not popup and enabled.MapPins and addonWrites == 0 and reloads == 0, "adding must keep the addon on without reloading or applying unrelated changes")
    assert((personal.base.MapPins == true) == (layer == "base")
        and (personal.class.PALADIN.MapPins == true) == (layer == "class")
        and (personal.character.paladin.MapPins == true) == (layer == "character"), "only the chosen layer should get the addon")
    assert(enabled.Old and not SmartAddonManagerDB.profiles.Another.base.MapPins, "adding must not affect other flags or profiles")
    login()
    assert(not popup, "an addon saved to the active profile must not be offered again")
end

setup()
personal.character.paladin.MapPins = false
login()
click("OnAlt")
assert(not menu.Baseline.enabled and not menu["Class: Paladin"].enabled and menu["Character: Tester"].enabled,
    "a higher-layer exclusion must not offer a save that cannot keep the addon enabled")

setup()
installed[#installed + 1] = "SecondAddon"
enabled.SecondAddon = true
login()
click("OnAlt")
menu.Baseline.pick()
flushTimers()
assert(popup and popup.text:find("SecondAddon", 1, true) and not personal.base.SecondAddon,
    "saving one of multiple new addons must leave the other available for its own choice")
click("OnCancel")
assert(not popup and enabled.SecondAddon, "deferring the remaining addon must leave it enabled")

setup()
login()
inCombat = true
event("PLAYER_REGEN_DISABLED")
assert(not popup.restore.enabled, "the restore button must be disabled in combat")
click("OnAccept")
assert(popup and addonWrites == 0 and reloads == 0, "a restore attempted in combat must leave flags and the prompt intact")
inCombat = false
event("PLAYER_REGEN_ENABLED")
assert(popup.restore.enabled, "restore must be available again after combat")

setup()
guid = "paladin"
loadAddon()
ns.TrackProfile(SmartAddonManagerDB, guid, "Daily", ns.ReadCatalog(guid))
login()
assert(not popup, "explicitly activating a profile must seed the installed-addon inventory")
ns.TrackProfile(SmartAddonManagerDB, guid)
installed[#installed + 1] = "SecondAddon"
enabled.SecondAddon = true
login()
assert(not popup, "returning to Current Character must stop tracking that character")

print("Login popup tests passed: new addon detection, restore, deferral, three layers, overrides, multiple addons, combat, and tracking")
