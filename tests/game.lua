-- Tiny UE4SS stand-in. It models the API contract, not how Unreal renders soldiers.
local game, nextId
local function object(fields)
    nextId = nextId + 1
    local o = fields or {}
    o.id = nextId
    function o:GetAddress() return self.id end
    function o:IsValid() return not self.destroyed end
    function o:GetWorld() return game.world end
    function o:IsA(name) return self.class == name end
    return o
end

local function array(entries)
    function entries:ForEach(callback)
        for i, value in ipairs(self) do
            if callback(i, { get = function() return value end }) then break end
        end
    end
    return entries
end

local function unit(owner, id, x)
    local u = object({
        assignedSquadID = { Value = id }, ownerPawn = owner, dead = false, isAnimal = false,
        realPos = { X = x, Y = 0, Z = 0 }, realRot = { Yaw = 0 }, bHidden = false,
        morale = 53, baseAttack = 12, att = 17, rangedAtt = 1, armorPierce = 3,
        visible = { [0] = true, [1] = true, [6] = false },
        banner = object({ bHiddenInGame = false }),
    })
    function u:isSoldier() return not self.civilian end
    function u:isVAMPControllerVisibile(slot) return self.visible[slot] end
    function u:hideVAMPSLot(slot) self.visible[slot] = false end
    function u:unhideVAMPSLot(slot) self.visible[slot] = true end
    function u:SetActorHiddenInGame(b) self.bHidden = b end
    function u.banner:SetHiddenInGame(b) self.bHiddenInGame = b end
    function u:just_die() self.dead = true end
    return u
end

local function spawn(_, _, pos)
    local actor = object({ SkeletalMeshComponent = object(), pos = pos })
    game.actor = actor
    local comp = actor.SkeletalMeshComponent
    function actor:SetActorEnableCollision(b) self.collision = b end
    function actor:SetActorScale3D(scale) self.scale = scale end
    function actor:K2_SetActorLocationAndRotation(p, r) self.pos, self.rot = p, r return true end
    function actor:K2_DestroyActor() self.destroyed = true end
    function comp:SetSkeletalMeshAsset(mesh) self.mesh = mesh end
    function comp:GetSkeletalMeshAsset() return self.mesh end
    function comp:PlayAnimation(clip, loop) self.clip, self.loop, self.position = clip, loop, 0 end
    function comp:IsPlaying() return true end
    function comp:GetPosition() return self.position end
    function comp:SetPlayRate(rate) self.rate = rate end
    return actor
end

package.preload.UEHelpers = function()
    return {
        GetPlayerController = function() return game.pc end,
        GetGameplayStatics = function() return { GetTimeSeconds = function() return game.now end } end,
    }
end

return function(mode, lethal)
    nextId = 0
    game = { now = 0, keys = {}, queue = {}, messages = {}, world = object({ SpawnActor = spawn }) }
    local g = game
    g.pawn = object({ isMainPlayer = true, commandedSquads = array({ 1 }), enemySquads = array({ {Value=2} }) })
    g.pc = object({ Pawn = g.pawn })
    g.enemy = object({ isMainPlayer = false })
    g.ox = unit(g.pawn, -1, 400)
    g.ox.isAnimal = true
    function g.pawn:getPlayersOxen() return array({g.ox}) end
    g.a, g.b = unit(g.enemy, 2, -100), unit(g.enemy, 2, 100)
    g.player, g.neutral, g.villager = unit(g.pawn, 1, 320), unit(g.enemy, 3, 250), unit(g.pawn, 1, 190)
    g.villager.civilian = true
    g.units = {g.a, g.b, g.player, g.neutral, g.villager, g.ox}
    local enum = object()
    function enum:ForEachName(fn)
        for name, id in pairs({Body=0, Weapon=1, Head=6, None=7, EEquipmentSlot_MAX=8}) do
            fn({ ToString = function() return "EEquipmentSlot::" .. name end }, id)
        end
    end
    local skeleton = object()
    function StaticFindObject(path)
        if path == "/Script/ManorLords.EEquipmentSlot" then return enum end
        if path == "/Script/Engine.SkeletalMeshActor" then return object() end
    end
    function LoadAsset(path)
        if g.missing and path:find(g.missing, 1, true) then return nil end
        if path:find("SK_Wyrm") then
            return object({ class="/Script/Engine.SkeletalMesh", GetSkeleton=function() return skeleton end })
        end
        return object({ class="/Script/Engine.AnimSequence", Skeleton=g.badRig or skeleton,
                        name=path, GetPlayLength=function() return 2 end })
    end
    function FindAllOf(name) assert(name == "SMUnit") return g.units end
    function RegisterKeyBind(key, _, callback) g.keys[key] = callback end
    function RegisterLoadMapPreHook(fn) g.loadMap = fn end
    function ExecuteInGameThread(fn) fn() end
    function ExecuteInGameThreadWithDelay(_, fn) g.queue[#g.queue+1] = fn end
    Key = { F6=6, F7=7, F8=8, F9=9, F10=10 }
    ModifierKey = { CONTROL=1, SHIFT=2 }
    function g.step(time)
        g.now = time
        local tick = assert(table.remove(g.queue, 1), "no pending tick")
        tick()
    end
    function g.start() g.keys[7]() g.keys[9]() end
    function g.logged(text) return table.concat(g.messages):find(text, 1, true) ~= nil end
    local cfg = require("wyrm.config")
    cfg.mode, cfg.lethal = mode or "observe", lethal == true
    local env = setmetatable({print = function(msg) g.messages[#g.messages+1] = msg end}, {__index=_G})
    assert(loadfile("mod/ManorLordsDragon/Scripts/main.lua", "t", env))()
    return g
end
