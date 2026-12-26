# North Gower

Read the [repository contract](../../../AGENTS.md) and [app guide](README.md).

- The [web game](../../../Web/NorthGower/AGENTS.md) owns the surveyed geometry, lane starts and GT dimensions. Regenerate the local assets after changing them. A separate road approximation here would let the tyres, map and visible lanes disagree.
- The game uses metres east and south. A 3D position inserts elevation between those coordinates. Keep the same triangle diagonal for tyre contacts and the ground mesh. A steep ditch exposes even a small discrepancy.
- Run `./test NorthGowerTests` for the bundled survey, driving and renderer. Check the same start and light on iPhone and Mac Catalyst after graphics or input changes.
