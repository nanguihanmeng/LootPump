local config = GLOBAL.require("loot_pump/config")
local CONFIG_BOUNDS = {
    LOOT_PUMP_SCALE = { 0.33, 2 },
    LOOT_PUMP_SPEED = { 0.33, 3 },
}
-- Keep numeric bounds aligned with modinfo.lua.
for key, default in pairs(config) do
    local value = GetModConfigData(key)
    local bounds = CONFIG_BOUNDS[key]
    if type(value) == type(default) and (type(value) ~= "number" or (value > 0 and value < math.huge
        and (bounds == nil or (value >= bounds[1] and value <= bounds[2])))) then
        config[key] = value
    end
end

Assets = {
    Asset("ATLAS", "images/inventoryimages/loot_pump.xml"),
    Asset("IMAGE", "images/inventoryimages/loot_pump.tex"),
    Asset("ATLAS", "minimap/loot_pump.xml"),
}
PrefabFiles = { "loot_pump" }

GLOBAL.STRINGS.NAMES.LOOT_PUMP = "Loot Pump"
GLOBAL.STRINGS.RECIPE_DESC.LOOT_PUMP = "Throw items into containers."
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
