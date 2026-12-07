// GPU Compute 2D Conservative Shallow-Water Equations (SWE) + Refracted
// Photon-Splatted Caustics for Tideweave, ported from `examples/fluid3d/flip3d.plr`.
//
// Runs 100% on GPU via `Garnet::Graphics::ComputePass` on Metal, Vulkan, D3D12,
// and OpenGL 4.3+, writing directly into `StorageImage` textures sampled zero-copy
// by `ocean_water.slang` (`oceanWaterVertex` + `oceanWaterFragment`).

struct SweParams {
    // x = gridN, y = causticN, z = impulseCount, w = flags (bit0: write surfaceImage)
    uint4 grid;
    // x = originX, y = originZ, z = worldSize, w = dt
    float4 window;
    // x = dtSub, y = shiftDx (cells), z = shiftDz (cells), w = reserved
    float4 stepParams;
    // xyz = sunDirection (pointing toward sun), w = unused
    float4 sunDir;
    // Active boat inverse world transform rows (world -> boat local space) for physical
    // Archimedes hull volume displacement in the SWE grid!
    float4 boatInvRow0;
    float4 boatInvRow1;
    float4 boatInvRow2;
    // x = halfLengthZ (3.65), y = halfWidthX (0.62), z = boatWorldY, w = submersion (0..1)
    float4 boatHull;
    // xyz = boat linear velocity in world space, w = reserved
    float4 boatVel;
};

struct SweImpulse {
    // x = worldX, y = worldZ, z = radius, w = strength
    float4 posRad;
    // x = vx, y = vy, z = vz, w = mode (0 = body wake/plunge, 1 = re-absorbed droplet)
    float4 velMode;
};

[[vk::binding(0, 0)]] ConstantBuffer<SweParams> params;
[[vk::binding(1, 0)]] StructuredBuffer<float4> stateIn;
[[vk::binding(2, 0)]] RWStructuredBuffer<float4> stateOut;
[[vk::binding(3, 0)]] StructuredBuffer<float2> bathymetry; // x = seabedDepth, y = obstacle (0 or 1)
[[vk::binding(4, 0)]] StructuredBuffer<SweImpulse> impulses;
[[vk::binding(5, 0)]] RWTexture2D<float4> outImage;
[[vk::binding(6, 0)]] RWStructuredBuffer<uint> causticBins;

uint clampIdx(int v, int n) {
    return uint(clamp(v, 0, n - 1));
}

float4 readState(int gx, int gz, int n) {
    uint x = clampIdx(gx, n);
    uint z = clampIdx(gz, n);
    return stateIn[z * uint(n) + x];
}

float boundarySponge(int gx, int gz, int n) {
    int m = min(min(gx, gz), min(n - 1 - gx, n - 1 - gz));
    if (m >= 4) return 1.0;
    return 0.78 + 0.055 * float(m);
}

// 1. Toroidal whole-cell shift when the sliding SWE window follows the boat.
[shader("compute")]
[numthreads(8, 8, 1)]
void sweShift(uint3 tid : SV_DispatchThreadID) {
    int n = int(params.grid.x);
    int gx = int(tid.x);
    int gz = int(tid.y);
    if (gx >= n || gz >= n) return;

    int sx = gx + int(round(params.stepParams.y));
    int sz = gz + int(round(params.stepParams.z));
    uint dst = uint(gz * n + gx);
    if (sx < 0 || sx >= n || sz < 0 || sz >= n) {
        stateOut[dst] = float4(0.0, 0.0, 0.0, 0.0);
    } else {
        stateOut[dst] = stateIn[uint(sz * n + sx)];
    }
}

// 2. Inject rigid-body/boat wake impulses + droplet re-absorption + foam advection.
[shader("compute")]
[numthreads(8, 8, 1)]
void sweImpulseAndFoam(uint3 tid : SV_DispatchThreadID) {
    int n = int(params.grid.x);
    int gx = int(tid.x);
    int gz = int(tid.y);
    if (gx >= n || gz >= n) return;

    uint idx = uint(gz * n + gx);
    float2 bathy = bathymetry[idx];
    if (bathy.y > 0.5) {
        stateOut[idx] = float4(0.0, 0.0, 0.0, 0.0);
        return;
    }

    float cs = params.window.z / float(n);
    float dt = params.window.w;
    float dtScale = dt * 60.0;
    float wx = params.window.x + (float(gx) + 0.5) * cs;
    float wz = params.window.y + (float(gz) + 0.5) * cs;

    float4 cur = stateIn[idx];
    float dhSum = 0.0;
    float fxSum = 0.0;
    float fzSum = 0.0;
    float foamAdd = 0.0;

    uint impCount = min(params.grid.z, 64u);
    for (uint i = 0u; i < impCount; i++) {
        SweImpulse imp = impulses[i];
        float strength = imp.posRad.w;
        if (strength <= 0.0001) continue;

        float dx = wx - imp.posRad.x;
        float dz = wz - imp.posRad.y;
        float r = max(imp.posRad.z, cs * 0.85);
        float r2 = r * r;
        float d2 = dx * dx + dz * dz;
        if (d2 > r2 * 6.5) continue;

        float q = d2 / r2;
        float g = exp(-q * 1.55);
        if (imp.velMode.w > 0.5) {
            // Re-absorbed 3D splash droplet secondary micro-ripple!
            float dhDrop = imp.velMode.y * g * strength;
            dhSum += dhDrop;
            foamAdd += clamp(abs(dhDrop) * 6.5, 0.0, 0.35);
        } else {
            float invD = 1.0 / sqrt(d2 + r2 * 0.25);
            float radialPush = (-imp.velMode.y) * g * 0.65 * strength;
            fxSum += (imp.velMode.x * g * 0.78 + dx * invD * radialPush) * strength;
            fzSum += (imp.velMode.z * g * 0.78 + dz * invD * radialPush) * strength;
            // Vertical plunge cavity + dipole bow-pileup / stern-suction for moving rigid bodies.
            float dotV = (dx * imp.velMode.x + dz * imp.velMode.z) * invD;
            dhSum += (imp.velMode.y * (1.0 - 0.70 * q) * 0.055 + dotV * 0.028) * g * strength;
            float spd = sqrt(imp.velMode.x * imp.velMode.x + imp.velMode.z * imp.velMode.z) + abs(imp.velMode.y);
            foamAdd += clamp((spd - 1.35) * g * 0.22 * strength, 0.0, 0.45);
        }
    }

    // Physical Archimedes + hydrodynamic hull displacement:
    //   1. Main canoe footprint strongly depresses the water column beneath the keel
    //      and pushes velocity radially outward across the beam (mass-conserving!).
    //   2. Forward motion piles up a crisp bow wave crest at the cutwater (-Z) and
    //      carves a trailing stern suction trough (+Z) that radiates into a Kelvin V-wake.
    //   3. Twin bamboo outriggers (katig at local X = +/-2.30) carve parallel miniature wakes.
    float submersion = clamp(params.boatHull.w, 0.0, 1.0);
    if (submersion > 0.01) {
        // Sample at the boat's actual horizontal waterline slice (immune to Gerstner swell offset).
        float4 wp4 = float4(wx, params.boatHull.z + 0.25, wz, 1.0);
        float3 lp = float3(
            dot(params.boatInvRow0, wp4),
            dot(params.boatInvRow1, wp4),
            dot(params.boatInvRow2, wp4)
        );
        float halfLen = max(params.boatHull.x, 0.5);
        float halfWid = max(params.boatHull.y, 0.1);
        float absZ = abs(lp.z);

        // Boat linear velocity projected into boat-local frame (bow is local -Z).
        float localVx = dot(params.boatInvRow0.xyz, params.boatVel.xyz);
        float localVz = dot(params.boatInvRow2.xyz, params.boatVel.xyz);
        float fwdSpd = max(-localVz, 0.0);
        float revSpd = max(localVz, 0.0);
        float hSpd = length(params.boatVel.xz);

        // World XZ directions of boat-local +X (starboard) and -Z (bow forward).
        float2 rightXZ = float2(params.boatInvRow0.x, params.boatInvRow0.z);
        float2 fwdXZ = -float2(params.boatInvRow2.x, params.boatInvRow2.z);

        // --- Main Canoe Hull ---
        if (absZ < halfLen + 1.4 && abs(lp.x) < halfWid + 1.8) {
            float tz = clamp(absZ / halfLen, 0.0, 1.0);
            float canoeW = halfWid * pow(max(1.0 - tz * tz, 0.0), 0.42);
            float sideSign = lp.x >= 0.0 ? 1.0 : -1.0;

            float insideX = 1.0 - smoothstep(canoeW * 0.55, canoeW + 0.24, abs(lp.x));
            float insideZ = 1.0 - smoothstep(halfLen * 0.78, halfLen + 0.22, absZ);
            float hullMask = insideX * insideZ * submersion;
            if (hullMask > 0.001) {
                // Depress water column beneath the hull keel.
                float targetH = -0.54 * hullMask;
                dhSum += (targetH - cur.x) * 0.46 * hullMask;
                // Push displaced fluid radially outward across the hull beam (stronger when moving).
                float outPush = (1.25 + fwdSpd * 0.72 + abs(localVx) * 0.45) * hullMask;
                fxSum += rightXZ.x * sideSign * outPush;
                fzSum += rightXZ.y * sideSign * outPush;
            }

            // Exterior displaced bow wave crest & side-hull collar (mass conservation + plowing).
            float outsideX = abs(lp.x) - canoeW;
            if (outsideX > -0.10 && outsideX < 1.35) {
                float collarX = exp(-pow(max(outsideX - 0.18, 0.0) / 0.55, 2.0));
                float collarZ = 1.0 - smoothstep(halfLen * 0.75, halfLen + 0.85, absZ);
                float collar = collarX * collarZ * submersion;

                // Bow wave crest focused around the forward cutwater (lp.z near -halfLen).
                float bowZone = exp(-pow((lp.z + halfLen * 0.82) / 1.35, 2.0));
                float bowLift = (0.045 + clamp(fwdSpd * 0.065, 0.0, 0.22)) * bowZone * collar;
                float sideLift = 0.022 * collar;
                dhSum += bowLift + sideLift;

                // Divergent bow push launching long Kelvin wake arms!
                float bowJet = clamp(fwdSpd * 0.55, 0.0, 2.4) * bowZone * collar;
                fxSum += (rightXZ.x * sideSign * 0.82 + fwdXZ.x * 0.52) * bowJet;
                fzSum += (rightXZ.y * sideSign * 0.82 + fwdXZ.y * 0.52) * bowJet;
                // Only emit lacy bow-breaking foam when actively sailing forward (zero static froth at rest!).
                float moveFoam = max(fwdSpd - 1.25, 0.0) * 0.12;
                foamAdd += clamp(moveFoam * collar * bowZone, 0.0, 0.48);
            }

            // Stern wake suction trough & narrow churning transom trail behind moving boat (lp.z near +halfLen).
            if (fwdSpd > 1.25 && lp.z > halfLen * 0.55 && lp.z < halfLen + 1.25 && abs(lp.x) < halfWid + 0.45) {
                float sternZ = exp(-pow((lp.z - halfLen * 0.98) / 0.70, 2.0));
                float sternX = exp(-pow(lp.x / (halfWid * 0.85), 2.0));
                float sternMask = sternZ * sternX * submersion * clamp((fwdSpd - 1.25) * 0.22, 0.0, 0.85);
                dhSum -= 0.085 * sternMask;
                foamAdd += clamp(0.22 * sternMask, 0.0, 0.36);
            } else if (revSpd > 0.85 && lp.z > halfLen * 0.55) {
                float revZone = exp(-pow((lp.z - halfLen) / 0.80, 2.0)) * exp(-pow(lp.x / (halfWid + 0.30), 2.0));
                dhSum += 0.06 * revZone * submersion * clamp(revSpd * 0.4, 0.0, 1.0);
                foamAdd += 0.16 * revZone * submersion;
            }
        }

        // --- Twin Bamboo Outriggers (Katig at local X = +/-2.30, |Z| <= 2.25) ---
        float outDistX = abs(abs(lp.x) - 2.30);
        if (outDistX < 0.75 && absZ < 2.65) {
            float katigMask = (1.0 - smoothstep(0.10, 0.34, outDistX)) * (1.0 - smoothstep(1.90, 2.45, absZ)) * submersion;
            float katigSign = (abs(lp.x) >= 2.30 ? 1.0 : -1.0) * (lp.x >= 0.0 ? 1.0 : -1.0);
            if (katigMask > 0.001) {
                dhSum += (-0.22 * katigMask - cur.x) * 0.32 * katigMask;
                float kPush = (0.45 + fwdSpd * 0.55) * katigMask;
                fxSum += rightXZ.x * katigSign * kPush;
                fzSum += rightXZ.y * katigSign * kPush;
                foamAdd += clamp(max(hSpd - 1.6, 0.0) * 0.07 * katigMask, 0.0, 0.25);
            }
            // Miniature bow ripples off the front tips of each bamboo float.
            float kBow = exp(-pow((lp.z + 2.15) / 0.65, 2.0)) * exp(-pow(outDistX / 0.42, 2.0)) * submersion;
            if (fwdSpd > 1.4 && kBow > 0.01) {
                dhSum += clamp(fwdSpd * 0.032, 0.0, 0.11) * kBow;
                foamAdd += clamp((fwdSpd - 1.4) * 0.07 * kBow, 0.0, 0.24);
            }
        }
    }

    float hImp = clamp(cur.x + clamp(dhSum, -0.24, 0.24) * dtScale, -0.78, 0.78);
    float uxImp = clamp(cur.y + clamp(fxSum, -4.6, 4.6) * dtScale, -5.6, 5.6);
    float uzImp = clamp(cur.z + clamp(fzSum, -4.6, 4.6) * dtScale, -5.6, 5.6);

    // Advect, lightly diffuse, and cleanly decay lacy seafoam so it trails in crisp streaks
    // without bloating into a white cloud around the hull.
    float fBlur = clamp(0.045 * dtScale, 0.0, 0.14);
    float fKeep = 1.0 - fBlur;
    float fAdv = clamp(0.24 * dt / cs, 0.0, 0.45);
    float fDecay = exp(-0.95 * dt);

    float fL = readState(gx - 1, gz, n).w;
    float fR = readState(gx + 1, gz, n).w;
    float fD = readState(gx, gz - 1, n).w;
    float fU = readState(gx, gz + 1, n).w;
    float fBlurred = cur.w * fKeep + (fL + fR + fD + fU) * 0.25 * fBlur;
    float adv = (uxImp * (fR - fL) * 0.5 + uzImp * (fU - fD) * 0.5) * fAdv;
    float fNext = clamp(clamp(fBlurred - adv, 0.0, 1.0) * fDecay + clamp(foamAdd, 0.0, 0.65) * 0.14 * dtScale, 0.0, 0.82);

    stateOut[idx] = float4(hImp, uxImp, uzImp, fNext);
}

// 3. Conservative SWE horizontal momentum substep (Sobel height gradients + damping + sponge).
[shader("compute")]
[numthreads(8, 8, 1)]
void sweMomentum(uint3 tid : SV_DispatchThreadID) {
    int n = int(params.grid.x);
    int gx = int(tid.x);
    int gz = int(tid.y);
    if (gx >= n || gz >= n) return;

    uint idx = uint(gz * n + gx);
    float4 cur = stateIn[idx];
    float2 bathy = bathymetry[idx];
    if (gx == 0 || gx == n - 1 || gz == 0 || gz == n - 1 || bathy.y > 0.5) {
        stateOut[idx] = float4(cur.x, 0.0, 0.0, cur.w);
        return;
    }

    float cs = params.window.z / float(n);
    float inv2dx = 0.5 / cs;
    float dtSub = params.stepParams.x;
    float subRatio = dtSub / 0.004;
    float uSmooth = clamp(0.012 * subRatio, 0.0, 0.025);
    float uKeep = 1.0 - uSmooth;
    float uDamp = exp(-0.20 * dtSub);

    float hMM = readState(gx - 1, gz - 1, n).x;
    float h0M = readState(gx,     gz - 1, n).x;
    float hPM = readState(gx + 1, gz - 1, n).x;
    float hM0 = readState(gx - 1, gz,     n).x;
    float hP0 = readState(gx + 1, gz,     n).x;
    float hMP = readState(gx - 1, gz + 1, n).x;
    float h0P = readState(gx,     gz + 1, n).x;
    float hPP = readState(gx + 1, gz + 1, n).x;

    float dhdx = ((hPM + 2.0 * hP0 + hPP) - (hMM + 2.0 * hM0 + hMP)) * 0.25;
    float dhdz = ((hMP + 2.0 * h0P + hPP) - (hMM + 2.0 * h0M + hPM)) * 0.25;

    float2 uNbr = (
        readState(gx, gz - 1, n).yz +
        readState(gx - 1, gz, n).yz +
        readState(gx + 1, gz, n).yz +
        readState(gx, gz + 1, n).yz
    ) * 0.25;
    float2 uS = cur.yz * uKeep + uNbr * uSmooth;
    float sponge = boundarySponge(gx, gz, n);
    float2 uNext = clamp((uS - 11.5 * float2(dhdx, dhdz) * inv2dx * dtSub) * uDamp * sponge, float2(-4.8), float2(4.8));

    stateOut[idx] = float4(cur.x, uNext.x, uNext.y, cur.w);
}

// 4. Conservative SWE height divergence substep + direct pack into `outImage` (`StorageImage`).
[shader("compute")]
[numthreads(8, 8, 1)]
void sweHeightAndPack(uint3 tid : SV_DispatchThreadID) {
    int n = int(params.grid.x);
    int gx = int(tid.x);
    int gz = int(tid.y);
    if (gx >= n || gz >= n) return;

    uint idx = uint(gz * n + gx);
    float4 cur = stateIn[idx];
    float2 bathy = bathymetry[idx];
    float hNext = 0.0;

    if (bathy.y <= 0.5) {
        float cs = params.window.z / float(n);
        float inv2dx = 0.5 / cs;
        float dtSub = params.stepParams.x;
        float subRatio = dtSub / 0.004;
        float hSm = clamp(0.003 * subRatio, 0.0, 0.006);
        float hKeep = 1.0 - hSm;
        float hDamp = exp(-0.08 * dtSub);

        float4 sMM = readState(gx - 1, gz - 1, n);
        float4 s0M = readState(gx,     gz - 1, n);
        float4 sPM = readState(gx + 1, gz - 1, n);
        float4 sM0 = readState(gx - 1, gz,     n);
        float4 sP0 = readState(gx + 1, gz,     n);
        float4 sMP = readState(gx - 1, gz + 1, n);
        float4 s0P = readState(gx,     gz + 1, n);
        float4 sPP = readState(gx + 1, gz + 1, n);

        float duxdx = ((sPM.y + 2.0 * sP0.y + sPP.y) - (sMM.y + 2.0 * sM0.y + sMP.y)) * 0.25;
        float duzdz = ((sMP.z + 2.0 * s0P.z + sPP.z) - (sMM.z + 2.0 * s0M.z + sPM.z)) * 0.25;

        float hNbr = (s0M.x + sM0.x + sP0.x + s0P.x) * 0.20 + (sMM.x + sPM.x + sMP.x + sPP.x) * 0.05;
        float hS = cur.x * hKeep + hNbr * hSm;
        float divU = (duxdx + duzdz) * inv2dx;
        float depth = clamp(2.35 + hS, 0.45, 3.2);
        float sponge = boundarySponge(gx, gz, n);
        hNext = clamp((hS - depth * divU * dtSub) * hDamp * sponge, -0.82, 0.82);
    }

    stateOut[idx] = float4(hNext, cur.y, cur.z, cur.w);

    // On the final substep (flag bit 0), pack (h, nx, nz, foam) directly into the GPU texture!
    if ((params.grid.w & 1u) != 0u) {
        float cs = params.window.z / float(n);
        float inv2dx = 0.5 / cs;
        float dhdx = (readState(gx + 1, gz, n).x - readState(gx - 1, gz, n).x) * inv2dx;
        float dhdz = (readState(gx, gz + 1, n).x - readState(gx, gz - 1, n).x) * inv2dx;
        float invLen = 1.0 / sqrt(dhdx * dhdx + 1.0 + dhdz * dhdz);
        float nx = -dhdx * invLen;
        float nz = -dhdz * invLen;

        outImage[uint2(gx, gz)] = float4(
            clamp((hNext / 0.85) * 0.5 + 0.5, 0.0, 1.0),
            clamp(nx * 0.5 + 0.5, 0.0, 1.0),
            clamp(nz * 0.5 + 0.5, 0.0, 1.0),
            clamp(cur.w, 0.0, 1.0)
        );
    }
}

// 5a. Clear atomic caustic photon bins before scatter.
[shader("compute")]
[numthreads(8, 8, 1)]
void sweCausticsClear(uint3 tid : SV_DispatchThreadID) {
    uint cn = params.grid.y;
    if (tid.x >= cn || tid.y >= cn) return;
    causticBins[tid.y * cn + tid.x] = 0u;
}

// 5b. GPU Snell-law photon refraction & atomic scatter (`InterlockedAdd`).
[shader("compute")]
[numthreads(8, 8, 1)]
void sweCausticsScatter(uint3 tid : SV_DispatchThreadID) {
    int n = int(params.grid.x);
    int cn = int(params.grid.y);
    int gx = int(tid.x);
    int gz = int(tid.y);
    if (gx <= 0 || gx >= n - 1 || gz <= 0 || gz >= n - 1 || cn <= 0) return;

    uint idx = uint(gz * n + gx);
    float2 bathy = bathymetry[idx];
    if (bathy.y > 0.5) return;

    float cs = params.window.z / float(n);
    float inv2dx = 0.5 / cs;
    float h = stateIn[idx].x;
    float dhdx = (readState(gx + 1, gz, n).x - readState(gx - 1, gz, n).x) * inv2dx;
    float dhdz = (readState(gx, gz + 1, n).x - readState(gx, gz - 1, n).x) * inv2dx;
    float3 nw = normalize(float3(-dhdx, 1.0, -dhdz));

    float3 s = normalize(params.sunDir.xyz);
    float3 inc = float3(-s.x, -abs(s.y), -s.z);
    float cosi = clamp(-dot(inc, nw), 0.0, 1.0);
    float eta = 0.75;
    float k = 1.0 - eta * eta * (1.0 - cosi * cosi);
    float factor = eta * cosi - sqrt(max(k, 0.0001));
    float3 tr = inc * eta + nw * factor;
    if (tr.y >= -0.05) return;

    float depth = max(bathy.x + h, 0.25);
    float tFloor = -depth / tr.y;
    float wx = params.window.x + (float(gx) + 0.5) * cs;
    float wz = params.window.y + (float(gz) + 0.5) * cs;
    float fx = wx + tr.x * tFloor;
    float fz = wz + tr.z * tFloor;
    float u = (fx - params.window.x) / params.window.z;
    float v = (fz - params.window.y) / params.window.z;
    if (u < 0.0 || u >= 1.0 || v < 0.0 || v >= 1.0) return;

    uint cx = uint(clamp(int(u * float(cn)), 0, cn - 1));
    uint cz = uint(clamp(int(v * float(cn)), 0, cn - 1));
    float ratio = float(cn) / float(n);
    uint fixedEnergy = uint(max(ratio * ratio * 4096.0, 1.0));
    uint dummy;
    InterlockedAdd(causticBins[cz * uint(cn) + cx], fixedEnergy, dummy);
}

// 5c. 3x3 isotropic filter writing refracted caustics directly to `outImage` (`StorageImage`).
[shader("compute")]
[numthreads(8, 8, 1)]
void sweCausticsBlur(uint3 tid : SV_DispatchThreadID) {
    int cn = int(params.grid.y);
    int cx = int(tid.x);
    int cz = int(tid.y);
    if (cx >= cn || cz >= cn) return;

    int xm = max(cx - 1, 0);
    int xp = min(cx + 1, cn - 1);
    int zm = max(cz - 1, 0);
    int zp = min(cz + 1, cn - 1);
    float invScale = 1.0 / 4096.0;

    float c00 = float(causticBins[uint(cz * cn + cx)]) * invScale;
    float axial = (
        float(causticBins[uint(zm * cn + cx)]) +
        float(causticBins[uint(cz * cn + xm)]) +
        float(causticBins[uint(cz * cn + xp)]) +
        float(causticBins[uint(zp * cn + cx)])
    ) * invScale * 0.12;
    float diag = (
        float(causticBins[uint(zm * cn + xm)]) +
        float(causticBins[uint(zm * cn + xp)]) +
        float(causticBins[uint(zp * cn + xm)]) +
        float(causticBins[uint(zp * cn + xp)])
    ) * invScale * 0.05;

    float filtered = clamp(c00 * 0.32 + axial + diag, 0.22, 3.6);
    float norm = clamp(filtered / 3.2, 0.0, 1.0);
    outImage[uint2(cx, cz)] = float4(norm, norm, norm, 1.0);
}
