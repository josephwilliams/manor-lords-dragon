local World = require("wyrm.world")
local Visual = {}
Visual.__index = Visual

local function asset(config, name, class)
    local path = config.assetRoot .. name .. "." .. name
    local obj = StaticFindObject(path)
    if not World.valid(obj) then obj = LoadAsset(path) end
    assert(World.valid(obj) and obj:IsA("/Script/Engine." .. class), "missing or wrong type: " .. path)
    return obj
end

local function transform(p, config)
    return { X = p.x, Y = p.y, Z = p.z + config.groundOffset },
           { Pitch = 0, Roll = 0, Yaw = p.yaw }
end

function Visual.spawn(world, config, pose, preview)
    local mesh = asset(config, config.mesh, "SkeletalMesh")
    local clips = {}
    for kind, name in pairs(config.clips) do
        if not preview or kind == "idle" then
            local clip = asset(config, name, "AnimSequence")
            assert(World.same(mesh:GetSkeleton(), clip.Skeleton), "incompatible skeleton: " .. name)
            assert(clip:GetPlayLength() > 0, "empty clip: " .. name)
            clips[kind] = clip
        end
    end
    local actorClass = StaticFindObject("/Script/Engine.SkeletalMeshActor")
    assert(World.valid(actorClass), "SkeletalMeshActor unavailable")
    local position, rotation = transform(pose, config)
    local actor = world:SpawnActor(actorClass, position, rotation)
    assert(World.valid(actor), "could not spawn dragon")
    local self = setmetatable({ actor = actor, config = config, clips = clips }, Visual)
    local ok, err = pcall(function()
        actor:SetActorEnableCollision(false)
        local s = config.scale
        actor:SetActorScale3D({ X = s, Y = s, Z = s })
        self.component = actor.SkeletalMeshComponent
        self.component:SetSkeletalMeshAsset(mesh)
        assert(World.same(self.component:GetSkeletalMeshAsset(), mesh), "mesh assignment failed")
        self:show({ clip = "idle", pose = pose })
    end)
    if not ok then self:destroy() error(err) end
    return self
end

function Visual:show(frame)
    assert(World.valid(self.actor) and World.valid(self.component), "lost dragon visual")
    local position, rotation = transform(frame.pose, self.config)
    assert(self.actor:K2_SetActorLocationAndRotation(position, rotation, false, {}, true), "dragon move failed")
    local kind = frame.clip
    if kind ~= self.kind then
        local clip = self.clips[kind]
        assert(World.valid(clip), "lost animation " .. kind)
        self.component:PlayAnimation(clip, kind == "idle" or kind == "walk")
        assert(self.component:IsPlaying(), "could not play " .. kind)
        self.kind = kind
    end
    local rate = kind == "walk" and math.max(0.25, math.min(2.5, frame.pose.speed / self.config.walkSpeed)) or 1
    self.component:SetPlayRate(rate)
end

function Visual:progress()
    if self.kind == "swipe" or self.kind == "bite" then
        assert(World.valid(self.component) and World.valid(self.clips[self.kind]), "lost attack animation")
        return self.component:GetPosition() / self.clips[self.kind]:GetPlayLength()
    end
end

function Visual:destroy()
    if World.valid(self.actor) then self.actor:K2_DestroyActor() end
end

return Visual
