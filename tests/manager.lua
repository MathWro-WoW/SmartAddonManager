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
local tabs, menus, strokes = {}, {}, {}
function CreateFrame(kind, name, parent, template)
    local f = create(kind, name, parent, template)
    if template == 'TabSystemTemplate' then
        local n = 0
        function f:AddTab(label)
            n = n + 1
            local id = n
            tabs[label] = function() f.select(id, true) end
            return id
        end
        function f:SetTabSelectedCallback(cb) self.select = cb end
        function f:SetTabVisuallySelected(id) self.selected = id end
    elseif kind == 'DropdownButton' then
        menus[#menus + 1] = f
    elseif kind == 'Frame' then
        function f:CreateLine()
            local line = { SetThickness = f.SetWidth, SetStartPoint = f.SetPoint, SetEndPoint = f.SetPoint }
            function line:SetColorTexture(r, g, b) self.color = {r, g, b} end
            strokes[#strokes + 1] = line
            return line
        end
    elseif kind == 'Button' then
        function f:SetHighlightTexture() end
        function f:LockHighlight() end
        function f:UnlockHighlight() end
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
    MenuUtil.CreateContextMenu = function(owner, generate) generate(owner, menu) end
    click('More')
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
local accent, repaint = {0.1, 0.9, 0.6}
local function noop() end
manager:Skin({
    Button=noop, Font=noop, Dropdown=noop, EditBox=noop, ScrollBar=noop, Checkbox=noop,
    GetAccentColor=function() return unpack(accent) end,
    OnLooksChanged=function(callback) repaint = callback end,
})
assert(strokes[1].color[2] == 0.9 and strokes[2].color[3] == 0.6)
accent = {0.7, 0.4, 0.1}
repaint()
assert(strokes[1].color[1] == 0.7 and strokes[2].color[2] == 0.4, 'More chevron must follow live skin color changes')
manager:Open('Daily')
toggle('Map')
tabs.Classes()
respond('OnCancel')
assert(widgets.list.rows.Map.check:GetChecked() and not profile.base.Map, 'cancel must retain the draft')
tabs.Classes()
respond('OnAccept')
assert(profile.base.Map, 'save before leaving must write to the previous target')
choose('Druid')
assert(not widgets.list.rows.Bags.check:GetChecked())
widgets.list.rows.Bags.reset:OnClick()
assert(widgets.list.rows.Bags.check:GetChecked(), 'reset must preview Shared')
tabs.Characters()
respond('OnAlt')
assert(profile.class.DRUID.Bags == false, 'discard must preserve the saved class exclusion')
choose('West', 'East')
widgets.list.rows.Bags.reset:OnClick()
assert(not widgets.list.rows.Bags.check:GetChecked(), 'reset must use the offline alt’s class, including false')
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
