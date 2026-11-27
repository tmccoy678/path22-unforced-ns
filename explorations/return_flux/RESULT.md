# Path 22 local return-flux result

The deterministic `64^3`, zero-body-force, divergence-free initial condition
was reconstructed from the preserved Path 22 source.  The local frame was not
tied to the global coordinate axes:

- the mean tangent of return samples 1176 and 1376 is the first base axis;
- their separation, orthogonalized against that tangent, is the local normal;
- the cross-product completes a right-handed frame.

The two returning branches are nearly parallel (`t_A dot t_C =
0.9999886504`).  The local normal is `(0.4830750, -0.0689740, 0.8728580)`, so
the measured return separation does carry a large global-z component while
remaining a locally defined direction.

## Closed-volume balance

Five nested boxes of half-extent `0.12, 0.18, 0.24, 0.32, 0.48` were sampled
on all six faces.  Net outward flux divided by total absolute face flux ranges
from `0.000109043` to `0.00104216`.  The field's spectral normalized
divergence is `4.49617e-17`.

This is a numerically closed local through-flow.  It is not a stagnant region:
large signed face fluxes cancel through the opposite and side faces.

## Strong lobe and broad return

On the central plane at extent `0.48`:

- strong normal peak: `94.7415`;
- opposite-sign peak: `18.8940` (`5.014x` lighter);
- opposite-sign area / strong-sign area: `2.23539`;
- opposite-sign flux / strong-sign flux: `0.594855`.

Thus the measured body has the proposed anatomy: a narrow strong normal lobe
and a broader, lighter opposite-sign return.  The plane alone is not perfectly
balanced; the remaining flux closes through the side faces.

## Reciprocal z faces

At half-extent `0.12`, the directly reflected top and bottom outward-flux maps
have:

- signed cosine: `-0.988451`;
- absolute-value cosine: `0.989269`;
- bottom/top L2 amplitude ratio: `0.590973`.

The two faces therefore locate almost the same spatial footprint with opposite
outward sign.  This is one coherent channel crossing the cube, viewed through
the two handed face normals, rather than two independent outward jets.

## Leray pressure

The pressure scalar implicit in the nonlinear Leray projection was recovered
spectrally as

`p = q - |u|^2/2`, where `grad(q)` is the gradient removed from
`u cross vorticity`.  Its pressure-Poisson relative residual is
`2.94070e-16`.

At return samples 1176 and 1376:

- pressure: `-1656.9253` and `-1673.3238`;
- local-normal pressure gradient: `+2678.5247` and `-371.5526`.

The returning branches therefore occupy nearly the same low-pressure basin
while the normal pressure-gradient direction reverses.  On the two tight cube
faces, the demeaned pressure maps have correlation `-0.883525`; its magnitude
reaches `0.900403` at extent `0.24`.  Pressure thus carries a reciprocal
opposition across the same node where the velocity-flux footprints coincide.

## Boundary

This experiment measures velocity flux in the finite unforced
Navier--Stokes realization at its initial condition and reconstructs the
mean-zero pressure chosen by its periodic Leray projection.  It does not yet
track the pressure cube through the later evolution times or assign an
absolute material pressure gauge.

Reproduce with `Rscript explorations/return_flux/analyze_return_flux.R`.
The complete plane, face, box, branch, and receipt tables are in `output/`.
