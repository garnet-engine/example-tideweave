#pragma clang diagnostic ignored "-Wmissing-prototypes"
#pragma clang diagnostic ignored "-Wmissing-braces"

#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

template<typename T, size_t Num>
struct spvUnsafeArray
{
    T elements[Num ? Num : 1];
    
    thread T& operator [] (size_t pos) thread
    {
        return elements[pos];
    }
    constexpr const thread T& operator [] (size_t pos) const thread
    {
        return elements[pos];
    }
    
    device T& operator [] (size_t pos) device
    {
        return elements[pos];
    }
    constexpr const device T& operator [] (size_t pos) const device
    {
        return elements[pos];
    }
    
    constexpr const constant T& operator [] (size_t pos) const constant
    {
        return elements[pos];
    }
    
    threadgroup T& operator [] (size_t pos) threadgroup
    {
        return elements[pos];
    }
    constexpr const threadgroup T& operator [] (size_t pos) const threadgroup
    {
        return elements[pos];
    }
};

struct _Array_std140_matrix_float_4_4_32
{
    float4x4 data[32];
};

struct _Array_std140_vector_float_4_23
{
    float4 data[23];
};

struct _Array_std140_matrix_float_4_4_128
{
    float4x4 data[128];
};

struct _Array_std140_vector_float_4_6
{
    float4 data[6];
};

struct _Array_std140_vector_float_4_8
{
    float4 data[8];
};

struct _Array_std140_vector_float_4_48
{
    float4 data[48];
};

struct _Array_std140_vector_float_4_15
{
    float4 data[15];
};

struct _Array_std140_vector_float_4_2
{
    float4 data[2];
};

struct Draw3D_std140
{
    float4x4 viewProjection;
    _Array_std140_matrix_float_4_4_32 models;
    float4 tint;
    float4 material;
    float4 attributes;
    float4 uvU;
    float4 uvV;
    _Array_std140_vector_float_4_23 environment;
    float4 options;
    float4x4 shadowView;
    float4 shadow;
    _Array_std140_matrix_float_4_4_128 joints;
    float4 physical;
    float4 emission;
    float4 mapFlags;
    _Array_std140_vector_float_4_6 diffuseProbe;
    _Array_std140_vector_float_4_8 spotCones;
    _Array_std140_vector_float_4_48 boundShadow;
    float4 outline;
    float4 clipPlane;
    float4x4 inverseViewProjection;
    float4 sceneDepthParams;
    _Array_std140_vector_float_4_15 cascadeShadow;
    _Array_std140_vector_float_4_2 sceneEnv;
    float4 lightmap;
    float4 lightmapRect;
    float4x4 previousViewProjection;
    float4x4 previousModel;
    float4 probeBoundsMin;
    float4 probeBoundsMax;
    float4 probeGrid;
    float4 clusterParams;
    float4 reflectionBoundsMin;
    float4 reflectionBoundsMax;
    float4 reflectionOrigin;
    _Array_std140_vector_float_4_2 morphWeights;
    float4 morphParams;
    float4 clusterGridParams;
    float4 clusterDepthParams;
    float4 clusterViewZ;
    float4 instanceParams;
};

struct OceanWaterParameters_std140
{
    float waveScale;
    float foamDistance;
    float reflectionStrength;
    float clarity;
    float4 sweRegion;
    float4 swellParams;
    float4 shoreFocus;
    float4 windAndTime;
    float4 boatInvRow0;
    float4 boatInvRow1;
    float4 boatInvRow2;
    float4 boatHull;
};

constant spvUnsafeArray<float4, 6> _1077 = spvUnsafeArray<float4, 6>({ float4(0.847999989986419677734375, 0.5299999713897705078125, 34.0, 0.3400000035762786865234375), float4(0.4230000078678131103515625, 0.90600001811981201171875, 22.5, 0.23999999463558197021484375), float4(-0.545000016689300537109375, 0.8389999866485595703125, 15.0, 0.1599999964237213134765625), float4(0.939999997615814208984375, -0.34200000762939453125, 10.5, 0.100000001490116119384765625), float4(-0.865999996662139892578125, 0.5, 7.19999980926513671875, 0.0599999986588954925537109375), float4(0.259000003337860107421875, -0.966000020503997802734375, 4.80000019073486328125, 0.0350000001490116119384765625) });
constant spvUnsafeArray<float, 6> _1133 = spvUnsafeArray<float, 6>({ 0.4000000059604644775390625, 1.89999997615814208984375, 3.2999999523162841796875, 0.800000011920928955078125, 2.5, 4.69999980926513671875 });

struct oceanWaterVertex_out
{
    float3 entryPointParam_oceanWaterVertex_worldPosition [[user(locn0)]];
    float3 entryPointParam_oceanWaterVertex_worldNormal [[user(locn1)]];
    float2 entryPointParam_oceanWaterVertex_texcoord [[user(locn2)]];
    float4 entryPointParam_oceanWaterVertex_vertexColor [[user(locn3)]];
    float3 entryPointParam_oceanWaterVertex_objectPosition [[user(locn4)]];
    float2 entryPointParam_oceanWaterVertex_texcoord1 [[user(locn5)]];
    float2 entryPointParam_oceanWaterVertex_texcoord2 [[user(locn6)]];
    float2 entryPointParam_oceanWaterVertex_texcoord3 [[user(locn7)]];
    float4 entryPointParam_oceanWaterVertex_worldTangent [[user(locn8)]];
    float4 entryPointParam_oceanWaterVertex_currClip [[user(locn9)]];
    float4 entryPointParam_oceanWaterVertex_prevClip [[user(locn10)]];
    float4 gl_Position [[position]];
};

struct oceanWaterVertex_in
{
    float3 input_position [[attribute(0)]];
    float2 input_uv [[attribute(1)]];
    float4 input_jointIndices [[attribute(3)]];
    float4 input_jointWeights [[attribute(4)]];
    float2 input_uv1 [[attribute(6)]];
    float2 input_uv2 [[attribute(7)]];
    float2 input_uv3 [[attribute(8)]];
    float4 input_tangent [[attribute(9)]];
    float4 input_instanceCol0 [[attribute(10)]];
    float4 input_instanceCol1 [[attribute(11)]];
    float4 input_instanceCol2 [[attribute(12)]];
    float4 input_instanceCol3 [[attribute(13)]];
};

vertex oceanWaterVertex_out oceanWaterVertex(oceanWaterVertex_in in [[stage_in]], constant Draw3D_std140& draw [[buffer(2)]], constant OceanWaterParameters_std140& parameters [[buffer(9)]], texture2d<float> normalMap [[texture(4)]], texture2d<float> morphTargetsImage [[texture(13)]], sampler normalMapSmplr [[sampler(4)]], sampler morphTargetsImageSmplr [[sampler(13)]], uint gl_InstanceIndex [[instance_id]], uint gl_VertexIndex [[vertex_id]])
{
    oceanWaterVertex_out out = {};
    float2 _2400 = in.input_uv;
    float4 _2402 = in.input_jointIndices;
    float4 _2403 = in.input_jointWeights;
    float2 _2405 = in.input_uv1;
    float2 _2406 = in.input_uv2;
    float2 _2407 = in.input_uv3;
    float4 _2408 = in.input_tangent;
    float4 _2409 = in.input_instanceCol0;
    float4 _2410 = in.input_instanceCol1;
    float4 _2411 = in.input_instanceCol2;
    float4 _2412 = in.input_instanceCol3;
    int _1566 = int(draw.morphParams.x + 0.5);
    float3 _1541;
    if (_1566 > 0)
    {
        int _1574 = max(int(draw.morphParams.y + 0.5), 1);
        int _1579 = max(int(draw.morphParams.z + 0.5), 1);
        int _1584 = max(int(draw.morphParams.w + 0.5), 1);
        int _1586 = int(gl_VertexIndex) - _1574 * (int(gl_VertexIndex) / _1574);
        int _1587 = int(gl_VertexIndex) / _1574;
        bool _1591 = draw.clusterParams.w > 0.5;
        int _1544 = 0;
        _1541 = in.input_position;
        int _1545;
        float _2031;
        for (;;)
        {
            bool _1594_ladder_break = false;
            do
            {
                if (!(_1544 < 8))
                {
                    _1594_ladder_break = true;
                    break;
                }
                if (_1544 >= _1566)
                {
                    _1594_ladder_break = true;
                    break;
                }
                do
                {
                    if (_1544 == 0)
                    {
                        _2031 = draw.morphWeights.data[0].x;
                        break;
                    }
                    if (_1544 == 1)
                    {
                        _2031 = draw.morphWeights.data[0].y;
                        break;
                    }
                    if (_1544 == 2)
                    {
                        _2031 = draw.morphWeights.data[0].z;
                        break;
                    }
                    if (_1544 == 3)
                    {
                        _2031 = draw.morphWeights.data[0].w;
                        break;
                    }
                    if (_1544 == 4)
                    {
                        _2031 = draw.morphWeights.data[1].x;
                        break;
                    }
                    if (_1544 == 5)
                    {
                        _2031 = draw.morphWeights.data[1].y;
                        break;
                    }
                    if (_1544 == 6)
                    {
                        _2031 = draw.morphWeights.data[1].z;
                        break;
                    }
                    _2031 = draw.morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2031) < 9.9999999747524270787835121154785e-07)
                {
                    break;
                }
                int _1614 = ((_1544 * 2) * _1579) + _1587;
                if (_1591)
                {
                    _1545 = (_1584 - 1) - _1614;
                }
                else
                {
                    _1545 = _1614;
                }
                _1541 += (morphTargetsImage.read(uint2(int2(_1586, _1545)), 0).xyz * _2031);
                break;
            } while(false);
            if (_1594_ladder_break)
            {
                break;
            }
            _1544++;
            continue;
        }
    }
    else
    {
        _1541 = in.input_position;
    }
    float4x4 _1549;
    if (draw.instanceParams.x > 0.5)
    {
        _1549 = transpose(float4x4(_2409, _2410, _2411, _2412));
    }
    else
    {
        _1549 = transpose(draw.models.data[uint(int(gl_InstanceIndex))]);
    }
    if (draw.attributes.w > 0.0)
    {
        int4 _1717 = int4(_2402);
        int _1721 = _1717.x;
        int _1735 = _1717.y;
        int _1761 = _1717.z;
        int _1787 = _1717.w;
        _1549 = float4x4((((float4(draw.joints.data[_1721][0][0], draw.joints.data[_1721][1][0], draw.joints.data[_1721][2][0], draw.joints.data[_1721][3][0]) * _2403.x) + (float4(draw.joints.data[_1735][0][0], draw.joints.data[_1735][1][0], draw.joints.data[_1735][2][0], draw.joints.data[_1735][3][0]) * _2403.y)) + (float4(draw.joints.data[_1761][0][0], draw.joints.data[_1761][1][0], draw.joints.data[_1761][2][0], draw.joints.data[_1761][3][0]) * _2403.z)) + (float4(draw.joints.data[_1787][0][0], draw.joints.data[_1787][1][0], draw.joints.data[_1787][2][0], draw.joints.data[_1787][3][0]) * _2403.w), (((float4(draw.joints.data[_1721][0][1], draw.joints.data[_1721][1][1], draw.joints.data[_1721][2][1], draw.joints.data[_1721][3][1]) * _2403.x) + (float4(draw.joints.data[_1735][0][1], draw.joints.data[_1735][1][1], draw.joints.data[_1735][2][1], draw.joints.data[_1735][3][1]) * _2403.y)) + (float4(draw.joints.data[_1761][0][1], draw.joints.data[_1761][1][1], draw.joints.data[_1761][2][1], draw.joints.data[_1761][3][1]) * _2403.z)) + (float4(draw.joints.data[_1787][0][1], draw.joints.data[_1787][1][1], draw.joints.data[_1787][2][1], draw.joints.data[_1787][3][1]) * _2403.w), (((float4(draw.joints.data[_1721][0][2], draw.joints.data[_1721][1][2], draw.joints.data[_1721][2][2], draw.joints.data[_1721][3][2]) * _2403.x) + (float4(draw.joints.data[_1735][0][2], draw.joints.data[_1735][1][2], draw.joints.data[_1735][2][2], draw.joints.data[_1735][3][2]) * _2403.y)) + (float4(draw.joints.data[_1761][0][2], draw.joints.data[_1761][1][2], draw.joints.data[_1761][2][2], draw.joints.data[_1761][3][2]) * _2403.z)) + (float4(draw.joints.data[_1787][0][2], draw.joints.data[_1787][1][2], draw.joints.data[_1787][2][2], draw.joints.data[_1787][3][2]) * _2403.w), (((float4(draw.joints.data[_1721][0][3], draw.joints.data[_1721][1][3], draw.joints.data[_1721][2][3], draw.joints.data[_1721][3][3]) * _2403.x) + (float4(draw.joints.data[_1735][0][3], draw.joints.data[_1735][1][3], draw.joints.data[_1735][2][3], draw.joints.data[_1735][3][3]) * _2403.y)) + (float4(draw.joints.data[_1761][0][3], draw.joints.data[_1761][1][3], draw.joints.data[_1761][2][3], draw.joints.data[_1761][3][3]) * _2403.z)) + (float4(draw.joints.data[_1787][0][3], draw.joints.data[_1787][1][3], draw.joints.data[_1787][2][3], draw.joints.data[_1787][3][3]) * _2403.w)) * _1549;
    }
    else
    {
    }
    float3 _2301 = (float4(_1541, 1.0) * _1549).xyz;
    float4 _2309;
    if (draw.probeGrid.w > 0.5)
    {
        _2309 = float4((float4(_2408.xyz, 0.0) * _1549).xyz, _2408.w);
    }
    else
    {
        _2309 = float4(0.0, 0.0, 0.0, 1.0);
    }
    float2 _1551;
    if (draw.attributes.x > 0.0)
    {
        _1551 = _2400;
    }
    else
    {
        _1551 = float2(0.0);
    }
    float2 _2303 = _1551;
    if (draw.attributes.x > 1.5)
    {
        _1551 = _2405;
    }
    else
    {
        _1551 = _2303;
    }
    float2 _2306 = _1551;
    if (draw.attributes.x > 2.5)
    {
        _1551 = _2406;
    }
    else
    {
        _1551 = _2303;
    }
    float2 _2307 = _1551;
    if (draw.attributes.x > 3.5)
    {
        _1551 = _2407;
    }
    else
    {
        _1551 = _2303;
    }
    float2 _2308 = _1551;
    float3 _2305 = _1541;
    float3 _2363 = _2301;
    float2 _2365 = _2303;
    float3 _2367 = _2305;
    float2 _2368 = _2306;
    float2 _2369 = _2307;
    float2 _2370 = _2308;
    float4 _2371 = _2309;
    float _2181 = precise::max(parameters.shoreFocus.z, 1.0);
    float _2193 = fast::clamp((length(_2301.xz - parameters.shoreFocus.xy) - _2181) / (precise::max(parameters.shoreFocus.w, _2181 + 1.0) - _2181), 0.0, 1.0);
    float swellAmp = (precise::max(parameters.swellParams.x, 0.0) * precise::max(parameters.waveScale, 0.20000000298023223876953125)) * mix(0.2800000011920928955078125, 1.0, (_2193 * _2193) * (3.0 - (2.0 * _2193)));
    float _1032 = fast::clamp(parameters.swellParams.w, 0.0, 1.5);
    float3 _2199 = float3(0.0);
    int _2200 = 0;
    float3 _2201 = float3(1.0, 0.0, 0.0);
    float3 _2202 = float3(0.0, 0.0, 1.0);
    float _2203 = 0.0;
    for (;;)
    {
        if (!(_2200 < 6))
        {
            break;
        }
        int _2216 = _2200;
        float _2221 = 6.283185482025146484375 / _1077[_2216].z;
        float _2230 = _1077[_2216].w * swellAmp;
        float _2232 = fast::clamp(_1032 * 0.23999999463558197021484375, 0.0, 0.4199999868869781494140625);
        float _2241 = ((_2221 * dot(_1077[_2216].xy, _2301.xz)) - ((_2221 * (sqrt(1.5613100528717041015625 * _1077[_2216].z) * precise::max(parameters.swellParams.y, 0.100000001490116119384765625))) * parameters.windAndTime.w)) + _1133[_2216];
        float _2242 = sin(_2241);
        float _2243 = cos(_2241);
        float _2247 = (_2232 * _2230) * _2243;
        float3 _2446 = _2199;
        _2446.x = _2446.x + (_1077[_2216].x * _2247);
        _2446.y = _2446.y + (_2230 * _2242);
        _2446.z = _2446.z + (_1077[_2216].y * _2247);
        _2199 = _2446;
        float _2260 = _2221 * _2230;
        float _2261 = -_1077[_2216].x;
        float _2264 = (_2232 * _2260) * _2242;
        float _2266 = _2260 * _2243;
        float _2269 = (_2261 * _1077[_2216].y) * _2264;
        _2200++;
        _2201 += float3((_2261 * _1077[_2216].x) * _2264, _1077[_2216].x * _2266, _2269);
        _2202 += float3(_2269, _1077[_2216].y * _2266, ((-_1077[_2216].y) * _1077[_2216].y) * _2264);
        _2203 += (precise::max(_2242, 0.0) * (_2230 * _2221));
        continue;
    }
    float3 waveNormal = fast::normalize(cross(_2202, _2201));
    float4 _2299 = float4(_2199, fast::clamp(_2203 * 1.4500000476837158203125, 0.0, 1.0));
    _2363 += _2299.xyz;
    bool _19;
    if (parameters.sweRegion.w > 0.5)
    {
        _19 = parameters.sweRegion.z > 0.00999999977648258209228515625;
    }
    else
    {
        _19 = false;
    }
    if (_19)
    {
        float2 sweUV = (_2363.xz - parameters.sweRegion.xy) / float2(parameters.sweRegion.z);
        float2 _1241 = precise::min(sweUV, float2(1.0) - sweUV);
        float _1245 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, precise::min(_1241.x, _1241.y));
        if (_1245 > 0.001000000047497451305389404296875)
        {
            float3 _2455 = _2363;
            _2455.y = _2455.y + ((((normalMap.sample(normalMapSmplr, fast::clamp(sweUV, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0)).x * 2.0) - 1.0) * 0.36000001430511474609375) * _1245);
            _2363 = _2455;
        }
    }
    float sideSign;
    if (parameters.boatHull.w > 0.5)
    {
        float3 _1276 = _2363;
        float4 wp4 = float4(_1276, 1.0);
        float _1280 = dot(parameters.boatInvRow0, wp4);
        float _1283 = dot(parameters.boatInvRow1, wp4);
        float _1286 = dot(parameters.boatInvRow2, wp4);
        float _1289 = precise::max(parameters.boatHull.x, 0.5);
        float _1292 = precise::max(parameters.boatHull.y, 0.100000001490116119384765625);
        float _1295 = abs(_1286);
        if (_1295 < (_1289 + 1.35000002384185791015625))
        {
            _19 = abs(_1280) < (_1292 + 1.64999997615814208984375);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 > (-0.449999988079071044921875);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 < (parameters.boatHull.z + 0.75);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            float _1328 = fast::clamp(_1295 / _1289, 0.0, 1.0);
            float canoeW = _1292 * powr(precise::max(1.0 - (_1328 * _1328), 0.0), 0.4199999868869781494140625);
            float _1337 = abs(_1280);
            float _1340 = _1289 * 0.85000002384185791015625;
            float insideMask = (1.0 - smoothstep(canoeW * 0.7200000286102294921875, canoeW + 0.1599999964237213134765625, _1337)) * (1.0 - smoothstep(_1340, _1289 + 0.1599999964237213134765625, _1295));
            if (insideMask > 0.001000000047497451305389404296875)
            {
                float3 _2461 = _2363;
                _2461.y = _2461.y - (precise::max(_1283 + 0.07999999821186065673828125, 0.0) * insideMask);
                _2363 = _2461;
                sideSign = 0.0;
            }
            else
            {
                float collar = exp(-powr(precise::max(_1337 - canoeW, precise::max(_1295 - _1289, 0.0)) * 1.53846156597137451171875, 2.0)) * (1.0 - smoothstep(_1340, _1289 + 1.25, _1295));
                float3 _2458 = _2363;
                _2458.y = _2458.y + (((0.04500000178813934326171875 * collar) * mix(0.550000011920928955078125, 1.25, fast::clamp((_1289 - _1286) / (2.0 * _1289), 0.0, 1.0))) * smoothstep(-0.3499999940395355224609375, 0.1500000059604644775390625, _1283));
                _2363 = _2458;
                if (_1280 >= 0.0)
                {
                    sideSign = 1.0;
                }
                else
                {
                    sideSign = -1.0;
                }
                float2 outXZ = float2(parameters.boatInvRow0.x, parameters.boatInvRow0.z) * sideSign;
                waveNormal = fast::normalize(waveNormal + (float3(outXZ.x, 0.0, outXZ.y) * (0.119999997317790985107421875 * collar)));
                sideSign = collar * 0.14000000059604644775390625;
            }
        }
        else
        {
            sideSign = 0.0;
        }
        float _1422 = abs(abs(_1280) - 2.2999999523162841796875);
        if (_1422 < 0.300000011920928955078125)
        {
            _19 = _1295 < 2.349999904632568359375;
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 > (-0.25);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 < 0.550000011920928955078125;
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            float3 _2464 = _2363;
            _2464.y = _2464.y - ((precise::max(_1283 + 0.0199999995529651641845703125, 0.0) * ((1.0 - smoothstep(0.100000001490116119384765625, 0.2599999904632568359375, _1422)) * (1.0 - smoothstep(1.9500000476837158203125, 2.2999999523162841796875, _1295)))) * 0.85000002384185791015625);
            _2363 = _2464;
        }
    }
    else
    {
        sideSign = 0.0;
    }
    float4 _1485 = draw.viewProjection * float4(_2363, 1.0);
    out.gl_Position = _1485;
    out.entryPointParam_oceanWaterVertex_worldPosition = _2363;
    out.entryPointParam_oceanWaterVertex_worldNormal = waveNormal;
    out.entryPointParam_oceanWaterVertex_texcoord = _2365;
    out.entryPointParam_oceanWaterVertex_vertexColor = float4(fast::clamp(_2299.w + (sideSign * 0.3499999940395355224609375), 0.0, 1.0), swellAmp, 0.0, 1.0);
    out.entryPointParam_oceanWaterVertex_objectPosition = _2367;
    out.entryPointParam_oceanWaterVertex_texcoord1 = _2368;
    out.entryPointParam_oceanWaterVertex_texcoord2 = _2369;
    out.entryPointParam_oceanWaterVertex_texcoord3 = _2370;
    out.entryPointParam_oceanWaterVertex_worldTangent = _2371;
    out.entryPointParam_oceanWaterVertex_currClip = _1485;
    out.entryPointParam_oceanWaterVertex_prevClip = _1485;
    return out;
}

