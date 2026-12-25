// Ruin shader: how paint, concrete and metal age. Each function adds one layer to `color`; Ruin.hlsl calls them in order.

struct Weather
{
    float age;            // overgrowth 0..1
    float grime;          // age * the material's grime setting
    float car;            // 1 for vehicles
    float upright;        // 1 on walls, 0 on floors and roofs
    float2 wallUV;        // metres along and up the wall
    float3 pos, normal;   // where the pattern is painted (not where the object is now)
    float4 big, mid;      // triplanar noise, coarse and medium
};

Weather GetWeather(Varyings i, float4 big, float4 mid)
{
    Weather w;
    w.age = _Overgrowth;
    w.grime = _Grime * w.age;
    w.car = step(0.5, _Rust);
    w.pos = i.patternPos;
    w.normal = normalize(i.patternNormal);
    w.upright = saturate(1 - abs(w.normal.y) * 1.6);
    w.wallUV = abs(w.normal.x) > abs(w.normal.z) ? w.pos.zy : w.pos.xy;
    w.big = big;
    w.mid = mid;
    return w;
}

float Luma(float3 color) { return dot(color, float3(0.3, 0.6, 0.1)); }

// Car paint goes chalky and grey
void FadeCarPaint(inout float3 color, Weather w)
{
    if (_Rust > 0.5) color = lerp(color, Luma(color) * 0.8 + float3(0.16, 0.17, 0.17), 0.60 * w.age);
}

// Sun-bleached paint, then patches where it is gone and plaster shows, with a dark rim
void PeelPaint(inout float3 color, Weather w)
{
    color = lerp(color, lerp(Luma(color).xxx, float3(0.84, 0.82, 0.76), 0.25), 0.34 * w.grime);

    float amount = w.mid.g * 0.55 + w.big.r * 0.5 * w.grime + 0.04;
    float peel = smoothstep(0.60, 0.63, amount) * w.grime * w.upright * (1 - w.car);
    float rim = smoothstep(0.565, 0.60, amount) * w.grime * w.upright - peel;
    color = lerp(color, lerp(color, float3(0.88, 0.86, 0.80), 0.55), peel);
    color *= 1 - 0.32 * saturate(rim);
}

// Dark streaks where rain runs down. Returns how wet this spot gets, moss likes it.
float RainStreaks(inout float3 color, Weather w)
{
    float streak = CityNoise(float2(w.wallUV.x * 0.23, w.wallUV.y * 0.012)).g * 0.6
                 + CityNoise(float2(w.wallUV.x * 0.61, w.wallUV.y * 0.03 + 0.3)).r * 0.4;
    float run = smoothstep(0.52, 0.70, streak + (w.big.g - 0.5) * 0.35) * w.grime * w.upright;
    color = lerp(color, color * float3(0.60, 0.58, 0.53), run * 0.8);
    return run;
}

// Rust running down walls, then rust eating metal and vehicles. Returns how rusted this spot is.
float Rust(inout float3 color, Weather w, bool metal, float height)
{
    float drip = CityNoise(float2(w.wallUV.x * 0.41 + 0.6, w.wallUV.y * 0.018 + 0.2)).g * 0.8 + (w.big.r - 0.4) * 0.35;
    float run = smoothstep(0.66, 0.74, drip) * w.grime * w.upright;
    color = lerp(color, float3(0.60, 0.33, 0.17), run * 0.55);

    float strength = metal ? 0.9 : _Rust;
    float spread = metal ? 0.20 : 0.10 - 0.16 * saturate(height - 0.5); // vehicles rust from the bottom up
    float pattern = w.mid.r * 0.5 + w.big.g * 0.35 + w.mid.g * 0.25 - 0.06 + spread * w.age;
    float rust = smoothstep(lerp(0.50, 0.46, w.car), lerp(0.56, 0.66, w.car), pattern) * strength * w.age;

    float3 bright = lerp(float3(0.74, 0.40, 0.18), float3(0.52, 0.29, 0.17), w.car);
    float3 rustColor = lerp(float3(0.34, 0.17, 0.11), bright, smoothstep(0.3, 0.7, w.mid.g));
    color = lerp(color, rustColor, rust * (metal ? 1 : 0.8));
    return rust;
}

void Cracks(inout float3 color, Weather w)
{
    float crack = 1 - smoothstep(0.0, 0.22, TriNoise(w.pos, w.normal, 0.085).b);
    color *= 1 - 0.45 * crack * w.grime * smoothstep(0.45, 0.6, w.big.r) * w.upright * (1 - _Rust);
}

// Moss settles on whatever faces up now, and creeps up from the street. Returns how mossy this spot is.
float Moss(inout float3 color, Weather w, float3 normal, float height, float wet)
{
    float up = saturate(normal.y);
    float foot = exp(-max(height, 0) * 0.16) * (1 - 0.95 * _Rust);
    float amount = up * lerp(0.62, 0.50, _Rust) + foot * 0.26
                 + (w.big.g - 0.5) * 0.62 + (w.mid.g - 0.5) * 0.36
                 + wet * 0.10 - (1 - w.age) * 1.35 + (_Moss - 1) * 0.6;
    amount -= w.car * 0.10 + _Chunk * 0.36;

    float moss = smoothstep(0.30, lerp(0.345, 0.42, w.car), amount);
    float rim = smoothstep(0.24, 0.30, amount) - moss;
    color *= 1 - 0.28 * saturate(rim);

    float tone = smoothstep(0.32, 0.68, w.mid.r * 0.6 + w.mid.g * 0.4 + up * 0.12);
    color = lerp(color, lerp(float3(0.16, 0.30, 0.09), float3(0.45, 0.60, 0.17), tone), moss * 0.94);
    return moss;
}
