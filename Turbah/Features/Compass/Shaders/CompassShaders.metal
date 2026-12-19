//
//  CompassShaders.metal
//  Turbah
//
//  SwiftUI stitchable shaders for the compass screen.
//
//  Coordinate conventions: SwiftUI positions are in points with y pointing down. Angles passed
//  in are radians, measured clockwise from north (compass convention). "World" space is a flat
//  map in points: +x = east, +y = north.
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
#include "RippleStyles.h"
using namespace metal;

namespace turbah {

/// The Qibla accent: luminous violet.
constant float3 accent = float3(0.62, 0.48, 1.0);
/// A paler lavender for the brightest parts of the beam and the ripple's sheen.
constant float3 accentLight = float3(0.86, 0.80, 1.0);
/// A deep indigo for the ambient glow behind the dial.
constant float3 accentDeep = float3(0.30, 0.16, 0.78);


/// Anti-aliased mask for an infinite square grid of lines.
float gridMask(float2 p, float spacing, float halfWidth) {
    float2 d = abs(fract(p / spacing + 0.5) - 0.5) * spacing;
    float distanceToLine = min(d.x, d.y);
    return 1.0 - smoothstep(halfWidth, halfWidth + 1.0, distanceToLine);
}

/// Anti-aliased "+" marks at every grid intersection.
float crossMask(float2 p, float spacing, float arm, float halfWidth) {
    float2 d = abs(fract(p / spacing + 0.5) - 0.5) * spacing;
    float horizontal = (1.0 - smoothstep(halfWidth, halfWidth + 1.0, d.y)) * (1.0 - smoothstep(arm, arm + 1.0, d.x));
    float vertical = (1.0 - smoothstep(halfWidth, halfWidth + 1.0, d.x)) * (1.0 - smoothstep(arm, arm + 1.0, d.y));
    return max(horizontal, vertical);
}

/// Screen offset (y down) → world (east, north). A screen direction θ clockwise from "up" has
/// world bearing θ + heading, so rotate the y-up screen vector clockwise by the heading.
float2 toWorld(float2 screen, float s, float c) {
    float2 up = float2(screen.x, -screen.y);
    return float2(up.x * c + up.y * s, -up.x * s + up.y * c);
}

/// Brightness of the world-locked grid at a screen offset.
float gridAt(float2 screen, float s, float c) {
    float2 world = toWorld(screen, s, c);
    float minor = gridMask(world, 32.0, 0.3);
    float major = gridMask(world, 128.0, 0.45);
    float crosses = crossMask(world, 128.0, 5.0, 0.7);
    return minor * 0.05 + major * 0.10 + crosses * 0.38;
}

/// Cheap hash for dithering, to avoid banding in the soft gradients on OLED displays.
float hash12(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

} // namespace turbah

/// The compass background: a world-locked grid that fades out from the centre, a beam of light
/// toward the target, an ambient glow as the user nears alignment, and the alignment ripple.
///
/// - Parameters:
///   - center: Centre of the dial, in the shaded view's coordinates.
///   - dialRadius: Radius of the dial, in points.
///   - heading: Device heading (radians).
///   - target: Bearing to the target (radians).
///   - hasTarget: 1 if the target bearing is known, otherwise 0.
///   - proximity: 0…1, how close the user is to facing the target.
///   - time: Seconds, for gentle ambient motion.
///   - rippleAge: Seconds since alignment, or negative for no ripple.
///   - rippleStyle: A `ripple::Style` raw value.
[[ stitchable ]] half4 compassField(
    float2 position,
    float2 center,
    float dialRadius,
    float heading,
    float target,
    float hasTarget,
    float proximity,
    float time,
    float rippleAge,
    float rippleStyle
) {
    float2 p = position - center;
    float r = length(p);
    float2 radial = r > 0.0001 ? p / r : float2(0.0);
    float s = sin(heading);
    float c = cos(heading);

    // Ripple: displace where the field is sampled so the grid itself waves. Sampling each colour
    // channel with a slightly different displacement splits the lines into a prismatic fringe
    // for styles that want one, and does nothing when the surface is calm.
    ripple::Sample wave = ripple::sample(int(rippleStyle), r, rippleAge, dialRadius);

    float outerFade = 1.0 - smoothstep(dialRadius * 0.5, dialRadius * 2.5, r);
    outerFade *= outerFade;

    // The grid is the costliest part, so skip it where it has faded out, and sample it once
    // rather than per channel when the ripple has no prismatic fringe (almost always).
    float3 lines = float3(0.0);
    if (outerFade > 0.0) {
        float2 centre = p - radial * wave.displacement;
        if (wave.chroma == 0.0) {
            lines = float3(turbah::gridAt(centre, s, c));
        } else {
            lines = float3(
                turbah::gridAt(p - radial * wave.displacement * (1.0 - wave.chroma), s, c),
                turbah::gridAt(centre, s, c),
                turbah::gridAt(p - radial * wave.displacement * (1.0 + wave.chroma), s, c)
            );
        }
        float innerQuiet = mix(0.3, 1.0, smoothstep(dialRadius * 0.2, dialRadius * 0.8, r));
        lines *= outerFade * innerQuiet * max(0.0, 1.0 + wave.glow * 2.5 + wave.light * 2.5);
    }

    float rippleBoost = (rippleAge >= 0.0 && rippleStyle > 0.5) ? exp(-rippleAge * 1.8) : 0.0;
    float3 color = float3(0.0);

    if (hasTarget > 0.5) {
        float2 world = turbah::toWorld(p, s, c);
        float2 u = float2(sin(target), cos(target));
        float along = dot(world, u);
        float perpendicular = abs(world.x * u.y - world.y * u.x);

        float begins = smoothstep(dialRadius * 0.98, dialRadius * 1.18, along);
        float ends = 1.0 - smoothstep(dialRadius * 1.1, dialRadius * 3.0, along);
        float breathe = 0.86 + 0.14 * sin(time * 1.4);
        float strength = (0.3 + 0.7 * proximity) * breathe * begins * ends * (1.0 + rippleBoost * 1.2);

        float coreWidth = 1.2 + along * 0.008;
        float glowWidth = 16.0 + along * 0.09;
        float core = exp(-pow(perpendicular / coreWidth, 2.0));
        float glow = exp(-pow(perpendicular / glowWidth, 2.0));

        // Grid lines near the beam pick up its colour.
        float tint = exp(-pow(perpendicular / (glowWidth * 2.5), 2.0)) * begins;
        color += mix(lines, lines * turbah::accentLight * 1.2, tint);
        color += turbah::accentLight * core * 0.85 * strength;
        color += turbah::accent * glow * 0.4 * strength;
    } else {
        color += lines;
    }

    // Ambient glow behind the dial as the user approaches alignment.
    float ambient = pow(proximity, 3.0) * exp(-pow(r / (dialRadius * 1.3), 2.0));
    color += turbah::accentDeep * ambient * 0.28;

    // Ripple light: accent glow on the wavefronts, and a pale sheen where the wave brightens.
    // The glow is allowed to reach a little further than the grid so rings fade out gracefully.
    float glowFade = 1.0 - smoothstep(dialRadius * 0.8, dialRadius * 3.2, r);
    color += turbah::accent * wave.glow * 0.12 * glowFade;
    color += turbah::accentLight * max(wave.light, 0.0) * 0.05 * glowFade;

    color += (turbah::hash12(position) - 0.5) / 255.0;
    return half4(half3(max(color, 0.0)), 1.0);
}

/// Applies the same ripple as `compassField` to a layer (the dial), so the dial and the
/// background move as one surface. The wave is centred on the layer's bounds.
[[ stitchable ]] half4 rippleLayer(
    float2 position,
    SwiftUI::Layer layer,
    float4 bounds,
    float rippleAge,
    float rippleStyle,
    float dialRadius,
    float strength
) {
    float2 center = bounds.xy + bounds.zw * 0.5;
    float2 p = position - center;
    float r = length(p);
    float2 radial = r > 0.0001 ? p / r : float2(0.0);
    ripple::Sample wave = ripple::sample(int(rippleStyle), r, rippleAge, dialRadius);

    float displacement = wave.displacement * strength;
    half4 color = layer.sample(position - radial * displacement);
    if (wave.chroma > 0.0) {
        half4 red = layer.sample(position - radial * displacement * (1.0 - wave.chroma));
        half4 blue = layer.sample(position - radial * displacement * (1.0 + wave.chroma));
        color = half4(red.r, color.g, blue.b, max(color.a, max(red.a, blue.a)));
    }
    // Lighten or darken with the wave (premultiplied, so scale by alpha), plus accent glow.
    color.rgb += half3(0.3 * wave.light * strength) * color.a;
    color.rgb += half3(turbah::accent * wave.glow * 0.25 * strength) * color.a;
    // Colours are premultiplied: a channel brighter than alpha is invalid and renders as
    // garbage (rainbow stripes), so clamp.
    color.rgb = clamp(color.rgb, half3(0.0), half3(color.a));
    return color;
}
