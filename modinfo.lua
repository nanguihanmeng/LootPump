name = "Loot Pump"
description = [[
Catches items from the ground and throw them in containers. (Autoloot)

Recipe: 1 Gears, 1 Whirly Fan and 2 Electrical Doodads.

The Loot Pump collects ground items after a configurable delay. It tries to store the whole stack and leaves any remainder at its original spot. Among ordinary containers with equal room, it prefers one that already holds the same item.

There are two placement rings, the inner ring defines the looting region and the outer ring defines the container region.
NOTE: If the option "Two Zones" is activated, containers in the inner ring will not be considered by the Loot Pump.

With Farm Automat available, fertilizer goes to the Poop Flingomatic and crop seeds go to the Seedomatic by default. If the corresponding machine type is unavailable or its routing option is off, fertilizer is sorted as ordinary loot and crop seeds as food. Food goes only into preserving containers, with Salt Boxes first and Ice Boxes next. Items stay on the ground when their eligible containers have no room. With "Allow Overflow Throws" enabled, a pump can drop one ordinary item at a time beside a full container for another pump to collect.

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

]]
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
		name = "LOOT_PUMP_SCALE",
		label = "Range Scale",
		hover = "Scale the looting and throwing range.",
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
		label = "Speed Scale",
		hover = "Scale the speed that items move while being looted.",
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
		label = "Play Sound",
		hover = "Play item launch sound and container animation?",
		options =	
		{
			{description = " No", data = false},
			{description = "Yes", data = true},
		},
		default = true	,
	},
	
	{
		name = "LOOT_PUMP_TWOZN",
		label = "Two Zones",
		hover = "One zone for looting and other for containers.",
		options =	
		{
			{description = " No", data = false},
			{description = "Yes", data = true},
		},
		default = false	,
	},
	{
		name = "LOOT_PUMP_EQUIP",
		label = "Loot Equipments",
		hover = "Loot equipable items on ground?",
		options =	
		{
			{description = " No", data = false},
			{description = "Yes", data = true},
		},
		default = true,
	},
	{
		name = "LOOT_PUMP_WALLS",
		label = "Loot through walls?",
		hover = "Allow items being moved to pass through walls?",
		options =	
		{
			{description = " No", data = false},
			{description = "Yes", data = true},
		},
		default = true,
	},

    {
        name = "LOOT_PUMP_STACKS",
        label = "Collect Stacks",
        hover = "Move the whole stack when it fits, or only what the destination can hold.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = true,
    },
    {
        name = "LOOT_PUMP_MATCH_ONLY",
        label = "Only Store Items Already in the Container",
        hover = "A container must already hold at least one of the same item. Leave a sample in each container you want to use.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = false,
    },
    {
        name = "LOOT_PUMP_OVERFLOW",
        label = "Allow Overflow Throws",
        hover = "Drop one ordinary item at a time beside a full container so another pump can collect it.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = false,
    },
    {
        name = "LOOT_PUMP_SKIP_ROBOTS",
        label = "Skip Robots and Remote",
        hover = "Leave Terramites, W.I.N.bots and the Handy Remote on the ground.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = false,
    },
    {
        name = "LOOT_PUMP_SKIP_BAIT",
        label = "Skip Pig Skin, Tallbird Eggs and Powdercake",
        hover = "Leave Pig Skin, Tallbird Eggs and Powdercake on the ground.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = false,
    },
    {
        name = "LOOT_PUMP_DELAY",
        label = "Pickup Delay",
        hover = "Seconds a dropped item waits before the pump can collect it.",
        options = {
            { description = "Off", data = 0 },
            { description = "0.5 s", data = 0.5 },
            { description = "1 s", data = 1 },
            { description = "3 s", data = 3 },
            { description = "5 s", data = 5 },
            { description = "10 s", data = 10 },
            { description = "30 s", data = 30 },
        },
        default = 1,
    },
    {
        name = "LOOT_PUMP_INTERVAL",
        label = "Ground Scan Interval",
        hover = "Time between ground-item scans. The first scan runs one second after the pump starts.",
        options = {
            { description = "0.25 s", data = 0.25 },
            { description = "0.5 s", data = 0.5 },
            { description = "1 s", data = 1 },
            { description = "2 s", data = 2 },
        },
        default = 0.5,
    },
    {
        name = "LOOT_PUMP_INNER_SCALE",
        label = "Inner Ring Size",
        hover = "Inner pickup radius as a percentage of the outer radius when Two Zones is enabled.",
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
        label = "Fertilizer to Flingomatic",
        hover = "Send fertilizer only to Poop Flingomatics. If none in range can accept it, leave it on the ground. If the machine type is unavailable or this is off, sort it as ordinary loot.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = true,
    },
    {
        name = "LOOT_PUMP_SEEDS",
        label = "Seeds to Seedomatic",
        hover = "Send crop seeds only to Seedomatics. If none in range can accept them, leave them on the ground. If the machine type is unavailable or this is off, sort them with food.",
        options = {
            { description = "No", data = false },
            { description = "Yes", data = true },
        },
        default = true,
    },
}
