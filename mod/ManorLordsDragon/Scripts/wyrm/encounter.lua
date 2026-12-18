-- Pure Lua. Positions are Unreal centimetres, yaw is in degrees, time is game seconds.
local Encounter = {}
Encounter.__index = Encounter

function Encounter.new(config)
    return setmetatable({ config = config, readyAt = 0 }, Encounter)
end

-- Circular mean avoids flipping the head when a formation faces across +/-180 degrees.
local function pose(members, last, dt)
    local x, y, z, dx, dy = 0, 0, 0, 0, 0
    for _, u in ipairs(members) do
        x, y, z = x + u.x, y + u.y, z + u.z
        dx, dy = dx + math.cos(math.rad(u.yaw)), dy + math.sin(math.rad(u.yaw))
    end
    local n = #members
    x, y, z = x / n, y / n, z / n
    local yaw = math.deg(math.atan(dy, dx))
    if dx * dx + dy * dy < (0.15 * n)^2 then yaw = last and last.yaw or members[1].yaw end
    local speed = 0
    if last and dt > 0 and last.count == n then
        speed = math.sqrt((x - last.x)^2 + (y - last.y)^2) / dt
    end
    return { x = x, y = y, z = z, yaw = yaw, speed = speed, count = n }
end

local function relative(p, u)
    local yaw = math.rad(p.yaw)
    local dx, dy = u.x - p.x, u.y - p.y
    return dx * math.cos(yaw) + dy * math.sin(yaw),
           dy * math.cos(yaw) - dx * math.sin(yaw)
end

-- Keep the native pathfinder in control. A scattered line must not become invisible.
local function fits(p, members, config)
    for _, unit in ipairs(members) do
        local x, y = relative(p, unit)
        if (x / config.halfLength)^2 + (y / config.halfWidth)^2 > 1
            or math.abs(p.z - unit.z) > config.maxHeightDifference then return false end
    end
    return true
end

local function targets(self, kind, soldiers)
    local attack, result = self.config[kind], {}
    local direction = kind == "bite" and 1 or -1
    local cosine = math.cos(math.rad(attack.halfAngle))
    for _, unit in ipairs(soldiers) do
        local x, y = relative(self.pose, unit)
        local d2 = x*x + y*y
        if d2 > 0 and d2 <= attack.range^2 and direction*x >= math.sqrt(d2)*cosine
            and math.abs(self.pose.z - unit.z) <= self.config.maxHeightDifference then
            result[#result+1] = { id = unit.id, distance = d2 }
        end
    end
    table.sort(result, function(a, b)
        if a.distance == b.distance then return a.id < b.id end
        return a.distance < b.distance
    end)
    local ids = {}
    for i = 1, math.min(#result, attack.limit) do ids[i] = result[i].id end
    return ids
end

-- A visual can supply the current animation fraction. Without one, use a simulated clock.
function Encounter:step(now, members, soldiers, fraction)
    assert(not self.time or now >= self.time, "game clock rewound")
    local dt = self.time and now - self.time or 0
    self.time = now
    local c = self.config
    if #members == 0 or self.diedAt then
        assert(self.pose, "cannot attach an empty squad")
        self.diedAt = self.diedAt or now
        self.attack = nil
        return { pose = self.pose, clip = "death", hits = {}, finished = now - self.diedAt >= c.deathHold }
    end

    self.pose = pose(members, self.pose, dt)
    local frame = { pose = self.pose, fits = fits(self.pose, members, c), hits = {} }
    local a = self.attack
    if a then
        local spec = c[a.kind]
        local progress = fraction or (now - a.start) / spec.seconds
        -- Re-evaluate the arc at contact. A soldier who escaped during wind-up lives.
        if not a.landed and progress >= spec.impact then
            a.landed = true
            frame.impact = a.kind
            frame.hits = targets(self, a.kind, soldiers)
        end
        if progress >= 0.999 then
            self.attack = nil
            self.readyAt = now + c.recovery
        end
    elseif now >= self.readyAt then
        local rear = targets(self, "swipe", soldiers)
        local front = targets(self, "bite", soldiers)
        if #front + #rear > 0 then
            local kind = (#rear >= 2 or #front == 0) and "swipe" or "bite"
            self.attack = { kind = kind, start = now }
        end
    end
    frame.clip = self.attack and self.attack.kind or (self.pose.speed > 12 and "walk" or "idle")
    return frame
end

return Encounter
