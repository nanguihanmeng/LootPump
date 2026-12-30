local is_chinese = locale == "zh" or locale == "zhr"
local function Text(english, chinese)
    return is_chinese and chinese or english
end

name = "Loot Pump"
description = Text([[
Catches items from the ground and throw them in containers. (Autoloot)

Recipe: 1 Gears, 1 Whirly Fan and 2 Electrical Doodads.

The Loot Pump collects ground items after a configurable delay. It tries to store the whole stack and leaves any remainder at its original spot. Among ordinary containers with equal room, it prefers one that already holds the same item.

There are two placement rings, the inner ring defines the looting region and the outer ring defines the container region.
NOTE: If the option "Two Zones" is activated, containers in the inner ring will not be considered by the Loot Pump.

By default, fertilizer goes to the Poop Flingomatic, crop seeds go to the Seedomatic, and food goes to the Salt Box, Ice Box or another preserving container. Items stay on the ground when their eligible containers have no room. With "Allow Overflow Throws" enabled, ordinary items can be dropped beside full containers for transport between pumps.

The range, inner ring size, scan interval, looting speed and sound effects can be configured.

#Changelog:

v1.10:
-- Added an option to itens being looted go through walls.


v1.09:
-- Included some extra verifications.

v1.08:
-- Removed Pumpkin Lantern removed from the "look for items" list.
-- Targets with the tag "birds", "trap", "canbetrapped" and "smallcreature" will not be looted anymore.
-- Now the Loot Pump double-check the item "existence". This should reduce the incompatibility with mod that combine stacks.

v1.07:
-- Removed Life Giving Amulet from the "look for items" list. (Thanks for the suggestion @greeking13)
-- Added the option "Loot Equipment" (default: "Yes") on the mod configuration menu.
-- -- If this option is set to "No" the Loot Pump will not loot equipable items.

v1.06:
-- Removed Celestial Orb from the "look for items" list.

v1.05:
-- Removed Tooth Trap, Bee Mine and Bramble Trap from the "look for items" list.

v1.04:
-- Removed Thermal Stone, Glommer's Flower, Trap, Bird Trap, Tallbird Egg and Red Lantern from the "look for items" list.

v1.03:
-- Improved the container priority for the looting:
-- -- Now the priority is: Has a similar item > Will reduce the perish rate > Not full > Random;
-- Removed Woby, Chester and Hutch from the "look for containers" list;
-- Removed Lantern, Eyebone and Star-Sky from the "look for items" list.

]], [[
拾物泵会捡起地上的物品，并送入附近的容器。

配方：齿轮 ×1、旋转的风扇 ×1、电子元件 ×2。

物品掉落后会等待一段时间，再由泵收纳。泵优先整堆搬运，装不下的部分会留在原处。普通容器容量相当时，优先使用已经存有同类物品的容器。

开启拾取与投递分区后，泵只拾取内圈里的物品，并投递到内外圈之间的容器。

默认将肥料送入施肥机、作物种子送入播种机。食物优先送往盐盒，其次是冰箱和其他保鲜容器。符合条件的容器都装满时，物品留在地上。开启满箱接力后，普通物品可以投到满箱旁，再由另一台泵接手。

收纳范围、内圈大小、检测间隔、搬运速度和音效均可在模组设置中调整。

原版更新记录

v1.10：新增搬运穿墙选项。
v1.09：补充了若干检查。
v1.08：南瓜灯、鸟类、陷阱、可被陷阱捕捉的对象和小型生物不再被收取。收取前再次确认物品仍然存在，减少与自动堆叠模组的冲突。
v1.07：排除重生护符。新增装备收纳选项，默认开启；关闭后，地上的可装备物品会留在原处。
v1.06：排除天体宝球。
v1.05：排除犬牙陷阱、蜜蜂地雷和荆棘陷阱。
v1.04：排除暖石、格罗姆花、陷阱、捕鸟陷阱、高脚鸟蛋和红灯笼。
v1.03：调整当时的容器优先级，依次考虑已有同类物品、减缓腐坏、尚有空位和随机投递。沃比、切斯特和哈奇不再作为收纳目标，提灯、眼骨和星空不再被收取。
]])
author = "Gleenus, Catherine and Jess"
version = "1.10"
forumthread = ""
api_version = 10
dst_compatible = true

all_clients_require_mod = true
client_only_mod = false

icon_atlas = "images/modicon.xml"
icon = "modicon.tex"

----------------------------
-- Configuration settings --
----------------------------

configuration_options = 
{
    {
        name = "LOOT_PUMP_LANGUAGE",
        label = Text("Language", "模组语言"),
        hover = Text("Choose the language for Loot Pump's in-world text. Reopen the world after changing it.",
            "设置拾物泵的物品名称和制作说明。更改后需重新加载世界。"),
        options = {
            { description = "English", data = "en" },
            { description = "简体中文", data = "zh" },
        },
        default = "en",
    },
	{
		name = "LOOT_PUMP_SCALE",
		label = Text("Range Scale", "收纳范围"),
		hover = Text("Scale the looting and throwing range.", "调整拾取和投递的整体范围。"),
		options =	
		{
			{description = " 33%", data = 0.33},
			{description = " 50%", data = 0.50},
			{description = " 66%", data = 0.66},
			{description = "100%", data = 1.00},
            {description = "150%", data = 1.50},
			{description = "200%", data = 2.00},			
		},
		default = 1,
	},

	{
		name = "LOOT_PUMP_SPEED",
		label = Text("Speed Scale", "搬运速度"),
		hover = Text("Scale the speed that items move while being looted.", "调整拾物泵搬运物品的速度。"),
		options =	
		{
			{description = " 33%", data = 0.33},
			{description = " 50%", data = 0.50},
			{description = "100%", data = 1.00},
            {description = "200%", data = 2.00},
			{description = "300%", data = 3.00},			
		},
		default = 1,
	},
	
	{
		name = "LOOT_PUMP_SOUND",
		label = Text("Play Sound", "音效与开箱动画"),
		hover = Text("Play item launch sound and container animation?", "播放投递音效和容器开合动画。"),
		options =	
		{
			{description = Text(" No", "关闭"), data = false},
			{description = Text("Yes", "开启"), data = true},
		},
		default = true	,
	},
	
	{
		name = "LOOT_PUMP_TWOZN",
		label = Text("Two Zones", "拾取与投递分区"),
		hover = Text("One zone for looting and other for containers.", "只拾取内圈里的物品，投递到内外圈之间的容器。"),
		options =	
		{
			{description = Text(" No", "关闭"), data = false},
			{description = Text("Yes", "开启"), data = true},
		},
		default = false	,
	},
	{
		name = "LOOT_PUMP_EQUIP",
		label = Text("Loot Equipments", "收纳装备"),
		hover = Text("Loot equipable items on ground?", "收纳地上可以装备的物品。"),
		options =	
		{
			{description = Text(" No", "关闭"), data = false},
			{description = Text("Yes", "开启"), data = true},
		},
		default = true,
	},
	{
		name = "LOOT_PUMP_WALLS",
		label = Text("Loot through walls?", "搬运穿墙"),
		hover = Text("Itens being looted can pass through walls?", "允许搬运中的物品穿过墙壁。"),
		options =	
		{
			{description = Text(" No", "关闭"), data = false},
			{description = Text("Yes", "开启"), data = true},
		},
		default = true,
	},

    {
        name = "LOOT_PUMP_STACKS",
        label = Text("Collect Stacks", "整堆收纳"),
        hover = Text("Move the whole stack when it fits, or only what the destination can hold.", "优先整堆搬运，装不下的部分留在原处。"),
        options = {
            { description = Text("No", "关闭"), data = false },
            { description = Text("Yes", "开启"), data = true },
        },
        default = true,
    },
    {
        name = "LOOT_PUMP_OVERFLOW",
        label = Text("Allow Overflow Throws", "满箱接力"),
        hover = Text("Allow ordinary items to land beside a full container so another pump can collect them.",
            "普通物品可以投到满箱旁，再由另一台泵接手。"),
        options = {
            { description = Text("No", "关闭"), data = false },
            { description = Text("Yes", "开启"), data = true },
        },
        default = false,
    },
    {
        name = "LOOT_PUMP_DELAY",
        label = Text("Pickup Delay", "掉落后等待时间"),
        hover = Text("Seconds a dropped item waits before the pump can collect it.", "物品掉落后，至少要等多久才会被拾取。"),
        options = {
            { description = Text("Off", "不等待"), data = 0 },
            { description = Text("0.5 s", "0.5 秒"), data = 0.5 },
            { description = Text("1 s", "1 秒"), data = 1 },
            { description = Text("3 s", "3 秒"), data = 3 },
            { description = Text("5 s", "5 秒"), data = 5 },
            { description = Text("10 s", "10 秒"), data = 10 },
            { description = Text("30 s", "30 秒"), data = 30 },
        },
        default = 1,
    },
    {
        name = "LOOT_PUMP_INTERVAL",
        label = Text("Ground Scan Interval", "地面物品扫描间隔"),
        hover = Text("Seconds between ground-item scans while a pump is on.", "拾物泵运转时，每隔多久检查一次地上的物品。"),
        options = {
            { description = Text("0.25 s", "0.25 秒"), data = 0.25 },
            { description = Text("0.5 s", "0.5 秒"), data = 0.5 },
            { description = Text("1 s", "1 秒"), data = 1 },
            { description = Text("2 s", "2 秒"), data = 2 },
        },
        default = 0.5,
    },
    {
        name = "LOOT_PUMP_INNER_SCALE",
        label = Text("Inner Ring Size", "内圈半径"),
        hover = Text("Inner pickup radius as a percentage of the outer radius when Two Zones is enabled.",
            "开启分区后，内圈半径占外圈半径的比例。"),
        options = {
            { description = "25%", data = 0.25 },
            { description = "33%", data = 0.33 },
            { description = "50%", data = 0.5 },
            { description = "67%", data = 0.67 },
            { description = "75%", data = 0.75 },
        },
        default = 0.5,
    },
    {
        name = "LOOT_PUMP_FERTILIZER",
        label = Text("Fertilizer to Flingomatic", "肥料送入施肥机"),
        hover = Text("Send fertilizer to Poop Flingomatic. Turn off to sort it as ordinary loot.", "将肥料送入施肥机。关闭后，肥料按普通物品收纳。"),
        options = {
            { description = Text("No", "关闭"), data = false },
            { description = Text("Yes", "开启"), data = true },
        },
        default = true,
    },
    {
        name = "LOOT_PUMP_SEEDS",
        label = Text("Seeds to Seedomatic", "种子送入播种机"),
        hover = Text("Send crop seeds to Seedomatic. Turn off to sort them with food.", "将作物种子送入播种机。关闭后，作物种子按食物收纳。"),
        options = {
            { description = Text("No", "关闭"), data = false },
            { description = Text("Yes", "开启"), data = true },
        },
        default = true,
    },
}
