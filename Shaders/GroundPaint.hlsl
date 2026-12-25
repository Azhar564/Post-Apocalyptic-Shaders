// Asphalt, road paint, moss and soil. Shared so grass roots match the ground they grow from.
float RoadPaint(float2 p)
{
    float2 a = abs(p); float w = 0;
    if (a.x < 12.5 && a.y > 15.5 && a.y < 20.5) w = step(frac(p.x / 1.1), 0.5);        // crossings over the avenue
    if (a.y < 12.5 && a.x > 15.0 && a.x < 18.5) w = step(frac(p.y / 1.1), 0.5);        // crossings over the side street
    float2 d = float2(p.x + p.y, p.x - p.y) * 0.7071;                                  // diagonal scramble
    if (abs(d.y) < 2.6 && abs(d.x) < 16) w = max(w, step(frac(d.x / 1.1), 0.5));
    if (abs(d.x) < 2.6 && abs(d.y) < 16) w = max(w, step(frac(d.y / 1.1), 0.5));
    if (a.y > 23 && a.x < 0.28 && a.x > 0.10) w = 1;                                    // centre lines and lanes
    if (a.y > 23 && abs(a.x - 6.2) < 0.08) w = step(frac(p.y / 7), 0.5);
    if (a.x > 23 && a.y < 0.10) w = step(frac(p.x / 7), 0.5);
    if (a.y > 21.4 && a.y < 21.9 && a.x < 12.5) w = 1;
    return w;
}
float GrassAmount(float2 p) // 0..1, how grassy this spot ends up
{
    float n = CityNoiseLod(p * 0.021 + 0.37).r, m = CityNoiseLod(p * 0.083).g;
    float edge = smoothstep(7, 15, abs(p.x)) * 0.20;
    return saturate((n * 0.75 + m * 0.35 + edge - 0.36) * 2.2);
}
float3 GrassColor(float2 p)
{
    float n = CityNoiseLod(p * 0.034 + 0.7).r, m = CityNoiseLod(p * 0.12 + 0.2).g;
    float3 c = lerp(float3(0.20, 0.40, 0.11), float3(0.42, 0.60, 0.15), smoothstep(0.28, 0.72, n));
    return lerp(c, float3(0.62, 0.68, 0.22), smoothstep(0.62, 0.90, m) * 0.55);
}
