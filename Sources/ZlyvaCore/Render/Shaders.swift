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

    fragment float4 compositeFragment(ScreenVertex in [[stage_in]], texture2d<float> scene [[texture(0)]]) {
        constexpr sampler smooth(filter::linear);
        return float4(toneMap(scene.sample(smooth, in.uv).rgb), 1);
    }
    """
}
