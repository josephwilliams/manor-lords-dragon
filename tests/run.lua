package.path = "mod/ManorLordsDragon/Scripts/?.lua;tests/?.lua;" .. package.path
local config = require("wyrm.config")
local Encounter = require("wyrm.encounter")
local game = require("game")
local count = 0
local function test(title, run)
    run()
    count = count + 1
    print("ok " .. count .. " - " .. title)
end
local function p(id, x, y, yaw, z) return {id=id, x=x, y=y or 0, yaw=yaw or 0, z=z or 0} end
local unit = { p(1, 0) }
local front = { p(2, 410), p(3, 310) }

test("shipping defaults are read-only", function()
    assert(config.mode == "observe" and config.lethal == false)
end)

test("centroid, angular wraparound, walk and footprint", function()
    local e = Encounter.new(config)
    local f = e:step(0, {p(1,-30,0,179),p(2,30,0,-179)}, {})
    assert(f.pose.x == 0 and math.abs(f.pose.yaw) == 180 and f.clip == "idle" and f.fits)
    f = e:step(1, {p(1,160,-300),p(2,160,300)}, {})
    assert(f.clip == "walk" and f.pose.speed == 160 and not f.fits)
end)

test("bite picks the nearest soldier once and respects recovery", function()
    local e = Encounter.new(config)
    assert(e:step(0, unit, front).clip == "bite")
    assert(#e:step(0.2, unit, front).hits == 0)
    local f = e:step(0.8, unit, front)
    assert(#f.hits == 1 and f.hits[1] == 3)
    assert(#e:step(0.8, unit, front).hits == 0)
    assert(e:step(1.6, unit, front).clip == "idle")
    assert(e:step(2.0, unit, front).clip == "idle")
    assert(e:step(3.0, unit, front).clip == "bite")
end)

test("tail swipe rotates with the body, caps targets and ignores high ground", function()
    local e = Encounter.new(config)
    local facing = { p(1,0,0,90) }
    local men = { p(5,0,-300), p(4,0,-140), p(3,0,-220), p(2,0,-400), p(6,0,160), p(7,0,-30,0,400) }
    assert(e:step(0, facing, men).clip == "swipe")
    assert(table.concat(e:step(1.5, facing, men).hits, ",") == "4,3,5")
end)

test("a dodge during wind-up misses even across a long frame", function()
    local e = Encounter.new(config)
    e:step(0, unit, front)
    local f = e:step(3, unit, {p(2,590), p(3,-100)})
    assert(f.impact == "bite" and #f.hits == 0)
end)

test("death interrupts a pending attack and holds the last pose", function()
    local e = Encounter.new(config)
    e:step(0, unit, front)
    local f = e:step(1, {}, front)
    assert(f.clip == "death" and f.pose.x == 0 and not f.finished and #f.hits == 0)
    assert(e:step(1+config.deathHold, {}, front).finished)
end)

test("observation works without a model and leaves every unit intact", function()
    local g = game()
    g.start()
    g.step(0.9)
    assert(g.logged("1 predicted hits") and not g.actor)
    for _, u in ipairs(g.units) do assert(not u.dead and not u.bHidden and u.att == 17) end
end)

test("ox preview needs only idle and mesh, then cleans up", function()
    local g = game()
    g.missing = "A_Walk"
    g.keys[8]()
    assert(g.actor.pos.Y == 500 and g.actor.pos.X == g.ox.realPos.X and not g.actor.collision)
    assert(g.actor.SkeletalMeshComponent.clip.name:find("A_Idle"))
    g.keys[10]()
    assert(g.actor.destroyed and not g.ox.bHidden)
end)

test("missing clip or mismatched skeleton cannot hide a squad", function()
    for _, problem in ipairs({"missing","badRig"}) do
        local g = game("wrap")
        if problem == "missing" then g.missing = "A_Death" else g.badRig = g.pawn end
        g.start()
        assert(g.logged("Aborting") and not g.actor and not g.a.bHidden and g.a.att == 17)
    end
end)

test("follow moves the visual without mutating the enemy", function()
    local g = game("follow")
    g.start()
    g.a.realPos.X, g.b.realPos.X = 75, 275
    g.step(0.5)
    assert(g.actor.pos.X == 175 and not g.a.bHidden and g.b.att == 17)
end)

test("mask, reapply and restore slots, banners, stats and prior hidden state", function()
    local g = game("wrap")
    g.b.bHidden, g.b.banner.bHiddenInGame = true, true
    g.start()
    assert(g.a.bHidden and g.a.banner.bHiddenInGame and not g.b.visible[1])
    assert(g.a.morale == config.moraleFloor and g.b.baseAttack == 0)
    assert(not g.player.bHidden and not g.neutral.bHidden and not g.villager.bHidden)
    g.a.visible[1], g.a.att = true, 12
    g.step(0.1)
    assert(not g.a.visible[1] and g.a.att == 0)
    g.loadMap()
    assert(not g.a.bHidden and not g.a.banner.bHiddenInGame and g.a.visible[1] and not g.a.visible[6])
    assert(g.a.att == 17 and g.b.baseAttack == 12 and g.a.morale == 53 and g.actor.destroyed)
    assert(g.b.bHidden and g.b.banner.bHiddenInGame)
    g.step(0.2)
    assert(#g.queue == 0)
end)

test("partial mask failure rolls back every touched soldier", function()
    local g = game("wrap")
    function g.b:hideVAMPSLot() error("simulated renderer failure") end
    g.start()
    assert(g.logged("simulated renderer failure") and g.actor.destroyed)
    assert(g.a.visible[0] and not g.a.bHidden and not g.a.banner.bHiddenInGame and g.b.att == 17)
end)

test("unknown or conflicting allegiance fails closed", function()
    for _, field in ipairs({"enemySquads","commandedSquads"}) do
        local g = game("wrap")
        g.pawn[field] = nil
        g.start()
        assert(g.logged("Aborting") and not g.actor)
    end
    local g = game("wrap")
    g.pawn.enemySquads[1] = 1
    g.start()
    assert(g.logged("conflicting ownership") and not g.actor)
end)

test("ownership changes and dispersal both stop and restore", function()
    for _, reason in ipairs({"ownership","dispersal","missing"}) do
        local g = game("wrap")
        g.start()
        if reason == "ownership" then g.a.ownerPawn = g.pawn
        elseif reason == "dispersal" then g.a.realPos.Y = 900
        else g.a.destroyed = true end
        g.step(0.1)
        assert(g.logged("Aborting") and not g.b.bHidden and g.b.att == 17 and g.actor.destroyed)
    end
end)

test("only explicit wrap damage can kill, driven by the playing clip", function()
    local g = game("observe", true)
    g.start()
    assert(g.logged("lethal requires wrap") and not g.player.dead)
    g = game("wrap", true)
    g.start()
    g.actor.SkeletalMeshComponent.position = 0.4
    g.step(1.5)
    assert(not g.player.dead)
    g.actor.SkeletalMeshComponent.position = 0.9
    g.step(1.6)
    assert(g.player.dead and not g.villager.dead and not g.neutral.dead and not g.ox.dead)
end)

test("known corpses remain masked during the death clip", function()
    local g = game("wrap")
    g.start()
    g.a.dead, g.b.dead, g.a.visible[0] = true, true, true
    g.step(0.1)
    assert(not g.a.visible[0] and g.actor.SkeletalMeshComponent.clip.name:find("A_Death"))
    g.step(0.2 + config.deathHold)
    assert(g.actor.destroyed and g.a.visible[0] and not g.player.dead)
end)

print(count .. " tests passed")
