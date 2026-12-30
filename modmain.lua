local config = GLOBAL.require("loot_pump/config")
local CONFIG_BOUNDS = {
    LOOT_PUMP_SCALE = { 0.33, 2 },
    LOOT_PUMP_SPEED = { 0.33, 3 },
    LOOT_PUMP_INTERVAL = { 0.25, 2 },
}
-- Keep numeric bounds and inner-ring choices aligned with modinfo.lua.
local INNER_SCALES = { [0.25] = true, [0.33] = true, [0.5] = true, [0.67] = true, [0.75] = true }
for key, default in pairs(config) do
    local value = GetModConfigData(key)
    local bounds = CONFIG_BOUNDS[key]
    if type(value) == type(default) and (type(value) ~= "number" or (value >= 0 and value < math.huge
        and (key == "LOOT_PUMP_DELAY" or value > 0)
        and (bounds == nil or (value >= bounds[1] and value <= bounds[2]))
        and (key ~= "LOOT_PUMP_INNER_SCALE" or INNER_SCALES[value]))) then
        config[key] = value
    end
end

local function OnDropped(item)
    item._loot_pump_ground_since = GLOBAL.GetTime()
end

local function OnPutInInventory(item)
    item._loot_pump_ground_since = nil
end

local function OnStackSizeChange(item, data)
    local inventory = item.components.inventoryitem
    if data ~= nil and data.stacksize ~= nil and data.oldstacksize ~= nil and data.stacksize > data.oldstacksize
        and item._loot_pump_transfer == nil and inventory ~= nil and not inventory:IsHeld() then
        OnDropped(item)
    end
end

-- Track ground age from native inventory events, including ground stack merges.
AddComponentPostInit("inventoryitem", function(_, inst)
    inst:ListenForEvent("ondropped", OnDropped)
    inst:ListenForEvent("onputininventory", OnPutInInventory)
    inst:ListenForEvent("stacksizechange", OnStackSizeChange)
end)

Assets = {
    Asset("ATLAS", "images/inventoryimages/loot_pump.xml"),
    Asset("IMAGE", "images/inventoryimages/loot_pump.tex"),
    Asset("ATLAS", "minimap/loot_pump.xml"),
}
PrefabFiles = { "loot_pump" }

-- The host's world setting controls names and recipes. modinfo follows the menu locale.
local is_chinese = GetModConfigData("LOOT_PUMP_LANGUAGE") == "zh"
GLOBAL.STRINGS.NAMES.LOOT_PUMP = is_chinese and "拾物泵" or "Loot Pump"
GLOBAL.STRINGS.RECIPE_DESC.LOOT_PUMP = is_chinese and "把地上的物品收进附近的容器。" or "Throw items into containers."
AddMinimapAtlas("minimap/loot_pump.xml")

AddRecipe2("loot_pump", {
    GLOBAL.Ingredient("gears", 1),
    GLOBAL.Ingredient("minifan", 1),
    GLOBAL.Ingredient("transistor", 2),
}, GLOBAL.TECH.SCIENCE_TWO, {
    placer = "loot_pump_placer",
    min_spacing = 1.5,
    atlas = "images/inventoryimages/loot_pump.xml",
    image = "loot_pump.tex",
}, { "STRUCTURES" })
