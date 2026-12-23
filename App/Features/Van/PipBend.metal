#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;
#include "PipBendGeometry.h"

// Pip's bend (spec `2026-11-30-pip-alive-design.md` §3.1, with the plan's rulings), for SwiftUI's `distortionEffect`:
// for each point drawn, where in his picture it comes from. Everything is worked out in his close-up's pixels
// (`pip-from-van.jpg`), with the numbers the art script generates into `PipBendGeometry.h`. `PipBend` in MapleCore is a
// plain copy of this maths, which the tests check, and `pip_rig.py` has another, which the art checks use: the three
// stay the same.

/// `PipLimb.tail.rawValue`: the one limb that never turns with his head.
constant int pipTail = 1;

/// 0 at `e0`, 1 at `e1`, and a smootherstep between, so nothing has a crease. `e1` may be below `e0`.
static float pipSmoother(float e0, float e1, float v) {
    float s = clamp((v - e0) / (e1 - e0), 0.0f, 1.0f);
    return s * s * s * (s * (s * 6.0f - 15.0f) + 10.0f);
}

/// `p` turned about `c` by the angle whose cosine and sine are `turn`: clockwise on the screen, where y points down.
static float2 pipTurned(float2 p, float2 c, float2 turn) {
    float2 d = p - c;
    return c + float2(turn.x * d.x - turn.y * d.y, turn.y * d.x + turn.x * d.y);
}

/// Corner `i` of his head's outline: the seam from left to right, then a point far above its right end and one far
/// above its left end.
static float2 pipHeadCorner(int i) {
    if (i < PIP_SEAM_COUNT) {
        return PIP_SEAM[i];
    }
    if (i == PIP_SEAM_COUNT) {
        return float2(PIP_SEAM[PIP_SEAM_COUNT - 1].x, PIP_SEAM_TOP);
    }
    return float2(PIP_SEAM[0].x, PIP_SEAM_TOP);
}

/// Whether `p` is inside his head's outline: a line from it to the right crosses the outline an odd number of times.
static bool pipInHead(float2 p) {
    bool inside = false;
    int corners = PIP_SEAM_COUNT + 2;
    for (int i = 0; i < corners; i++) {
        float2 a = pipHeadCorner(i);
        float2 b = pipHeadCorner((i + 1) % corners);
        if ((a.y > p.y) != (b.y > p.y)) {
            float x = a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y);
            if (p.x < x) {
                inside = !inside;
            }
        }
    }
    return inside;
}

/// How far `p` is from the nearest of the seam's segments: positive in his head, negative below it.
static float pipSeamSide(float2 p) {
    float best = 1e9f;
    for (int i = 0; i + 1 < PIP_SEAM_COUNT; i++) {
        float2 a = PIP_SEAM[i];
        float2 ab = PIP_SEAM[i + 1] - a;
        float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0f, 1.0f);
        best = min(best, length(p - (a + t * ab)));
    }
    return pipInHead(p) ? best : -best;
}

/// How much `p` turns with his head: 0 below the seam, 1 above it, across a band that widens away from his neck (the
/// larger of `PIP_HEAD_BAND_MIN` and `PIP_HEAD_BAND_PER_DISTANCE` × the distance from it), `PIP_HEAD_BAND_BELOW` of it
/// below the seam. `seamBox` is the seam's bounding box (left, top, right, bottom): a point further from it than the
/// band is wide is wholly head or wholly body, and only the outline need say which, which gives the same weight sooner.
static float pipHeadWeight(float2 p, float4 seamBox) {
    float band = max(PIP_HEAD_BAND_MIN, PIP_HEAD_BAND_PER_DISTANCE * distance(p, PIP_NECK));
    float2 outside = max(max(seamBox.xy - p, p - seamBox.zw), float2(0.0f));
    float side = length(outside) > band ? (pipInHead(p) ? band : -band) : pipSeamSide(p);
    return pipSmoother(-PIP_HEAD_BAND_BELOW * band, (1.0f - PIP_HEAD_BAND_BELOW) * band, side);
}

/// Where the point `p` of his picture is drawn. First the layer's own limb turns about its root, fading in along its
/// axis from `PIP_LIMB_START` to `PIP_LIMB_END`, so its root stays put. Then the body's bones, the same for every
/// layer, with their weights taken where the point is in his picture: his chest turns about his waist (0 at his feet,
/// 1 from his belly up), and his head turns about his neck, riding on his chest. The bones blend linearly.
static float2 pipForward(float2 p, int limb, float2 limbTurn, float2 chestTurn, float2 headTurn, float4 seamBox) {
    float2 moved = p;
    if (limb > 0) {
        float along = dot(p - PIP_LIMB_ROOT[limb], PIP_LIMB_AXIS[limb]);
        float weight = pipSmoother(PIP_LIMB_START[limb], PIP_LIMB_END[limb], along);
        moved = p + weight * (pipTurned(p, PIP_LIMB_ROOT[limb], limbTurn) - p);
    }
    float chest = pipSmoother(PIP_CHEST_LOW, PIP_CHEST_HIGH, p.y);
    if (chest <= 0.0f) {
        return moved;
    }
    float head = limb == pipTail ? 0.0f : pipHeadWeight(p, seamBox);
    float2 onChest = pipTurned(moved, PIP_WAIST, chestTurn);
    float2 onHead = pipTurned(pipTurned(moved, PIP_NECK, headTurn), PIP_WAIST, chestTurn);
    return (1.0f - chest) * moved + chest * ((1.0f - head) * onChest + head * onHead);
}

/// For each point drawn, where in his picture it comes from: the forward bend undone in `PIP_SOURCE_STEPS` fixed-point
/// steps (the bend is small and smooth, so they settle well inside a tenth of a pixel).
///
/// - `position`: the point drawn, in the layer's points.
/// - `unit`: points to one of his close-up's pixels.
/// - `corner`: the drawn area's top-left in his close-up: (0, 0) for home's layers, (190, 135) for the maple's, less
///   any room `VanPipBent` gives a layer round its square.
/// - `chest`, `head`: radians, clockwise in his picture.
/// - `limb`: the layer's `PipLimb.rawValue` (0 for the body and head layers), and `limbAngle` its turn in radians.
[[ stitchable ]] float2 pipBend(float2 position, float unit, float2 corner, float chest, float head, float limb, float limbAngle) {
    if (unit <= 0.0f || (chest == 0.0f && head == 0.0f && limbAngle == 0.0f)) {
        return position;
    }
    int which = int(round(limb));
    if (which < 0 || which > 6) {
        which = 0;
    }
    float2 limbTurn = float2(cos(limbAngle), sin(limbAngle));
    float2 chestTurn = float2(cos(chest), sin(chest));
    float2 headTurn = float2(cos(head), sin(head));
    float4 seamBox = float4(PIP_SEAM[0], PIP_SEAM[0]);
    for (int i = 1; i < PIP_SEAM_COUNT; i++) {
        seamBox = float4(min(seamBox.xy, PIP_SEAM[i]), max(seamBox.zw, PIP_SEAM[i]));
    }
    float2 drawn = position / unit + corner;
    float2 source = drawn;
    for (int step = 0; step < PIP_SOURCE_STEPS; step++) {
        source = drawn - (pipForward(source, which, limbTurn, chestTurn, headTurn, seamBox) - source);
    }
    return (source - corner) * unit;
}
