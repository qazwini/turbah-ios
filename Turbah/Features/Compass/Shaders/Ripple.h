//
//  Ripple.h
//  Turbah
//
//  The alignment ripple: a soft band of light that sweeps out from the dial and lights the grid.
//
//  It's a pure function of (distance from the dial centre, age), so the background field and the
//  dial's layer effect compute identical values and move as one surface.
//

#ifndef Ripple_h
#define Ripple_h

#include <metal_stdlib>
using namespace metal;

namespace ripple {

/// What the ripple does at one point.
struct Sample {
    /// Signed brightness change, roughly −1…1.
    float light;
    /// Additive accent-coloured glow, 0…1.
    float glow;
};

/// The ripple at distance `r` from the dial's centre, `age` seconds after alignment (negative for
/// no ripple).
inline Sample sample(float r, float age, float dialRadius) {
    if (age < 0.0 || age > 2.2) return Sample { 0.0, 0.0 };
    // Leaves the dial's rim and eases out to about 260 pt beyond it while it fades: a slow, calm
    // ring (about 1.5 s) rather than a flash.
    float front = dialRadius + 260.0 * (1.0 - exp(-age * 1.1));
    float x = (r - front) / 55.0;
    float band = exp(-x * x);
    float fade = smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.6, 1.9, age));
    // A faint afterglow inside the ring.
    float inside = smoothstep(front + 40.0, front - 200.0, r) * 0.08 * fade;
    // A gentle swell of light behind the dial, rising rather than popping on.
    float bloom = smoothstep(0.0, 0.3, age) * exp(-age * 2.2) * exp(-pow(r / dialRadius, 2.0)) * 0.35;
    return Sample { band * fade * 0.9, band * fade * 1.3 + inside + bloom };
}

} // namespace ripple

#endif /* Ripple_h */
