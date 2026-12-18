# First Windows playtest

Use a disposable save at normal speed. Start with one small hostile squad and one player squad already deployed. Keep other gameplay mods off for the first run. Record the game build, UE4SS version and the lines prefixed with `[ManorLordsDragon]`. Keep full logs and saves private.

## Checks in order

1. **Inspect.** Confirm the ready line. Press Ctrl+Shift+F6 and check for the player squad lists, soldier owner, position, rotation, death flag and equipment functions below. A missing name is a compatibility finding. Do not guess a replacement or classify all non-player units as enemies.
2. **Observe.** Ctrl+Shift+F7 cycles the confirmed enemies. Match the ID, position and size to the intended squad. Ctrl+Shift+F9 starts observation. Check a march, a turn across 180 degrees, front contact, a rear surround and the final death. The logs should show one prediction per impact. Stop with Ctrl+Shift+F10. No model is needed.
3. **Preview.** Follow the [ox test](visual.md). Confirm that removing the dragon leaves the ox unaffected. Check the materials in sunlight, shade and at maximum zoom.
4. **Follow.** Set `mode = "follow"` and repeat selection. Watch whether the feet track movement and whether the bite and sweep coincide with predicted contacts. The original soldiers remain visible. Compare the footprint log with what the dragon can cover. If it is consistently too wide, use a smaller group for the next test.
5. **Wrap without kills.** Only after those checks, switch to `wrap` and leave `lethal` false. Inspect close and distant rendering of skin, clothing, weapons, shields, shadows and banners. Check that enemies still surround the body, native damage is low and morale holds. Kill one proxy soldier and look for a separate corpse. Try a formation split. Stop and verify visibility and combat values recover. Reload a clean save.
6. **Test contact damage last.** If the native death method and all earlier checks work, opt into `lethal` on a throwaway battle. Verify that a charging soldier who exits the arc escapes. One bite can kill at most one player soldier and one swipe at most three. Check campaign casualty accounting after the fight. Stop and discard the save.

If a callback fails, the script attempts to undo recorded changes. A native crash, a mod reload, a missing actor or an autosave can bypass cleanup. Stop before saving, reloading scripts or leaving the map. Closing the game and removing the mod folder disables the script. Remove any separately installed dragon package as well.

## What is known and what needs proof

| Binding | Evidence and remaining uncertainty |
| --- | --- |
| UE4SS | [4.0.0 Lua declarations](https://github.com/UE4SS-RE/RE-UE4SS/blob/v4.0.0/assets/Mods/shared/Types.lua) and [loader implementation](https://github.com/UE4SS-RE/RE-UE4SS/blob/v4.0.0/UE4SS/src/Mod/LuaMod.cpp) document key binds, game-thread scheduling, asset lookup and map hooks. |
| Armies | [Sandbox Toolbox on 0.8.117](https://www.nexusmods.com/manorlords/mods/439) provides recent evidence for [squad handles](https://github.com/carpdeath/sandbox-toolbox/blob/7c2a430e9a2d47a607565cd49bd6c770c5713080/mod/SandboxToolbox/Scripts/toolbox/game/army.lua) and [attack and morale fields](https://github.com/carpdeath/sandbox-toolbox/blob/7c2a430e9a2d47a607565cd49bd6c770c5713080/mod/SandboxToolbox/Scripts/toolbox/config.lua). This script accepts an integer ID or a handle with a Value field. |
| Game-specific calls | [Older 0.8.048 reflection reference](https://github.com/Psiae/ManorLordsConsoleCommandsMod/blob/main/Game/v0.8.048/gameassets/CXXHeaderDump/ManorLords.hpp) suggests `PawnCPP.enemySquads`, `commandedSquads`, `getPlayersOxen`, `SMUnit.ownerPawn`, `realPos`, `realRot`, `dead`, `isSoldier` and `just_die`. Confirm each on the installed build. |
| Rendering | The same older reference suggests `isVAMPControllerVisibile`, `hideVAMPSLot`, `unhideVAMPSLot` and `banner`. The unusual spellings match that reference. The script reads the equipment enum at runtime. Verify that hidden slots also disappear from instanced rendering. |

The initial roster is fixed at activation. Stop and reselect after reinforcements arrive. A missing soldier without a recorded death aborts the session. Bodies still managed by their original soldier actors stay masked during the dragon's death. Detached corpse actors, UI flags and equipment spawned elsewhere remain unverified. Restoration can reveal original corpses after the dragon disappears.

The defaults use an elliptical footprint with semi-axes of 4.6 m and 2.3 m. The script measures the formation and never writes pathfinding coordinates. Actual formation control, squad-level routing prevention and automatic encounter spawning remain open. Raising individual morale and zeroing four attack values are experiments. They do not guarantee that the native combat engine suppresses every rout or kill.
