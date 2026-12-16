-- Exercise native control callbacks without a game client.
local ns, widgets, buttons, dialogs = {}, {}, {}, {}
local flags = { Bags = true, Map = false, Meter = true }
local combat, reloads = false, 0
local profile = { base = { Bags = true, Meter = true }, class = {}, character = {} }
SmartAddonManagerDB = { profiles = { Daily = profile }, appliedProfiles = { hero = { name = 'Daily', seen = {} } } }
function UnitGUID() return 'hero' end
function UnitName() return 'Hero' end
function UnitClass() return 'Mage', 'MAGE' end
function InCombatLockdown() return combat end
function ReloadUI() reloads = reloads + 1 end
C_AddOns = {
    GetNumAddOns = function() return 3 end,
    GetAddOnInfo = function(i) local key = ({'Bags','Map','Meter'})[i]; return key, key end,
    GetAddOnEnableState = function(name) return flags[name] and 2 or 0 end,
    EnableAddOn = function(name) flags[name] = true end,
    DisableAddOn = function(name) flags[name] = false end,
    SaveAddOns = function() end,
}
StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
CANCEL, tinsert = 'Cancel', table.insert
function StaticPopup_Show(id, text, _, data) dialogs[1] = { definition = StaticPopupDialogs[id], data = data } end
function StaticPopup_Hide() end
local function noop() end
local methods = {}
function methods:SetScript(event, handler) self[event] = handler end
methods.HookScript = methods.SetScript
function methods:SetText(text)
    self.text = text
    if self.kind == 'Button' then buttons[text] = self end
end
function methods:GetText() return self.text or '' end
function methods:SetChecked(value) self.checked = value end
function methods:GetChecked() return self.checked end
function methods:SetEnabled(value) self.enabled = value end
function methods:SetShown(value) self.shown = value end
function methods:IsShown() return self.shown end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false; if self.OnHide then self:OnHide() end end
function methods:GetName() return self.name end
function methods:GetElementData() return self.entry end
function methods:GetRight() return nil end
function methods:CreateFontString() return CreateFrame('Font') end
function methods:CreateTexture()
    local t = CreateFrame('Texture')
    self.textures = self.textures or {}
    table.insert(self.textures, t)
    function t:SetTexture(path) self.path = path end
    t.SetAtlas = t.SetTexture
    function t:SetVertexColor(...) self.color = {...} end
    function t:SetColorTexture(...) self.color = {...} end
    return t
end
function methods:SetupMenu(callback) self.generate = callback end
function methods:OverrideText(label)
    self:SetText(label)
    buttons[label] = self
    self.OnClick = function(owner) MenuUtil.CreateContextMenu(owner, self.generate) end
end
function methods:ForEachFrame(callback) for _, row in pairs(self.rows or {}) do callback(row) end end
for key in ('SetPoint SetSize SetWidth SetHeight SetFrameStrata SetClampedToScreen EnableMouse SetMovable RegisterForDrag SetJustifyH SetWordWrap SetDefaultText GenerateMenu SetHitRectInsets RegisterEvent UnregisterEvent ClearFocus ClearAllPoints SetTextColor SetAllPoints SetJustifyV SetAutoFocus SetMaxLetters'):gmatch('%S+') do methods[key] = noop end
function CreateFrame(kind, name, parent, template)
    local f = setmetatable({kind=kind, name=name, shown=true, parent=parent}, { __index=methods })
    if name then widgets[name] = f end
    if template == 'BasicFrameTemplateWithInset' then f.TitleText = f:CreateFontString() end
    if template == 'CheckboxWithLabelTemplate' then f.Text = f:CreateFontString() end
    if template == 'SearchBoxTemplate' then widgets.search = f end
    if kind == 'DropdownButton' then
        f.Text = f:CreateFontString()
        f.Arrow = f:CreateTexture()
    end
    return f
end
function CreateScrollBoxListLinearView() return {SetElementExtent=noop, SetElementInitializer=function(self, _, cb) self.init=cb end} end
function CreateDataProvider(entries) return entries end
ScrollBoxConstants = { RetainScrollPosition=true }
GREEN_FONT_COLOR = {GetRGB=noop}; RED_FONT_COLOR=GREEN_FONT_COLOR
ScrollUtil = {InitScrollBoxListWithScrollBar=function(list, _, view)
    function list:SetDataProvider(entries)
        self.rows = {}
        for _, entry in ipairs(entries) do
            local row = CreateFrame('Frame'); row.entry=entry; view.init(row,entry)
            self.rows[entry.name]=row
            if row.check then widgets.list=self end
            if row.pick then widgets.profiles=self end
        end
    end
end}
for path in io.lines('SmartAddonManager.toc') do
    if path:match('%.lua$') then assert(loadfile(path))('SmartAddonManager',ns) end
end
local function click(label)
    local button = assert(buttons[label],label)
    assert(button.enabled ~= false,label); button:OnClick()
end
local function toggle(name)
    local check = widgets.list.rows[name].check
    check:SetChecked(not check:GetChecked()); check:OnClick()
end
SlashCmdList.SMARTADDONMANAGER()
assert(widgets.list.rows.Map.state.text == 'Off by default' and widgets.list.rows.Meter.state.text == 'Shared',
    'an unchecked addon absent from the profile must not look saved to Shared')
toggle('Meter')
assert(flags.Meter and profile.base.Meter)
click('Apply & Reload')
assert(reloads == 1 and not flags.Meter and flags.Bags and not flags.Map, 'local apply must not need a second confirmation')
assert(profile.base.Meter and SmartAddonManagerDB.appliedProfiles.hero.name == 'Daily')
SlashCmdList.SMARTADDONMANAGER(); SlashCmdList.SMARTADDONMANAGER()
assert(not widgets.list.rows.Meter.check:GetChecked(), 'reopen must show live state, not the profile')
widgets.search:SetText('Map'); widgets.search:OnTextChanged()
click('Disable All')
assert(flags.Bags and reloads == 1)
local confirm = assert(dialogs[1]); confirm.definition.OnAccept(nil,confirm.data)
combat = true
widgets.SmartAddonManagerWindow:OnEvent('PLAYER_REGEN_DISABLED')
assert(not buttons['Apply & Reload'].enabled)
combat = false
widgets.SmartAddonManagerWindow:OnEvent('PLAYER_REGEN_ENABLED')
click('Apply & Reload')
assert(not flags.Bags and reloads == 2, 'bulk must include hidden rows')
SlashCmdList.SMARTADDONMANAGER(); SlashCmdList.SMARTADDONMANAGER()
local choices = { SetScrollMode=noop, CreateDivider=noop }
local flyouts = {}
MenuResponse = { CloseAll = 1 }
function choices:CreateCheckbox(label, selected, callback)
    local submenu = self:CreateButton(label, callback)
    submenu.active = selected()
    return submenu
end
function choices:CreateButton(label, callback)
    self[label] = callback
    local submenu = {}
    submenu.checked = {}
    function submenu:CreateCheckbox(text, selected, pick)
        self[text] = pick
        self.checked[text] = selected()
    end
    flyouts[label] = submenu
    return submenu
end
MenuUtil = { CreateContextMenu = function(owner, generate) generate(owner, choices) end }
click('Switch Profile')
choices['Stop Using Profile']()
confirm = assert(dialogs[1]); confirm.definition.OnAccept(nil,confirm.data)
assert(not SmartAddonManagerDB.appliedProfiles.hero and not flags.Bags and not flags.Meter and reloads == 2)
SmartAddonManagerDB.profiles.Daily = nil
ns.RefreshMain(true)
assert(buttons['Create Profile…'].shown and not buttons['Manage Profiles'].shown)
local save = buttons['Save to Profile…']
assert(not save.shown, 'without a profile only creation is available')
click('Not Now')
toggle('Map')
click('Apply & Reload')
assert(flags.Map and not SmartAddonManagerDB.appliedProfiles.hero and reloads == 3)
SmartAddonManagerDB.profiles.Daily = profile
ns.TrackProfile(SmartAddonManagerDB, 'hero', 'Daily', ns.ReadCatalog('hero'), 'character')
SlashCmdList.SMARTADDONMANAGER(); SlashCmdList.SMARTADDONMANAGER()
print('Window checks passed: local apply, reopen, filtered bulk, combat, disconnect and unassigned play')
toggle('Meter')
widgets.search:SetText('Bags'); widgets.search:OnTextChanged()
combat = true
widgets.SmartAddonManagerWindow:OnEvent('PLAYER_REGEN_DISABLED')
dialogs[1] = nil
click('Restore')
assert(not dialogs[1] and widgets.list.rows.Bags.check:GetChecked() and not buttons.Restore.enabled)
assert(not buttons['Apply & Reload'].enabled and not flags.Bags and flags.Map and reloads == 3)
widgets.search:SetText(''); widgets.search:OnTextChanged()
assert(not widgets.list.rows.Map.check:GetChecked() and widgets.list.rows.Meter.check:GetChecked())
click('Discard')
assert(not widgets.list.rows.Meter.check:GetChecked() and widgets.list.rows.Map.check:GetChecked())
combat = false
widgets.SmartAddonManagerWindow:OnEvent('PLAYER_REGEN_ENABLED')
click('Restore')
toggle('Bags')
assert(buttons.Restore.enabled and not widgets.list.rows.Bags.check:GetChecked())
click('Restore')
click('Apply & Reload')
assert(flags.Meter and flags.Bags and not flags.Map and reloads == 4)
assert(SmartAddonManagerDB.appliedProfiles.hero.name == 'Daily' and profile.base.Bags and not profile.base.Map)
print('Restore checks passed: filtered changes, combat, discard, restaging and apply')
SlashCmdList.SMARTADDONMANAGER(); SlashCmdList.SMARTADDONMANAGER()
local db = SmartAddonManagerDB
click('Switch Profile')
flyouts.Daily['Shared + Class']()
click('Activate Profile')
click('Switch Profile')
flyouts.Daily['Shared + Class + Personal']()
assert(save.shown and not save.enabled and db.appliedProfiles.hero.variant == 'class',
    'previewing personal settings must keep Save visible without changing the Mage assignment')
toggle('Map')
assert(save.shown and save.enabled, 'personal edits should be savable before activation')
click('Save to Profile…')
click('Save Only')
assert(profile.character.hero.Map and not flags.Map and db.appliedProfiles.hero.variant == 'class')
assert(not save.enabled and widgets.list.rows.Map.check.checked, 'saved preview stays staged')
click('Discard')
toggle('Map')
assert(save.shown and save.enabled and db.appliedProfiles.hero.variant == 'class',
    'discard must restore saving for the active setup')
click('Discard')
click('Switch Profile')
flyouts.Daily['Shared + Class + Personal']()
toggle('Map')
assert(save.enabled, 'returning to live flags can still edit the preview')
click('Save to Profile…')
click('Save & Activate')
assert(profile.character.hero.Map == false and db.appliedProfiles.hero.variant == 'character' and reloads == 4)
assert(widgets.list.rows.Map.state.text == 'Personal', 'a saved personal exclusion is not off by default')
click('Switch Profile')
flyouts.Daily['Shared + Class']()
click('Activate Profile')
click('Switch Profile')
flyouts.Daily['Shared + Class + Personal']()
click('Activate Profile')
assert(save.shown and not save.enabled and db.appliedProfiles.hero.variant == 'character' and reloads == 4,
    'matching personal settings need activation but no reload or save')
db.profiles.Raid = { base = { Bags=true, Meter=true, Missing=true }, class={ MAGE={ Meter=false } }, character={ hero={ Map=true } } }
dialogs[1] = nil
toggle('Meter')
click('Switch Profile')
choices.Raid()
assert(dialogs[1] and not widgets.list.rows.Map.check.checked, 'wait for confirmation before replacing direct edits')
dialogs[1] = nil -- cancel
assert(not widgets.list.rows.Meter.check.checked and save.enabled)
click('Switch Profile')
choices.Raid()
confirm = assert(dialogs[1])
dialogs[1] = nil
confirm.definition.OnAccept(nil,confirm.data)
assert(widgets.list.rows.Map.check.checked and not save.enabled)
click('Switch Profile')
flyouts.Raid.Shared()
assert(not dialogs[1], 'browsing without manual edits must stay immediate')
toggle('Bags')
widgets.search:SetText('Meter'); widgets.search:OnTextChanged()
assert(not widgets.list.rows.Bags and widgets.list.rows.Meter and save.enabled)
click('Switch Profile')
choices.Daily()
assert(dialogs[1], 'hidden preview adjustments must still be protected')
dialogs[1] = nil
widgets.search:SetText(''); widgets.search:OnTextChanged()
assert(not widgets.list.rows.Bags.check.checked)
click('Switch Profile')
choices['Cancel Preview']()
assert(dialogs[1] and not widgets.list.rows.Bags.check.checked)
confirm = dialogs[1]
dialogs[1] = nil
confirm.definition.OnAccept(nil,confirm.data)
assert(widgets.list.rows.Bags.check.checked and not save.enabled)
click('Switch Profile')
choices.Raid()
flags.Map = true
click('Activate & Reload')
assert(db.appliedProfiles.hero.name == 'Daily' and reloads == 4 and flags.Meter,
    'an outside change must update the activation preview before applying')
assert(widgets.list.rows.Map.check.checked and not widgets.list.rows.Meter.check.checked)
flags.Map = false
click('Discard')
click('Switch Profile')
assert(flyouts.Daily.active and not flyouts.Raid.active)
assert(flyouts.Daily.checked['Shared + Class + Personal'])
assert(not flyouts.Raid.checked['Shared + Class + Personal'])
choices.Raid()
click('Switch Profile')
assert(flyouts.Raid.active and not flyouts.Daily.active and flyouts.Raid.checked['Shared + Class + Personal'])
click('Hide Changes')
assert(db.hideChanges)
click('Show Changes')
assert(not db.hideChanges)
assert(widgets.list.rows.Map.check.checked and not widgets.list.rows.Meter.check.checked)
assert(flags.Meter and not flags.Map and db.appliedProfiles.hero.name == 'Daily')
click('Discard')
assert(not widgets.list.rows.Map.check.checked and widgets.list.rows.Meter.check.checked)
click('Switch Profile')
assert(flyouts.Daily.active and not flyouts.Raid.active)
choices.Raid()
click('Switch Profile')
flyouts.Raid.Shared()
click('Activate Profile')
assert(db.appliedProfiles.hero.variant == 'base' and db.appliedProfiles.hero.name == 'Raid' and reloads == 4)
click('Switch Profile')
local raid = flyouts.Raid
assert(raid.active and not flyouts.Daily.active)
assert(raid.checked.Shared and not raid.checked['Shared + Class'] and not raid.checked['Shared + Class + Personal'])
assert(widgets.list.rows.Meter.check.checked and not widgets.list.rows.Map.check.checked)
raid['Shared + Class']()
assert(not widgets.list.rows.Meter.check.checked and not widgets.list.rows.Map.check.checked)
click('Switch Profile')
assert(not flyouts.Raid.checked.Shared and flyouts.Raid.checked['Shared + Class']
    and db.appliedProfiles.hero.variant == 'base', 'checkmarks follow the preview without activating it')
flyouts.Raid['Shared + Class + Personal']()
assert(save.shown and not save.enabled, 'a switch that requires a reload is not a set of edits to save')
toggle('Bags')
click('Save to Profile…')
assert(widgets.list.rows.Bags and not widgets.list.rows.Map and not widgets.list.rows.Meter)
click('Cancel')
click('Restore')
combat = true
widgets.SmartAddonManagerWindow:OnEvent('PLAYER_REGEN_DISABLED')
assert(not buttons['Activate & Reload'].enabled)
combat = false
widgets.SmartAddonManagerWindow:OnEvent('PLAYER_REGEN_ENABLED')
local enable = C_AddOns.EnableAddOn
C_AddOns.EnableAddOn = noop
click('Activate & Reload')
assert(db.appliedProfiles.hero.variant == 'base' and not flags.Meter and reloads == 4)
C_AddOns.EnableAddOn = enable
click('Activate & Reload')
assert(flags.Map and db.appliedProfiles.hero.variant == 'character' and reloads == 5)
print('Inline switching passed: preview, discard, missing, settings, combat, partial failure and retry')

-- Recreate the window with the optional skin registered before the first open.
-- EUI records protected textures at setup and fades other artwork again later.
local function skinButton(control, keepKeys)
    if control.kind ~= 'DropdownButton' then return end
    local keep = {}
    for _, key in ipairs(keepKeys or {}) do
        if control[key] then keep[control[key]] = true end
    end
    function control:restrip()
        for _, texture in ipairs(self.textures) do
            if not keep[texture] then texture:Hide() end
        end
    end
    control:restrip()
end
local theme = {
    Shell=noop, Inset=noop, CloseButton=noop, Dropdown=noop, EditBox=noop, Checkbox=noop,
    Font=noop, ScrollBar=noop, Button=skinButton, OnLooksChanged=noop, Panel=noop,
    GetAccentColor=function() return 1,1,1 end,
    StateButtonLabel=function(control) control.stateLabel = true end,
}
EllesmereUI = { RegisterSkin=function(_, callback) callback(theme) end }
assert(loadfile('Window.lua'))('SmartAddonManager',ns)
SlashCmdList.SMARTADDONMANAGER()
assert(buttons['Switch Profile'].menuArrow.color[1] == 1 and buttons['Apply & Reload'].stateLabel)
local switch = buttons['Switch Profile']
switch:restrip()
assert(switch.menuArrow:IsShown() and not switch.Arrow:IsShown(),
    'skin refresh must leave just the accent chevron visible')
local prior = flags.Meter
toggle('Meter')
click('Discard')
assert(widgets.list.rows.Meter.check:GetChecked() == prior and not buttons['Apply & Reload'].enabled,
    'discard must restore the live selection in the skinned window')
toggle('Meter')
assert(buttons['Save to Profile…'].shown and buttons['Save to Profile…'].enabled)
click('Save to Profile…')
click('Save Only')
assert(db.profiles.Raid.character.hero.Meter and db.profiles.Raid.class.MAGE.Meter == false and not flags.Meter,
    'after activation saving should default to Personal without changing the Mage setting or live addons')
print('Skinned window callbacks passed')
assert(loadfile('tests/manager.lua'))(ns, widgets, buttons, dialogs, click, toggle)
