local mod = arg[1] or "."
package.path = mod .. "/scripts/?.lua;" .. package.path

local config = require("loot_pump/config")
local routing = require("loot_pump/routing")
TUNING = { PERISH_FRIDGE_MULT = 0.5 }
FOODGROUP = { OMNI = { types = { "MEAT", "SEEDS" } } }
Prefabs = { poop_flingomatic = {}, seedomatic = {} }

local function Entity(prefab, tag, edible, fertilizer)
    return {
        prefab = prefab,
        HasTag = function(_, name) return tag == name end,
        components = { perishable = edible and {}, edible = edible and { foodtype = "MEAT" }, fertilizer = fertilizer and {} },
    }
end

local function Stack(prefab, size, maxsize)
    local item = Entity(prefab)
    item.components.stackable = {
        maxsize = maxsize,
        StackSize = function() return size end,
        RoomLeft = function() return maxsize - size end,
        CanStackWith = function(_, other) return other.prefab == prefab end,
    }
    return item
end

local function Container(inst, slots, existing, can_take, accepts_stacks)
    return {
        inst = inst,
        AcceptsStacks = function() return accepts_stacks ~= false end,
        GetSpecificSlotForItem = function() end,
        GetNumSlots = function() return slots end,
        CanTakeItemInSlot = function(_, item, slot) return can_take == nil or can_take(item, slot) end,
        GetItemInSlot = function(_, slot) return existing[slot] end,
        IsFull = function() return #existing == slots end,
    }
end

local fridge = Entity("icebox", "fridge")
local saltbox = Entity("saltbox")
saltbox.components.preserver = { GetPerishRateMultiplier = function() return 0.2 end }
local chest = Entity("treasurechest")
local fertilizer = Entity("poop_flingomatic")
local seeder = Entity("seedomatic")
local fish = Entity("fishmeat", nil, true)
local seeds = Entity("carrot_seeds", nil, true)
local manure = Entity("poop", nil, false, true)
local rocks = Entity("rocks")

local plain = Container(chest, 1, {})
local cold = Container(fridge, 1, {})
local salt = Container(saltbox, 1, {})
local manure_bin = Container(fertilizer, 1, {})
local seed_bin = Container(seeder, 1, {})
assert(routing.LookForContainers({cold, plain, salt}, fish, true) == saltbox)
assert(routing.LookForContainers({plain, cold, Container(saltbox, 1, {rocks})}, fish, true) == fridge)
assert(routing.LookForContainers({plain, Container(saltbox, 1, {rocks}), Container(fridge, 1, {rocks})}, fish, true) == nil)
assert(routing.LookForContainers({plain, manure_bin}, manure, true) == fertilizer)
assert(routing.LookForContainers({cold, seed_bin}, seeds, true) == seeder)
assert(routing.LookForContainers({plain, Container(fertilizer, 1, {manure})}, manure, true) == nil)
assert(routing.LookForContainers({cold, Container(seeder, 1, {seeds})}, seeds, true) == nil)
assert(routing.LookForContainers({plain}, manure, true) == nil)
assert(routing.LookForContainers({cold}, seeds, true) == nil)

Prefabs.poop_flingomatic = nil
assert(routing.LookForContainers({plain}, manure, false) == chest)
assert(routing.LookForContainers({cold}, seeds, false) == nil)
Prefabs.poop_flingomatic = {}
Prefabs.seedomatic = nil
assert(routing.LookForContainers({plain}, manure, false) == nil)
assert(routing.LookForContainers({cold}, seeds, false) == fridge)
Prefabs.poop_flingomatic = nil
assert(routing.LookForContainers({plain}, seeds, true) == nil)
assert(routing.LookForContainers({plain}, fish, true) == nil)
assert(routing.LookForContainers({plain, cold}, manure, false) == chest)
assert(routing.LookForContainers({plain, cold}, seeds, false) == fridge)

Prefabs = { poop_flingomatic = {}, seedomatic = {} }
config.LOOT_PUMP_FERTILIZER = false
config.LOOT_PUMP_SEEDS = false
assert(routing.LookForContainers({manure_bin, plain}, manure, true) == chest)
assert(routing.LookForContainers({seed_bin, cold}, seeds, true) == fridge)
saltbox.components.preserver.GetPerishRateMultiplier = function() return "0.2" end
assert(routing.LookForContainers({salt, cold}, fish, true) == fridge)

local twigs = Stack("twigs", 99, 40)
twigs.components.edible = { foodtype = "ROUGHAGE" }
local compact = Container(chest, 3, { Stack("twigs", 37, 40), rocks })
local plan, capacity = routing.FindContainerSlots(compact, twigs, 99)
assert(capacity == 43 and plan[1].room == 3 and plan[2].room == 40)
local large_chest = Entity("dragonflychest")
local large = Container(large_chest, 3, { Stack("twigs", 20, 40) })
local target, count = routing.LookForContainers({compact, large}, twigs, false)
assert(target == large_chest and count == 99)
local restricted = Container(chest, 3, {}, function(_, slot) return slot == 2 end, false)
plan, capacity = routing.FindContainerSlots(restricted, twigs, 99)
assert(capacity == 1 and plan[1].slot == 2)
config.LOOT_PUMP_STACKS = false
target, count = routing.LookForContainers({compact, large}, twigs, false)
assert(target ~= nil and count == 1)
print("Loot Pump routing defaults, typed overflow, capacity, and single-item mode passed")

local launched_seed = Entity("carrot_seeds", "NOBLOCK", true)
launched_seed.components.seedomaticseed = {}
assert(not routing.CheckProjectile(launched_seed), "Farm Automat seed can be recaptured while its launch is active")
launched_seed.HasTag = function() return false end
assert(routing.CheckProjectile(launched_seed), "a failed Farm Automat launch must become collectible once its tag clears")
assert(routing.CheckProjectile(Entity("twigs", "NOBLOCK")), "NOBLOCK alone must not affect unrelated items")
print("Farm Automat seed launch survives the pump until its active tag clears")
