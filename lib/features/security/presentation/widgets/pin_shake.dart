import 'dart:math' as math;

/// Horizontal pixel offset for the shake: four fast oscillations, exponentially
/// damped, forced to exactly zero at t=1 so a repeat can restart cleanly.
double pinShakeOffset(double t) =>
    math.sin(t * math.pi * 8) * math.exp(-5 * t) * (1 - t) * 14;
