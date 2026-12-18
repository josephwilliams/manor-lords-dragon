return {
    -- observe = logs only, follow = add the mesh, wrap = also hide and weaken the squad.
    mode = "observe",
    lethal = false,  -- Only valid with wrap. Actual casualties cannot be undone.
    sampleMs = 100,
    assetRoot = "/Game/ManorLordsDragon/",
    mesh = "SK_Wyrm",
    clips = { idle = "A_Idle", walk = "A_Walk", bite = "A_Bite",
              swipe = "A_TailSwipe", death = "A_Death" },
    scale = 1.0,
    groundOffset = 0,       -- cm, mesh origin at the ground
    walkSpeed = 125,        -- cm/s covered by one second of in-place walking
    moraleFloor = 1000,     -- experimental, tune against the target build
    halfLength = 460,       -- tolerated formation around the mesh, in cm
    halfWidth = 230,
    maxHeightDifference = 175,
    deathHold = 6,          -- seconds to leave the fallen dragon visible
    -- impact is a fraction of the actual clip. Seconds are for observation without assets.
    bite  = { range = 560, halfAngle = 40,  limit = 1, impact = 0.43, seconds = 1.5 },
    swipe = { range = 590, halfAngle = 100, limit = 3, impact = 0.57, seconds = 2.2 },
    recovery = 1.25,
}
