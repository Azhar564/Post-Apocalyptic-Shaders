// Ruin shader: window panes that reflect the sky, get dirty and shatter.

// Cuts broken glass away. Shards stay near the frame.
void ClipGlass(Varyings i)
{
    if (!IsGlass(i.color.a)) return;

    // A seed above 1.5 means the pane belongs to a piece of wall that falls: it goes when the wall goes
    if (i.fate.y > 1.5) { clip(i.fate.x - _Overgrowth); return; }

    float4 cells = CityNoise(i.uv * 0.32 + i.fate.y * 7.3);
    float edge = min(min(i.uv.x, 1 - i.uv.x), min(i.uv.y, 1 - i.uv.y));
    float gone = saturate((_Overgrowth - i.fate.x) * 7);
    clip(cells.a * 0.6 + (0.5 - edge) * 0.75 - gone * 0.93 + 0.001);
}

float3 ShadeGlass(Varyings i, float3 normal, float3 view, float4 big, float4 mid, float shadow, float ao)
{
    float3 p = i.positionWS;

    // Every pane is slightly bent, so reflections break up from window to window
    float bend = (CityNoise(p.xz * 0.05 + p.y * 0.07).g - 0.5) * 0.10 + (i.fate.y - 0.5) * 0.05;
    float3 r = reflect(-view, normalize(normal + bend));
    r.y = abs(r.y) * 0.8 + 0.06;

    float clouds = smoothstep(0.45, 0.6, CityNoise(r.xz / (r.y + 0.35) * 0.23 + 0.1).r);
    float3 sky = SkyGradient(r) * (0.72 + 0.28 * clouds);
    float fresnel = 0.38 + 0.62 * pow(1 - saturate(dot(normal, view)), 3);
    float3 inside = float3(0.10, 0.19, 0.24) * (0.7 + 0.5 * i.uv.y);
    float3 color = lerp(inside, sky, fresnel * 0.85);

    // Dirt and algae collect at the bottom of the pane
    float dirt = smoothstep(0.42, 0.62, mid.r * 0.55 + big.g * 0.3 + (0.35 - i.uv.y) * 0.5) * _Overgrowth;
    float3 dirtColor = lerp(float3(0.50, 0.53, 0.45), float3(0.29, 0.42, 0.20), mid.g);
    float3 dirtLight = _SkyFill + _MainLightColor.rgb * 0.4 * shadow;
    color = lerp(color, dirtColor * dirtLight, dirt * 0.75);

    return color * lerp(0.7, 1, ao);
}
