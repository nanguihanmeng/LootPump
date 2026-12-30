local config = require("loot_pump/config")
local routing = require("loot_pump/routing")

local OUTER_RANGE = 15 * config.LOOT_PUMP_SCALE
local INNER_RANGE = config.LOOT_PUMP_TWOZN and OUTER_RANGE / 2 or 0
local LOOT_SPEED = 10 * config.LOOT_PUMP_SPEED
local LAUNCH_DELAY = 0.15
local ITEMS_PER_UPDATE = 16

local ANIMATED_CONTAINERS = {
    treasurechest = true,
    dragonflychest = true,
    icebox = true,
    saltbox = true,
}
local overflow_history = setmetatable({}, { __mode = "k" })
local retry_after = setmetatable({}, { __mode = "k" })

local function ForgetOverflow(item)
    overflow_history[item] = nil
    item:RemoveEventCallback("onputininventory", ForgetOverflow)
end

local function MarkOverflow(pump, item)
    local pumps = overflow_history[item]
    if pumps == nil then
        pumps = setmetatable({}, { __mode = "k" })
        overflow_history[item] = pumps
        item:ListenForEvent("onputininventory", ForgetOverflow)
    end
    pumps[pump] = true
end

local function StopMotion(item, transfer)
    local physics = item.Physics
    if transfer.projectile ~= nil and item.components.projectile == transfer.projectile then
        if physics ~= nil then
            transfer.projectile:Stop()
        end
        item:RemoveTag("activeprojectile")
        item:RemoveComponent("projectile")
    end
    if transfer.arc ~= nil and item.components.complexprojectile == transfer.arc then
        if physics ~= nil then
            transfer.arc:Cancel()
        end
        item:RemoveTag("activeprojectile")
        item:RemoveComponent("complexprojectile")
    end
    if physics ~= nil then
        physics:Stop()
        physics:SetCollisionMask(transfer.collision_mask)
    end
end

local function ForgetRemovedItem(item)
    local transfer = item._loot_pump_transfer
    if transfer ~= nil then
        transfer.pump._loot_pump_transfers[item] = nil
        item._loot_pump_transfer = nil
    end
    return transfer
end

local function Release(item)
    local transfer = ForgetRemovedItem(item)
    if transfer == nil or not item:IsValid() then
        return
    end
    transfer.timeout:Cancel()
    if transfer.delay ~= nil then
        transfer.delay:Cancel()
    end
    item:RemoveEventCallback("onremove", ForgetRemovedItem)
    item:RemoveEventCallback("onputininventory", transfer.abort)
    StopMotion(item, transfer)
    item:RemoveTag("NOCLICK")
    item:RemoveTag("lootpump_oncatch")
    item:RemoveTag("lootpump_onflight")
    return transfer
end

local function CheckDropPoint(pos, platform)
    return pos ~= nil and TheWorld.Map:IsPassableAtPoint(pos:Get())
        and TheWorld.Map:GetPlatformAtPoint(pos.x, pos.z) == platform
end

local function Settle(item, transfer)
    local inventory = item.components.inventoryitem
    if inventory == nil or item.Physics == nil or inventory:IsHeld() or item:IsInLimbo() then
        return
    end
    local pos = item:GetPosition()
    local platform = transfer.origin.walkable_platform
    if platform ~= nil and not platform:IsValid() then
        platform = nil
    end
    if not CheckDropPoint(pos, platform) then
        local pump = transfer.pump
        pos = transfer.origin:GetPosition()
        if not CheckDropPoint(pos, platform) then
            pos = pump:IsValid() and pump:GetPosition() or nil
            if not CheckDropPoint(pos, platform) then
                inventory:OnDropped(false)
                return
            end
        end
    end
    item.Physics:Teleport(pos.x, 0, pos.z)
    inventory:SetLanded(true, false)
end

local function ItemMiss(item)
    local transfer = Release(item)
    if transfer ~= nil then
        retry_after[item] = GetTime() + 3
        Settle(item, transfer)
    end
end

local function CanFinish(item, transfer)
    if transfer == nil or not item:IsValid() or item.Physics == nil then
        return
    end
    local pump = transfer.pump
    return pump:IsValid() and pump.components.machine ~= nil and pump.components.machine:IsOn()
        and routing.CanMoveItem(item)
        and routing.CheckValidContainer(pump, transfer.target, INNER_RANGE, OUTER_RANGE)
end

local function GiveItem(container, item)
    local target = container.inst
    if routing.GetPerishRate(target, item) == nil or not target:IsValid()
        or target.components.container ~= container or not item:IsValid() or not routing.CanMoveItem(item) then
        return false
    end
    local slot, capacity = routing.FindContainerSlot(container, item)
    local stack = item.components.stackable
    return slot ~= nil and capacity >= (stack ~= nil and stack:StackSize() or 1)
        and container:GiveItem(item, slot, nil, false)
end

local function ContainerHit(item)
    local transfer = item._loot_pump_transfer
    local container = CanFinish(item, transfer)
    if not container or item:GetDistanceSqToInst(transfer.target) > 2.25 then
        ItemMiss(item)
        return
    end

    local target = transfer.target
    Release(item)
    if item:IsValid() and GiveItem(container, item) then
        -- Play the vanilla animation after depositing, independently of player openers.
        if target:IsValid() and target.components.container == container
            and config.LOOT_PUMP_SOUND and ANIMATED_CONTAINERS[target.prefab]
            and not container:IsOpen() and container.onopenfn ~= nil then
            local opened = pcall(container.onopenfn, target, { doer = transfer.pump })
            if opened and target:IsValid() then
                target:DoTaskInTime(LAUNCH_DELAY, function()
                    if target.components.container == container and not container:IsOpen() and container.onclosefn ~= nil then
                        pcall(container.onclosefn, target, transfer.pump)
                    end
                end)
            end
        end
        return
    end
    if item:IsValid() then
        MarkOverflow(transfer.pump, item)
        Settle(item, transfer)
    end
end

local function SetWallMask(item)
    if config.LOOT_PUMP_WALLS then
        item.Physics:ClearCollisionMask()
        item.Physics:CollidesWith(COLLISION.WORLD)
        item.Physics:CollidesWith(COLLISION.SMALLOBSTACLES)
    end
end

local function ItemFlingToContainer(item)
    local transfer = item._loot_pump_transfer
    if not CanFinish(item, transfer) then
        ItemMiss(item)
        return
    end
    local pump = transfer.pump
    local target_pos = transfer.target:GetPosition()
    local x, y, z = pump.Transform:GetWorldPosition()
    item.Physics:Teleport(x, y + 2.25, z)
    local speed = math.sqrt(25 * math.sqrt(pump:GetDistanceSqToInst(transfer.target))) + 1
    transfer.arc = item:AddComponent("complexprojectile")
    transfer.arc:SetHorizontalSpeed(speed)
    transfer.arc:SetGravity(-25)
    transfer.arc:SetOnHit(ContainerHit)
    transfer.arc:SetOnDeflect(ItemMiss)
    transfer.arc:SetKeepOnDeflect(true)
    transfer.arc:Launch(target_pos, pump, item)
end

local function ItemHit(item)
    local transfer = item._loot_pump_transfer
    if not CanFinish(item, transfer) then
        ItemMiss(item)
        return
    end
    local pump = transfer.pump
    StopMotion(item, transfer)
    transfer.projectile = nil
    SetWallMask(item)
    item:RemoveTag("lootpump_oncatch")
    item:AddTag("lootpump_onflight")
    if config.LOOT_PUMP_SOUND then
        pump.SoundEmitter:PlaySound("dontstarve/creatures/together/bee_queen/beeguard/puff")
    end
    pump.AnimState:PlayAnimation("firing")
    pump.AnimState:PushAnimation("idle_on", true)
    transfer.delay = item:DoTaskInTime(LAUNCH_DELAY, ItemFlingToContainer)
end

local function CatchItem(pump, item, target, capacity)
    local stack = item.components.stackable
    local pos = item:GetPosition()
    local origin = DynamicPosition(pos, item:GetCurrentPlatform())
    if stack ~= nil and stack:StackSize() > capacity then
        item = stack:Get(capacity)
        if item == nil or not item:IsValid() or not routing.CanMoveItem(item) then
            return
        end
        item.Transform:SetPosition(pos:Get())
        if item.Physics == nil or item.components.projectile ~= nil or item.components.complexprojectile ~= nil then
            return
        end
    end

    -- The same item is owned by this pump from suction through the return arc.
    local transfer = { pump = pump, target = target, origin = origin,
        collision_mask = item.Physics:GetCollisionMask(), abort = ItemMiss }
    pump._loot_pump_transfers[item] = true
    item._loot_pump_transfer = transfer
    item:ListenForEvent("onremove", ForgetRemovedItem)
    item:ListenForEvent("onputininventory", ItemMiss)
    transfer.timeout = item:DoTaskInTime(OUTER_RANGE / LOOT_SPEED + 5, ItemMiss)

    item:AddTag("NOCLICK")
    item:AddTag("lootpump_oncatch")
    SetWallMask(item)
    transfer.projectile = item:AddComponent("projectile")
    transfer.projectile:SetSpeed(LOOT_SPEED)
    transfer.projectile:SetOnMissFn(ItemMiss)
    transfer.projectile:SetOnHitFn(ItemHit)
    transfer.projectile:SetOnDeflectFn(ItemMiss)
    transfer.projectile:SetKeepOnDeflect(true)
    transfer.projectile:SetHitDist(0.2)
    transfer.projectile:Throw(pump, pump)

    if not pump.AnimState:IsCurrentAnimation("firing") then
        pump.AnimState:PlayAnimation("aspiration")
        pump.AnimState:PushAnimation("idle_on", true)
    end
end

local function DoUpdate(pump)
    local items = routing.LookForItems(pump, INNER_RANGE > 0 and INNER_RANGE or OUTER_RANGE)
    if #items == 0 then
        pump._loot_pump_next_item = nil
        return
    end
    local containers
    local next_item = pump._loot_pump_next_item or 1
    for _ = 1, math.min(#items, ITEMS_PER_UPDATE) do
        local index = (next_item - 1) % #items + 1
        local item = items[index]
        next_item = index + 1
        pump._loot_pump_next_item = next_item
        if (retry_after[item] == nil or retry_after[item] <= GetTime()) and routing.CheckValidItem(pump, item) then
            containers = containers or routing.FindNearbyContainers(pump, INNER_RANGE, OUTER_RANGE)
            if #containers == 0 then
                return
            end
            local pumps = overflow_history[item]
            local allow_overflow = config.LOOT_PUMP_OVERFLOW and (pumps == nil or not pumps[pump])
            local target, capacity, overflow = routing.LookForContainers(containers, item, allow_overflow)
            if target ~= nil then
                CatchItem(pump, item, target, config.LOOT_PUMP_STACKS and not overflow and capacity or 1)
                return
            end
        end
    end
end

local function Stop(pump)
    for item in pairs(pump._loot_pump_transfers) do
        ItemMiss(item)
    end
end

return { DoUpdate = DoUpdate, Stop = Stop }
