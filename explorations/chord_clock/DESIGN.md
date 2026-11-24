# Frozen chord-clock pilot

Date frozen: 2026-11-24  
Branch: `explore/chord-clock-20261124`  
Publication state: private; no push or release

## Question

Does a material point initialized at the midpoint of the phase-modulated Path 22
carrier encounter a later carrier-normal vorticity section whose normalized
shape returns after the local vorticity direction has first reversed?

## Numerical body

- exact committed `path22_music` construction;
- periodic domain `[0,2*pi)^3`;
- resolution `64^3` only;
- viscosity `nu = 0.01`;
- body force `f = 0`;
- evolution interval `0 <= t <= 0.5`;
- output times `0, 0.0025, ..., 0.5`;
- existing RK2 spectral update and CFL rule, with every step shortened to land
  on the next declared output.

No resolution, viscosity, output cadence, section size, or event definition may
change after the result is seen.

## Material center and transported frame

The material center begins at `curve(L/2)`. Each solver step advances it with
the same explicit midpoint/RK2 structure as the velocity field:

1. interpolate velocity at the current center;
2. form the RK2 midpoint field and midpoint center;
3. interpolate midpoint velocity and take the full center step;
4. wrap the center periodically into the box.

At every output, the interpolated local vorticity direction defines the signed
tangent `T(t)`. The initial normal is the least-aligned Cartesian axis projected
off `T(0)`. Each later normal is the prior normal projected off the new tangent
and normalized; the second normal is `T cross N1`. A deterministic fallback uses
the prior second normal, then the least-aligned Cartesian axis, if projection is
degenerate.

Signed orientation is

`orientation(t) = dot(T(t), T(0))`.

## Carrier-normal section

At every output, sample `|omega|` on a `51 x 51` grid in the transported
`(N1,N2)` plane, centered on the material point, over
`[-0.8,0.8] x [-0.8,0.8]`.

For section `W(t)` record:

- normalized density `Q(t) = W(t) / sum(W(t))`;
- relative shape distance
  `||Q(t)-Q(0)||_2 / ||Q(0)||_2`;
- shape cosine with `Q(0)`;
- unnormalized integral amplitude and peak;
- weighted centroid in `(N1,N2)`;
- square roots of the ordered covariance eigenvalues;
- tangent and transported-frame orientation diagnostics.

## Dense annular profile

Sample `|omega|` at 128 equally spaced angles on radius `0.22` in the same
normal plane. Record profile cosine, L2 amplitude ratio, and

`retention = max(0, cosine) * min(1, amplitude_ratio)`.

## Field diagnostics

At every output record resolved energy, normalized divergence, and the WRB-NU1
spectral-tail fraction:

`sum(spec[mask and |k| >= 0.8*(N/3)]) / sum(spec)`.

The WRB-NU1 continuum gate is `tail_fraction <= 0.005`. This pilot remains
`unresolved_for_continuum` when that gate fails, regardless of its section
geometry.

## Frozen candidate event

After the first nonempty interval with `orientation < 0`, the candidate event is
the first interior output `i` satisfying all of:

1. `orientation[i] > 0`;
2. `distance[i] < distance[i-1]`;
3. `distance[i] <= distance[i+1]`.

The first such output is accepted once. If none exists, the event is `none`.
No smoothing, interpolation of the event time, alternative minimum, or threshold
retuning is permitted.

## Outputs

- full metrics TSV;
- tangent/frame TSV;
- dense annular-profile TSV;
- exact `t=0` plane and candidate-event plane TSV (empty candidate file if no
  event exists);
- compact receipt with event, clock, scale, tail, and runtime metrics;
- journal-style section/clock/scale figure.

