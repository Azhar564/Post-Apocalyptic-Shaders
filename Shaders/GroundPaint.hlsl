// Where the road markings and the meadow are, seen from above. Positions are world xz in metres.
// Ground and Grass both use this, so blades match the soil they grow from.

// 1 on white stripes along a line, 0 between them
float Stripes(float position, float period) { return step(frac(position / period), 0.5); }

// White paint of the demo's crossing. The avenue runs along z, the side street along x.
float RoadPaint(float2 p)
{
    float2 a = abs(p);
    float paint = 0;

    // Zebra crossings over the avenue and the side street
    if (a.x < 12.5 && a.y > 15.5 && a.y < 20.5) paint = Stripes(p.x, 1.1);
    if (a.y < 12.5 && a.x > 15.0 && a.x < 18.5) paint = Stripes(p.y, 1.1);

    // Two diagonal crossings in the middle
    float2 diagonal = float2(p.x + p.y, p.x - p.y) * 0.7071;
    if (abs(diagonal.y) < 2.6 && abs(diagonal.x) < 16) paint = max(paint, Stripes(diagonal.x, 1.1));
    if (abs(diagonal.x) < 2.6 && abs(diagonal.y) < 16) paint = max(paint, Stripes(diagonal.y, 1.1));

    // Avenue: double centre line and dashed lanes. Side street: dashed centre line. Then the stop lines.
    if (a.y > 23 && a.x < 0.28 && a.x > 0.10) paint = 1;
    if (a.y > 23 && abs(a.x - 6.2) < 0.08) paint = Stripes(p.y, 7);
    if (a.x > 23 && a.y < 0.10) paint = Stripes(p.x, 7);
    if (a.y > 21.4 && a.y < 21.9 && a.x < 12.5) paint = 1;
    return paint;
}

// 0..1, how grassy this spot ends up. The sidewalks get a little more than the road.
float GrassAmount(float2 p)
{
    float large = CityNoiseLod(p * 0.021 + 0.37).r, small = CityNoiseLod(p * 0.083).g;
    float sidewalk = smoothstep(7, 15, abs(p.x)) * 0.20;
    return saturate((large * 0.75 + small * 0.35 + sidewalk - 0.36) * 2.2);
}

// Dark green to light green in large patches, with some dry yellow spots
float3 GrassColor(float2 p)
{
    float patch = CityNoiseLod(p * 0.034 + 0.7).r, dry = CityNoiseLod(p * 0.12 + 0.2).g;
    float3 green = lerp(float3(0.20, 0.40, 0.11), float3(0.42, 0.60, 0.15), smoothstep(0.28, 0.72, patch));
    return lerp(green, float3(0.62, 0.68, 0.22), smoothstep(0.62, 0.90, dry) * 0.55);
}
