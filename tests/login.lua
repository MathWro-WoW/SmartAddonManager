local ns = {}
local guid = "paladin"
local enabled, installed, frames, timers, popup, menu, inCombat
local reloads, addonWrites, personal, rejected

function UnitGUID() return guid end
function UnitClass() return "Paladin", "PALADIN" end
function UnitName() return "Tester" end
function GetRealmName() return guid == "untracked" and "Other Realm" or "Home Realm" end
function InCombatLockdown() return inCombat end
function ReloadUI() reloads = reloads + 1 end
local review, flushTimers
local function noop() end
local function newMenu()
    local entries = { SetScrollMode = noop, SetEnabled = function(self, state) self.enabled = state end }
    function entries:CreateButton(text, callback, data)
        local choice = { enabled = true, SetEnabled = self.SetEnabled }
        function choice.pick() assert(choice.enabled); callback(data) end
        self[text] = choice
        return choice
    end
    function entries:CreateRadio(text, selected, callback, data)
        local choice = self:CreateButton(text, callback, data)
        choice.selected = selected(data)
        self[data] = choice
        return choice
    end
    return entries
end
function CreateFrame(kind, name, parent, template)
    local frame = { events = {}, enabled = true }
    if name == "SmartAddonManagerNewAddons" then review = frame end
    if template == "BasicFrameTemplateWithInset" then frame.TitleText = CreateFrame("Font") end
    if kind == "DropdownButton" then frame.Text = CreateFrame("Font") end
    function frame:SetText(text) self.text = text end
    function frame:SetEnabled(value) self.enabled = value end
    function frame:SetChecked(value) self.checked = value end
    function frame:GetChecked() return self.checked end
    function frame:GetElementData() return self.entry end
    function frame:SetupMenu(callback) self.generate = callback end
    function frame:GenerateMenu() self.menu = newMenu(); self:generate(self.menu) end
    function frame:CreateTexture()
        return { SetTexture=noop, SetPoint=noop, SetSize=noop, SetVertexColor=noop }
    end
    function frame:click()
        assert(self.enabled, self.text)
        if kind == "CheckButton" then self.checked = not self.checked end
        self:OnClick()
        flushTimers()
    end
    frame.SetSize, frame.SetFrameStrata, frame.SetJustifyH, frame.ClearAllPoints = noop, noop, noop, noop
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:UnregisterEvent(event) self.events[event] = nil end
    function frame:SetScript(script, handler) self[script] = handler end
    function frame:CreateFontString()
        return { SetPoint = function() end, SetJustifyH = function() end, SetWordWrap = function() end,
            SetAlpha = function(self, alpha) self.alpha = alpha end,
            SetText = function(self, text) self.text = text end, SetTextColor = function() end }
    end
    frame.SetPoint, frame.SetWidth, frame.SetHeight, frame.SetClampedToScreen, frame.EnableMouse =
        function() end, function() end, function() end, function() end, function() end
    function frame:Show() self.shown = true end
    function frame:Hide()
        if self.shown then self.shown = false; if self.OnHide then self:OnHide() end end
    end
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
        self.labels, self.rows = {}, {}
        for _, entry in ipairs(entries) do
            local row = CreateFrame()
            row.entry = entry
            view.initialize(row, entry)
            self.rows[entry.name] = row
            self.labels[#self.labels + 1] = row.label.text
        end
    end
    function list:ForEachFrame(callback) for _, row in pairs(self.rows or {}) do callback(row) end end
end }
GREEN_FONT_COLOR = { GetRGB = function() return 0, 1, 0 end }
RED_FONT_COLOR = { GetRGB = function() return 1, 0, 0 end }

local function setEnabled(addon, character, state)
    assert(character == guid, "must only change the current character's addon flags")
    if addon == rejected then return end
    enabled[addon] = state
    addonWrites = addonWrites + 1
end
C_AddOns = {
    GetNumAddOns = function() return #installed end,
    GetAddOnInfo = function(index)
        local name = installed[index]
        return name, name:gsub("_", " "), "Description", true, nil, "INSECURE"
    end,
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
    menu = newMenu()
    generate(owner, menu)
end }

local function event(name, ...)
    for _, frame in ipairs(frames) do
        if frame.events[name] then frame:OnEvent(name, ...) end
    end
end

flushTimers = function()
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
    review, UISpecialFrames = nil, {}
    for path in io.lines("SmartAddonManager.toc") do
        if path:match("%.lua$") then assert(loadfile(path))("SmartAddonManager", ns) end
    end
end

local function login(character, reloading)
    guid = character or "paladin"
    loadAddon()
    event("PLAYER_LOGIN")
    event("PLAYER_ENTERING_WORLD", not reloading, reloading)
    flushTimers()
end

local function setup()
    personal = { base = { Bags = true }, class = { PALADIN = { PallyPower = true, PaladinLib = true } },
        character = { paladin = { Gather = true } } }
    SmartAddonManagerDB = { selected = "Another", profiles = { Daily = personal, Another = { base = {}, class = {}, character = {} } },
        appliedProfiles = { paladin = { name = "Daily", seen = { Bags = true, PallyPower = true, Gather = true, Old = true, DisabledNew = true } } } }
    enabled = { Bags = true, PallyPower = true, Gather = true, Old = true, MapPins = true, PaladinLib = true }
    installed = { "Bags", "PallyPower", "Gather", "Old", "MapPins", "PaladinLib", "DisabledNew" }
    reloads, addonWrites, inCombat, rejected = 0, 0, false, nil
end

setup()
SmartAddonManagerDB = nil
login("untracked")
login()
local characters = SmartAddonManagerDB and SmartAddonManagerDB.characters
assert(characters and characters.untracked.name == "Tester" and characters.untracked.realm == "Other Realm"
    and characters.paladin.name == "Tester" and characters.paladin.realm == "Home Realm"
    and characters.paladin.class == "PALADIN" and characters.paladin.className == "Paladin" and not popup,
    "same-named characters must be collected separately even before a profile exists")

setup()
enabled.Old, enabled.MapPins = false, false
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
login()
local assignment = SmartAddonManagerDB.appliedProfiles.paladin
assert(ns.ApplyLocal(SmartAddonManagerDB, guid, { disable = { "Bags" }, enable = { "Old" } }))
assert(not enabled.Bags and enabled.Old and personal.base.Bags and not personal.base.Old
    and SmartAddonManagerDB.appliedProfiles.paladin == assignment, "local apply must keep the saved setup and assignment")
login(nil, true)
assert(not popup, "local edits must survive reload without a restore prompt")
installed[#installed + 1] = "NewPins"
enabled.NewPins = true
login(nil, true)
assert(review.shown and review.list.rows.NewPins and not review.list.rows.Old and not popup,
    "only unrelated changes should prompt on reload")
assert(not review.disable.enabled)
local heading = review.destinationLabel
local fullAlpha = heading.alpha
review.list.rows.NewPins.check:click()
assert(not review.scope.enabled and heading.alpha < fullAlpha)
review.list.rows.NewPins.check:click()
assert(review.scope.enabled and heading.alpha == fullAlpha)
review.list.rows.NewPins.check:click()
assert(review.disable.enabled and not review.add.enabled and not review.keep.enabled and enabled.NewPins)
review.disable:click()
login(nil, true)
assert(not popup and enabled.Old and not enabled.Bags, "restoring another addon must preserve local edits")
login()
assert(popup and popup.changes == "- Old|+ Bags" and popup.text:find("temporary", 1, true),
    "next character login must identify and offer to restore both local edits")
click("OnAccept")
assert(enabled.Bags and not enabled.Old)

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
assert(review.list.rows.NewPins and not review.list.rows.MapPins, "separate new installs from known changes")
assert(review.scope.menu.base.enabled, "an inactive exclusion must not block saving to Shared")
assert(review.scope.menu.base.selected, "Shared-only assignments should start on Shared")
review.scope.menu.class.pick()
review.add:click()
assert(personal.class.PALADIN.NewPins and not personal.base.NewPins and enabled.NewPins and addonWrites == 0,
    "saving to another variant may change the saved layer but must not switch variants or change live addon flags")
assert(popup and not popup.canAdd and popup.changes == "- MapPins",
    "saving outside the active settings must not immediately ask to undo the new addon")
click("OnAccept")
login(nil, true)
assert(enabled.NewPins and not popup and not review)
login()
assert(popup and popup.changes == "- NewPins" and popup.text:find("temporary", 1, true))

setup()
guid = "returning-alt"
loadAddon()
personal.base.Old = true
enabled.Gather, enabled.MapPins = false, false
ns.TrackProfile(SmartAddonManagerDB, guid, "Daily", ns.ReadCatalog(guid))
personal.base.Old, personal.base.MapPins = nil, true
SmartAddonManagerDB.hideChanges = true
login("returning-alt")
assert(popup and popup.changes == "- Old|+ MapPins" and not popup.canAdd and popup.text:find("updated", 1, true),
    "a returning alt must see what the saved profile would enable and disable even without newly installed addons")
click("OnCancel")
assert(enabled.Old and not enabled.MapPins and addonWrites == 0, "leaving the preview must not apply the new profile")
login("returning-alt", true)
assert(not popup, "a declined update must not immediately return on reload")
login("returning-alt", true)
assert(not popup, "a declined update must remain deferred across repeated reloads")
login("returning-alt")
assert(popup and popup.text:find("updated", 1, true), "a deferred update is still a known change next login")
click("OnAccept")
assert(not enabled.Old and enabled.MapPins and enabled.PallyPower and not enabled.Gather and reloads == 1,
    "restoring a returning alt must use today's baseline, its class, and only its own character overrides")
login("returning-alt")
assert(not popup, "a returning alt should stop seeing the preview once its flags match the saved profile")

setup()
login("untracked")
assert(not popup, "another character's profile or the last browsed profile must not trigger a prompt")
login()
assert(review.shown and review.list.rows.MapPins.check.checked and review.summary.text:find("Daily", 1, true))
assert(not review.list.rows.Old and not popup, "a known difference is not a new addon")
review:Hide()
flushTimers()
assert(popup and popup.changes == "- Old" and not popup.text:find("updated", 1, true))
click("OnCancel")
assert(not popup and addonWrites == 0 and reloads == 0 and not personal.base.MapPins)
login()
assert(review.shown and review.list.rows.MapPins, "closing defers the review to the next login")
review.list.rows.MapPins.check:click()
review.disable:click()
assert(not enabled.MapPins and enabled.Old and enabled.PallyPower and enabled.Gather and enabled.PaladinLib and reloads == 1,
    "disabling new addons must not restore unrelated differences")
login(nil, true)
assert(popup.changes == "- Old")
click("OnAccept")
login()
assert(not popup, "restoring must not re-prompt when live flags match the saved profile")
enabled.DisabledNew = true
login()
assert(popup and not popup.canAdd and popup.changes == "- DisabledNew",
    "manually enabling a known addon may cause drift, but must not be offered as a new installation")

for _, layer in ipairs({ "base", "class", "character" }) do
    setup()
    login()
    review.scope.menu[layer].pick()
    assert(not personal.base.MapPins and not personal.class.PALADIN.MapPins and not personal.character.paladin.MapPins)
    review.add:click()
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
assert(not review.scope.menu.base.enabled and not review.scope.menu.class.enabled and review.scope.menu.character.selected,
    "a higher-layer exclusion must not offer a save that cannot keep the addon enabled")

setup()
installed[#installed + 1] = "SecondAddon"
enabled.SecondAddon = true
login()
assert(review.list.rows.MapPins.check.checked and review.list.rows.SecondAddon.check.checked)
assert(review.scope.menu.character.selected, "legacy assignments include Personal")
review.scope.menu.base.pick()
review.add:click()
assert(personal.base.MapPins and personal.base.SecondAddon and not personal.base.Old
    and popup and popup.changes == "- Old" and not popup.canAdd and addonWrites == 0,
    "batch save must only add new installations and leave unrelated differences for review")

setup()
installed[#installed + 1] = "SecondAddon"
enabled.SecondAddon = true
personal.character.paladin.MapPins = false
login()
assert(not review.scope.menu.base.enabled)
review.list.rows.MapPins.check:click()
assert(review.scope.menu.base.enabled, "an excluded unchecked addon must not block Shared")
review.list.rows.MapPins.check:click()
review.list.rows.SecondAddon.check:click()
review.keep:click()
assert(review.shown and review.list.rows.SecondAddon and not review.list.rows.MapPins
    and not personal.base.MapPins and personal.character.paladin.MapPins == false)
assert(not review.list.rows.SecondAddon.check.checked and review.disable.enabled)
review.list.rows.SecondAddon.check:click()
review.scope.menu.base.pick()
review.add:click()
assert(enabled.MapPins and personal.base.SecondAddon and popup.changes == "- Old" and addonWrites == 0)
click("OnAccept")
login(nil, true)
assert(not popup and enabled.MapPins, "restoring another difference must preserve an intentional local addition")
login()
assert(popup and not popup.canAdd and popup.changes == "- MapPins" and popup.text:find("temporary", 1, true),
    "kept installations become local changes, not repeated new-install prompts")

setup()
enabled.MapPins, enabled.Old = false, false
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
login()
assert(ns.ApplyLocal(SmartAddonManagerDB, guid, { disable = { "Bags" }, enable = {} }))
personal.base.Old = true
enabled.Gather = false
installed[#installed + 1] = "NewPins"
enabled.NewPins = true
login()
assert(review.list.rows.NewPins and not popup)
review.keep:click()
assert(popup and popup.changes == "+ Old" and popup.text:find("updated", 1, true) and popup.canAdd,
    "only a confirmed update should be in the update plan alongside local changes and unknown drift")
click("OnAlt")
menu["Temporary changes"].pick()
flushTimers()
assert(popup and popup.changes == "+ Bags", "a mixed login must still offer restoration of earlier local edits")
click("OnAlt")
menu["Profile updates"].pick()
flushTimers()
click("OnAccept")
assert(enabled.Old and not enabled.Bags and not enabled.Gather and enabled.NewPins and reloads == 1,
    "applying updates must preserve unrelated intentional and uncertain differences")
login(nil, true)
assert(not popup, "a deliberate update must not immediately reopen the other reviews")

setup()
login()
review:Hide()
flushTimers()
click("OnCancel")
login(nil, true)
assert(not review and not popup, "declining must defer both new addons and uncertain differences through a reload")
installed[#installed + 1] = "Later"
enabled.Later = true
login(nil, true)
assert(review.list.rows.Later and not review.list.rows.MapPins, "deferral must not hide another installation")
review:Hide()
flushTimers()
login()
assert(review.list.rows.Later and review.list.rows.MapPins, "all deferred installations return next login")
ns.DismissLoginPrompt()
login(nil, true)
assert(not popup and not review, "opening the manager must dismiss both reviews through a deliberate reload")

setup()
enabled.MapPins, enabled.Old = false, false
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
login()
installed = { "PallyPower", "Gather", "Old", "MapPins", "PaladinLib", "DisabledNew" }
login()
assert(not popup and personal.base.Bags, "missing-only changes must not prompt or erase choices")
installed[#installed + 1] = "Bags"
enabled.Bags = false
login()
assert(popup and not popup.canAdd and popup.changes == "+ Bags" and not popup.text:find("updated", 1, true),
    "reinstalling a previously saved addon must offer the saved choice without inventing a profile update")

setup()
SmartAddonManagerDB.appliedProfiles.paladin.seen = nil
login()
assert(popup and not popup.canAdd and not popup.text:find("updated", 1, true),
    "legacy assignments without an inventory cannot prove that enabled addons are new")

setup()
enabled.MapPins = false
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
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
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
login()
rejected = "Old"
click("OnAccept")
assert(popup and popup.changes == "- Old" and not popup.canAdd and popup.text:find("Old", 1, true)
    and enabled.Old and not enabled.MapPins and reloads == 0,
    "a partially failed restore must report the rejected addon and refresh the plan without reloading")
rejected = nil
click("OnAccept")
assert(not enabled.Old and addonWrites == 2 and reloads == 1, "retry must only write outstanding changes")

setup()
login()
ns.TrackProfile(SmartAddonManagerDB, guid)
review.add:click()
assert(not personal.base.MapPins and not SmartAddonManagerDB.appliedProfiles[guid],
    "a stale review must not write through an assignment that was removed")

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

local function installPair()
    setup()
    enabled.Old, enabled.MapPins = false, false
    SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
    for _, name in ipairs({ "TellMeWhen", "TellMeWhen_Options" }) do
        installed[#installed+1], enabled[name] = name, true
    end
    login()
end

local theme = { Shell=noop, Inset=noop, CloseButton=noop, ScrollBar=noop, Font=noop, Checkbox=noop,
    Button=noop, StateButtonLabel=noop, OnLooksChanged=noop, GetAccentColor=function() return 1,1,1 end }
local skin
EllesmereUI = { RegisterSkin = function(_, callback) skin = callback end }
installPair()
skin(theme)
local rows = review.list.rows
assert(rows.TellMeWhen.check.checked and rows.TellMeWhen_Options.check.checked)
assert(rows.TellMeWhen_Options.label.text:find("TellMeWhen_Options", 1, true))
rows.TellMeWhen_Options.check:click()
rows.TellMeWhen.check:click()
assert(not review.add.enabled and not review.keep.enabled and review.disable.enabled)
rows.TellMeWhen.check:click()
review.scope.menu.base.pick()
review.add:click()
assert(personal.base.TellMeWhen and not personal.base.TellMeWhen_Options and not review.list.rows.TellMeWhen)
assert(not review.list.rows.TellMeWhen_Options.check.checked and enabled.TellMeWhen_Options)
review.list.rows.TellMeWhen_Options.check:click()
review.scope.menu.character.pick()
review.add:click()
assert(personal.character.paladin.TellMeWhen_Options and not personal.character.paladin.TellMeWhen
    and enabled.TellMeWhen and enabled.TellMeWhen_Options and addonWrites == 0 and not review.shown and not popup)

EllesmereUI.RegisterSkin = function(_, callback) callback(theme) end
installPair()
review.list.rows.TellMeWhen_Options.check:click()
inCombat = true
event("PLAYER_REGEN_DISABLED")
assert(not review.disable.enabled and review.keep.enabled and review.add.enabled)
review.disable:OnClick()
assert(addonWrites == 0)
inCombat = false
event("PLAYER_REGEN_ENABLED")
review.disable:click()
assert(enabled.TellMeWhen and not enabled.TellMeWhen_Options and addonWrites == 1 and reloads == 1)
login(nil, true)
assert(review.list.rows.TellMeWhen and not review.list.rows.TellMeWhen_Options)
EllesmereUI = nil

installPair()
rejected = "TellMeWhen_Options"
review.list.rows.TellMeWhen.check:click()
review.list.rows.TellMeWhen_Options.check:click()
review.disable:click()
assert(not enabled.TellMeWhen and enabled.TellMeWhen_Options and not review.list.rows.TellMeWhen
    and review.list.rows.TellMeWhen_Options and reloads == 0)
rejected = nil
review.disable:click()
assert(not enabled.TellMeWhen_Options and addonWrites == 2 and reloads == 1)
setup()
for i = 1, 25 do
    local name = ("Module%02d"):format(i)
    installed[#installed+1], enabled[name] = name, true
end
login()
review.list.rows.Module25.check:click()
review.scope.menu.base.pick()
review.add:click()
assert(personal.base.Module24 and not personal.base.Module25 and not review.list.rows.Module25.check.checked)
review:Hide()
flushTimers()
assert(popup and popup.changes == "- Old" and addonWrites == 0)
setup()
enabled.Old = false
installed[#installed+1] = "TellMeWhen"
login()
assert(review.list.rows.MapPins and not review.list.rows.TellMeWhen)
review.add:click()
assert(not review.list.rows.TellMeWhen.check.checked and review.disable.enabled and not review.add.enabled)
review:Hide()
flushTimers()
login(nil, true)
assert(not review and not popup)
login()
review.disable:click()
login()
assert(not review and not popup and addonWrites == 0 and reloads == 0 and not personal.base.TellMeWhen)
table.remove(installed)
login()
installed[#installed+1] = "TellMeWhen"
installed[#installed+1] = "TellMeWhen_Options"
login()
review.list.rows.TellMeWhen.check:click()
review.scope.menu.class.pick()
inCombat = true
event("PLAYER_REGEN_DISABLED")
assert(not review.add.enabled and not review.keep.enabled and review.disable.enabled)
review.add:OnClick()
assert(addonWrites == 0 and not personal.class.PALADIN.TellMeWhen)
inCombat = false
event("PLAYER_REGEN_ENABLED")
rejected = "TellMeWhen"
review.add:click()
assert(not personal.class.PALADIN.TellMeWhen and reloads == 0 and review.list.rows.TellMeWhen.check.checked)
rejected = nil
review.add:click()
assert(enabled.TellMeWhen and personal.class.PALADIN.TellMeWhen and not personal.base.TellMeWhen and reloads == 1)
login(nil, true)
assert(not review.list.rows.TellMeWhen and not review.list.rows.TellMeWhen_Options.check.checked)
assert(review.scope.menu.class.selected, "keep the chosen class for the rest of the batch across reload")
review.list.rows.TellMeWhen_Options.check:click()
review.keep:click()
assert(enabled.TellMeWhen_Options and not personal.base.TellMeWhen_Options and reloads == 2)
login(nil, true)
assert(not review and not popup)
login()
assert(popup and popup.changes == "- TellMeWhen Options")
setup()
enabled.Old, enabled.MapPins = false, false
login()
review.list.rows.MapPins.check:click()
review.scope.menu.class.pick()
local originalReload = ReloadUI
function ReloadUI()
    reloads = reloads + 1
    assert(review.shown and enabled.MapPins and personal.class.PALADIN.MapPins)
    event("ADDON_ACTION_BLOCKED", "SmartAddonManager", "Reload()")
end
review.add:click()
flushTimers()
assert(not review.shown and reloads == 1 and addonWrites == 1)
assert(popup and popup.text:find("/reload", 1, true), "blocked reload must give manual instructions")
ReloadUI = originalReload
setup()
enabled.Old, enabled.MapPins = false, false
installed[#installed+1] = "Options"
login()
review.list.rows.MapPins.check:click()
review.scope.menu.class.pick()
review.disable:click()
assert(review.scope.menu.class.selected and review.list.rows.MapPins.check.checked)
review.add:click()
assert(personal.class.PALADIN.MapPins and not personal.base.MapPins and not enabled.Options)

setup()
local tracked = SmartAddonManagerDB.appliedProfiles.paladin
tracked.variant = "class"
enabled.Old, enabled.MapPins, enabled.Gather = false, false, false
login()
assert(review.scope.menu.class.selected)
review.list.rows.MapPins.check:click()
review.scope.menu.character.pick()
review.add:click()
login(nil, true)
assert(enabled.MapPins and not popup and not review and tracked.variant == "class")
login()
assert(popup and popup.changes == "- MapPins" and popup.text:find("temporary", 1, true))

setup()
enabled.Old, enabled.MapPins = false, false
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
login()
rejected = "PallyPower"
assert(not ns.ApplyLocal(SmartAddonManagerDB, guid, { disable = { "Bags", "PallyPower" }, enable = { "Old" } }))
assert(not enabled.Bags and enabled.PallyPower and enabled.Old)
rejected = nil
assert(ns.ApplyLocal(SmartAddonManagerDB, guid, { disable = { "PallyPower" }, enable = {} }))
login(nil, true)
assert(not popup and not review, "successful temporary writes must survive a partial failure and retry")
login()
assert(popup.changes == "- Old|+ Bags|+ PallyPower" and popup.text:find("temporary", 1, true))

setup()
SmartAddonManagerDB.appliedProfiles.paladin.seen.MapPins = true
login()
enabled.Old = false
click("OnAccept")
assert(addonWrites == 0 and reloads == 0 and popup.changes == "- MapPins")
click("OnAccept")
assert(not enabled.MapPins and addonWrites == 1 and reloads == 1)

installPair()
review.scope.menu.class.pick()
enabled.TellMeWhen_Options = false
review.add:click()
assert(not personal.class.PALADIN.TellMeWhen and review.list.rows.TellMeWhen and not review.list.rows.TellMeWhen_Options)
review.add:click()
assert(personal.class.PALADIN.TellMeWhen and not personal.class.PALADIN.TellMeWhen_Options)
assert(not review.list.rows.TellMeWhen_Options.check.checked and addonWrites == 0)

-- One disabled installation can be new to several characters on the same profile.
setup()
enabled = { Bags = true }
SmartAddonManagerDB.profiles.Another.base.Bags = true
for _, alt in ipairs({ "paladin", "waiting", "fresh", "enabled", "other" }) do
    guid = alt
    ns.TrackProfile(SmartAddonManagerDB, alt, alt == "other" and "Another" or "Daily", ns.ReadCatalog(alt),
        alt == "paladin" and "class" or "base")
end
installed[#installed+1] = "LootCouncil"
login("waiting")
review:Hide()
flushTimers()
enabled.PallyPower, enabled.PaladinLib = true, true
login()
assert(review.list.rows.LootCouncil, "closing the prompt must not decide for the profile")
review.disable:click()
login()
assert(not review and not popup and addonWrites == 0 and reloads == 0)
enabled.PallyPower, enabled.PaladinLib = false, false
for _, alt in ipairs({ "waiting", "fresh", "waiting" }) do
    login(alt)
    assert(not review and not popup, "Keep Disabled must cover pending and unseen installs on the same profile")
end
login("other")
assert(review.list.rows.LootCouncil, "another profile still gets its own decision")
enabled.LootCouncil = true
login("enabled")
assert(review.list.rows.LootCouncil.check.checked, "an enabled install still needs review")
enabled.LootCouncil = false
personal.base.LootCouncil = true
login("fresh")
assert(not review and popup.changes == "+ LootCouncil", "Keep Disabled must not mask a later Shared update")
personal.base.LootCouncil = nil
table.remove(installed)
login("fresh")
installed[#installed+1] = "LootCouncil"
login("fresh")
assert(review.list.rows.LootCouncil and not review.list.rows.LootCouncil.check.checked,
    "a recorded uninstall must clear the profile's earlier decision")

print("Login tests passed: separate modules, scopes, skins, batches, mixed reviews, deferral, combat and retry")
