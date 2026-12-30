local config = require("loot_pump/config")

local BLOWDARTS = {
    blowdart_pipe = true,
    blowdart_sleep = true,
    blowdart_fire = true,
    blowdart_yellow = true,
}

local ITEM_BLACKLIST = {
    amulet = true,
    beemine = true,
    birdtrap = true,
    boat_magnet = true,
    boat_magnet_beacon = true,
    boat_magnet_kit = true,
    bullkelp_root = true,
    chester_eyebone = true,
    glommerflower = true,
    heatrock = true,
    hutch_fishbowl = true,
    lantern = true,
    moonrockseed = true,
    pumpkin_lantern = true,
    redlantern = true,
    storage_robot = true,
    tallbirdegg = true,
    trap = true,
    trap_bramble = true,
    trap_teeth = true,
    winona_storage_robot = true,
}

local CONTAINER_BLACKLIST = {
    bundle = true,
    chester = true,
    hutch = true,
    livingtree_halloween = true,
    mushroom_light = true,
    mushroom_light2 = true,
    sacred_chest = true,
    tacklecontainer = true,
    supertacklecontainer = true,
    teleportato_base = true,
    winter_tree = true,
    winter_twiggytree = true,
    winter_deciduoustree = true,
    wobybig = true,
    wobysmall = true,
}

local SPOILED_ITEMS = {
    spoiled_food = true,
    rottenegg = true,
    spoiled_fish = true,
    spoiled_fish_small = true,
}

local ITEM_MUST_TAGS = { "_inventoryitem" }
local ITEM_CANT_TAGS = {
    "FX",
    "DECOR",
    "NOCLICK",
    "noclick",
    "INLIMBO",
    "lootpump_oncatch",
    "lootpump_onflight",
    "birds",
    "trap",
    "canbetrapped",
    "smallcreature",
    "irreplaceable",
    "event_trigger",
    "mineactive",
    "catchable",
    "fire",
    "heavy",
    "outofreach",
    "deployedplant",
    "storagerobot",
    "boatmagnetbeacon",
}
local CONTAINER_MUST_TAGS = { "_container" }
local CONTAINER_CANT_TAGS = {
    "FX",
    "DECOR",
    "NOCLICK",
    "INLIMBO",
    "burnt",
    "fire",
    "companion",
    "wx78_backupbody",
    "portablestorage",
    "mermonly",
    "mastercookware",
}

local function IsBurning(inst)
    local burnable = inst.components.burnable
    return burnable ~= nil and burnable:IsBurning()
end

local function CanMoveItem(item)
    local inventory = item.components.inventoryitem
    return inventory ~= nil and inventory.canbepickedup and inventory.cangoincontainer
        and not inventory.canonlygoinpocket and not inventory.canonlygoinpocketorpocketcontainers
        and not inventory:IsHeld() and not item:IsInLimbo()
        and not item:HasTag("fire") and not IsBurning(item)
end

local function CheckProjectile(item)
    local projectile = item.components.projectile
    if BLOWDARTS[item.prefab] then
        return projectile ~= nil and not projectile:IsThrown() and item.components.complexprojectile == nil
    end
    return projectile == nil and item.components.complexprojectile == nil
end

local function CheckValidItem(pump, item)
    local components = item.components
    return not ITEM_BLACKLIST[item.prefab] and item.Physics ~= nil
        and CanMoveItem(item) and not item:HasTag("burnt")
        and CheckProjectile(item)
        and (config.LOOT_PUMP_EQUIP or components.equippable == nil)
        and (components.bait == nil or components.bait.trap == nil)
        and (components.health == nil or components.health:IsDead())
        and item:GetPosition().y < 0.05 and item:IsOnPassablePoint()
        and item:GetCurrentPlatform() == pump:GetCurrentPlatform()
end

local function LookForItems(pump, radius)
    local x, y, z = pump.Transform:GetWorldPosition()
    return TheSim:FindEntities(x, y, z, radius, ITEM_MUST_TAGS, ITEM_CANT_TAGS)
end

local function CheckValidContainer(pump, target, inner_range, outer_range)
    if not target:IsValid() or target:IsInLimbo() or target:HasTag("burnt")
        or CONTAINER_BLACKLIST[target.prefab] or IsBurning(target)
        or target:GetCurrentPlatform() ~= pump:GetCurrentPlatform() or not target:IsOnPassablePoint() then
        return
    end

    local distance = pump:GetDistanceSqToInst(target)
    local components = target.components
    local container = components.container
    if container ~= nil and not container.readonlycontainer
        and (container.canbeopened or container.canacceptgivenitems)
        and (container.type == nil or container.type == "chest" or container.type == "pack")
        and components.inventoryitem == nil and components.health == nil and components.locomotor == nil
        and components.stewer == nil and components.dryer == nil and components.dryingrack == nil
        and distance >= inner_range * inner_range and distance <= outer_range * outer_range then
        return container
    end
end

local function FindNearbyContainers(pump, inner_range, outer_range)
    local x, y, z = pump.Transform:GetWorldPosition()
    local containers = {}
    for _, target in ipairs(TheSim:FindEntities(x, y, z, outer_range, CONTAINER_MUST_TAGS, CONTAINER_CANT_TAGS)) do
        local container = CheckValidContainer(pump, target, inner_range, outer_range)
        if container ~= nil then
            containers[#containers + 1] = container
        end
    end
    return containers
end

local function HasRequiredItem(container, item)
    return not config.LOOT_PUMP_MATCH_ONLY or container:Has(item.prefab, 1)
end

-- Plan explicit legal slots before moving any items. Native GiveItem owns each insertion.
local function FindContainerSlots(container, item, count)
    if not HasRequiredItem(container, item) then
        return {}, 0, false, false
    end
    local stack = item.components.stackable
    local accepts_stacks = stack ~= nil and container:AcceptsStacks()
    local specific = container:GetSpecificSlotForItem(item)
    local first = specific or 1
    local last = specific or container:GetNumSlots()
    local merging, empty = {}, {}
    local capacity, has_same, accepts_item = 0, false, false

    for slot = first, last do
        if container:CanTakeItemInSlot(item, slot) then
            accepts_item = true
            local existing = container:GetItemInSlot(slot)
            if existing == nil then
                local room = accepts_stacks
                    and (container.infinitestacksize and count or (stack.originalmaxsize or stack.maxsize)) or 1
                empty[#empty + 1] = { slot = slot, room = math.min(room, count) }
                capacity = capacity + room
            elseif existing.prefab == item.prefab then
                has_same = true
                local other_stack = existing.components.stackable
                if accepts_stacks and other_stack ~= nil and other_stack:CanStackWith(item)
                    and stack:CanStackWith(existing) and other_stack:RoomLeft() > 0 then
                    local room = other_stack:RoomLeft()
                    merging[#merging + 1] = { slot = slot, room = math.min(room, count) }
                    capacity = capacity + room
                end
            end
        end
    end
    for _, entry in ipairs(empty) do
        merging[#merging + 1] = entry
    end
    return merging, math.min(count, capacity), has_same, accepts_item
end

local function GetPerishRate(target, item)
    if item.components.perishable == nil then
        return 1
    end
    local preserver = target.components.preserver
    local rate = 1
    if preserver ~= nil then
        local ok, value = pcall(preserver.GetPerishRateMultiplier, preserver, item)
        -- Native perishable compares these operands before it computes decay.
        if not ok or type(value) ~= "number" or type(TUNING.PERISH_FRIDGE_MULT) ~= "number" then
            return
        end
        rate = value
    elseif target:HasTag("fridge") then
        rate = tonumber(item:HasTag("frozen") and not target:HasAnyTag("nocool", "lowcool")
            and TUNING.PERISH_COLD_FROZEN_MULT or TUNING.PERISH_FRIDGE_MULT)
    elseif target:HasTag("foodpreserver") then
        rate = tonumber(TUNING.PERISH_FOOD_PRESERVER_MULT)
    end
    if rate == nil or not (rate > -math.huge and rate < math.huge) then
        return
    end
    return SPOILED_ITEMS[item.prefab] and 1 or math.min(rate, 1)
end

local function GetItemCount(item)
    local stack = item.components.stackable
    return config.LOOT_PUMP_STACKS and stack ~= nil and stack:StackSize() or 1
end

local function LookForContainers(containers, item, allow_overflow)
    local count = GetItemCount(item)
    local best, best_capacity, best_priority, best_matches
    local overflow, overflow_count = nil, 0
    for _, container in ipairs(containers) do
        local priority = GetPerishRate(container.inst, item)
        if priority ~= nil then
            local _, capacity, matches, accepts_item = FindContainerSlots(container, item, count)
            if capacity > 0 then
                matches = matches == true
                if best == nil or priority < best_priority or (priority == best_priority
                    and (capacity > best_capacity or (capacity == best_capacity and matches and not best_matches))) then
                    best, best_capacity, best_priority, best_matches = container.inst, capacity, priority, matches
                end
            elseif allow_overflow and accepts_item and container:IsFull() then
                overflow_count = overflow_count + 1
                if math.random(overflow_count) == 1 then
                    overflow = container.inst
                end
            end
        end
    end
    if best ~= nil then
        return best, best_capacity, false
    end
    if overflow ~= nil then
        return overflow, 1, true
    end
end

return {
    CanMoveItem = CanMoveItem,
    CheckProjectile = CheckProjectile,
    CheckValidItem = CheckValidItem,
    LookForItems = LookForItems,
    FindNearbyContainers = FindNearbyContainers,
    CheckValidContainer = CheckValidContainer,
    HasRequiredItem = HasRequiredItem,
    FindContainerSlots = FindContainerSlots,
    GetPerishRate = GetPerishRate,
    GetItemCount = GetItemCount,
    LookForContainers = LookForContainers,
}
