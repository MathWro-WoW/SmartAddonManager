-- Drive the dialog callbacks against the real catalog, profile and assignment code.
local ns, dialog, flags, combat, refused, cleared = {}
local reloads, writes = 0, 0
function UnitGUID() return "hero" end
function UnitClass() return "Mage", "MAGE" end
function UnitName() return "Ada" end
function InCombatLockdown() return combat end
function ReloadUI() reloads = reloads + 1 end
local function flag(name, guid, value)
    assert(guid == "hero")
    writes = writes + 1
    if refused ~= name then flags[name] = value end
end
local installed = { "Bags", "Map", "Meter" }
C_AddOns = {
    GetNumAddOns = function() return #installed end,
    GetAddOnInfo = function(i) return installed[i], installed[i] end,
    GetAddOnEnableState = function(name) return flags[name] and 2 or 0 end,
    EnableAddOn = function(name, guid) flag(name, guid, true) end,
    DisableAddOn = function(name, guid) flag(name, guid, false) end,
    SaveAddOns = function() end,
}
StaticPopupDialogs, UISpecialFrames, SlashCmdList, CANCEL, tinsert = {}, {}, {}, "Cancel", table.insert
local function noop() end
local widget = {}
for key in ("SetSize SetWidth SetHeight SetPoint SetAllPoints SetFrameStrata SetClampedToScreen EnableMouse " ..
    "RegisterEvent UnregisterEvent SetWordWrap SetJustifyH SetJustifyV SetTextColor SetHitRectInsets " ..
    "SetFocus ClearFocus SetMaxLetters SetAutoFocus SetDefaultText GenerateMenu"):gmatch("%S+") do widget[key] = noop end
function widget:SetScript(event, callback) self[event] = callback end
widget.HookScript = widget.SetScript
function widget:Show() self.shown = true end
function widget:Hide() self.shown = false; if self.OnHide then self:OnHide() end end
function widget:SetShown(shown) self.shown = shown end
function widget:IsShown() return self.shown end
function widget:SetText(text) self.text = text; if self.OnTextChanged then self:OnTextChanged() end end
function widget:GetText() return self.text or "" end
function widget:SetEnabled(value) self.enabled = value end
function widget:IsEnabled() return self.enabled end
function widget:SetChecked(value) self.checked = value end
function widget:GetChecked() return self.checked end
function widget:CreateFontString() return CreateFrame("Font") end
function widget:GetElementData() return self.entry end
function widget:SetupMenu(callback) self.menu = callback end
function widget:pick(value)
    local options = { SetScrollMode = noop, CreateRadio = function(menu, _, _, pick, key) menu[key] = pick end }
    self:menu(options)
    assert(options[value])(value)
end
function widget:click()
    assert(self.enabled ~= false and self.shown, self.text)
    if self.kind == "CheckButton" then self.checked = not self.checked end
    self:OnClick()
end
function CreateFrame(kind, _, _, template)
    local f = setmetatable({ kind = kind, shown = true }, { __index = widget })
    if template == "BasicFrameTemplateWithInset" then dialog = f; f.TitleText = f:CreateFontString() end
    if template == "CheckboxWithLabelTemplate" then f.Text = f:CreateFontString() end
    return f
end
function CreateScrollBoxListLinearView()
    return { SetElementExtent = noop, SetElementInitializer = function(view, _, init) view.init = init end }
end
function CreateDataProvider(entries) return entries end
ScrollBoxConstants = { RetainScrollPosition = true }
ScrollUtil = { InitScrollBoxListWithScrollBar = function(list, _, view)
    function list:SetDataProvider(entries)
        self.rows = {}
        for _, entry in ipairs(entries) do
            local row = CreateFrame("Frame")
            row.entry = entry
            view.init(row, entry)
            self.rows[entry.name] = row
        end
    end
end }
for _, path in ipairs({ "Profiles.lua", "Login.lua", "Window.lua", "Dialogs.lua" }) do
    assert(loadfile(path))("SmartAddonManager", ns)
end
function ns.RefreshMain(clear) cleared = clear end

local db = { profiles = {} }
SmartAddonManagerDB = db
flags = { Bags = true, Map = false, Meter = true }
ns.ShowCreate({ Bags = false, Map = true })
dialog.input:SetText("  Daily  ")
dialog.action:click()
local daily = db.profiles.Daily
assert(not daily.base.Bags and daily.base.Map and daily.base.Meter and flags.Map and not flags.Bags)
assert(cleared and reloads == 1 and db.appliedProfiles.hero.name == "Daily", "first creation activates the pending selection")
local tracked = db.appliedProfiles.hero
ns.ShowCreate({ Bags = true })
for _, invalid in ipairs({ " ", "daILY", "a|b" }) do
    dialog.input:SetText(invalid)
    assert(not dialog.action:IsEnabled(), "invalid names must not replace a profile")
end
dialog.input:SetText("Raid")
dialog.action:click()
local raid = db.profiles.Raid
assert(raid.base.Bags and not flags.Bags and not cleared and db.appliedProfiles.hero == tracked)
raid.base.Bags, raid.base.Missing = nil, true
raid.class.MAGE = { Meter = false }
raid.character.hero = { Bags = true }
ns.ShowSwitch("Raid", nil, { Map = false })
local rows = dialog.list.rows
assert(rows.Missing and rows.Bags and rows.Meter and rows.Map.result.text == "Stays on",
    "switching must warn that the pending Map disable will be discarded, not applied")
assert(db.appliedProfiles.hero == tracked and not flags.Bags and flags.Meter)
ns.CloseDialogs()
assert(db.appliedProfiles.hero == tracked and reloads == 1)
ns.ShowSwitch("Raid", nil, {})
dialog.scope:pick("base")
assert(not dialog.list.rows.Bags and not dialog.list.rows.Meter)
local prior = writes
dialog.action:click()
tracked = db.appliedProfiles.hero
assert(tracked.variant == "base" and tracked.name == "Raid" and writes == prior and reloads == 1,
    "missing addons alone must not trigger a write or reload")
ns.ShowSwitch("Raid", nil, {})
assert(not dialog.list.rows.Bags and not dialog.list.rows.Meter, "restore defaults to the assigned settings")
dialog.scope:pick("character")
combat = true
dialog:OnEvent("PLAYER_REGEN_DISABLED")
assert(not dialog.action.enabled)
dialog.action:OnClick()
assert(writes == prior and db.appliedProfiles.hero == tracked)
combat, refused = false, "Bags"
dialog:OnEvent("PLAYER_REGEN_ENABLED")
dialog.action:click()
assert(db.appliedProfiles.hero == tracked and reloads == 1 and not flags.Meter)
assert(dialog.list.rows.Bags and not dialog.list.rows.Meter, "refresh partial writes before retry")
refused = nil
dialog.action:click()
tracked = db.appliedProfiles.hero
assert(tracked.variant == "character" and flags.Bags and reloads == 2)

flags.Map = false
tracked.localChanges = { Map = false }
local edits = { Bags = false, Meter = true }
ns.ShowSave(edits)
rows = dialog.list.rows
assert(rows.Bags.check.checked and rows.Meter.check.checked and not rows.Map.check.checked,
    "saving pending edits must not silently include earlier local changes")
rows.Bags.check:click()
dialog.profile:pick("Daily")
assert(not dialog.action.enabled, "saving to an inactive profile must not apply it")
dialog.save:click()
assert(daily.character.hero.Meter and daily.character.hero.Bags == nil and daily.character.hero.Map == nil)
assert(flags.Bags and not flags.Map and not flags.Meter and edits.Bags == false and not cleared and db.appliedProfiles.hero == tracked)
ns.ShowSave({})
dialog.scope:pick("base")
dialog.save:click()
assert(not raid.base.Map and raid.base.Missing and raid.character.hero.Bags and not flags.Map,
    "saving an existing difference must not replace unrelated choices")
assert(not (tracked.localChanges and tracked.localChanges.Map ~= nil))
ns.ShowSave({ Meter = true })
dialog.scope:pick("base")
assert(not dialog.action.enabled, "the class setting already keeps Meter off; there is nothing to apply")
dialog.scope:pick("class")
dialog.action:click()
assert(raid.class.MAGE.Meter and raid.base.Meter and flags.Meter and flags.Bags and not flags.Map)
assert(db.appliedProfiles.hero == tracked and cleared and reloads == 3, "targeted apply keeps the active assignment")

-- Saving to an unused setting is allowed even in combat, but must never apply.
tracked.variant = "base"
combat = true
ns.ShowSave({ Bags = false })
dialog.scope:pick("character")
assert(not dialog.action.enabled)
dialog.save:click()
assert(raid.character.hero.Bags == false and flags.Bags and not cleared and tracked.variant == "base")
combat = false

-- A failed first activation must leave the name available for retry.
SmartAddonManagerDB = { profiles = {} }
refused = "Bags"
ns.ShowCreate({ Bags = false })
dialog.input:SetText("Retry")
dialog.action:click()
assert(not next(SmartAddonManagerDB.profiles) and not SmartAddonManagerDB.appliedProfiles and reloads == 3)
refused = nil
dialog.action:click()
assert(SmartAddonManagerDB.appliedProfiles.hero.name == "Retry" and not flags.Bags and reloads == 4)
print("Dialog checks passed: create, preview, restore, combat, partial writes, targeted saves and overrides")
