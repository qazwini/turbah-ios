//
//  RippleStyles.h
//  Turbah
//
//  The alignment ripple, in several styles. TEMPORARY: the style picker exists so they can be
//  compared on device; once one is chosen, delete the rest along with `RippleStyle.swift`.
//
//  Every style is a pure function of (distance from the dial centre, age), so the background
//  field and the dial's layer effect compute identical values and move as one surface.
//

#ifndef RippleStyles_h
#define RippleStyles_h

#include <metal_stdlib>
using namespace metal;

namespace ripple {

/// Must match `RippleStyle` in Swift.
enum Style : int {
    none = 0,
    original = 1,
    drop = 2,
    apple = 3,
    pond = 4,
    shockwave = 5,
    halo = 6,
    sonar = 7,
};

/// What a ripple does at one point.
struct Sample {
    /// Radial offset (points) of where to sample: positive samples closer to the centre.
    float displacement;
    /// Signed brightness change, roughly −1…1 (Apple-style lighten/darken).
    float light;
    /// Additive accent-coloured glow, 0…1.
    float glow;
    /// Fraction by which the red and blue channels' displacement differs (prismatic fringe).
    float chroma;
};

constant float tau = 6.2831853;

inline Sample empty() {
    return Sample { 0.0, 0.0, 0.0, 0.0 };
}

// MARK: - Original: one travelling sine packet.

inline Sample originalRipple(float r, float age) {
    if (age > 3.5) return empty();
    float x = (r - age * 540.0) / 70.0;
    float envelope = exp(-x * x) * exp(-age * 1.3) * smoothstep(0.0, 0.1, age);
    return Sample { sin(x * 4.5) * envelope * 10.0, 0.0, envelope, 0.0 };
}

// MARK: - Drop: three dispersive rings with a sheen.

inline float dropWave(float r, float age, thread float &glow) {
    glow = 0.0;
    float wave = 0.0;
    for (int ring = 0; ring < 3; ring++) {
        float t = age - float(ring) * 0.2;
        if (t <= 0.0) continue;
        float strength = ring == 0 ? 1.0 : (ring == 1 ? 0.55 : 0.3);
        float front = 1100.0 * (1.0 - exp(-t * 1.1));
        float wavelength = 44.0 + 46.0 * t;
        float d = r - front;
        float spread = d > 0.0 ? wavelength * 0.3 : wavelength * 1.5;
        float envelope = exp(-(d * d) / (spread * spread));
        float decay = exp(-t * 1.15) * smoothstep(0.0, 0.06, t) * strength;
        float oscillation = cos(d / wavelength * tau);
        wave += oscillation * envelope * decay;
        glow += max(oscillation, 0.0) * envelope * decay;
    }
    return wave;
}

inline Sample dropRipple(float r, float age, float dialRadius) {
    if (age > 4.0) return empty();
    float glow;
    float wave = dropWave(r, age, glow);
    float ignored;
    float slope = dropWave(r + 2.0, age, ignored) - dropWave(r - 2.0, age, ignored);
    float sheen = clamp(-slope * 1.6, 0.0, 1.0);
    float flash = exp(-age * 4.8) * exp(-pow(r / (dialRadius * 0.9), 2.0)) * 3.0;
    return Sample { wave * 12.0, sheen * 0.6, glow + flash, 0.25 };
}

// MARK: - Apple: the WWDC24 "Create custom visual effects with SwiftUI" ripple.
//
// Each point begins a damped oscillation when the wave reaches it (delay = distance / speed),
// so the surface keeps rippling in place behind the front, and brightens/darkens with it.

inline Sample appleRipple(float r, float age, float amplitude, float frequency, float decay, float speed, float lightAmount) {
    float t = max(0.0, age - r / speed);
    float amount = amplitude * sin(frequency * t) * exp(-decay * t);
    // Apple samples at `position + amount * n`, i.e. further from the origin for positive amounts.
    return Sample { -amount, lightAmount * amount / amplitude, 0.0, 0.0 };
}

// MARK: - Shockwave: a single sharp refracting ring with a prismatic edge.

inline Sample shockwaveRipple(float r, float age) {
    if (age > 2.5) return empty();
    float front = 1200.0 * (1.0 - exp(-age * 1.3));
    float x = (r - front) / 40.0;
    float band = exp(-x * x);
    float fade = exp(-age * 1.5) * smoothstep(0.0, 0.05, age);
    // x·e^(−x²) pushes outward on the outer edge and inward on the inner one: a lens.
    float displacement = 26.0 * x * band * fade;
    return Sample { displacement, band * fade * 0.5, band * fade * 1.4, 0.6 * band };
}

// MARK: - Halo: a soft band of light sweeps outward, lighting the grid. No distortion.

inline Sample haloRipple(float r, float age, float dialRadius) {
    if (age > 2.2) return empty();
    // Leaves the dial's rim and eases out to about 200 pt beyond it, while it fades: a slow,
    // calm ring (about 1.5 s) rather than a flash that's off screen in a quarter of a second.
    float front = dialRadius + 260.0 * (1.0 - exp(-age * 1.1));
    float x = (r - front) / 55.0;
    float band = exp(-x * x);
    float fade = smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.6, 1.9, age));
    // A faint afterglow inside the ring.
    float inside = smoothstep(front + 40.0, front - 200.0, r) * 0.08 * fade;
    // A gentle swell of light behind the dial, rising rather than popping on.
    float bloom = smoothstep(0.0, 0.3, age) * exp(-age * 2.2) * exp(-pow(r / dialRadius, 2.0)) * 0.35;
    return Sample { 0.0, band * fade * 0.9, band * fade * 1.3 + inside + bloom, 0.0 };
}

// MARK: - Sonar: three crisp, evenly spaced pings.

inline Sample sonarRipple(float r, float age) {
    Sample result = empty();
    for (int ping = 0; ping < 3; ping++) {
        float t = age - float(ping) * 0.5;
        if (t <= 0.0 || t > 2.6) continue;
        float front = t * 520.0;
        float d = r - front;
        float ring = exp(-(d * d) / 40.0);                  // ~6 pt line
        float trail = d < 0.0 ? exp(d / 60.0) : 0.0;         // faint wake behind it
        float fade = exp(-t * 1.3) * smoothstep(0.0, 0.05, t) * (1.0 - float(ping) * 0.22);
        result.glow += (ring * 2.4 + trail * 0.2) * fade;
        result.light += ring * fade * 1.5;
        result.displacement += exp(-(d * d) / 400.0) * fade * 2.5;
    }
    return result;
}

// MARK: - Dispatch

inline Sample sample(int style, float r, float age, float dialRadius) {
    if (age < 0.0) return empty();
    switch (style) {
        case original: return originalRipple(r, age);
        case drop: return dropRipple(r, age, dialRadius);
        case apple: return age > 3.0 ? empty() : appleRipple(r, age, 12.0, 15.0, 8.0, 1200.0, 0.3);
        case pond: return age > 5.0 ? empty() : appleRipple(r, age, 16.0, 7.0, 1.8, 380.0, 0.6);
        case shockwave: return shockwaveRipple(r, age);
        case halo: return haloRipple(r, age, dialRadius);
        case sonar: return sonarRipple(r, age);
        default: return empty();
    }
}

} // namespace ripple

#endif /* RippleStyles_h */
