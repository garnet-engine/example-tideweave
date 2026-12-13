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
    float4 shelf;
    float4 otherShelf;
    float4 windAndTime;
    float4 boatInvRow0;
    float4 boatInvRow1;
    float4 boatInvRow2;
    float4 boatHull;
};

constant spvUnsafeArray<float4, 7> _1143 = spvUnsafeArray<float4, 7>({ float4(0.847999989986419677734375, 0.5299999713897705078125, 34.0, 0.3400000035762786865234375), float4(0.4230000078678131103515625, 0.90600001811981201171875, 22.5, 0.23999999463558197021484375), float4(-0.545000016689300537109375, 0.8389999866485595703125, 15.0, 0.1599999964237213134765625), float4(0.939999997615814208984375, -0.34200000762939453125, 10.5, 0.100000001490116119384765625), float4(-0.865999996662139892578125, 0.5, 7.19999980926513671875, 0.0599999986588954925537109375), float4(0.259000003337860107421875, -0.966000020503997802734375, 4.80000019073486328125, 0.0350000001490116119384765625), float4(0.60000002384185791015625, -0.800000011920928955078125, 57.0, 0.3300000131130218505859375) });
constant spvUnsafeArray<float, 7> _1213 = spvUnsafeArray<float, 7>({ 0.4000000059604644775390625, 1.89999997615814208984375, 3.2999999523162841796875, 0.800000011920928955078125, 2.5, 4.69999980926513671875, 2.099999904632568359375 });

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
    float2 _2536 = in.input_uv;
    float4 _2538 = in.input_jointIndices;
    float4 _2539 = in.input_jointWeights;
    float2 _2541 = in.input_uv1;
    float2 _2542 = in.input_uv2;
    float2 _2543 = in.input_uv3;
    float4 _2544 = in.input_tangent;
    float4 _2545 = in.input_instanceCol0;
    float4 _2546 = in.input_instanceCol1;
    float4 _2547 = in.input_instanceCol2;
    float4 _2548 = in.input_instanceCol3;
    int _1648 = int(draw.morphParams.x + 0.5);
    float3 _1623;
    if (_1648 > 0)
    {
        int _1656 = max(int(draw.morphParams.y + 0.5), 1);
        int _1661 = max(int(draw.morphParams.z + 0.5), 1);
        int _1666 = max(int(draw.morphParams.w + 0.5), 1);
        int _1668 = int(gl_VertexIndex) - _1656 * (int(gl_VertexIndex) / _1656);
        int _1669 = int(gl_VertexIndex) / _1656;
        bool _1673 = draw.clusterParams.w > 0.5;
        int _1626 = 0;
        _1623 = in.input_position;
        int _1627;
        float _2113;
        for (;;)
        {
            bool _1676_ladder_break = false;
            do
            {
                if (!(_1626 < 8))
                {
                    _1676_ladder_break = true;
                    break;
                }
                if (_1626 >= _1648)
                {
                    _1676_ladder_break = true;
                    break;
                }
                do
                {
                    if (_1626 == 0)
                    {
                        _2113 = draw.morphWeights.data[0].x;
                        break;
                    }
                    if (_1626 == 1)
                    {
                        _2113 = draw.morphWeights.data[0].y;
                        break;
                    }
                    if (_1626 == 2)
                    {
                        _2113 = draw.morphWeights.data[0].z;
                        break;
                    }
                    if (_1626 == 3)
                    {
                        _2113 = draw.morphWeights.data[0].w;
                        break;
                    }
                    if (_1626 == 4)
                    {
                        _2113 = draw.morphWeights.data[1].x;
                        break;
                    }
                    if (_1626 == 5)
                    {
                        _2113 = draw.morphWeights.data[1].y;
                        break;
                    }
                    if (_1626 == 6)
                    {
                        _2113 = draw.morphWeights.data[1].z;
                        break;
                    }
                    _2113 = draw.morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2113) < 9.9999999747524270787835121154785e-07)
                {
                    break;
                }
                int _1696 = ((_1626 * 2) * _1661) + _1669;
                if (_1673)
                {
                    _1627 = (_1666 - 1) - _1696;
                }
                else
                {
                    _1627 = _1696;
                }
                _1623 += (morphTargetsImage.read(uint2(int2(_1668, _1627)), 0).xyz * _2113);
                break;
            } while(false);
            if (_1676_ladder_break)
            {
                break;
            }
            _1626++;
            continue;
        }
    }
    else
    {
        _1623 = in.input_position;
    }
    float4x4 _1631;
    if (draw.instanceParams.x > 0.5)
    {
        _1631 = transpose(float4x4(_2545, _2546, _2547, _2548));
    }
    else
    {
        _1631 = transpose(draw.models.data[uint(int(gl_InstanceIndex))]);
    }
    if (draw.attributes.w > 0.0)
    {
        int4 _1799 = int4(_2538);
        int _1803 = _1799.x;
        int _1817 = _1799.y;
        int _1843 = _1799.z;
        int _1869 = _1799.w;
        _1631 = float4x4((((float4(draw.joints.data[_1803][0][0], draw.joints.data[_1803][1][0], draw.joints.data[_1803][2][0], draw.joints.data[_1803][3][0]) * _2539.x) + (float4(draw.joints.data[_1817][0][0], draw.joints.data[_1817][1][0], draw.joints.data[_1817][2][0], draw.joints.data[_1817][3][0]) * _2539.y)) + (float4(draw.joints.data[_1843][0][0], draw.joints.data[_1843][1][0], draw.joints.data[_1843][2][0], draw.joints.data[_1843][3][0]) * _2539.z)) + (float4(draw.joints.data[_1869][0][0], draw.joints.data[_1869][1][0], draw.joints.data[_1869][2][0], draw.joints.data[_1869][3][0]) * _2539.w), (((float4(draw.joints.data[_1803][0][1], draw.joints.data[_1803][1][1], draw.joints.data[_1803][2][1], draw.joints.data[_1803][3][1]) * _2539.x) + (float4(draw.joints.data[_1817][0][1], draw.joints.data[_1817][1][1], draw.joints.data[_1817][2][1], draw.joints.data[_1817][3][1]) * _2539.y)) + (float4(draw.joints.data[_1843][0][1], draw.joints.data[_1843][1][1], draw.joints.data[_1843][2][1], draw.joints.data[_1843][3][1]) * _2539.z)) + (float4(draw.joints.data[_1869][0][1], draw.joints.data[_1869][1][1], draw.joints.data[_1869][2][1], draw.joints.data[_1869][3][1]) * _2539.w), (((float4(draw.joints.data[_1803][0][2], draw.joints.data[_1803][1][2], draw.joints.data[_1803][2][2], draw.joints.data[_1803][3][2]) * _2539.x) + (float4(draw.joints.data[_1817][0][2], draw.joints.data[_1817][1][2], draw.joints.data[_1817][2][2], draw.joints.data[_1817][3][2]) * _2539.y)) + (float4(draw.joints.data[_1843][0][2], draw.joints.data[_1843][1][2], draw.joints.data[_1843][2][2], draw.joints.data[_1843][3][2]) * _2539.z)) + (float4(draw.joints.data[_1869][0][2], draw.joints.data[_1869][1][2], draw.joints.data[_1869][2][2], draw.joints.data[_1869][3][2]) * _2539.w), (((float4(draw.joints.data[_1803][0][3], draw.joints.data[_1803][1][3], draw.joints.data[_1803][2][3], draw.joints.data[_1803][3][3]) * _2539.x) + (float4(draw.joints.data[_1817][0][3], draw.joints.data[_1817][1][3], draw.joints.data[_1817][2][3], draw.joints.data[_1817][3][3]) * _2539.y)) + (float4(draw.joints.data[_1843][0][3], draw.joints.data[_1843][1][3], draw.joints.data[_1843][2][3], draw.joints.data[_1843][3][3]) * _2539.z)) + (float4(draw.joints.data[_1869][0][3], draw.joints.data[_1869][1][3], draw.joints.data[_1869][2][3], draw.joints.data[_1869][3][3]) * _2539.w)) * _1631;
    }
    else
    {
    }
    float3 _2437 = (float4(_1623, 1.0) * _1631).xyz;
    float4 _2445;
    if (draw.probeGrid.w > 0.5)
    {
        _2445 = float4((float4(_2544.xyz, 0.0) * _1631).xyz, _2544.w);
    }
    else
    {
        _2445 = float4(0.0, 0.0, 0.0, 1.0);
    }
    float2 _1633;
    if (draw.attributes.x > 0.0)
    {
        _1633 = _2536;
    }
    else
    {
        _1633 = float2(0.0);
    }
    float2 _2439 = _1633;
    if (draw.attributes.x > 1.5)
    {
        _1633 = _2541;
    }
    else
    {
        _1633 = _2439;
    }
    float2 _2442 = _1633;
    if (draw.attributes.x > 2.5)
    {
        _1633 = _2542;
    }
    else
    {
        _1633 = _2439;
    }
    float2 _2443 = _1633;
    if (draw.attributes.x > 3.5)
    {
        _1633 = _2543;
    }
    else
    {
        _1633 = _2439;
    }
    float2 _2444 = _1633;
    float3 _2441 = _1623;
    float3 _2499 = _2437;
    float2 _2501 = _2439;
    float3 _2503 = _2441;
    float2 _2504 = _2442;
    float2 _2505 = _2443;
    float2 _2506 = _2444;
    float4 _2507 = _2445;
    float _2258;
    if (parameters.shelf.w > 0.0)
    {
        _2258 = length((_2437.xz - parameters.shelf.xy) * float2(parameters.shelf.w, 1.0)) - parameters.shelf.z;
    }
    else
    {
        _2258 = 0.0;
    }
    if (parameters.otherShelf.w > 0.0)
    {
        _2258 = precise::min(_2258, length((_2437.xz - parameters.otherShelf.xy) * float2(parameters.otherShelf.w, 1.0)) - parameters.otherShelf.z);
    }
    float _2281 = smoothstep(22.0, 322.0, _2258);
    float exposure = _2281;
    float _2285 = precise::max(parameters.shoreFocus.z, 1.0);
    float _2297 = fast::clamp((length(_2437.xz - parameters.shoreFocus.xy) - _2285) / (precise::max(parameters.shoreFocus.w, _2285 + 1.0) - _2285), 0.0, 1.0);
    float _2306 = precise::min(mix(0.2800000011920928955078125, 1.0, (_2297 * _2297) * (3.0 - (2.0 * _2297))), mix(0.2700000107288360595703125, 1.0, smoothstep(-40.0, 0.0, _2258)));
    float swellAmp = ((precise::max(parameters.swellParams.x, 0.0) * precise::max(parameters.waveScale, 0.20000000298023223876953125)) * _2306) * (1.0 + (0.920000016689300537109375 * _2281));
    float _1092 = fast::clamp(parameters.swellParams.w, 0.0, 1.5);
    float3 _2327 = float3(0.0);
    int _2328 = 0;
    float3 _2329 = float3(1.0, 0.0, 0.0);
    float3 _2330 = float3(0.0, 0.0, 1.0);
    float _2331 = 0.0;
    float _2333;
    for (;;)
    {
        if (!(_2328 < 7))
        {
            break;
        }
        int _2345 = _2328;
        float _2350 = 6.283185482025146484375 / _1143[_2345].z;
        if (_2345 == 6)
        {
            _2333 = _2281;
        }
        else
        {
            _2333 = 1.0;
        }
        float _2366 = (_1143[_2345].w * swellAmp) * _2333;
        float _2368 = fast::clamp(_1092 * 0.23999999463558197021484375, 0.0, 0.4199999868869781494140625);
        float _2377 = ((_2350 * dot(_1143[_2345].xy, _2499.xz)) - ((_2350 * (sqrt(1.5613100528717041015625 * _1143[_2345].z) * precise::max(parameters.swellParams.y, 0.100000001490116119384765625))) * parameters.windAndTime.w)) + _1213[_2328];
        float _2378 = sin(_2377);
        float _2379 = cos(_2377);
        float _2383 = (_2368 * _2366) * _2379;
        float3 _2582 = _2327;
        _2582.x = _2582.x + (_1143[_2345].x * _2383);
        _2582.y = _2582.y + (_2366 * _2378);
        _2582.z = _2582.z + (_1143[_2345].y * _2383);
        _2327 = _2582;
        float _2396 = _2350 * _2366;
        float _2397 = -_1143[_2345].x;
        float _2400 = (_2368 * _2396) * _2378;
        float _2402 = _2396 * _2379;
        float _2405 = (_2397 * _1143[_2345].y) * _2400;
        _2328++;
        _2329 += float3((_2397 * _1143[_2345].x) * _2400, _1143[_2345].x * _2402, _2405);
        _2330 += float3(_2405, _1143[_2345].y * _2402, ((-_1143[_2345].y) * _1143[_2345].y) * _2400);
        _2331 += (precise::max(_2378, 0.0) * (_2366 * _2350));
        continue;
    }
    float3 waveNormal = fast::normalize(cross(_2330, _2329));
    float4 _2435 = float4(_2327, fast::clamp(_2331 * 1.4500000476837158203125, 0.0, 1.0));
    _2499 += _2435.xyz;
    bool _21;
    if (parameters.sweRegion.w > 0.5)
    {
        _21 = parameters.sweRegion.z > 0.00999999977648258209228515625;
    }
    else
    {
        _21 = false;
    }
    if (_21)
    {
        float2 sweUV = (_2499.xz - parameters.sweRegion.xy) / float2(parameters.sweRegion.z);
        float2 _1322 = precise::min(sweUV, float2(1.0) - sweUV);
        float _1326 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, precise::min(_1322.x, _1322.y));
        if (_1326 > 0.001000000047497451305389404296875)
        {
            float3 _2591 = _2499;
            _2591.y = _2591.y + ((((normalMap.sample(normalMapSmplr, fast::clamp(sweUV, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0)).x * 2.0) - 1.0) * 0.36000001430511474609375) * _1326);
            _2499 = _2591;
        }
    }
    float sideSign;
    if (parameters.boatHull.w > 0.5)
    {
        float3 _1357 = _2499;
        float4 wp4 = float4(_1357, 1.0);
        float _1361 = dot(parameters.boatInvRow0, wp4);
        float _1364 = dot(parameters.boatInvRow1, wp4);
        float _1367 = dot(parameters.boatInvRow2, wp4);
        float _1370 = precise::max(parameters.boatHull.x, 0.5);
        float _1373 = precise::max(parameters.boatHull.y, 0.100000001490116119384765625);
        float _1376 = abs(_1367);
        if (_1376 < (_1370 + 1.35000002384185791015625))
        {
            _21 = abs(_1361) < (_1373 + 1.64999997615814208984375);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 > (-0.449999988079071044921875);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 < (parameters.boatHull.z + 0.75);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            float _1409 = fast::clamp(_1376 / _1370, 0.0, 1.0);
            float canoeW = _1373 * powr(precise::max(1.0 - (_1409 * _1409), 0.0), 0.4199999868869781494140625);
            float _1418 = abs(_1361);
            float _1421 = _1370 * 0.85000002384185791015625;
            float insideMask = (1.0 - smoothstep(canoeW * 0.7200000286102294921875, canoeW + 0.1599999964237213134765625, _1418)) * (1.0 - smoothstep(_1421, _1370 + 0.1599999964237213134765625, _1376));
            if (insideMask > 0.001000000047497451305389404296875)
            {
                float3 _2597 = _2499;
                _2597.y = _2597.y - (precise::max(_1364 + 0.07999999821186065673828125, 0.0) * insideMask);
                _2499 = _2597;
                sideSign = 0.0;
            }
            else
            {
                float collar = exp(-powr(precise::max(_1418 - canoeW, precise::max(_1376 - _1370, 0.0)) * 1.53846156597137451171875, 2.0)) * (1.0 - smoothstep(_1421, _1370 + 1.25, _1376));
                float3 _2594 = _2499;
                _2594.y = _2594.y + (((0.04500000178813934326171875 * collar) * mix(0.550000011920928955078125, 1.25, fast::clamp((_1370 - _1367) / (2.0 * _1370), 0.0, 1.0))) * smoothstep(-0.3499999940395355224609375, 0.1500000059604644775390625, _1364));
                _2499 = _2594;
                if (_1361 >= 0.0)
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
        float _1503 = abs(abs(_1361) - 2.2999999523162841796875);
        if (_1503 < 0.300000011920928955078125)
        {
            _21 = _1376 < 2.349999904632568359375;
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 > (-0.25);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 < 0.550000011920928955078125;
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            float3 _2600 = _2499;
            _2600.y = _2600.y - ((precise::max(_1364 + 0.0199999995529651641845703125, 0.0) * ((1.0 - smoothstep(0.100000001490116119384765625, 0.2599999904632568359375, _1503)) * (1.0 - smoothstep(1.9500000476837158203125, 2.2999999523162841796875, _1376)))) * 0.85000002384185791015625);
            _2499 = _2600;
        }
    }
    else
    {
        sideSign = 0.0;
    }
    float4 _1567 = draw.viewProjection * float4(_2499, 1.0);
    out.gl_Position = _1567;
    out.entryPointParam_oceanWaterVertex_worldPosition = _2499;
    out.entryPointParam_oceanWaterVertex_worldNormal = waveNormal;
    out.entryPointParam_oceanWaterVertex_texcoord = _2501;
    out.entryPointParam_oceanWaterVertex_vertexColor = float4(fast::clamp(_2435.w + (sideSign * 0.3499999940395355224609375), 0.0, 1.0), _2306, exposure, 1.0);
    out.entryPointParam_oceanWaterVertex_objectPosition = _2503;
    out.entryPointParam_oceanWaterVertex_texcoord1 = _2504;
    out.entryPointParam_oceanWaterVertex_texcoord2 = _2505;
    out.entryPointParam_oceanWaterVertex_texcoord3 = _2506;
    out.entryPointParam_oceanWaterVertex_worldTangent = _2507;
    out.entryPointParam_oceanWaterVertex_currClip = _1567;
    out.entryPointParam_oceanWaterVertex_prevClip = _1567;
    return out;
}

