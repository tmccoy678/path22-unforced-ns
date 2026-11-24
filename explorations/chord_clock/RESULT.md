# Result: one-way reorganization, no frozen chord return

The single frozen `64^3`, `nu=0.01`, `f=0` pilot completed 201 outputs from
`t=0` through `t=0.5` in 434.602 seconds.

## Event result

The local vorticity tangent first became negative relative to its initial
direction at `t=0.13`. It reached its most negative orientation,
`-0.9698714984`, at `t=0.3625` and ended at `-0.3821005130`.

No positive-orientation output occurred after the first negative interval.
Therefore the predeclared candidate event—the first positive-orientation local
minimum of normalized section distance after that interval—is `none`.

The closest normalized shape encountered after the sign change occurred at
`t=0.175`, with distance `0.4482260744` and cosine `0.9044265325`, while the
tangent orientation remained negative at `-0.2430031586`. It is retained as a
descriptive near-shape, not promoted to the frozen return event.

## Clock and scale

Across the declared output clock:

- output-sampled material-center path length: `15.0293812458`;
- net unwrapped displacement: `14.5429108104`;
- accumulated output-to-output tangent turn: `6.5033155124` radians;
- accumulated transported-normal turn: `1.9153145257` radians;
- minimum frame determinant: `0.9999999999999998`;
- minimum prior-normal overlap: `0.9958583339`.

At `t=0.5`:

- section distance / cosine: `0.5459863302` / `0.8419521487`;
- amplitude ratio: `0.3576702340`;
- major/minor width ratios: `1.1847209779` / `1.3937323738`;
- annular retention: `0.4201682225`;
- resolved energy: `0.2017474104`.

The section therefore loses amplitude while broadening and retaining a
recognizable normalized profile. Within this finite computation, that is a
forward dissipative reorganization rather than a recovered chord orientation.

## Resolution boundary

The spectral-tail fraction crossed the frozen `0.005` gate at the first
positive output, `t=0.0025`, peaked at `0.2810732682` at `t=0.315`, and ended at
`0.2222470636`. The pilot status is `unresolved_for_continuum`.

The appropriate literature analogy is forward organization: restricted
forward self-similar Navier–Stokes classes and dissipative Oseen-type attractor
behavior provide closer conceptual neighbors than backward blow-up profiles.
The known obstruction to nonzero finite-`L3` backward Leray profiles reinforces
that direction of interpretation. This pilot establishes no membership in any
of those analytic classes.

## Files

- `output/metrics.tsv`: all field, clock, section, scale, and tail diagnostics;
- `output/frames.tsv`: tangent and transported normal frames;
- `output/annular_profiles.tsv`: all 25,728 dense annular samples;
- `output/planes/t0.tsv`: initial carrier-normal plane;
- `output/planes/candidate_return.tsv`: header only, recording event `none`;
- `output/receipt.txt`: frozen compact outcome;
- `paper/Path22_Chord_Clock_N64_Pilot.*`: journal figure.

