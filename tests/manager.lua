-- Run with tests/window.lua's frame harness and live flag fixture.
local ns, widgets, buttons, dialogs, click, toggle = ...
local create, flags = CreateFrame, { Bags = true, Map = false, Meter = true }
C_AddOns.GetAddOnEnableState = function(name, guid)
    assert(guid == 'hero', 'offline editors must not query an alt’s live flags')
    return flags[name] and 2 or 0
end
C_AddOns.EnableAddOn = function() error('editing saved profiles must not enable addons') end
C_AddOns.DisableAddOn = function() error('editing saved profiles must not disable addons') end
C_SpecializationInfo = { GetAllClassIDs = function() return { 1, 2 } end }
function GetClassInfo(id)
    if id == 1 then return 'Mage', 'MAGE' end
    return 'Druid', 'DRUID'
end
local tabs, menus = {}, {}
function CreateFrame(kind, name, parent, template)
    local f = create(kind, name, parent, template)
    if template == 'TabSystemTemplate' then
        local n = 0
        f.tabs = {}
        function f:AddTab(label)
            n = n + 1
            local id = n
            tabs[label] = function() f.select(id, true) end
            f.tabs[id] = { label = label }
            return id
        end
        function f:SetTabSelectedCallback(cb) self.select = cb end
        function f:SetTabVisuallySelected(id) self.selected = id end
    elseif kind == 'DropdownButton' then
        menus[#menus + 1] = f
    elseif kind == 'Button' then
        function f:SetHighlightTexture(path)
            self.highlight = self:CreateTexture()
            self.highlight:SetTexture(path)
        end
        function f:GetHighlightTexture() return self.highlight end
    end
    return f
end
local function choose(label, excluded)
    local items, menu = {}, {}
    function menu:SetScrollMode() end
    function menu:CreateTitle() end
    function menu:CreateButton(text, fn, value)
        items[text] = function() fn(value) end
        return self
    end
    function menu:CreateRadio(text, _, fn, value) return self:CreateButton(text, fn, value) end
    for _, dropdown in ipairs(menus) do
        if dropdown:IsShown() then dropdown:generate(menu) end
    end
    for text in pairs(items) do
        assert(not text:find("unknown", 1, true) and not text:find("legacy", 1, true))
        assert(not excluded or not text:find(excluded, 1, true))
    end
    for text, run in pairs(items) do
        if text:find(label, 1, true) then return run() end
    end
    error('Missing menu option: ' .. label)
end
local function respond(event, text)
    local popup = assert(dialogs[1])
    dialogs[1] = nil
    local edit = { GetText = function() return text end }
    local dialog = { GetEditBox = function() return edit end }
    if popup.definition[event] then popup.definition[event](dialog, popup.data) end
end

local profile = { base = { Bags = true, Absent = true }, class = { DRUID = { Bags = false } },
    character = { alt = { Bags = true }, other = { Meter = false }, unknown = { Map = false } } }
local assignments = { hero = { name = 'Daily', variant = 'base' }, alt = { name = 'Daily', variant = 'character' },
    legacy = { name = 'Daily' }, other = { name = 'Raid' } }
local db = { profiles = { Daily = profile, Raid = { base = {}, class = {}, character = {} } },
    appliedProfiles = assignments, characters = {
        hero = { name = 'Hero', realm = 'East', class = 'MAGE', className = 'Mage' },
        alt = { name = 'Hero', realm = 'West', class = 'DRUID', className = 'Druid' },
        other = { name = 'Other', realm = 'East', class = 'MAGE', className = 'Mage' },
    } }
SmartAddonManagerDB = db
local closed, manager = false
manager = ns.CreateManager(widgets.SmartAddonManagerWindow, function() closed = true; manager:Hide() end)
local accent, repaint, selectedTabs = {0.1, 0.9, 0.6}, {}, {}
local function noop() end
manager:Open('Daily')
local native = widgets.profiles.rows
assert(native.Daily.selection.shown and native.Daily.stripe.shown and not buttons.More.menuArrow)
assert(not native.Raid.selection.shown and not native.Raid.stripe.shown)
native.Raid.pick:OnClick()
assert(native.Raid.stripe.shown and not native.Daily.selection.shown)
native.Daily.pick:OnClick()
local theme = {
    Button=noop, Font=noop, Dropdown=noop, EditBox=noop, ScrollBar=noop, Checkbox=noop,
    GetAccentColor=function() return unpack(accent) end,
    OnLooksChanged=function(callback) repaint[#repaint+1] = callback end,
    Tab=noop, StateButtonLabel=noop,
    SetTabSelection=function(tab, selected) selectedTabs[tab.label] = selected end,
}
manager:Skin(theme)
assert(widgets.profiles.rows.Daily.selection.shown and not widgets.profiles.rows.Raid.selection.shown)
manager:Hide()
-- With EUI active at login the manager is skinned before any rows exist.
manager = ns.CreateManager(widgets.SmartAddonManagerWindow, function() closed = true; manager:Hide() end)
manager:Skin(theme)
manager:Open('Daily')
local daily, raid = widgets.profiles.rows.Daily, widgets.profiles.rows.Raid
assert(widgets.list.rows.Map.state.text == 'Off by default' and widgets.list.rows.Bags.state.text == 'Shared')
assert(daily.title.text == 'Daily' and daily.state.text:find('3 characters') and raid.title.text == 'Raid')
assert(daily.pick:GetHighlightTexture().color[4] < 0.2, 'hover must not obscure the profile label')
raid.pick:OnClick()
assert(raid.selection.shown and not daily.selection.shown and widgets.list.rows.Map)
daily.pick:OnClick()
assert(daily.selection.shown and not raid.selection.shown)
assert(buttons.More.menuArrow.color[2] == 0.9)
accent = {0.7, 0.4, 0.1}
for _, paint in ipairs(repaint) do paint() end
assert(widgets.profiles.rows.Daily.selection.color[2] == 0.4)
assert(buttons.More.menuArrow.color[1] == 0.7, 'More chevron must follow live skin color changes')
toggle('Map')
tabs.Classes()
respond('OnCancel')
assert(widgets.list.rows.Map.check:GetChecked() and not profile.base.Map, 'cancel must retain the draft')
assert(selectedTabs.Shared and not selectedTabs.Classes, 'cancel must keep the original underline')
tabs.Classes()
respond('OnAccept')
assert(profile.base.Map, 'save before leaving must write to the previous target')
assert(selectedTabs.Classes and not selectedTabs.Shared)
choose('Druid')
assert(menus[#menus-1].menuArrow.color[1] == 0.7)
assert(not widgets.list.rows.Bags.check:GetChecked())
widgets.list.rows.Bags.reset:OnClick()
assert(widgets.list.rows.Bags.check:GetChecked(), 'reset must preview Shared')
tabs.Characters()
respond('OnAlt')
assert(profile.class.DRUID.Bags == false, 'discard must preserve the saved class exclusion')
choose('West', 'East')
assert(menus[#menus-1].menuArrow.color[1] == 0.7)
widgets.list.rows.Bags.reset:OnClick()
assert(not widgets.list.rows.Bags.check:GetChecked(), 'reset must use the offline alt’s class, including false')
assert(widgets.list.rows.Bags.state.text:find('Class') and widgets.list.rows.Meter.state.text == 'Off by default',
    'a class exclusion and an absent choice must remain distinguishable')
toggle('Meter')
click('Save Changes')
assert(profile.character.alt.Meter and profile.character.alt.Bags == nil and not profile.character.hero,
    'personal edits must be isolated by GUID even for identical names')
tabs.Classes()
choose('Mage')
tabs.Characters()
choose('Other', 'West')
widgets.list.rows.Meter.reset:OnClick()
click('Save Changes')
assert(not profile.character.other and assignments.other.name == 'Raid', 'remove unassigned choices without reassigning')
assert(profile.character.unknown.Map == false and assignments.legacy.name == 'Daily', 'unresolved choices must be preserved')
choose('Rename')
respond('OnAccept', ' Renamed ')
assert(db.profiles.Renamed == profile and not db.profiles.Daily and assignments.hero.name == 'Renamed'
    and assignments.alt.variant == 'character' and assignments.legacy.name == 'Renamed')
choose('Duplicate')
respond('OnAccept', 'Copy')
local copy = db.profiles.Copy
assert(copy.character.alt.Meter and copy.character.alt ~= profile.character.alt and assignments.alt.name == 'Renamed')
choose('Replace Shared')
respond('OnAccept')
assert(copy.base.Absent and copy.base.Meter and not copy.base.Map and copy.class.DRUID.Bags == false
    and copy.character.alt.Meter and profile.base.Map, 'replacement must preserve unavailable choices and exceptions')
manager:Open('Renamed')
choose('Delete')
respond('OnAccept')
assert(not db.profiles.Renamed and not assignments.hero and not assignments.alt and not assignments.legacy
    and assignments.other.name == 'Raid' and db.profiles.Copy == copy)
manager:Open('Copy')
toggle('Map')
manager:RequestClose()
respond('OnCancel')
assert(not closed and not copy.base.Map)
click('Back to Addons')
respond('OnAccept')
assert(closed and copy.base.Map, 'Back and Escape must guard the same draft')
print('Manager checks passed: offline editing, inheritance, navigation, rename, copy, replacement and deletion')
