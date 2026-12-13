// Hybrid Ocean + Interactive Shallow-Water Equations shader for Tideweave.
//
// Combines:
//   1. Vertex-displaced coastal waves and long-period offshore swell (match
//      with Crystal CPU `Ocean::WaveField` for zero-latency Rapier buoyancy)
//      with smooth coastal attenuation in shallow coves.
//   2. Sliding local 2D Shallow-Water Equations (SWE) map bound on `normalMap`
//      (R = height delta, G = nx, B = nz, A = advected Kelvin-wake seafoam)
//      with smooth edge blending into the open sea.
//   3. Optional refracted photon-splatted caustics bound on `occlusionMap`
//      (High/Ultra tiers), falling back seamlessly to procedural shallow caustics.
//   4. Beer-Lambert spectral absorption, backlit wave-crest subsurface scattering,
//      cascaded PCSS sun shadows, Schlick Fresnel + planar reflections (`base`),
//      whitecaps, shoreline contact foam, and Garnet atmospheric fog.
import garnet.lighting;
import garnet.noise;

struct OceanWaterParameters {
    [Range(0, 5)] [Label("Wave scale")] float waveScale;
    [Range(0, 10)] [Label("Foam distance")] float foamDistance;
    [Range(0, 1)] [Label("Reflection")] float reflectionStrength;
    [Range(0.2, 30)] [Label("Clarity")] float clarity;
    // xy = local SWE window origin XZ, z = window size in meters, w = enabled (0/1).
    float4 sweRegion;
    // x = Gerstner swell amplitude, y = swell speed, z = photon caustics enabled (0/1), w = choppiness.
    float4 swellParams;
    // xy = cove shelter center XZ, z = calm inner radius, w = open-sea outer radius.
    float4 shoreFocus;
    // xy = shelf center, z = radius, w = X scale (zero when omitted).
    float4 shelf;
    float4 otherShelf;
    // xy = wind direction XZ (unit), z = wind strength, w = synchronized simulation time.
    float4 windAndTime;
    // Front phase, spatial frequencies XZ and enabled flag (Ocean::Squall).
    float4 squall;
    // Active boat inverse world transform rows (world -> boat local space) for pixel-exact
    // dry-cockpit hull cutout so ocean crests & shoreline foam never clip inside the hull!
    float4 boatInvRow0;
    float4 boatInvRow1;
    float4 boatInvRow2;
    // x = halfLengthZ (3.65), y = halfWidthX (0.60), z = gunwaleTopY (1.15), w = enabled (0/1).
    float4 boatHull;
};

[[vk::binding(9, 0)]] ConstantBuffer<OceanWaterParameters> parameters;

// Coastal swell factor: calmer inside the sheltered cove, full ocean swell offshore.
float shelfDistance(float2 xz, float4 coast) {
    return length((xz - coast.xy) * float2(coast.w, 1.0)) - coast.z;
}

float oceanSwellMask(float2 xz, out float exposure) {
    float distance = parameters.shelf.w > 0.0 ? shelfDistance(xz, parameters.shelf) : 0.0;
    if (parameters.otherShelf.w > 0.0) {
        distance = min(distance, shelfDistance(xz, parameters.otherShelf));
    }
    exposure = smoothstep(22.0, 322.0, distance);
    float calmR = max(parameters.shoreFocus.z, 1.0);
    float openR = max(parameters.shoreFocus.w, calmR + 1.0);
    float d = length(xz - parameters.shoreFocus.xy);
    float t = clamp((d - calmR) / (openR - calmR), 0.0, 1.0);
    // Keep 28% gentle harbor swell near the pier, ramping up to 100% open ocean swell.
    float harbor = lerp(0.28, 1.0, t * t * (3.0 - 2.0 * t));
    float inland = lerp(0.27, 1.0, smoothstep(-40.0, 0.0, distance));
    return min(harbor, inland);
}

// Evaluates 6 coastal trains and the longer swell from Ocean::WaveField.
// Returns float4(dx, dy, dz, crestFactor) and writes surface normal into `outNormal`.
float4 evaluateGerstner(float2 xz, float time, float ampScale, float choppiness, float exposure, out float3 outNormal) {
    // Wave trains: (dirX, dirZ, wavelength, amplitude)
    const float4 waves[7] = {
        float4( 0.848,  0.530, 34.0, 0.34),
        float4( 0.423,  0.906, 22.5, 0.24),
        float4(-0.545,  0.839, 15.0, 0.16),
        float4( 0.940, -0.342, 10.5, 0.10),
        float4(-0.866,  0.500,  7.2, 0.06),
        float4( 0.259, -0.966,  4.8, 0.035),
        float4( 0.600, -0.800, 57.0, 0.33)
    };
    const float phases[7] = { 0.4, 1.9, 3.3, 0.8, 2.5, 4.7, 2.1 };

    float3 disp = float3(0.0, 0.0, 0.0);
    float3 tangentX = float3(1.0, 0.0, 0.0);
    float3 tangentZ = float3(0.0, 0.0, 1.0);
    float crest = 0.0;
    float g = 9.81;

    for (int i = 0; i < 7; i++) {
        float2 dir = waves[i].xy;
        float wl = waves[i].z;
        float k = 6.2831853 / wl;
        float c = sqrt(g / k) * max(parameters.swellParams.y, 0.1);
        float amp = waves[i].w * ampScale * (i == 6 ? exposure : 1.0);
        float q = clamp(choppiness * 0.24, 0.0, 0.42);
        float f = k * dot(dir, xz) - k * c * time + phases[i];
        float s = sin(f);
        float cs = cos(f);

        disp.x += dir.x * (q * amp * cs);
        disp.y += amp * s;
        disp.z += dir.y * (q * amp * cs);

        float wa = k * amp;
        tangentX += float3(
            -dir.x * dir.x * (q * wa * s),
             dir.x * (wa * cs),
            -dir.x * dir.y * (q * wa * s)
        );
        tangentZ += float3(
            -dir.x * dir.y * (q * wa * s),
             dir.y * (wa * cs),
            -dir.y * dir.y * (q * wa * s)
        );
        crest += max(s, 0.0) * (amp * k);
    }

    outNormal = normalize(cross(tangentZ, tangentX));
    return float4(disp, clamp(crest * 1.45, 0.0, 1.0));
}

[shader("vertex")]
Varyings oceanWaterVertex(VertexInput input, uint instance : SV_VulkanInstanceID, uint vertexId : SV_VulkanVertexID) {
    Varyings output = meshVertex(input, instance, vertexId);
    float t = parameters.windAndTime.w;
    float exposure;
    float shelter = oceanSwellMask(output.worldPosition.xz, exposure);
    float front = cos(parameters.squall.x - dot(output.worldPosition.xz, parameters.squall.yz));
    float storm = smoothstep(0.60, 0.984, front) * exposure * parameters.squall.w;
    float swellAmp = max(parameters.swellParams.x, 0.0) * max(parameters.waveScale, 0.2) * shelter * (1.0 + 0.92 * exposure + 0.55 * storm);
    float chop = clamp(parameters.swellParams.w + storm * 0.7, 0.0, 1.75);

    float3 waveNormal;
    float4 gerstner = evaluateGerstner(output.worldPosition.xz, t, swellAmp, chop, exposure, waveNormal);

    output.worldPosition += gerstner.xyz;
    // The same compressed trochoid as Ocean::Breaker. Preserve the
    // Jacobian in the normal so the sun catches the steep face.
    if (storm > 0.0) {
        float2 dir = float2(0.12, 0.992774);
        float2 side = float2(dir.y, -dir.x);
        float across = dot(side, output.worldPosition.xz);
        float2 bend = float2(0.091, 0.181) * across + float2(-0.42, 0.64) * t;
        float packet = 0.127 * across + 0.565 * t;
        float group = 0.84 + 0.16 * cos(packet);
        float f = 0.34906585 * dot(dir, output.worldPosition.xz) - 1.85 * t + dot(sin(bend), float2(0.72, 0.31));
        float a = 1.85 * storm * group;
        float s = sin(f);
        float c = cos(f);
        float stretch = 1.0 + 0.34906585 * 0.94 * a * (-s + 0.42 * (1.0 - 2.0 * s * s));
        float slope = 0.34906585 * a * c * (1.0 + 0.88 * s) / stretch;
        output.worldPosition.xz += dir * (0.94 * a * c * (1.0 + 0.42 * s));
        float profile = s + 0.22 * (2.0 * s * s - 1.0);
        float da = -1.85 * 0.16 * 0.127 * storm * sin(packet);
        float dp = dot(cos(bend), float2(0.06552, 0.05611));
        float lateral = profile * da + slope * (dp / 0.34906585 - 0.94 * c * (1.0 + 0.42 * s) * da);
        float2 gradient = dir * slope + side * lateral;
        output.worldPosition.y += a * profile;
        waveNormal = normalize(waveNormal - float3(gradient.x, 0.0, gradient.y) * waveNormal.y);
        gerstner.w = max(gerstner.w, storm * group * smoothstep(0.49, 0.97, s));
    }
    float sweDisp = 0.0;
    if (parameters.sweRegion.w > 0.5 && parameters.sweRegion.z > 0.01) {
        float2 sweUV = (output.worldPosition.xz - parameters.sweRegion.xy) / parameters.sweRegion.z;
        float2 edge = min(sweUV, 1.0 - sweUV);
        float sweFade = smoothstep(0.01, 0.14, min(edge.x, edge.y));
        if (sweFade > 0.001) {
            float4 sweTex = normalMap.SampleLevel(clamp(sweUV, float2(0.002), float2(0.998)), 0.0);
            sweDisp = (sweTex.r * 2.0 - 1.0) * 0.36 * sweFade;
            output.worldPosition.y += sweDisp;
        }
    }

    // Physical 3D hull-surface parting in vertex space (now backed by ~24cm dense LOD quads
    // centered on the boat!): even macro Gerstner crests physically bend underneath the submerged
    // hull keel and mound slightly around the exterior waterline planks instead of clipping through!
    float hullCrestBoost = 0.0;
    if (parameters.boatHull.w > 0.5) {
        float4 wp4 = float4(output.worldPosition, 1.0);
        float3 lp = float3(
            dot(parameters.boatInvRow0, wp4),
            dot(parameters.boatInvRow1, wp4),
            dot(parameters.boatInvRow2, wp4)
        );
        float halfLen = max(parameters.boatHull.x, 0.5);
        float halfWid = max(parameters.boatHull.y, 0.1);
        float topY = parameters.boatHull.z;
        float absZ = abs(lp.z);

        // Main canoe hull parting: depress vertices inside the hull below the keel,
        // and add a subtle displaced water wall hugging the outside planks.
        if (absZ < halfLen + 1.35 && abs(lp.x) < halfWid + 1.65 && lp.y > -0.45 && lp.y < topY + 0.75) {
            float tz = clamp(absZ / halfLen, 0.0, 1.0);
            float canoeW = halfWid * pow(max(1.0 - tz * tz, 0.0), 0.42);
            float insideX = 1.0 - smoothstep(canoeW * 0.72, canoeW + 0.16, abs(lp.x));
            float insideZ = 1.0 - smoothstep(halfLen * 0.85, halfLen + 0.16, absZ);
            float insideMask = insideX * insideZ;
            if (insideMask > 0.001) {
                float excessAboveKeel = max(lp.y + 0.08, 0.0);
                output.worldPosition.y -= excessAboveKeel * insideMask;
            } else {
                float outDist = max(abs(lp.x) - canoeW, max(absZ - halfLen, 0.0));
                float collar = exp(-pow(outDist / 0.65, 2.0)) * (1.0 - smoothstep(halfLen * 0.85, halfLen + 1.25, absZ));
                float bowWeight = lerp(0.55, 1.25, clamp((-lp.z + halfLen) / (2.0 * halfLen), 0.0, 1.0));
                float lift = 0.045 * collar * bowWeight * smoothstep(-0.35, 0.15, lp.y);
                output.worldPosition.y += lift;
                hullCrestBoost = collar * 0.14;
                float sideSign = lp.x >= 0.0 ? 1.0 : -1.0;
                float2 outXZ = float2(parameters.boatInvRow0.x, parameters.boatInvRow0.z) * sideSign;
                waveNormal = normalize(waveNormal + float3(outXZ.x, 0.0, outXZ.y) * (0.12 * collar));
            }
        }

        // Twin bamboo outriggers (katig at local X = +/-2.30, |Z| <= 2.25) physical parting.
        float outDistX = abs(abs(lp.x) - 2.30);
        if (outDistX < 0.30 && absZ < 2.35 && lp.y > -0.25 && lp.y < 0.55) {
            float kMask = (1.0 - smoothstep(0.10, 0.26, outDistX)) * (1.0 - smoothstep(1.95, 2.30, absZ));
            output.worldPosition.y -= max(lp.y + 0.02, 0.0) * kMask * 0.85;
        }
    }

    output.worldNormal = waveNormal;
    // Pass Gerstner crest intensity through vertexColor (do not double-count SWE height here).
    output.vertexColor = float4(clamp(gerstner.w + hullCrestBoost * 0.35, 0.0, 1.0), shelter, exposure, storm);

    float4 clip = mul(draw.viewProjection, float4(output.worldPosition, 1.0));
    output.currClip = clip;
    output.prevClip = clip;
#if GARNET_VULKAN
    clip.y = -clip.y;
#endif
    output.position = clip;
    return output;
}

[shader("fragment")]
float4 oceanWaterFragment(Varyings input) : SV_Target {
    float3 worldPosition = input.worldPosition;
    if (garnetClipped(worldPosition)) discard;

    // Pixel-exact canoe hull interior cutout so ocean wave crests & depth-foam never
    // clip through the inside of the boat's wooden cockpit!
    float hullContactFoam = 0.0;
    if (parameters.boatHull.w > 0.5) {
        float4 wp4 = float4(worldPosition, 1.0);
        float3 lp = float3(
            dot(parameters.boatInvRow0, wp4),
            dot(parameters.boatInvRow1, wp4),
            dot(parameters.boatInvRow2, wp4)
        );
        float halfLen = max(parameters.boatHull.x, 0.5);
        float halfWid = max(parameters.boatHull.y, 0.1);
        float topY = parameters.boatHull.z;
        float absZ = abs(lp.z);
        if (absZ < halfLen + 0.45 && lp.y > -0.65 && lp.y < topY) {
            float tz = clamp(absZ / halfLen, 0.0, 1.0);
            float canoeHalfW = halfWid * pow(max(1.0 - tz * tz, 0.0), 0.42);
            if (absZ < halfLen && abs(lp.x) < canoeHalfW) {
                discard;
            }
            // Crisp exterior waterline contact highlight hugging the outside wooden planks.
            float outsideDist = max(abs(lp.x) - canoeHalfW, max(absZ - halfLen, 0.0));
            hullContactFoam = (1.0 - smoothstep(0.0, 0.24, outsideDist)) * smoothstep(-0.25, 0.16, lp.y);
        }
    }

    float t = parameters.windAndTime.w;
    float2 wp = worldPosition.xz;
    float wScale = max(parameters.waveScale, 0.2);

    // 1. Start from the true displaced Gerstner normal and add fine capillary ripples.
    float3 N = length(input.worldNormal) > 1e-4 ? normalize(input.worldNormal) : float3(0.0, 1.0, 0.0);
    float2 windDir = length(parameters.windAndTime.xy) > 1e-4 ? normalize(parameters.windAndTime.xy) : float2(0.75, 0.66);
    float windStr = clamp(parameters.windAndTime.z, 0.2, 2.5);

    float r1 = g3Noise2D(wp * 0.65 * wScale + windDir * (t * 0.48 * windStr)) * 2.0 - 1.0;
    float r2 = g3Noise2D(wp * 1.45 * wScale - float2(windDir.y, -windDir.x) * (t * 0.62)) * 2.0 - 1.0;
    float r3 = sin(wp.x * 1.9 * wScale + wp.y * 1.3 * wScale + t * 2.2) * 0.5;
    N = normalize(N + float3((r1 * 0.045 + r2 * 0.032 + r3 * 0.018) * wScale, 0.0, (r2 * 0.045 - r1 * 0.032) * wScale));

    // 2. Sample local sliding 2D Shallow-Water Equations (SWE) map for Kelvin wakes & ripples.
    float sweFade = 0.0;
    float sweFoam = 0.0;
    float sweHeight = 0.0;
    float2 sweUV = float2(0.5, 0.5);
    if (parameters.sweRegion.w > 0.5 && parameters.sweRegion.z > 0.01) {
        sweUV = (wp - parameters.sweRegion.xy) / parameters.sweRegion.z;
        float2 edge = min(sweUV, 1.0 - sweUV);
        float edgeMin = min(edge.x, edge.y);
        sweFade = smoothstep(0.01, 0.14, edgeMin);
        if (sweFade > 0.001) {
            float4 sweTex = normalMap.SampleLevel(clamp(sweUV, float2(0.002), float2(0.998)), 0.0);
            sweHeight = (sweTex.r * 2.0 - 1.0) * 0.36 * sweFade;
            float2 sweGrad = (sweTex.gb * 2.0 - 1.0) * 0.92 * sweFade;
            N = normalize(float3(N.x + sweGrad.x, max(N.y, 0.22), N.z + sweGrad.y));
            sweFoam = sweTex.a * sweFade;
        }
    }

    // 3. Bathymetry depth & Beer-Lambert wavelength absorption.
    float3 V = normalize(garnetEyePosition() - worldPosition);
    float depth = max(garnetSceneDepthDistance(input.position.xy, worldPosition), 0.0);
    float clarity = max(parameters.clarity, 0.25);
    float opticalPath = depth / clarity;
    float3 beer = exp(-opticalPath * float3(1.18, 0.46, 0.28));
    float absorb = 1.0 - exp(-opticalPath);

    float3 shallowCol = draw.tint.rgb;
    float3 deepCol = length(draw.emission.rgb) > 0.001 ? draw.emission.rgb : draw.tint.rgb * 0.20;
    // Wind streaks tint the swell in deep water. Keep sheltered shallows
    // and localized shoals under the same depth-dependent absorption.
    // Scene depth can end on a fish, swimmer or hull. Outside the shelf
    // those short rays still pass through offshore water. Fade out the
    // sand tint and surf before wildlife can enter the wake.
    float openWater = smoothstep(0.01, 0.11, input.vertexColor.b);
    float storm = input.vertexColor.a;
    float offshore = max(openWater, smoothstep(0.32, 0.95, input.vertexColor.g) * absorb);
    float streak = g3Noise2D(wp * 0.066 - windDir * (t * 0.08));
    deepCol *= lerp(float3(1.0), float3(0.36, 0.53, 0.81) * (0.72 + streak * 0.51), offshore);
    deepCol *= lerp(float3(1.0), float3(0.24, 0.48, 0.59), storm);
    float3 waterCol = lerp(deepCol, shallowCol, beer * (1.0 - 0.84 * openWater));

    // 4. Refracted caustics: GPU/SWE photon-splatted caustics inside SWE window (High/Ultra),
    //    blending smoothly with procedural shallow caustics outside or on Low/Medium tiers.
    float procCaustic = pow(
        g3Noise2D(wp * 0.92 + float2(t * 0.34, t * 0.21)) *
        g3Noise2D(wp * 1.38 - float2(t * 0.27, -t * 0.31)),
        1.45
    );
    float causticVal = procCaustic;
    if (parameters.swellParams.z > 0.5 && sweFade > 0.001) {
        float photon = occlusionMap.SampleLevel(clamp(sweUV, float2(0.002), float2(0.998)), 0.0).r * 3.2;
        float photonWeb = max(photon - 0.65, 0.0);
        causticVal = lerp(procCaustic, photonWeb * 0.95 + procCaustic * 0.25, sweFade);
    }
    waterCol += (shallowCol * 0.85 + float3(0.25, 0.48, 0.52)) * causticVal *
        (1.0 - absorb) * (1.0 - 0.88 * openWater) * 1.15;

    // 5. Primary sun lighting + cascaded PCSS shadows.
    float3 sunDir = normalize(float3(0.4, 0.8, 0.4));
    float3 sunRad = float3(1.0);
    float vis = 1.0;
    int count = garnetLightCount();
    for (int i = 0; i < 8; i++) {
        if (i >= count) break;
        if (garnetDirectional(i)) {
            garnetLight(i, worldPosition, sunDir, sunRad);
            vis = garnetShadowPCSS(worldPosition, float3(0.0, 1.0, 0.0), sunDir, input.position.xy);
            break;
        }
    }
    float ndl = max(dot(N, sunDir), 0.0);
    waterCol *= (garnetAmbient() + sunRad * (0.42 + 0.58 * ndl) * vis);

    // 6. Backlit wave-crest & wake-ridge subsurface scattering (translucent turquoise glow).
    float crest = clamp(input.vertexColor.r + max(sweHeight, 0.0) * 0.75, 0.0, 1.0);
    float sss = pow(clamp(dot(V, -sunDir + N * 0.55), 0.0, 1.0), 3.0) * (0.30 + 0.70 * crest) * vis;
    waterCol += lerp(shallowCol, float3(0.18, 0.86, 0.82), 0.45) * sunRad * sss * 0.62;

    // 7. Schlick Fresnel + planar reflection with sunlit sky fallback.
    float ndv = max(dot(N, V), 0.0);
    float fresnel = 0.025 + 0.975 * pow(1.0 - ndv, 4.5);
    float2 reflUV = clamp(input.position.xy * draw.sceneDepthParams.xy + N.xz * 0.042, float2(0.002), float2(0.998));
    float4 planarRefl = base.Sample(reflUV);
    float reflAlpha = parameters.reflectionStrength > 0.0 ? clamp(planarRefl.a, 0.0, 1.0) : 0.0;
    float3 skyFallback = garnetAmbient() * float3(0.26, 0.62, 0.96) + sunRad * float3(0.028, 0.094, 0.15);
    float3 reflRgb = reflAlpha > 0.005 ? (planarRefl.rgb / reflAlpha) : skyFallback;
    // Broad chop scatters reflections of distant cliffs. Keep the local
    // detail at docks and use the original coverage when unpremultiplying.
    float reflected = reflAlpha * lerp(1.0, 0.22, offshore);
    float3 envCol = lerp(skyFallback, reflRgb, reflected);
    // Rough seas break up the sky reflection. Preserve the specular
    // glints and the high Fresnel reflectance at grazing incidence.
    float roughSea = offshore * (1.0 - smoothstep(0.66, 1.0, fresnel));
    envCol *= lerp(float3(1.0), float3(0.24, 0.65, 0.94), roughSea);
    float reflMix = clamp(
        (lerp(0.034, 0.13, reflected) + fresnel * max(0.32, parameters.reflectionStrength)) * smoothstep(0.03, 0.32, depth),
        0.0,
        0.84
    );
    float3 lit = lerp(waterCol, envCol, reflMix);

    // 8. Diamond sun specular sparkles (broad sheen + sharp sun glint).
    float3 H = normalize(sunDir + V);
    float ndh = max(dot(N, H), 0.0);
    float sparkle = (pow(ndh, 220.0) * 3.2 + pow(ndh, 36.0) * 0.28) * vis;
    lit += sunRad * sparkle;

    // 9. Delicate shoreline foam + lacy advected SWE wake streaks + sparse breaking whitecaps.
    float foamDist = max(parameters.foamDistance, 0.05);
    float foamNoise1 = g3Noise2D(wp * 2.1 + windDir * (t * 0.32));
    float foamNoise2 = g3Noise2D(wp * 5.2 - windDir * (t * 0.45));
    float foamLace = foamNoise1 * (0.45 + 0.75 * foamNoise2);

    float shoreFoam = (1.0 - openWater) * (1.0 - smoothstep(0.0, foamDist * 0.85, depth)) *
        smoothstep(0.30, 0.70, foamNoise1 + (1.0 - depth / max(foamDist * 0.85, 0.05)) * 0.45) * 0.80;
    float whitecap = smoothstep(0.72 - 0.31 * input.vertexColor.b, 1.02 - 0.26 * input.vertexColor.b, crest + foamLace * 0.22) * 0.52;
    float spindrift = smoothstep(0.66, 1.02, crest + foamLace * 0.29) * storm;
    float patches = g3Noise2D(wp * float2(0.34, 0.7) - windDir * t * 1.45);
    whitecap = max(whitecap, spindrift * (0.48 + 0.57 * foamNoise2));
    float breaking = storm * smoothstep(0.68, 0.96, crest);
    whitecap *= 1.0 - storm * (0.79 - 0.56 * breaking) * (1.0 - smoothstep(0.32, 0.76, patches + foamLace * 0.33));
    float wakeFoam = smoothstep(0.16, 0.74, sweFoam * (0.55 + 0.95 * foamLace)) * 0.68;
    float hullFoam = hullContactFoam * smoothstep(0.24, 0.68, foamLace + 0.26) * 0.48;
    float totalFoam = clamp(max(max(shoreFoam, hullFoam), max(wakeFoam, whitecap)), 0.0, 0.88);

    float3 foamCol = float3(0.95, 0.98, 1.0) * (garnetAmbient() + sunRad * (0.68 + 0.24 * ndl) * vis);
    lit = lerp(lit, foamCol, totalFoam);

    float surfaceAlpha = lerp(0.36, 0.14, openWater);
    float alpha = clamp(lerp(surfaceAlpha, 0.97, absorb) + totalFoam * 0.68 + fresnel * 0.28, 0.0, 1.0);
    lit = garnetFog(lit, worldPosition);
    return float4(lit * alpha, alpha);
}
