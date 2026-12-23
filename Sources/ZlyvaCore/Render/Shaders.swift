/// Shader source, compiled at run time because the Metal Toolchain is optional
/// in Xcode and resource bundles are awkward inside the screen saver host.
enum Shaders {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Instance { float3 position; float width; uint glyph; float brightness; float head; };
    struct Uniforms { float4 headColor; float4 tailColor; float aspect; float cellAspect; float headIntensity; float glow; uint2 atlasCells; };

    struct GlyphVertex {
        float4 position [[position]];
        float2 uv;
        float3 color [[flat]];
    };

    vertex GlyphVertex glyphVertex(uint vertexID [[vertex_id]], uint instanceID [[instance_id]],
                                   const device Instance *instances [[buffer(0)]],
                                   constant Uniforms &u [[buffer(1)]]) {
        Instance g = instances[instanceID];
        float2 corner = float2(vertexID & 1, vertexID >> 1);
        float2 world = g.position.xy + (corner - 0.5) * float2(g.width, g.width * u.cellAspect);
        GlyphVertex out;
        out.position = float4(world.x * 2 / u.aspect, world.y * 2, 0, g.position.z);
        float2 cell = float2(g.glyph % u.atlasCells.x, g.glyph / u.atlasCells.x);
        out.uv = (cell + float2(corner.x, 1 - corner.y)) / float2(u.atlasCells);
        float intensity = g.brightness * mix(1.0, u.headIntensity, g.head);
        out.color = mix(u.tailColor.rgb, u.headColor.rgb, g.head) * intensity;
        return out;
    }

    fragment float4 glyphFragment(GlyphVertex in [[stage_in]], texture2d<float> atlas [[texture(0)]]) {
        constexpr sampler smooth(filter::linear, mip_filter::linear);
        float distance = atlas.sample(smooth, in.uv).r - 128.0 / 255.0;
        float edge = max(fwidth(distance), 0.002) * 0.7;
        return float4(in.color * smoothstep(-edge, edge, distance), 1);
    }

    struct ScreenVertex { float4 position [[position]]; float2 uv; };

    vertex ScreenVertex screenVertex(uint vertexID [[vertex_id]]) {
        float2 uv = float2((vertexID << 1) & 2, vertexID & 2);
        return { float4(uv * float2(2, -2) + float2(-1, 1), 0, 1), uv };
    }

    // Compresses the brightest channel and scales the rest with it, so bright
    // colours keep their hue. A little white is mixed in only far above 1.
    float3 toneMap(float3 color) {
        float peak = max(max(color.r, color.g), max(color.b, 1e-5));
        float mapped = 1 - exp(-peak);
        float3 scaled = color / peak * mapped;
        return mix(scaled, float3(mapped), 0.25 * smoothstep(3.0, 12.0, peak));
    }

    // Averages a 4x4 block with four samples between pixels.
    fragment float4 shrinkFragment(ScreenVertex in [[stage_in]], texture2d<float> source [[texture(0)]]) {
        constexpr sampler smooth(filter::linear, address::clamp_to_edge);
        float2 step = 1.0 / float2(source.get_width(), source.get_height());
        float3 sum = source.sample(smooth, in.uv + step * float2(-1, -1)).rgb + source.sample(smooth, in.uv + step * float2(1, -1)).rgb
                   + source.sample(smooth, in.uv + step * float2(-1, 1)).rgb + source.sample(smooth, in.uv + step * float2(1, 1)).rgb;
        return float4(sum / 4, 1);
    }

    // Enlarges the coarser glow with a 3x3 tent and adds this level's own share.
    fragment float4 growFragment(ScreenVertex in [[stage_in]],
                                 texture2d<float> level [[texture(0)]], texture2d<float> coarser [[texture(1)]],
                                 constant float2 &weights [[buffer(0)]]) {
        constexpr sampler smooth(filter::linear, address::clamp_to_edge);
        float2 step = 1.0 / float2(coarser.get_width(), coarser.get_height());
        float3 sum = 0;
        for (int y = -1; y <= 1; y++) {
            for (int x = -1; x <= 1; x++) {
                sum += coarser.sample(smooth, in.uv + step * float2(x, y)).rgb * float((2 - abs(x)) * (2 - abs(y)));
            }
        }
        return float4(level.sample(smooth, in.uv).rgb * weights.x + sum / 16 * weights.y, 1);
    }

    float noise(float2 pixel) {
        return fract(52.9829189 * fract(dot(pixel, float2(0.06711056, 0.00583715))));
    }

    // The glass of an old monitor: slight bulge, dark corners, faint scanlines.
    fragment float4 compositeFragment(ScreenVertex in [[stage_in]],
                                      texture2d<float> scene [[texture(0)]], texture2d<float> bloom [[texture(1)]],
                                      constant Uniforms &u [[buffer(0)]]) {
        constexpr sampler smooth(filter::linear, address::clamp_to_edge);
        constexpr float bulge = 0.04, lines = 480;
        float2 centred = in.uv - 0.5;
        float radius = dot(centred, centred);
        float2 uv = centred * (1 + bulge * radius) / (1 + bulge * 0.25) + 0.5;

        float3 color = toneMap(scene.sample(smooth, uv).rgb + bloom.sample(smooth, uv).rgb * u.glow);

        float pixelsPerLine = float(scene.get_height()) / lines;
        float depth = 0.06 * smoothstep(2.0, 4.0, pixelsPerLine);
        color *= 1 - depth * (0.5 - 0.5 * cos(uv.y * lines * 2 * M_PI_F));
        color *= 1 - 0.5 * radius;

        float2 inside = (0.5 - abs(uv - 0.5)) * float2(scene.get_width(), scene.get_height());
        color *= saturate(inside.x + 0.5) * saturate(inside.y + 0.5);

        // Half a step of noise in display values hides banding in the dark glow.
        float3 slope = max(float3(1 / 12.92), 2.2 * pow(color, 0.545));
        color += (noise(in.position.xy) - 0.5) / 255 * slope;
        return float4(max(color, 0), 1);
    }
    """
}
