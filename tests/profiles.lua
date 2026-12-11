local ns = {}
local chunk = assert(loadfile("Profiles.lua"), "account-wide profile implementation is missing")
chunk("SmartAddonManager", ns)

local profiles = {}
local catalog = { Bags = { enabled = true }, Questie = { enabled = true }, PallyPower = {}, GatherMate = {} }
local name = assert(ns.Capture(profiles, " Everyday ", catalog))
local profile = profiles[name]
assert(name == "Everyday" and not ns.Capture(profiles, "everyday", {}), "capture must not overwrite a saved profile")
assert(not ns.Capture(profiles, "   ", {}), "blank profile name was accepted")
assert(ns.Capture(profiles, "Other", {}) and next(ns.Resolve(profiles.Other)) == nil, "new profiles must not share a baseline")

ns.SetChoice(profile, "class", "PALADIN", "PallyPower", true)
ns.SetChoice(profile, "character", "gatherer-at-realm-A", "GatherMate", true)
ns.SetChoice(profile, "character", "gatherer-at-realm-A", "Bags", false)

local warrior = ns.Resolve(profile, "WARRIOR", "warrior")
assert(warrior.Bags and warrior.Questie and not warrior.PallyPower and not warrior.GatherMate, "ordinary alt must use only the shared baseline")
local paladin = ns.Resolve(profile, "PALADIN", "another-paladin")
assert(paladin.Bags and paladin.Questie and paladin.PallyPower and not paladin.GatherMate, "every paladin must inherit the baseline and class additions")
local gatherer = ns.Resolve(profile, "PALADIN", "gatherer-at-realm-A")
assert(gatherer.Questie and gatherer.PallyPower and gatherer.GatherMate and not gatherer.Bags, "character additions and exclusions must win over the lower layers")
local sameName = ns.Resolve(profile, "PALADIN", "gatherer-at-realm-B")
assert(sameName.Bags and not sameName.GatherMate, "character overrides must not leak across realms")

ns.SetChoice(profile, "base", nil, "Questie", false)
ns.SetChoice(profile, "base", nil, "MapPins", true)
paladin = ns.Resolve(profile, "PALADIN", "another-paladin")
gatherer = ns.Resolve(profile, "PALADIN", "gatherer-at-realm-A")
assert(paladin.MapPins and not paladin.Questie and paladin.PallyPower, "the class layer must see later baseline additions and removals")
assert(gatherer.MapPins and not gatherer.Questie and gatherer.GatherMate, "the character layer must see later baseline additions and removals")
ns.SetChoice(profile, "class", "PALADIN", "MapPins", false)
ns.SetChoice(profile, "character", "gatherer-at-realm-A", "MapPins", true)
assert(not ns.Resolve(profile, "PALADIN", "another-paladin").MapPins, "class exclusion must beat the baseline")
assert(ns.Resolve(profile, "PALADIN", "gatherer-at-realm-A").MapPins, "character addition must beat a class exclusion")
ns.SetChoice(profile, "character", "gatherer-at-realm-A", "MapPins", nil)
assert(not ns.Resolve(profile, "PALADIN", "gatherer-at-realm-A").MapPins, "clearing a character override must restore the class choice")
ns.SetChoice(profile, "class", "PALADIN", "MapPins", nil)
assert(ns.Resolve(profile, "PALADIN", "gatherer-at-realm-A").MapPins, "clearing a class override must restore the baseline choice")

local installed = {
    Questie = { enabled = true }, Bags = { enabled = true }, PallyPower = { deps = { "libone", "Blizzard_PlayerSpells" } },
    LibOne = { deps = { "LibTwo" } }, LibTwo = {}, GatherMate = { deps = { "MissingLib" } },
}
ns.SetChoice(profile, "character", "gatherer-at-realm-A", "LibTwo", false)
C_AddOns = { DoesAddOnExist = function(addon) return addon == "Blizzard_PlayerSpells" end }
local plan = ns.Plan(profile, "PALADIN", "gatherer-at-realm-A", installed)
assert(table.concat(plan.enable, ",") == "GatherMate,LibTwo,LibOne,PallyPower", "required libraries must override exclusions and be enabled before dependants")
assert(table.concat(plan.disable, ",") == "Bags,Questie", "apply must turn off addons removed from the effective profile")
assert(table.concat(plan.missing, ",") == "MapPins,MissingLib", "report missing addons and transitive prerequisites, not available built-ins")
assert(ns.Resolve(profile, "PALADIN", "gatherer-at-realm-A").LibTwo == nil, "dependency resolution must not rewrite a saved override")
installed.MapPins = {}
plan = ns.Plan(profile, "PALADIN", "gatherer-at-realm-A", installed)
assert(table.concat(plan.missing, ",") == "MissingLib" and table.concat(plan.enable, ","):find("MapPins", 1, true), "a reinstalled addon must be restored from the original profile")

local current = { Questie = true, Bags = true }
local other = { Questie = true, Bags = true }
local character = "gatherer-at-realm-A"
local states = { [character] = current, other = other }
local saveCount, combat = 0, true
function InCombatLockdown() return combat end
function C_AddOns.EnableAddOn(addon, guid) states[guid][addon] = true end
function C_AddOns.DisableAddOn(addon, guid) states[guid][addon] = false end
function C_AddOns.GetAddOnEnableState(addon, guid) return states[guid][addon] and 2 or 0 end
function C_AddOns.SaveAddOns() saveCount = saveCount + 1 end
assert(not ns.Apply(plan, character) and saveCount == 0 and current.Bags and not current.GatherMate, "combat must leave all addon flags untouched")
combat = false
assert(ns.Apply(plan, character), "a permitted plan should apply")
assert(saveCount == 1 and not current.Bags and not current.Questie and current.GatherMate and current.PallyPower and current.LibTwo and current.MapPins,
    "apply must commit the composed profile for the current character")
assert(other.Bags and other.Questie and not other.GatherMate and not other.PallyPower, "apply must not change another character's addon flags")

local baselineName = assert(ns.Capture(profiles, "Baseline Update", {
    Old = { enabled = true }, StillEnabled = { enabled = true }, Unavailable = { enabled = true },
}))
local updated = profiles[baselineName]
ns.SetChoice(updated, "class", "PALADIN", "PallyPower", true)
ns.SetChoice(updated, "class", "PALADIN", "Bags", false)
ns.SetChoice(updated, "character", "gatherer-at-realm-A", "GatherMate", true)
ns.SetChoice(updated, "character", "gatherer-at-realm-A", "Pins", false)

local updateBaseline = assert(ns.UpdateBaseline, "existing profiles need an in-place baseline update")
updateBaseline(updated, {
    Bags = { enabled = true }, Old = { enabled = false }, StillEnabled = { enabled = true }, Pins = { enabled = false },
}, { StillEnabled = false, Pins = true })
warrior = ns.Resolve(profiles[baselineName], "WARRIOR", "warrior")
assert(warrior.Bags and warrior.Pins and not warrior.Old and not warrior.StillEnabled,
    "baseline update must use live flags and staged enables and disables")
assert(warrior.Unavailable, "updating installed addons must keep saved choices for addons that are missing")
paladin = ns.Resolve(profiles[baselineName], "PALADIN", "another-paladin")
assert(paladin.PallyPower and paladin.Pins and not paladin.Bags, "baseline replacement must preserve class additions and exclusions")
gatherer = ns.Resolve(profiles[baselineName], "PALADIN", "gatherer-at-realm-A")
assert(gatherer.GatherMate and gatherer.PallyPower and not gatherer.Pins, "baseline replacement must preserve character additions and exclusions")
assert(next(ns.Resolve(profiles.Other)) == nil, "updating a baseline must not modify another profile")

local draftName = assert(ns.Capture(profiles, "Draft", { Pins = { enabled = false }, Bags = { enabled = true } },
    { Pins = true, Bags = false }))
local draft = ns.Resolve(profiles[draftName])
assert(draft.Pins and not draft.Bags, "creating a profile from the same control must also save the staged list")

local copyProfile = assert(ns.CopyProfile, "saving as a new profile must copy the existing profile and its layers")
local copyName = assert(copyProfile(profiles, " Copy ", updated))
assert(not copyProfile(profiles, "baseline update", updated), "Save As must not overwrite an existing profile")
local copied = profiles[copyName]
assert(ns.Resolve(copied, "PALADIN", "gatherer-at-realm-A").GatherMate and ns.Resolve(copied, "PALADIN", "alt").PallyPower,
    "Save As must retain both kinds of overrides")
ns.SetChoice(copied, "base", nil, "Bags", false)
ns.SetChoice(copied, "class", "PALADIN", "Bags", nil)
ns.SetChoice(copied, "character", "gatherer-at-realm-A", "GatherMate", nil)
assert(ns.Resolve(updated, "WARRIOR", "alt").Bags and not ns.Resolve(updated, "PALADIN", "alt").Bags
    and ns.Resolve(updated, "PALADIN", "gatherer-at-realm-A").GatherMate,
    "editing the copy must not change the original baseline, class overrides, or character overrides")

local stored = {
    base = { Bags = true, Questie = true },
    class = { PALADIN = { Questie = false, PallyPower = true } },
    character = { [character] = { PallyPower = false } },
}
local live = { Bags = { enabled = true }, Questie = { enabled = false }, PallyPower = { enabled = false },
    GatherMate = { enabled = false }, Unrelated = { enabled = true } }
local planChanges = assert(ns.PlanChanges, "one-off apply needs a plan for only the edited addons")
local edits = { Bags = ns.INHERIT, GatherMate = true }
local oneOff = planChanges(live, edits, ns.Resolve(stored, nil, nil, "base", edits))
assert(table.concat(oneOff.enable, ",") == "GatherMate" and table.concat(oneOff.disable, ",") == "Bags",
    "applying baseline edits must not change unrelated live flags")
edits = { Questie = ns.INHERIT, Bags = false }
oneOff = planChanges(live, edits, ns.Resolve(stored, "PALADIN", nil, "class", edits))
assert(table.concat(oneOff.enable, ",") == "Questie" and table.concat(oneOff.disable, ",") == "Bags",
    "applying class edits must honor both Inherit and an explicit off switch")
edits = { PallyPower = ns.INHERIT }
oneOff = planChanges(live, edits, ns.Resolve(stored, "PALADIN", character, "character", edits))
assert(table.concat(oneOff.enable, ",") == "PallyPower" and #oneOff.disable == 0,
    "applying character Inherit must use the saved class value")
oneOff = planChanges(live, { Bags = true, Questie = false })
assert(#oneOff.enable + #oneOff.disable == 0, "matching direct edits must not write addon flags")
local original = ns.Resolve(stored, "PALADIN", character)
assert(original.Bags and not original.Questie and not original.PallyPower and not original.GatherMate,
    "planning a draft apply must not change any saved layer")

print("Profile tests passed: capture, baseline updates, profile copies, inheritance, resets, dependencies, missing addons, and one-off apply")
