-- Run from the mod root with Lua 5.1. The optional argument selects the mod directory.
local mod = arg[1] or "."
package.path = mod .. "/scripts/?.lua;" .. package.path

local function upvalue(fn, wanted)
    local index = 1
    while true do
        local name, value = debug.getupvalue(fn, index)
        assert(name ~= nil, "missing test entry point: " .. wanted)
        if name == wanted then
            return value
        end
        index = index + 1
    end
end

local transport = require("loot_pump/transport")
local catch = upvalue(transport.DoUpdate, "CatchItem")
local hit = upvalue(catch, "ItemHit")
local fling = upvalue(hit, "ItemFlingToContainer")
local deliver = upvalue(fling, "ContainerHit")
local give = upvalue(deliver, "GiveItem")
local routing = require("loot_pump/routing")

local function noop() end
local function yes() return true end
local function no() return false end
local function point(x)
    return { x = x, y = 0, z = 0, Get = function(self) return self.x, self.y, self.z end }
end

function GetTime() return 100 end
TheWorld = { Map = { IsPassableAtPoint = yes, GetPlatformAtPoint = noop } }

local function new_item(count, x)
    local item = { prefab = "twigs", components = {}, x = x }
    item.IsValid = function(self) return not self.removed end
    item.HasTag = no
    item.IsInLimbo = no
    item.RemoveTag = noop
    item.RemoveEventCallback = noop
    item.Remove = function(self) self.removed = true end
    item.GetPosition = function(self) return point(self.x) end
    item.GetDistanceSqToInst = function(self, other) return (self.x - other.x)^2 end
    item.Physics = { Stop = noop, SetCollisionMask = noop,
        Teleport = function(_, new_x) item.x = new_x end }
    item.Transform = { SetPosition = function(_, new_x) item.x = new_x end }
    item.components.inventoryitem = { canbepickedup = true, cangoincontainer = true, IsHeld = no, SetLanded = noop }

    local stack = { maxsize = 10, count = count }
    stack.StackSize = function(self) return self.count end
    stack.CanStackWith = yes
    stack.RoomLeft = function(self) return self.maxsize - self.count end
    stack.Put = function(self, portion)
        local amount = portion.components.stackable.count
        assert(amount <= self:RoomLeft())
        self.count = self.count + amount
        portion:Remove()
    end
    item.components.stackable = stack
    return item
end

local function new_transfer(stored_count)
    local item = new_item(8, 8)
    local stored = new_item(stored_count, 8)
    local container = { CanTakeItemInSlot = yes, canbeopened = true,
        GetNumSlots = function() return 1 end, GetSpecificSlotForItem = noop, AcceptsStacks = yes }
    container.GetItemInSlot = function() return stored end
    local target = { prefab = "audit_container", x = 8, IsValid = yes, IsInLimbo = no, HasTag = no,
        GetCurrentPlatform = noop, IsOnPassablePoint = yes, components = { container = container } }
    container.inst = target
    local pump = { x = 0, IsValid = yes, GetCurrentPlatform = noop, GetDistanceSqToInst = item.GetDistanceSqToInst,
        components = { machine = { IsOn = yes } }, _loot_pump_transfers = { [item] = true } }
    local origin = { GetPosition = function() return point(2) end }
    item._loot_pump_transfer = { pump = pump, target = target, origin = origin, capacity = 3,
        timeout = { Cancel = noop } }
    return item, stored, container, target
end

local function test_rejection(cause)
    local item, stored, container, target = new_transfer(7)
    local portion
    local tried_give = false
    container.CanTakeItemInSlot = function()
        assert(target:IsValid(), "slot callback ran against a removed target")
        return true
    end
    container.GiveItem = function()
        tried_give = true
        return false
    end
    item.components.stackable.Get = function(self, count)
        self.count = self.count - count
        -- Native Get calls SetStackSize before returning the new prefab. A listener can change the destination.
        if cause == "fills" then
            stored.components.stackable.count = 10
        elseif cause == "removed" then
            target.IsValid = no
        end
        portion = new_item(count, 0)
        return portion
    end

    deliver(item)
    assert(portion ~= nil, "the scenario did not split the source stack")
    assert(tried_give == (cause == "refuses"), "the scenario did not reach the intended rejection")
    assert(stored.components.stackable:StackSize() == (cause == "fills" and 10 or 7), "container changed unexpectedly")
    local on_ground = item.components.stackable:StackSize()
    if portion:IsValid() then
        on_ground = on_ground + portion.components.stackable:StackSize()
    end
    assert(on_ground == 8, "the source total changed after rejection")
    assert(item.x == 2 and (not portion:IsValid() or portion.x == 2),
        "rejected split stranded at x=" .. tostring(portion.x) .. " instead of its origin x=2")
end

local function test_increased_capacity()
    -- The outgoing plan was for three. By arrival the occupant has been reduced from seven to two.
    local item, stored, container = new_transfer(2)
    item.components.stackable.Get = function(self, count)
        self.count = self.count - count
        return new_item(count, 0)
    end
    container.GiveItem = function(_, portion)
        stored.components.stackable:Put(portion)
        return true
    end
    deliver(item)
    assert(stored.components.stackable:StackSize() == 10 and not item:IsValid(),
        "arrival capacity could hold eight, deposited " .. tostring(stored.components.stackable:StackSize() - 2))
end

local function test_invalid_delivery(cause)
    local item, _, container, target = new_transfer(2)
    if cause == "removed target" then
        target.IsValid = no
    elseif cause == "replaced container" then
        target.components.container = {}
    elseif cause == "removed item" then
        item:Remove()
    else
        item.components.inventoryitem.IsHeld = yes
    end
    -- With perishable set, the rules would call the injected preserver.
    item.components.perishable = {}
    local consulted = false
    target.components.preserver = { GetPerishRateMultiplier = function() consulted = true end }
    local priority = routing.GetContainerPriority
    if priority ~= nil then
        routing.GetContainerPriority = function(...)
            consulted = true
            return priority(...)
        end
    end
    local ok, stored = pcall(give, container, item)
    routing.GetContainerPriority = priority
    assert(ok and stored == false and not consulted, "rules ran for " .. cause)
end

local passed = true
local scenarios = {
    { "slot fills during split", test_rejection, "fills" },
    { "container refuses split", test_rejection, "refuses" },
    { "target removed during split", test_rejection, "removed" },
    { "whole stack uses increased arrival capacity", test_increased_capacity },
    { "removed target rejected before routing", test_invalid_delivery, "removed target" },
    { "replaced container rejected before routing", test_invalid_delivery, "replaced container" },
    { "removed item rejected before routing", test_invalid_delivery, "removed item" },
    { "held item rejected before routing", test_invalid_delivery, "held item" },
}
for _, scenario in ipairs(scenarios) do
    local ok, failure = pcall(scenario[2], scenario[3])
    if ok then
        print("PASS " .. scenario[1])
    else
        print("FAIL " .. scenario[1] .. " " .. failure)
        passed = false
    end
end
os.exit(passed and 0 or 1)
