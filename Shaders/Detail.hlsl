// Distance detail for plants. Far from the camera most cards (or blades) shrink away and the rest grow to fill the gaps.
// Once a card has shrunk to nothing, an LOD Group swaps in a mesh without it, so the swap is never seen.
// The LOD meshes were cut with the same numbers: 40% of the cards are left after `mid`, 15% after `far`.
#define KEEP_MID 0.40
#define KEEP_FAR 0.15

float _DetailScale; // camera zoom and Quality > LOD Bias (CityMood.cs)

float Shrink(float t, float order) { return 1 - smoothstep(0, 1, saturate((t * 1.3 - order) / 0.3)); }

// x: how much of this card is left 0..1, y: how much bigger the remaining ones get
// mid, far: distances (m) over which each step happens
float2 Detail(float random, float distance, float2 mid, float2 far, float growMid, float growFar)
{
    float rank = frac(random * 57.0);
    float a = saturate((distance - mid.x) / (mid.y - mid.x)), b = saturate((distance - far.x) / (far.y - far.x));
    float left = 1;
    if (rank > KEEP_MID) left = Shrink(a, (rank - KEEP_MID) / (1 - KEEP_MID));
    else if (rank > KEEP_FAR) left = Shrink(b, (rank - KEEP_FAR) / (KEEP_MID - KEEP_FAR));
    return float2(left, lerp(1, growMid, a) * lerp(1, growFar, b));
}
