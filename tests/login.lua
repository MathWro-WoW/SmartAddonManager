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
    function frame:CreateFontString()
        return { SetPoint = function() end, SetJustifyH = function() end, SetWordWrap = function() end,
            SetText = function(self, text) self.text = text end, SetTextColor = function() end }
    end
    frame.SetPoint, frame.SetWidth, frame.SetHeight, frame.SetClampedToScreen, frame.EnableMouse =
        function() end, function() end, function() end, function() end, function() end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    frames[#frames + 1] = frame
    return frame
end

function CreateScrollBoxListLinearView()
    return { SetElementExtent = function() end,
        SetElementInitializer = function(self, _, initializer) self.initialize = initializer end }
end
function CreateDataProvider(entries) return entries end
ScrollBoxConstants = { RetainScrollPosition = true }
ScrollUtil = { InitScrollBoxListWithScrollBar = function(list, _, view)
    function list:SetDataProvider(entries)
        self.labels = {}
        for _, entry in ipairs(entries) do
            local row = CreateFrame()
            view.initialize(row, entry)
            self.labels[#self.labels + 1] = row.label.text
        end
    end
end }
GREEN_FONT_COLOR = { GetRGB = function() return 0, 1, 0 end }
RED_FONT_COLOR = { GetRGB = function() return 1, 0, 0 end }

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
function StaticPopup_Show(id, text, text2, data, insertedFrame)
    assert(not popup, "must close the previous dialog before showing the next addon")
    local restore = { SetEnabled = function(self, state) self.enabled = state end }
    local definition = assert(StaticPopupDialogs[id])
    popup = { id = id, data = data, text = definition.text:format(text or "", text2 or ""), restore = restore, definition = definition }
    popup.changes = insertedFrame and table.concat(insertedFrame.panel.list.labels, "|")
    popup.canAdd = definition.button3 and (not definition.DisplayButton3 or definition.DisplayButton3(popup, data))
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
    personal = { base = { Bags = true }, class = { PALADIN = { PallyPower = true, PaladinLib = true } },
        character = { paladin = { Gather = true } } }
    SmartAddonManagerDB = { selected = "Another", profiles = { Daily = personal, Another = { base = {}, class = {}, character = {} } },
        appliedProfiles = { paladin = { name = "Daily", seen = { Bags = true, PallyPower = true, Gather = true, Old = true } } } }
    enabled = { Bags = true, PallyPower = true, Gather = true, Old = true, MapPins = true, PaladinLib = true }
    installed = { "Bags", "PallyPower", "Gather", "Old", "MapPins", "PaladinLib", "DisabledNew" }
    reloads, addonWrites, inCombat = 0, 0, false
end

for _, variant in ipairs({ "base", "class", "character" }) do
    setup()
    guid = "paladin"
    loadAddon()
    ns.TrackProfile(SmartAddonManagerDB, guid, "Daily", ns.ReadCatalog(guid), variant)
    local includesClass, includesCharacter = variant ~= "base", variant == "character"
    enabled = { Bags = false, PallyPower = includesClass, PaladinLib = includesClass, Gather = includesCharacter }
    login()
    assert(popup and popup.changes == "+ Bags" and not popup.canAdd,
        "login must only preview changes for the applied variant: " .. variant)
    click("OnAccept")
    assert(enabled.Bags and enabled.PallyPower == includesClass and enabled.Gather == includesCharacter
        and enabled.PaladinLib == includesClass and reloads == 1, "restore must not switch the applied variant: " .. variant)
    login()
    assert(not popup, "a restored variant must not trigger another prompt")
end

setup()
guid = "paladin"
loadAddon()
ns.TrackProfile(SmartAddonManagerDB, guid, "Daily", ns.ReadCatalog(guid), "class")
personal.class.PALADIN.PaladinLib = false
enabled = { Bags = true, PallyPower = true, PaladinLib = true }
login()
assert(popup and popup.changes == "- PaladinLib" and not popup.canAdd,
    "a baseline or class change made on another character must preview disabling an excluded dependency")
click("OnAccept")
assert(enabled.PallyPower and not enabled.PaladinLib and addonWrites == 1 and reloads == 1,
    "login restore must only disable the excluded dependency, not its selected dependant")
login()
assert(not popup, "a disabled dependency must not be re-enabled by a later login")

setup()
guid = "paladin"
loadAddon()
ns.TrackProfile(SmartAddonManagerDB, guid, "Daily", ns.ReadCatalog(guid), "base")
enabled = { Bags = true, MapPins = true }
installed[#installed + 1] = "NewPins"
enabled.NewPins = true
personal.character.paladin.NewPins = false
login()
assert(popup and popup.canAdd and popup.changes == "- MapPins|- NewPins", "Baseline must not restore unused overrides")
click("OnAlt")
assert(menu.Baseline.enabled, "an exclusion outside the active variant must not block saving to Baseline")
menu["Class: Paladin (other variant)"].pick()
flushTimers()
assert(personal.class.PALADIN.NewPins and not personal.base.NewPins and enabled.NewPins and addonWrites == 0,
    "saving to another variant may change the saved layer but must not switch variants or change live addon flags")
assert(popup and not popup.canAdd and popup.changes == "- MapPins|- NewPins",
    "saving to a different variant must not remove the addon from the active variant's restore preview")

setup()
guid = "returning-alt"
loadAddon()
personal.base.Old = true
enabled.Gather, enabled.MapPins = false, false
ns.TrackProfile(SmartAddonManagerDB, guid, "Daily", ns.ReadCatalog(guid))
personal.base.Old, personal.base.MapPins = nil, true
SmartAddonManagerDB.hideChanges = true
login("returning-alt")
assert(popup and popup.changes == "- Old|+ MapPins" and not popup.canAdd,
    "a returning alt must see what the saved profile would enable and disable even without newly installed addons")
click("OnCancel")
assert(enabled.Old and not enabled.MapPins and addonWrites == 0, "leaving the preview must not apply the new profile")
login("returning-alt")
click("OnAccept")
assert(not enabled.Old and enabled.MapPins and enabled.PallyPower and not enabled.Gather and reloads == 1,
    "restoring a returning alt must use today's baseline, its class, and only its own character overrides")
login("returning-alt")
assert(not popup, "a returning alt should stop seeing the preview once its flags match the saved profile")

setup()
login("untracked")
assert(not popup, "another character's profile or the last browsed profile must not trigger a prompt")
login()
assert(popup and popup.text:find("MapPins", 1, true) and popup.text:find("Daily", 1, true) and popup.canAdd,
    "login must prompt for the new enabled addon against the character's applied profile")
assert(popup.changes == "- MapPins|- Old", "the new-addon popup must show all changes that Restore would make")
click("OnCancel")
assert(not popup and addonWrites == 0 and reloads == 0 and not personal.base.MapPins, "Leave for Now must not change flags or saved layers")
login()
assert(popup and popup.text:find("MapPins", 1, true), "Leave for Now must offer the addon again on the next login")
click("OnAccept")
assert(not enabled.MapPins and not enabled.Old and enabled.PallyPower and enabled.Gather and enabled.PaladinLib and reloads == 1,
    "restore must keep the manually selected library and other choices in the composed profile")
login()
assert(not popup, "restoring must not re-prompt when live flags match the saved profile")
enabled.DisabledNew = true
login()
assert(popup and not popup.canAdd and popup.changes == "- DisabledNew",
    "manually enabling a known addon may cause drift, but must not be offered as a new installation")

for layer, choice in pairs({ base = "Baseline", class = "Class: Paladin", character = "Character: Tester" }) do
    setup()
    login()
    click("OnAlt")
    assert(menu[choice] and menu[choice].enabled, "the layer must be selectable: " .. layer)
    menu[choice].pick()
    flushTimers()
    assert(popup and not popup.canAdd and popup.changes == "- Old", "saving must remove only the added addon from the preview")
    assert(enabled.MapPins and addonWrites == 0 and reloads == 0, "adding must keep the addon on without reloading or applying unrelated changes")
    assert((personal.base.MapPins == true) == (layer == "base")
        and (personal.class.PALADIN.MapPins == true) == (layer == "class")
        and (personal.character.paladin.MapPins == true) == (layer == "character"), "only the chosen layer should get the addon")
    assert(enabled.Old and not SmartAddonManagerDB.profiles.Another.base.MapPins, "adding must not affect other flags or profiles")
    login()
    assert(popup and not popup.canAdd and popup.changes == "- Old", "an addon saved to the active profile must not be offered again")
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
assert(popup and not popup.canAdd, "explicitly activating a profile must seed the installed-addon inventory")
ns.TrackProfile(SmartAddonManagerDB, guid)
installed[#installed + 1] = "SecondAddon"
enabled.SecondAddon = true
login()
assert(not popup, "returning to Current Character must stop tracking that character")

print("Login popup tests passed: saved variants, returning alt, changes preview, new addons, restore, deferral, overrides, combat, and tracking")
