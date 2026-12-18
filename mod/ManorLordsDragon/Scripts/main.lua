local config = require("wyrm.config")
local Encounter = require("wyrm.encounter")
local World = require("wyrm.world")
local Visual = require("wyrm.visual")
local Mask = require("wyrm.mask")

local selected, active
local function log(message)
    print("[ManorLordsDragon] " .. message .. "\n")
end

local function stop()
    local old = active
    active, selected = nil, nil
    if not old then return end
    if old.mask then
        local ok, err = pcall(old.mask.restore, old.mask, log)
        if not ok then log("Restore failed: " .. tostring(err)) end
    end
    if old.visual then
        local ok, err = pcall(old.visual.destroy, old.visual)
        if not ok then log("Visual cleanup failed: " .. tostring(err)) end
    end
    log("Stopped")
end

local function guarded(fn)
    local ok, err = pcall(fn)
    if not ok then
        log("Aborting: " .. tostring(err))
        stop()
    end
end

local function selectNext()
    if active then log("Stop with Ctrl+Shift+F10 before selecting") return end
    local pawn = World.player()
    local groups, ids, defenders = World.scan(pawn)
    if #ids == 0 then
        selected = nil
        log("No confirmed enemy soldiers. Inspect the build with Ctrl+Shift+F6")
        return
    end
    local index = 1
    for i, id in ipairs(ids) do
        if selected and id == selected.id then index = i % #ids + 1 end
    end
    selected = groups[ids[index]]
    local unit = selected.units[1]
    log(("Selected enemy %d/%d: squad %d, %d soldiers near (%.0f, %.0f), %d player soldiers")
        :format(index, #ids, selected.id, #selected.units, unit.realPos.X, unit.realPos.Y, #defenders))
end

local function preview()
    stop()
    local pawn = World.player()
    local pose = World.nearOx(pawn)
    active = { visual = Visual.spawn(pawn:GetWorld(), config, pose, true) }
    log(("Idle preview near an ox at (%.0f, %.0f, %.0f). Ctrl+Shift+F10 removes it"):format(pose.x, pose.y, pose.z))
end

local function tick(session)
    if session ~= active then return end
    local members, soldiers, targets = World.sample(session)
    local now = World.time(session.pawn)
    local visual = session.visual
    local fraction = visual and visual:progress()
    local frame = session.encounter:step(now, members, soldiers, fraction)
    if frame.finished then stop() return end
    if session.mode == "wrap" and frame.clip ~= "death" then
        assert(frame.fits, "formation exceeds the dragon footprint")
    end
    if session.mode ~= "observe" then
        if not visual then
            visual = Visual.spawn(session.world, config, frame.pose, false)
            session.visual = visual
        end
        visual:show(frame)
    end
    if session.mode == "wrap" then
        session.mask = session.mask or Mask.new(session.group.units, config)
        session.mask:apply()
    end
    if frame.clip ~= session.lastClip or frame.fits ~= session.lastFit then
        log(("Squad %d: %s, %d standing, footprint %s"):format(session.group.id, frame.clip,
            #members, frame.clip == "death" and "ended" or (frame.fits and "fits" or "too wide")))
        session.lastClip, session.lastFit = frame.clip, frame.fits
    end
    if frame.impact then
        log(("%s impact: %d %s"):format(frame.impact, #frame.hits, session.lethal and "targets" or "predicted hits"))
        if session.lethal then
            for _, id in ipairs(frame.hits) do World.casualty(session.pawn, targets[id]) end
        end
    end
    ExecuteInGameThreadWithDelay(config.sampleMs, function()
        guarded(function() tick(session) end)
    end)
end

local function start()
    if active then log("Already running. Stop with Ctrl+Shift+F10") return end
    assert(selected, "select an enemy squad with Ctrl+Shift+F7")
    assert(config.mode == "observe" or config.mode == "follow" or config.mode == "wrap", "invalid mode")
    assert(not config.lethal or config.mode == "wrap", "lethal requires wrap mode")
    local pawn = World.player()
    local groups, _, defenders = World.scan(pawn)
    local group = groups[selected.id]
    assert(group and World.same(group.owner, selected.owner), "selection expired, scan again")
    local roster = {}
    for _, u in ipairs(selected.units) do
        assert(World.valid(u), "selection expired, scan again")
        roster[u:GetAddress()] = true
    end
    for _, u in ipairs(group.units) do
        assert(roster[u:GetAddress()], "new soldiers in selected squad, scan again")
    end
    active = { pawn = pawn, world = pawn:GetWorld(), group = group, defenders = defenders,
               mode = config.mode, lethal = config.lethal == true, dead = {}, encounter = Encounter.new(config) }
    log("Starting " .. active.mode .. (active.lethal and " with real casualties" or " with simulated hits"))
    tick(active)
end

local function bind(key, action)
    RegisterKeyBind(key, {ModifierKey.CONTROL, ModifierKey.SHIFT}, function()
        ExecuteInGameThread(function() guarded(action) end)
    end)
end

bind(Key.F6, function() World.inspect(log) end)
bind(Key.F7, selectNext)
bind(Key.F8, preview)
bind(Key.F9, start)
bind(Key.F10, stop)
RegisterLoadMapPreHook(function() stop() end)
log("Ready (" .. config.mode .. "). Ctrl+Shift plus F6 inspect, F7 select, F8 preview, F9 start, F10 stop")
