local config = require("loot_pump/config")
local routing = require("loot_pump/routing")

local OUTER_RANGE = 15 * config.LOOT_PUMP_SCALE
local INNER_RANGE = config.LOOT_PUMP_TWOZN and OUTER_RANGE * config.LOOT_PUMP_INNER_SCALE or 0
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

local function ForgetRetry(item)
    retry_after[item] = nil
    item:RemoveEventCallback("ondropped", ForgetRetry)
    item:RemoveEventCallback("onputininventory", ForgetRetry)
end

local function CanRetry(item, now)
    local due = retry_after[item]
    if due ~= nil then
        if now < due then
            return false
        end
        ForgetRetry(item)
    end
    return true
end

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
    if transfer.dart_motion ~= nil then
        transfer.dart_motion:Cancel()
        transfer.dart_motion = nil
    end
    if transfer.dart ~= nil and transfer.dart == item.components.projectile and transfer.dart:IsThrown() then
        if physics ~= nil and transfer.dart_mask ~= nil and physics:GetCollisionMask() == transfer.dart_mask then
            physics:SetCollisionMask(transfer.collision_mask)
            physics:ClearCollidesWith(COLLISION.LIMITS)
        end
        return true
    end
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
    item:RemoveEventCallback("onthrown", transfer.abort)
    local dart_is_thrown = StopMotion(item, transfer)
    if not dart_is_thrown then
        item:RemoveTag("NOCLICK")
    end
    item:RemoveTag("lootpump_oncatch")
    item:RemoveTag("lootpump_onflight")
    return transfer, dart_is_thrown
end

local function CheckDropPoint(pos, platform)
    return pos ~= nil and TheWorld.Map:IsPassableAtPoint(pos:Get())
        and TheWorld.Map:GetPlatformAtPoint(pos.x, pos.z) == platform
end

local function Settle(item, transfer, at_origin)
    local inventory = item.components.inventoryitem
    if inventory == nil or item.Physics == nil or inventory:IsHeld() or item:IsInLimbo() then
        return
    end
    local pos = at_origin and transfer.origin:GetPosition() or item:GetPosition()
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
    local transfer, dart_is_thrown = Release(item)
    if transfer ~= nil and not dart_is_thrown then
        Settle(item, transfer)
        local inventory = item:IsValid() and item.components.inventoryitem
        if inventory and not inventory:IsHeld() and not item:IsInLimbo() then
            -- Settle may call OnDropped itself. Only future inventory events clear this retry.
            retry_after[item] = GetTime() + 3
            item:ListenForEvent("ondropped", ForgetRetry)
            item:ListenForEvent("onputininventory", ForgetRetry)
        end
    end
end

local function CanFinish(item, transfer)
    if transfer == nil or not item:IsValid() or item.Physics == nil then
        return
    end
    local pump = transfer.pump
    return pump:IsValid() and pump.components.machine ~= nil and pump.components.machine:IsOn()
        and routing.CanMoveItem(item)
        and (transfer.dart == nil or (transfer.dart == item.components.projectile and not transfer.dart:IsThrown()))
        and routing.CheckValidContainer(pump, transfer.target, INNER_RANGE, OUTER_RANGE)
end

local function GiveItem(container, item, transfer)
    local target = container.inst
    if not target:IsValid() or target.components.container ~= container or not item:IsValid()
        or not routing.CanMoveItem(item) or routing.GetContainerPriority(target, item, routing.GetItemCategory(item)) == nil then
        return false
    end
    local deposited = false
    local remaining = routing.GetItemCount(item)
    local pos = item:GetPosition()
    for _ = 1, container:GetNumSlots() do
        if remaining == 0 or not item:IsValid() or not target:IsValid() or target.components.container ~= container
            or not routing.CanMoveItem(item) then
            break
        end
        local stack = item.components.stackable
        local count = stack ~= nil and stack:StackSize() or 1
        local slots = routing.FindContainerSlots(container, item, math.min(count, remaining))
        local entry = slots[1]
        if entry == nil then
            break
        end
        local amount = entry.room
        local portion = item
        if amount < count then
            portion = stack:Get(amount)
        end
        if portion == nil or not portion:IsValid() then
            break
        end
        if portion ~= item then
            if target:IsValid() and target.components.container == container and routing.CanMoveItem(portion) then
                portion.Transform:SetPosition(pos:Get())
                entry = routing.FindContainerSlots(container, portion, amount)[1]
            else
                entry = nil
            end
        end
        if entry == nil or entry.room < amount or not portion:IsValid() or not routing.CanMoveItem(portion)
            or not target:IsValid() or target.components.container ~= container
            or not routing.HasRequiredItem(container, portion)
            or not container:GiveItem(portion, entry.slot, nil, false) then
            if portion ~= item and portion:IsValid() then
                Settle(portion, transfer, true)
            end
            break
        end
        deposited = true
        remaining = remaining - amount
    end
    return deposited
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
    local deposited = item:IsValid() and GiveItem(container, item, transfer)
    if deposited then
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
    end
    if item:IsValid() and routing.CanMoveItem(item) then
        if transfer.overflow and not deposited and target:IsValid() and target.components.container == container
            and routing.HasRequiredItem(container, item) then
            local stack = item.components.stackable
            local pos = item:GetPosition()
            local dropped = item
            if stack ~= nil and stack:StackSize() > 1 then
                dropped = stack:Get(1)
            end
            if dropped ~= nil and dropped:IsValid() and routing.CanMoveItem(dropped) then
                -- Stack splitting can run listeners that change the destination.
                if target:IsValid() and target.components.container == container and routing.HasRequiredItem(container, dropped) then
                    if dropped ~= item then
                        dropped.Transform:SetPosition(pos:Get())
                    end
                    MarkOverflow(transfer.pump, dropped)
                    Settle(dropped, transfer)
                    if dropped == item then
                        return
                    end
                elseif dropped ~= item then
                    Settle(dropped, transfer, true)
                end
            end
        end
        if item:IsValid() then
            Settle(item, transfer, true)
        end
    end
end

local function SetWallMask(item)
    if config.LOOT_PUMP_WALLS then
        item.Physics:ClearCollisionMask()
        item.Physics:CollidesWith(COLLISION.WORLD)
        item.Physics:CollidesWith(COLLISION.SMALLOBSTACLES)
    end
end

-- Move an idle blowdart with its physics body. Its own projectile is reserved for combat.
local function MoveDart(item, destination, onreach, lift)
    local transfer = item._loot_pump_transfer
    local started = GetTime()
    local duration = math.max(0.4, math.sqrt(item:GetDistanceSqToInst(destination)) / LOOT_SPEED)
    transfer.dart_motion = item:DoPeriodicTask(FRAMES, function()
        if not CanFinish(item, transfer) or not destination:IsValid() then
            ItemMiss(item)
            return
        end

        local x, y, z = item.Transform:GetWorldPosition()
        local tx, ty, tz = destination.Transform:GetWorldPosition()
        local dx, dz = tx - x, tz - z
        local distance = math.sqrt(dx * dx + dz * dz)
        local progress = math.min(1, (GetTime() - started) / duration)
        if distance <= 0.25 and (not lift or progress == 1) then
            onreach(item)
            return
        end

        local height = lift and ty + (1 - progress) * (2.25 + 4 * progress) or y
        if distance > 0.05 then
            item:ForceFacePoint(tx, y, tz)
        end
        item.Physics:SetMotorVel(math.min(LOOT_SPEED, distance / FRAMES), (height - y) / FRAMES, 0)
    end, 0)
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
    if transfer.dart ~= nil then
        MoveDart(item, transfer.target, ContainerHit, true)
        return
    end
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

local function CatchItem(pump, item, target, overflow)
    local pos = item:GetPosition()
    local origin = DynamicPosition(pos, item:GetCurrentPlatform())

    -- Keep the ground stack intact in transit. Split only beside the destination.
    local transfer = { pump = pump, target = target, origin = origin, overflow = overflow,
        collision_mask = item.Physics:GetCollisionMask(), abort = ItemMiss, dart = item.components.projectile }
    pump._loot_pump_transfers[item] = true
    item._loot_pump_transfer = transfer
    item:ListenForEvent("onremove", ForgetRemovedItem)
    item:ListenForEvent("onputininventory", ItemMiss)
    local timeout = OUTER_RANGE / LOOT_SPEED + 5
    transfer.timeout = item:DoTaskInTime(transfer.dart ~= nil and (timeout + OUTER_RANGE / LOOT_SPEED) or timeout, ItemMiss)

    item:AddTag("NOCLICK")
    item:AddTag("lootpump_oncatch")
    SetWallMask(item)
    if transfer.dart ~= nil then
        if config.LOOT_PUMP_WALLS then
            transfer.dart_mask = item.Physics:GetCollisionMask()
        end
        item:ListenForEvent("onthrown", ItemMiss)
        MoveDart(item, pump, ItemHit)
    else
        transfer.projectile = item:AddComponent("projectile")
        transfer.projectile:SetSpeed(LOOT_SPEED)
        transfer.projectile:SetOnMissFn(ItemMiss)
        transfer.projectile:SetOnHitFn(ItemHit)
        transfer.projectile:SetOnDeflectFn(ItemMiss)
        transfer.projectile:SetKeepOnDeflect(true)
        transfer.projectile:SetHitDist(0.2)
        transfer.projectile:Throw(pump, pump)
    end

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
    local now = GetTime()
    local next_item = pump._loot_pump_next_item or 1
    for _ = 1, math.min(#items, ITEMS_PER_UPDATE) do
        local index = (next_item - 1) % #items + 1
        local item = items[index]
        next_item = index + 1
        pump._loot_pump_next_item = next_item
        if CanRetry(item, now) and routing.CheckValidItem(pump, item) then
            item._loot_pump_ground_since = item._loot_pump_ground_since or now
            if now - item._loot_pump_ground_since >= config.LOOT_PUMP_DELAY then
                containers = containers or routing.FindNearbyContainers(pump, INNER_RANGE, OUTER_RANGE)
                if #containers == 0 then
                    return
                end
                local pumps = overflow_history[item]
                local allow_overflow = config.LOOT_PUMP_OVERFLOW and (pumps == nil or not pumps[pump])
                local target, _, overflow = routing.LookForContainers(containers, item, allow_overflow)
                if target ~= nil then
                    CatchItem(pump, item, target, overflow)
                    return
                end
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
