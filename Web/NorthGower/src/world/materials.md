# Surface materials

The original Opel and the scenery are procedural Three.js geometry. All textures live in [public/textures](../../public/textures/). The skies and tiling materials are WebP encodings of [Poly Haven CC0 assets](https://polyhaven.com/license).

| File | Source |
| --- | --- |
| sky.webp | [Kloofendal 48d Partly Cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky), logarithmic upper hemisphere |
| asphalt.webp, relief.webp | [Clean Asphalt](https://polyhaven.com/a/clean_asphalt), footpath diffuse and packed road material |
| rock.webp, rockNormal.webp | [Worn Rock Natural 01](https://polyhaven.com/a/worn_rock_natural_01), weathered retaining blocks and culvert stones |
| concrete.webp | [Gravel Concrete](https://polyhaven.com/a/gravel_concrete) |
| patches.webp | [Asphalt 04](https://polyhaven.com/a/asphalt_04) |
| gravel.webp | [Gravel Stones](https://polyhaven.com/a/gravel_stones), packed shoulder material |
| wear.webp | Crack profiles from [Asphalt 02](https://polyhaven.com/a/asphalt_02), with generated branches, seals and repairs |
| lawn.webp, lawnNormal.webp | [Grass Ground](https://polyhaven.com/a/grass_ground), diffuse and OpenGL normal |
| brick.webp, brickNormal.webp | [Red Brick 03](https://polyhaven.com/a/red_brick_03), diffuse and OpenGL normal |
| limestone.webp, limestoneNormal.webp | [Castle Wall Slates](https://polyhaven.com/a/castle_wall_slates), diffuse and OpenGL normal |
| shingles.webp, shingleNormal.webp | [Roof Slates 02](https://polyhaven.com/a/roof_slates_02), diffuse and OpenGL normal |
| bark.webp, barkNormal.webp | [Trident Maple Bark](https://polyhaven.com/a/trident_maple_bark), diffuse and OpenGL normal |

## Roads

The [road shader](pavement.glsl) shares its texture budget with shadows, field boundaries and the survey. Keep each road material in one non-colour texture. Store the first two OpenGL normal components in red and green. Use the blue byte for contrast around the mean brightness of the aggregate, computed as twice the green byte of the diffuse scan minus 32, clamped to the byte range. The asphalt covers 4.86 m at 2,048 pixels per side. The gravel covers 3.46 m at 1,536 pixels. The [paths](sidewalks.ts) use a separate 1,024-pixel diffuse tile covering 2.08 m.

The [lane index](laneSurface.ts) points into a single floating-point texture. Its first three rows describe street segments, followed by four rows per highway and the [paint records](streetPaint.ts) starting at `paintRow`. Keep the width even so a stroke’s endpoints and style always fit side by side. Sharing that sampler leaves room for the sun shadow and the environment map on devices with 16 texture units.

The wear mask stores open cracks, sealant and asphalt infill in red, green and blue. Sample at two scales and angles, varying their strength along the road and across the lane. The [lane texture](laneSurface.ts) carries the measured through paths and the weaker, estimated paths inside the turn lanes at Danbury. Each pair polishes a band 0.795 m either side of its centre. Follow the outer white lines for edge wear as the asphalt widens. Elsewhere, estimate wear using the lane width. By Russvern, the photographs show a band of loose stone between the travel lanes and the grass. The estimated 7.74 m of asphalt widens to the painted section at either end. The surface layers affect appearance only. The cracks and patches are illustrative.

The [park surface mask](parkPaint.ts) shares the terrain canvas. Half alpha identifies the infields, play sand and painted court surfaces. Red still separates hard surfaces from gravel. Blue distinguishes the tennis apron, playing areas and basketball court. The [map](../hud/map.ts) uses the same outlines. Apply the vector markings after the court colours so the lines follow terrain and wear like the street paint.

## Sky

The [sky shader](sky.glsl) maps the bright spot in the panorama at longitude fraction 0.595 and altitude 47.9° to the scene sun. As the sun drops, stop stretching the clouds, suppress the bright spot in the panorama and keep the glow centred on the moving disc. Near the horizon, the cloud cover blends into bands of twilight and then a star field. The [lighting rig](daylight.ts) keeps the sky, fog, distant trees, water and shadow direction in step. It substitutes a cool fill light at night. To regenerate the texture, take the upper half of the 4K HDR panorama and encode each linear colour channel `v` as `clamp(log2(1 + 6v) / 6, 0, 1)` before 8-bit WebP compression at quality 95. Treat these bytes as data on load. This preserves the brightness differences across the clouds for [reflections](reflection.ts) as well as the driver's view.

On devices supporting multisampled floating-point render targets, the [driver's camera](../cameraOutput.ts) keeps the scene in linear light. It adds contact shadows, distance haze in the direction of the sun and a small amount of glare spread from the brightest surfaces. Only the [final display pass](../display.glsl) compresses the highlights for the screen. Other devices draw directly to the antialiased canvas.

## Rain and fog

[Rain](weather.ts) wraps a fixed field of drops around the camera. The streaks follow the projected velocity of the rain relative to the moving GT. The [haze pass](../mist.glsl) samples between the eye and the visible surface for moving banks of mist and headlight scatter. Devices without the display pass still get distance fog, headlights and precipitation.

[Water on the asphalt](puddles.glsl) darkens the surface between road markings. The [road mirror](roadMirror.ts) uses a plane through the current road height. The pavement shader samples it at several offsets along the reflection, varying the spread with wear, wheel paths and rain. Slopes and changes of grade make this an approximation. The mirror omits ground, precipitation and creek water. It replaces the lawn normal texture while wet to stay within the WebGL 2 sampler budget. The dry road skips the extra render.

Both mirrors use the [last rendered view](mirrorView.ts) to decide when to update. At 60 fps in a straight line, each can reuse a capture for two more frames. The road can refresh early to avoid drawing both reflections together. During reuse, project reflections from the current eye and estimate the height of the objects above each surface. Windows and traffic signals are lower than the trees along the creek. Turns, bumps and light changes can force a new view sooner. The creek’s texture matrix must stay paired with the water level at capture.

## Seasons

[Seasonal materials](seasons.ts) share the current season with tiles as they load. [Maples](canopies.ts) use the same measured crown sections for leaf sprays and bare forks. The evergreens keep their needles. In spring and autumn, the [field rows](crops.ts) draw only the base of each plant. The ground follows those rows into the distance.

[Plough banks](snowbanks.ts) follow the road edges and turning circles. The model estimates snow depth and leaves breaks for driveways, junctions and sidewalks. [Tyre marks](tracks.ts) use the rear track width and driving elevation. A bounded buffer replaces the oldest marks as the car moves. Changing streets from the map or leaving winter clears the trail. The [ice shader](water.glsl) replaces moving water in winter and skips the creek’s reflection pass.

The [scene](../scene.ts) updates object transforms once after the wheels, lamps and scenery move and before any cameras draw. Each set of [scenery blocks](tiles.ts) shares materials by texture and cutout mode. Finish the material once, then prepare each mesh’s attributes and layers separately. Removing one block releases its geometry and fixtures while neighbouring blocks keep their materials.

## Moving shadows

The [sun](daylight.ts) fits two shadow maps to the driving camera and blends between them. The inner cascade gives the tyres, lamps and vegetation finer shadows. The outer cascade carries them down the road to 88 m. The [car](../car/shadows.ts) casts a simplified shadow for each moving group. Only the sun sees these meshes on layer 2. The driver sees the full geometry. Keep the [ground and wall](indirect.glsl) transition inside the outer cascade's fade so the baked shadows take over smoothly. The bake is directional. As the sun moves away from the original light, retain the diffuse occlusion and fade out those fixed shadows.

[Headlight beams](lamps.ts) follow the wheel plane and light the road only after the two housings finish rotating. Tiled streets and houses register lamps with the same lifetime as the mesh that carries them. The nearest six cast pools of light. More distant bulbs and their halos remain visible. Keep the light count fixed because WebGL recompiles lit materials when the number of sources changes.

## Distant crowns

[Local trees](canopies.ts) use [surveyed clusters](data/README.md#terrain) of leaves around each trunk. The renderer shares trunk, limb, twig and foliage meshes across these trees and switches whole blocks between detailed and distant crowns. Leaf tips and their moving shadows follow the same [breeze](forest.ts). The ground light bake uses the detailed trees at rest.

`woodland.webp` contains eight orthographic views of the [tree models](forest.ts), once with the light behind the tree and once facing it. The [distant forest](woodland.ts) blends the views by sun angle. Each column has 192 pixels per side with a margin around the crown. The nearest trees use their full trunks and branches. At about 335 m, one camera-facing plane per tree takes over. Beyond the detailed tree survey these planes approximate [the canopy in 12 m cells](data/README.md#terrain).

## Street reflections

After 10 m of travel from the last capture point, the [reflection camera](reflection.ts) records the street colour and nearest surface depth in each direction. It captures one face of the cube per frame from a fixed location. Reflections use the previous complete panorama until all six faces are ready. Starting the game, changing a time, weather or season preset or jumping to a distant street takes a full capture in one frame. The road and paint both [compare the sun’s direction](reflectedLight.ts) because the local sky can change while the driving clock is paused. Changes to the solar angle, signals, brake lights and headlight beams also refresh a parked car’s reflections over six frames. The [reflection shader](streetReflection.glsl) on the glass, clear coat, chrome and polished wheels traces a reflected ray against those distances to approximate parallax as the driver moves. The sky and unresolved intersections use the distant panorama. On devices where the GPU cannot render into half-float textures, the car and creek reflections use ordinary eight-bit colour. Blurred mip levels of the street cube approximate the broad reflections on the paint. A probe sees only one layer of the scene and cannot show the hidden side of a tree or the car itself. Reflections may change abruptly at the next capture. [Window interiors](glass.glsl) use the viewing angle to show different parts of a simulated room behind the glass. A single shop window spans the whole opening behind metal mullions and shows a deeper room with illuminated ceiling panels and either shelves or a counter.

The [render layers](layers.ts) separate the driving view, sun and street reflections. Each face of the car’s 256 px cube uses a [coarser set of triangles](ground.ts) over the same terrain samples. Limit the mesh to the cube’s footprint with room for the terrain patch to move. Exclude the small stones and corrugations at driveway pipes. Distant crowns can still appear at the corners of the cube, including in the reflections on the GT’s fenders.

## Houses

The garage and siding maps are procedural. `garage.webp` and `garageNormal.webp` each hold four stacked 640 px squares. A square spans a single opening. The [door builder](houses.ts) repeats it twice for wide openings and chooses the same pattern for two adjacent doors. Each row represents a section of folded steel with a rolled edge, pressed beads and either a glazed opening or a stamped panel. Only the dark glass picks up reflections. The handle has its own geometry.

`siding.webp` and `sidingNormal.webp` tile over roughly a metre of wall. Eight courses overlap, with a rounded bottom edge and shallow horizontal grain. The normal maps for both surfaces use the OpenGL convention. The designs and paint choices are illustrative.

## Light on buildings

The [façade shader](facades.ts) uses the same [direct and indirect light](indirect.glsl) calculation as the road. A protected doorway receives less skylight than an exposed corner. The red, green and blue channels of `radiance.webp` encode direct visibility, ambient light and reflected sunlight in the same units as [the ground](#ground-light-and-vegetation). Trace from the siding, masonry, garage doors and shingles into the same scene. Use 128 sun rays and 320 cosine-weighted hemisphere rays per sample. For the ambient term, give unobstructed sky full weight, open ground about half weight and nearby obstructions a small contribution based on distance and albedo. Estimate one diffuse bounce from these surfaces. Window frames and trim cast shadows, but use their own materials.

Lay out the quads in a 2,560 px square. Project each corner onto the plane of its face with the bottom edge along U. Allocate more texels to surfaces close to the road. Extend the nearest valid sample into a one-texel gutter for bilinear filtering and smooth the indirect terms within each patch. Quantize the three channels to 24, 32 and 16 intervals respectively before lossless WebP encoding. Leave mipmaps off.

Refresh [the index](../../public/facades.bin) together with the texture. Each little-endian record has a 32-bit [key](facadeAtlas.ts) followed by four UV pairs of normalized unsigned 16-bit values, with V increasing down the image. For each XYZ coordinate in vertex order, round to 1/128 m, XOR into a 32-bit accumulator initially set to 2166136261 and multiply by 16777619 modulo 2³². Reject conflicting keys during the bake. An edited face falls back to live lighting until the next bake. Moving a nearby tree can also change the light on an unchanged wall.

## Ground light and vegetation

Two non-colour textures cover the same 3,584 m square as the [terrain survey](data/README.md#terrain), with north in the first row. They use clamp-to-edge sampling and no sRGB conversion.

- `daylight.webp` is a lighting bake for the fixed [sun direction](daylight.ts). Trace from the metre grid of bare earth into the street, bridge, building and instanced tree meshes. Intersect leaves using the bough alpha mask. On chain link, test the distance to the two repeating diagonals in UV space. The strand width is 4.2 px in a 128 px tile. In the live colour pass blend the wire’s mipmapped coverage to keep distant netting visible. The red channel stores the fraction of rays reaching the sun. Green stores cosine-weighted sky visibility. Blue stores an estimate of sunlight bouncing once from nearby surfaces, scaled by five. For each metre within 14 m of a feature and 120 m of a road, use 96 sun rays and 224 hemisphere rays with jittered origins. Sample less often near distant objects and assume open sky beyond the road corridors. Reduce the three channels to 2,048 pixels per side before lossless WebP encoding. The [lighting shader](indirect.glsl) blends to the baked shadows near the boundary of the moving shadow map. The car and moving parts always use live lighting. Changes to the sun direction, buildings or tree geometry can invalidate this approximation.
- `yards.webp` records estimates from the [Ontario aerial survey](data/README.md) and Canadian elevation data. Red is relative grass vigour from the difference between near infrared and red divided by their sum. Green identifies exposed surfaces near buildings using low vegetation response, low colour contrast and local continuity. Exclude water, crop fields, tree shadows and modelled roadways. Blue blends a synthetic mowing pattern along the building axes with rougher ground farther from homes. The alpha channel holds relative pavement brightness along the roads. Within the centre of each carriageway, downweight likely vegetation, lane paint, tall objects, bright vehicles and deep shade. Smooth the remaining visible brightness over 2.4 m, filling gaps from a wider 10 m average. Along the centre of each garage approach, sample the survey in 33 cross sections. Discard likely grass, strong colours, vehicles and deep shadows. Use the 63rd percentile of the remaining brightness to allow for partial shade. Blend it with the road surface at the curb. Encode the result divided by 140, with 112 as the neutral value where coverage runs out. These observations were made in spring. The game estimates late-summer colour. This map affects appearance only.

[Grass](turf.ts) grows in three overlapping bands out to 23 m. The [vertex shader](turf.glsl) interpolates the four corners of a square metre on the same triangles as the ground. The nearest band bends individual blades in the breeze. The drainage, crop, driveway and footpath masks set the height of each clump or suppress it altogether. A per-clump fade brings the tips back below ground before the patch leaves its band.

## Boughs

Generated with the built-in image generation tool on 23 December 2026 with transparent backgrounds. These branch textures use WebP with alpha. Their stems start at the bottom centre, where the 3D branches attach.

### maple.webp

Photorealistic-natural game texture for a 3D Ontario maple tree. A single complete dense, broad, fan-shaped outer bough of a mature sugar maple, isolated on true transparency, seen face on, square photograph. A slender dark woody stem emerges at bottom centre and forks very quickly into many branching thin twigs supporting hundreds of distinct tiny lobed leaves, about 2.4 metres across. Rich clusters throughout with irregular airy gaps all the way through the foliage and a finely serrated outer silhouette. Realistic pale yellow-green and deep olive foliage in soft even daylight, natural variation in value and translucency, high detail, deep focus everywhere. Fill the square, keep a thin margin of transparency around the entire bough. No tree trunk, ground, sky, background, shadows on a background, borders, watermarks or text.

### spruce.webp

Photorealistic-natural game texture, one complete lush branch of Canadian white spruce isolated on a true transparent background. Square orthographic photograph from directly above of a mature two-metre bough spreading out in a fan. One tapering dark brown branch emerges from the very bottom centre of frame and points upward, with many gently curved, partly overlapping side twigs radiating outward all the way up. Rich, full growth with distinct tufts of hundreds of tiny blue-green to yellow-green spruce needles, natural dark spaces and visible transparent gaps throughout the foliage, fine irregular silhouette. Soft even open shade, finely detailed, realistic natural colour and rich contrast. Fill the square with a little transparent space around all the outer sprigs. Only this one large branch, no ground or background, snow, trunk, cones, cast shadow, text, or borders.

## Field and bank plants

Generated on 23 December 2026 with the built-in image generation tool. Each WebP includes transparency between stems. Short sections follow the local slope.

### maize.webp

Photorealistic transparent vegetation asset for a 3D rural Ontario scene. Straight-on orthographic side view at waist height of a single 3.8-metre row of twelve closely spaced mature Canadian field corn plants in early autumn, no perspective vanishing point. Landscape 3:2 image. Tall 2.4-metre upright green stalks growing from a common horizontal ground line, irregular narrow arching leaves turning yellow and ochre at the lower edges, olive-green upper leaves sunlit at the tips, a few partially visible enclosed ears and delicate dry tan tassels. Different natural heights. The entire row is visible edge to edge and top to bottom, including the lowest ends of the stalks. Front diffuse natural lighting, individual crisp blades and fine tips, deep shadow among the lower stems. Natural little transparent gaps in the foliage, especially at the top and between stems at bottom. Fill the image with just this one row of plants and only a tiny transparent margin. Absolutely no soil, floating roots, ground shadow, sky, field background, border or lettering. Completely transparent background.

### soy.webp

Photorealistic game vegetation cutout of a row of Canadian soybean plants in early fall with dense leaf clusters, at street level, orthographic front elevation, photographed straight on against true transparency. A thick, untidy horizontal band of twelve interlocking bushy plants about 0.8 metre tall over a 2.5 metre row. Landscape wide format. Trifoliate oval leaves, individual thin stems, a few drooping pods, yellow-green with a mix of turning amber and ochre leaves and rich olive shadow. Dense and fluffy right to the bottom with a ragged airy silhouette of small leaves and gaps on top. Soft light, true colours, sharp photographic detail. Stem ends along a common ground level, no roots. Fill the frame with this row of vegetation alone and just a sliver of transparency at top and bottom. No soil, no landscape, no sky, no other objects, no people, no cast shadow, no lettering, no background.

### clover.webp

Generated on 24 December 2026 with the built-in image generation tool.

A single photorealistic, transparent cutout texture for a rural Ontario roadside, photographed orthographically at ground level, side elevation. A long, irregular, narrow strip of short meadow turf, entirely visible on a common horizontal base. Wide landscape format about 3:1. A dense intermingling of fine wiry arching blades of grass, a few tiny broad-leaf plantain rosettes and just a scattering of low white clover heads, a few of last year's tan stalks. It is roughly 85 cm wide by 17 cm high. Shorter at left, broken wisps of taller seed heads to the right. Natural medium greens and muted straw, deep rich dark greens at base, tips gently lit by daylight, irregular little gaps between the blades and leaves with true transparent background throughout. Readable individual blades throughout, finely textured. Keep the base level, with just 2% margin at the bottom, full horizontal composition, almost reaching both sides, with a narrow transparent margin. Isolate the plant only. No soil, no roots, no surface, no ground shadow, no landscape, no text, no checkerboard, no border.

### reeds.webp

Create a single photorealistic large clump of fine meadow grass and rushes for a Canadian creek bank as a game vegetation cutout on a fully transparent background. Wide landscape 2:1 photograph seen orthographically from the side. A long dense band of native sedges and meadow grasses: irregular masses of arching narrow blades gradually fading from deep green and dusty olive to pale straw tips in late summer. Small scattered bending seed heads, wispy uneven silhouette, random little gaps. No large flowers. Many separate stems emerging from a common horizontal baseline in dense tufts, bases shaded dark green/brown. Ultra-real, detailed, natural soft sky lighting. Isolate the grass completely, very little margin. No scenery, ground, roots, stones, water, sky, backdrop, text or shadow below it.
