# The ox test

The first visual milestone is a single grounded, idle animal beside a familiar ox in the village. Test it before masking any men. The UE4SS script spawns an ordinary SkeletalMeshActor and plays animation sequences directly. It needs neither a custom Blueprint class nor a gameplay plugin.

## Prepare a private content project

1. Confirm the engine version in the installed game's log. The [community 0.8.117 render profile](https://github.com/Zacxxx/mle-lib/blob/main/config/render_profiles/manor_lords_0_8_117.json) and [cooking notes](https://github.com/Zacxxx/mle-lib/blob/main/docs/material-cooking.md) are starting points for UE 5.5.4. A different engine patch, shader settings or package layout can break the test.
2. In a separate, matching Unreal project on Windows, import a mesh you have rights to use and its idle clip. Face local +X, use centimetres and place the origin on the ground below the torso. Use one skeleton for all clips and bake movement in place. Keep root translation and rotation out of attack clips.
3. In the Content Browser, put the following assets directly inside `Content/ManorLordsDragon/`. Update [config.lua](../mod/ManorLordsDragon/Scripts/wyrm/config.lua) if you use different names. Include the skeleton, materials, textures and dependencies when cooking. Explicitly include the folder in the Windows cook because Lua references do not create asset dependencies.

| Asset | Kind | Purpose |
| --- | --- | --- |
| SK_Wyrm | Skeletal Mesh | Needed for every visual mode |
| A_Idle | Animation Sequence | Looped for the ox test |
| A_Walk | Animation Sequence | Looped at a rate scaled by measured speed |
| A_Bite | Animation Sequence | One shot, initial contact at 43% |
| A_TailSwipe | Animation Sequence | One shot, initial contact at 57% |
| A_Death | Animation Sequence | One shot, default six-second hold including playback |

4. Package only your mod content with a compatible Windows mod cooking workflow. Verify that the game mounts it and registers the object paths. For example, the mesh must resolve as `/Game/ManorLordsDragon/SK_Wyrm.SK_Wyrm`. The Lua ZIP does not cook, mount or register assets. A successful editor preview alone cannot establish that the game will load the package.
5. Load a test village with an ox. Press **Ctrl+Shift+F8**. The script logs the spawn coordinates. It uses the ox's height without a terrain trace, so start on level ground. Press **Ctrl+Shift+F10** to remove it.

## Judge it in the village

- Compare shoulder height, foot contact, sun and shadow against the ox at street level. Use a matte, dirt-muted surface. Check for a default checkerboard material or an unexpected glow.
- Zoom to army-command height. Check the silhouette and transitions between levels of detail. Add simpler meshes before using a high-detail model in a large battle.
- Try `follow` with a marching squad. Set `walkSpeed` to the distance travelled by one complete stride divided by the loop duration. Tune the origin and scale to avoid sliding. Slope alignment and foot IK are future work.
- Scrub the two attack sequences. Divide the first contacting frame by the last frame index and update the corresponding `impact` fraction. Check the projected arcs against soldiers around the head and tail. Sampling is at 100 ms by default, so contact can land one tick late.
- A missing path means the object was unavailable through loaded objects and the asset registry, or its type differed. Check the mounted package path, dependencies and registry before changing combat logic. Stop if the mesh or a clip is missing.
