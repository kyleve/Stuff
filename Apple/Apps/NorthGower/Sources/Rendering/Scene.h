#ifndef NORTH_GOWER_SCENE_H
#define NORTH_GOWER_SCENE_H

#ifdef __METAL_VERSION__
#include <metal_stdlib>
using namespace metal;
typedef float4x4 NGMatrix;
typedef float4 NGVector;

// 28 bytes. Web/NorthGower/src/bake/geometry.ts packs the normals
// as signed bytes and stores the square root of each linear tint.
struct Vertex {
    packed_float3 position;
    char4 normal;
    uchar4 tint;
    half2 uv;
    ushort2 patch;
};
static_assert(sizeof(Vertex) == 28, "The packed mesh stride changed");
#else
#include <simd/simd.h>
typedef simd_float4x4 NGMatrix;
typedef simd_float4 NGVector;
#endif

// The bridging header is also compiled by Metal. Each change to the
// constant buffers has one layout on the CPU and GPU.
typedef struct {
    NGMatrix transform;
    NGVector tint;
} NGInstance;

// pivots.xy are distances along the body. pivots.z flags a bend even
// when the only pivot is at the origin. For each end, xy and zw are the
// sine and cosine of its inner and outer turns in outward coordinates.
typedef struct {
    NGVector pivots;
    NGVector front;
    NGVector rear;
} NGJoints;

typedef struct {
    NGMatrix projection;
    NGMatrix inverseProjection;
    NGMatrix shadow;
    NGMatrix outerShadow;
    NGMatrix roadMirror;
    NGMatrix creekMirror;
    NGMatrix inverseCar;
    NGMatrix spray;
    NGMatrix inverseFront;
    NGMatrix front;
    NGMatrix inverseRear;
    NGMatrix rear;
    NGJoints joints;
    NGVector eye;        // camera position, seconds
    NGVector sun;        // direction, slope of sky panorama
    NGVector light;      // direction, shadow texel size
    NGVector sunlight;
    NGVector skylight;
    NGVector bounce;
    NGVector haze;       // horizon colour, fog density
    NGVector sky;        // twilight, night, street lamps, cloud cover
    NGVector weather;    // wetness, mist, rain, snow
    NGVector season;     // spring, autumn, winter, paint row
    NGVector focus;      // vehicle centre, half wheelbase
    NGVector hull;       // half-width, half-length, roof height, reserved
    NGVector headlamp;   // local right lamp xyz, reserved
    NGVector marker;     // local right rear light xyz, reserved
    NGVector tyres;      // front and rear half-track and tyre half-width
    NGVector motion;     // headlamps, tail lights, brake lights, signed spray velocity on pavement
    NGVector patch;      // local mask origin xz, ground mesh anchor xz
    NGVector pass;       // reflection plane Y, is reflection, probe, nearby light count
} NGFrame;

typedef struct {
    NGVector color;
    NGVector finish;     // roughness, metalness, cutout, tiling
    unsigned int kind;
    unsigned int hasNormal;
    unsigned int isCar;
} NGMaterial;

typedef struct {
    NGVector root;       // east, south and row direction
    NGVector attributes; // length or crown radius, vegetation type
} NGPlant;

typedef struct {
    NGVector lamp;
    NGVector spill;
} NGLamp;

// Material behaviours. Many named parts share a single shader path.
// The driver, mirrors and probes map near to 1 and far to 0. Ambient.h
// reconstructs distances with the same range. Sun shadows use orthographic depth.
#define NG_CAMERA_NEAR 0.085f
#define NG_CAMERA_FAR 1850.0f
// Spray occupies the first instances of a storm.
#define NG_SPRAY_COUNT 384u

#define NG_SOLID 0u
#define NG_METAL 1u
#define NG_PAINT 2u
#define NG_GLASS 3u
#define NG_BEAM 4u
#define NG_BRAKE 5u
#define NG_DIAL 6u
#define NG_MAPLE 7u
#define NG_SPRUCE 8u
#define NG_TRUNK 9u
#define NG_WINDOW 10u
#define NG_SIGN 11u
#define NG_LENS 12u
#define NG_DECK 13u
#define NG_WATER 14u
#define NG_SNOW 15u
#define NG_GRASS 16u
#define NG_ILLUMINATED 17u
#define NG_INTERIOR 18u
#define NG_TAIL 19u
#define NG_LAMPLIT 20u
#define NG_GLOBE 21u

#endif
