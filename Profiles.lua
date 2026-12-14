local addonName, ns = ...
local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

function ns.ReadCatalog(character)
    local catalog = {}
    for i = 1, C_AddOns.GetNumAddOns() do
        local name, title, notes, _, _, security = C_AddOns.GetAddOnInfo(i)
        if name ~= addonName and name:sub(1, 9) ~= "Blizzard_" and security ~= "SECURE" and security ~= "BANNED" then
            catalog[name] = {
                title = title ~= "" and title or name,
                notes = notes,
                enabled = C_AddOns.GetAddOnEnableState(name, character) > 0,
                deps = { C_AddOns.GetAddOnDependencies(name) },
            }
        end
    end
    return catalog
end

function ns.ProfileName(profiles, input)
    local name = input:match("^%s*(.-)%s*$")
    if name == "" or name:find("[|%c]") then return end
    local lower = name:lower()
    for existing in pairs(profiles) do
        if existing:lower() == lower then return end
    end
    return name
end

function ns.UpdateBaseline(profile, catalog, edits)
    local base = profile.base
    for addon, info in pairs(catalog) do
        local enabled = edits and edits[addon]
        if enabled == nil then enabled = info.enabled end
        base[addon] = enabled or nil
    end
end

function ns.Capture(profiles, input, catalog, edits)
    local name = ns.ProfileName(profiles, input)
    if not name then return end
    local profile = { base = {}, class = {}, character = {} }
    ns.UpdateBaseline(profile, catalog, edits)
    profiles[name] = profile
    return name
end

local function copyTable(source)
    local result = {}
    for key, value in pairs(source) do
        result[key] = type(value) == "table" and copyTable(value) or value
    end
    return result
end

function ns.CopyProfile(profiles, input, source)
    local name = ns.ProfileName(profiles, input)
    if not name then return end
    profiles[name] = copyTable(source)
    return name
end

local variantLabels = { base = "Baseline only", class = "Baseline + Class", character = "Baseline + Class + Character" }

function ns.VariantLabel(variant)
    return variantLabels[variant] or variantLabels.character
end

function ns.VariantLayers(variant, class, character)
    if variant == "base" then return nil, nil end
    return class, variant ~= "class" and character or nil
end

function ns.Layer(profile, scope, key)
    if scope == "base" then return profile.base end
    return profile[scope][key]
end

function ns.SetChoice(profile, scope, key, addon, state)
    if scope == "base" then
        profile.base[addon] = state or nil
        return
    end
    local layers = profile[scope]
    local layer = layers[key]
    if not layer then
        if state == nil then return end
        layer = {}
        layers[key] = layer
    end
    layer[addon] = state
    if next(layer) == nil then layers[key] = nil end
end

local inherit = {}
ns.INHERIT = inherit

local function overlay(result, layer, edits)
    if layer then
        for addon, enabled in pairs(layer) do
            if not edits or edits[addon] == nil then result[addon] = enabled or nil end
        end
    end
    if edits then
        for addon, enabled in pairs(edits) do
            if enabled ~= inherit then result[addon] = enabled or nil end
        end
    end
end

function ns.Resolve(profile, class, character, editScope, edits)
    local result = {}
    overlay(result, profile.base, editScope == "base" and edits)
    overlay(result, profile.class[class], class and editScope == "class" and edits)
    overlay(result, profile.character[character], character and editScope == "character" and edits)
    return result
end

function ns.PlanChanges(catalog, edits, effective)
    local plan = { enable = {}, disable = {}, missing = {} }
    for addon, enabled in pairs(edits) do
        if enabled == inherit then enabled = effective and effective[addon] == true or false end
        local info = catalog[addon]
        if info then
            if info.enabled ~= enabled then
                local changes = enabled and plan.enable or plan.disable
                changes[#changes + 1] = addon
            end
        elseif enabled then
            plan.missing[#plan.missing + 1] = addon
        end
    end
    return plan
end

function ns.PlanResolved(requested, catalog, explainDependencies)
    local desired, missing, enable, disable = {}, {}, {}, {}
    local requiredBy
    local names = {}
    for name in pairs(catalog) do names[name:lower()] = name end

    local function include(name)
        if desired[name] then return end
        desired[name] = true
        local info = catalog[name]
        if info.deps then
            for _, dep in ipairs(info.deps) do
                local installed = names[dep:lower()]
                if installed then
                    if explainDependencies and not requested[installed] then
                        requiredBy = requiredBy or {}
                        requiredBy[installed] = requiredBy[installed] or name
                    end
                    include(installed)
                elseif not C_AddOns.DoesAddOnExist(dep) then
                    missing[dep] = true
                end
            end
        end
        if not info.enabled then enable[#enable + 1] = name end
    end

    for _, name in ipairs(sortedKeys(requested)) do
        if catalog[name] then
            include(name)
        else
            missing[name] = true
        end
    end
    for name, info in pairs(catalog) do
        if info.enabled and not desired[name] then disable[#disable + 1] = name end
    end
    table.sort(disable)
    return { enable = enable, disable = disable, missing = sortedKeys(missing) }, requiredBy
end

function ns.Plan(profile, class, character, catalog)
    local plan = ns.PlanResolved(ns.Resolve(profile, class, character), catalog)
    return plan
end

function ns.Apply(plan, character)
    if InCombatLockdown() then return false, "You can't apply an addon profile in combat." end
    for _, name in ipairs(plan.disable) do C_AddOns.DisableAddOn(name, character) end
    for _, name in ipairs(plan.enable) do C_AddOns.EnableAddOn(name, character) end
    C_AddOns.SaveAddOns()

    local function enabled(name)
        return C_AddOns.GetAddOnEnableState(name, character) > 0
    end
    for _, name in ipairs(plan.disable) do
        if enabled(name) then return false, "WoW did not disable " .. name .. ". Changes that succeeded were saved." end
    end
    for _, name in ipairs(plan.enable) do
        if not enabled(name) then return false, "WoW did not enable " .. name .. ". Changes that succeeded were saved." end
    end
    return true
end
