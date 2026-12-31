require("prefabutil")
local config = require("loot_pump/config")
local transport = require("loot_pump/transport")

local assets = {
    Asset("ANIM", "anim/loot_pump.zip"),
    Asset("IMAGE", "minimap/loot_pump.tex"),
    Asset("ATLAS", "minimap/loot_pump.xml"),
}
local prefabs = { "collapse_small" }
local OUTER_RANGE = 15 * config.LOOT_PUMP_SCALE
local INNER_SCALE = config.LOOT_PUMP_INNER_SCALE
local PLACER_SCALE = 0.47 * math.sqrt(OUTER_RANGE)
local PLACER_ANIM = "placer_single"
if config.LOOT_PUMP_TWOZN then
    PLACER_ANIM = INNER_SCALE == 0.5 and "placer" or string.format("placer_%d", math.floor(INNER_SCALE * 100 + 0.5))
end

local function onturnon(inst)
    if not inst:HasTag("burnt") then
        inst.AnimState:PlayAnimation("idle_on", true)
        if inst._loot_pump_task == nil then
            inst._loot_pump_task = inst:DoPeriodicTask(config.LOOT_PUMP_INTERVAL, transport.DoUpdate, 1)
        end
    end
end

local function StopPump(inst)
    if inst._loot_pump_task ~= nil then
        inst._loot_pump_task:Cancel()
        inst._loot_pump_task = nil
    end
    transport.Stop(inst)
end

local function onturnoff(inst)
    StopPump(inst)
    if not inst:HasTag("burnt") then
        inst.AnimState:PlayAnimation("idle_off", true)
    end
end

local function OnBurnt(inst)
    if inst.components.machine ~= nil then
        inst.components.machine:TurnOff()
    end
    DefaultBurntStructureFn(inst)
    inst:RemoveComponent("machine")
end

local function onhammered(inst)
    if inst.components.burnable ~= nil and inst.components.burnable:IsBurning() then
        inst.components.burnable:Extinguish()
    end
    StopPump(inst)
    inst.components.lootdropper:DropLoot()
    local fx = SpawnPrefab("collapse_small")
    fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
    fx:SetMaterial("metal")
    inst:Remove()
end

local function onhit(inst)
    if inst.components.machine ~= nil and not inst:HasTag("burnt") then
        inst.AnimState:PlayAnimation("hit")
        inst.AnimState:PushAnimation(inst.components.machine:IsOn() and "idle_on" or "idle_off", true)
    end
end

local function onsave(inst, data)
    if inst:HasTag("burnt") or (inst.components.burnable ~= nil and inst.components.burnable:IsBurning()) then
        data.burnt = true
    end
end

local function onload(inst, data)
    if data ~= nil and data.burnt and inst.components.burnable ~= nil and inst.components.burnable.onburnt ~= nil then
        inst.components.burnable.onburnt(inst)
    end
end

local function onbuilt(inst)
    inst.SoundEmitter:PlaySound("dontstarve_DLC001/common/firesupressor_craft")
    inst.AnimState:PlayAnimation("place")
    inst.AnimState:PushAnimation("idle_on", true)
end

local function OnUpdatePlacerHelper(helperinst)
    if not helperinst.placerinst:IsValid() then
        helperinst.components.updatelooper:RemoveOnUpdateFn(OnUpdatePlacerHelper)
        helperinst.AnimState:SetAddColour(0, 0, 0, 0)
    elseif helperinst:IsNear(helperinst.placerinst, OUTER_RANGE) then
        local hp = helperinst:GetPosition()
        local p1 = TheWorld.Map:GetPlatformAtPoint(hp.x, hp.z)

        local pp = helperinst.placerinst:GetPosition()
        local p2 = TheWorld.Map:GetPlatformAtPoint(pp.x, pp.z)

        if p1 == p2 then
            if not helperinst:IsNear(helperinst.placerinst, INNER_SCALE * OUTER_RANGE) or not config.LOOT_PUMP_TWOZN then
                helperinst.AnimState:SetAddColour(helperinst.placerinst.AnimState:GetAddColour())
            else
                helperinst.AnimState:SetAddColour(1, 0, 0, 0)
            end
        else
            helperinst.AnimState:SetAddColour(0, 0, 0, 0)
        end
    else
        helperinst.AnimState:SetAddColour(0, 0, 0, 0)
    end
end

local function OnEnableHelper(inst, enabled, recipename, placerinst)
    if enabled then
        if inst.helper == nil then
            inst.helper = CreateEntity()

            --[[Non-networked entity]]
            inst.helper.entity:SetCanSleep(false)
            inst.helper.persists = false

            inst.helper.entity:AddTransform()
            inst.helper.entity:AddAnimState()

            inst.helper:AddTag("CLASSIFIED")
            inst.helper:AddTag("NOCLICK")
            inst.helper:AddTag("placer")

            inst.helper.Transform:SetScale(PLACER_SCALE, PLACER_SCALE, PLACER_SCALE)

            inst.helper.AnimState:SetBank("loot_pump")
            inst.helper.AnimState:SetBuild("loot_pump")
            inst.helper.AnimState:PlayAnimation(PLACER_ANIM)
            inst.helper.AnimState:SetLightOverride(1)
            inst.helper.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
            inst.helper.AnimState:SetLayer(LAYER_BACKGROUND)
            inst.helper.AnimState:SetSortOrder(1)

            inst.helper.entity:SetParent(inst.entity)

            if placerinst ~= nil then
                inst.helper:AddComponent("updatelooper")
                inst.helper.components.updatelooper:AddOnUpdateFn(OnUpdatePlacerHelper)
                inst.helper.placerinst = placerinst
                OnUpdatePlacerHelper(inst.helper)
            end

        end
    elseif inst.helper ~= nil then
        inst.helper:Remove()
        inst.helper = nil
    end
end

local function placer_postinit_fn(inst)
    -- Show the Loot Pump above its ground range rings.

    local placer2 = CreateEntity()

    --[[Non-networked entity]]
    placer2.entity:SetCanSleep(false)
    placer2.persists = false

    placer2.entity:AddTransform()
    placer2.entity:AddAnimState()

    placer2:AddTag("CLASSIFIED")
    placer2:AddTag("NOCLICK")
    placer2:AddTag("placer")

    local s = 1 / PLACER_SCALE
    placer2.Transform:SetScale(s, s, s)

    placer2.AnimState:SetBank("loot_pump")
    placer2.AnimState:SetBuild("loot_pump")
    placer2.AnimState:PlayAnimation("idle", false)
    placer2.AnimState:SetLightOverride(1)

    placer2.entity:SetParent(inst.entity)

    inst.components.placer:LinkEntity(placer2)
end


local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity():SetIcon("loot_pump.tex")
    inst.entity:AddNetwork()
    inst.AnimState:SetBank("loot_pump")
    inst.AnimState:SetBuild("loot_pump")
    inst.AnimState:PlayAnimation("idle")
    inst:AddTag("structure")

    if not TheNet:IsDedicated() then
        inst:AddComponent("deployhelper").onenablehelper = OnEnableHelper
    end
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        return inst
    end

    inst._loot_pump_transfers = {}
    inst:ListenForEvent("onbuilt", onbuilt)
    inst:ListenForEvent("onremove", StopPump)
    inst:AddComponent("inspectable")
    local machine = inst:AddComponent("machine")
    machine.turnonfn = onturnon
    machine.turnofffn = onturnoff
    machine.cooldowntime = 0.5

    inst:AddComponent("lootdropper")
    local workable = inst:AddComponent("workable")
    workable:SetWorkAction(ACTIONS.HAMMER)
    workable:SetWorkLeft(4)
    workable:SetOnFinishCallback(onhammered)
    workable:SetOnWorkCallback(onhit)

    MakeMediumBurnable(inst, nil, nil, true)
    MakeMediumPropagator(inst)
    inst.components.burnable:SetOnBurntFn(OnBurnt)
    MakeHauntableWork(inst)
    inst.OnSave = onsave
    inst.OnLoad = onload
    machine:TurnOn()
    return inst
end

return Prefab("loot_pump", fn, assets, prefabs),
    MakePlacer("loot_pump_placer", "loot_pump", "loot_pump", PLACER_ANIM, true, nil, nil,
        PLACER_SCALE, nil, nil, placer_postinit_fn)
