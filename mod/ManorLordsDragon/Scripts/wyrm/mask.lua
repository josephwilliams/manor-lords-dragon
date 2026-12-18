-- Reversible changes for the explicitly selected enemy squad only.
local World = require("wyrm.world")
local Mask = {}
Mask.__index = Mask

local attacks = { "baseAttack", "att", "rangedAtt", "armorPierce" }

local function equipment()
    local enum = StaticFindObject("/Script/ManorLords.EEquipmentSlot")
    assert(World.valid(enum), "cannot resolve EEquipmentSlot")
    local slots = {}
    enum:ForEachName(function(name, value)
        local key = name:ToString():match("([^:]+)$")
        if key ~= "None" and not key:match("_MAX$") then slots[key] = value end
    end)
    assert(slots.Body and slots.Weapon and slots.Head, "unrecognized equipment layout")
    return slots
end

local function readStats(u)
    local out = { morale = u.morale }
    assert(type(out.morale) == "number", "missing morale")
    for _, name in ipairs(attacks) do
        assert(type(u[name]) == "number", "missing " .. name)
        out[name] = u[name]
    end
    return out
end

-- Snapshot the whole group before touching any soldier.
function Mask.new(units, config)
    local self = setmetatable({ slots = equipment(), records = {}, banners = {}, config = config }, Mask)
    for _, u in ipairs(units) do
        assert(type(u.bHidden) == "boolean", "missing actor visibility")
        assert(u.isVAMPControllerVisibile and u.hideVAMPSLot and u.unhideVAMPSLot, "missing VAMP methods")
        self.records[#self.records+1] = { unit = u, stats = readStats(u), hidden = u.bHidden, slots = {} }
    end
    return self
end

function Mask:apply()
    for _, record in ipairs(self.records) do
        local u = record.unit
        if World.valid(u) then
            record.touched = true
            if u.dead == false then
                u.morale = math.max(u.morale, self.config.moraleFloor)
                for _, name in ipairs(attacks) do u[name] = 0 end
            end
            -- Instanced equipment may be drawn independently of the actor, even on death.
            for _, slot in pairs(self.slots) do
                local visible = u:isVAMPControllerVisibile(slot)
                assert(type(visible) == "boolean", "cannot read slot visibility")
                if visible then
                    record.slots[slot] = true
                    u:hideVAMPSLot(slot)
                    assert(u:isVAMPControllerVisibile(slot) == false, "equipment stayed visible")
                end
            end
            if not u.bHidden then u:SetActorHiddenInGame(true) end
            local banner = u.banner
            if World.valid(banner) then
                assert(type(banner.bHiddenInGame) == "boolean", "missing banner visibility")
                if not banner.bHiddenInGame then
                    self.banners[banner:GetAddress()] = banner
                    banner:SetHiddenInGame(true, false)
                end
            end
        end
    end
end

function Mask:restore(log)
    -- A stale component must not prevent the remaining records from being restored.
    local function attempt(fn)
        local ok, err = pcall(fn)
        if not ok then log("Restore warning: " .. tostring(err)) end
    end
    for _, r in ipairs(self.records) do
        local u = r.unit
        if r.touched and World.valid(u) then
            for name, saved in pairs(r.stats) do
                attempt(function() u[name] = saved end)
            end
            for slot in pairs(r.slots) do
                attempt(function() u:unhideVAMPSLot(slot) end)
            end
            attempt(function() u:SetActorHiddenInGame(r.hidden) end)
        end
    end
    for _, banner in pairs(self.banners) do
        attempt(function()
            if World.valid(banner) then banner:SetHiddenInGame(false, false) end
        end)
    end
end

return Mask
