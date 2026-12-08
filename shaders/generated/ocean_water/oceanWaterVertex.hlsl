struct _Array_std140_matrix_float_4_4_32
{
    column_major float4x4 data[32];
};

struct _Array_std140_vector_float_4_23
{
    float4 data[23];
};

struct _Array_std140_matrix_float_4_4_128
{
    column_major float4x4 data[128];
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

static const float4 _1077[6] = { float4(0.847999989986419677734375f, 0.5299999713897705078125f, 34.0f, 0.3400000035762786865234375f), float4(0.4230000078678131103515625f, 0.90600001811981201171875f, 22.5f, 0.23999999463558197021484375f), float4(-0.545000016689300537109375f, 0.8389999866485595703125f, 15.0f, 0.1599999964237213134765625f), float4(0.939999997615814208984375f, -0.34200000762939453125f, 10.5f, 0.100000001490116119384765625f), float4(-0.865999996662139892578125f, 0.5f, 7.19999980926513671875f, 0.0599999986588954925537109375f), float4(0.259000003337860107421875f, -0.966000020503997802734375f, 4.80000019073486328125f, 0.0350000001490116119384765625f) };
static const float _1133[6] = { 0.4000000059604644775390625f, 1.89999997615814208984375f, 3.2999999523162841796875f, 0.800000011920928955078125f, 2.5f, 4.69999980926513671875f };

cbuffer Draw3D_std140 : register(b2, space0)
{
    column_major float4x4 draw_viewProjection : packoffset(c0);
    _Array_std140_matrix_float_4_4_32 draw_models : packoffset(c4);
    float4 draw_tint : packoffset(c132);
    float4 draw_material : packoffset(c133);
    float4 draw_attributes : packoffset(c134);
    float4 draw_uvU : packoffset(c135);
    float4 draw_uvV : packoffset(c136);
    _Array_std140_vector_float_4_23 draw_environment : packoffset(c137);
    float4 draw_options : packoffset(c160);
    column_major float4x4 draw_shadowView : packoffset(c161);
    float4 draw_shadow : packoffset(c165);
    _Array_std140_matrix_float_4_4_128 draw_joints : packoffset(c166);
    float4 draw_physical : packoffset(c678);
    float4 draw_emission : packoffset(c679);
    float4 draw_mapFlags : packoffset(c680);
    _Array_std140_vector_float_4_6 draw_diffuseProbe : packoffset(c681);
    _Array_std140_vector_float_4_8 draw_spotCones : packoffset(c687);
    _Array_std140_vector_float_4_48 draw_boundShadow : packoffset(c695);
    float4 draw_outline : packoffset(c743);
    float4 draw_clipPlane : packoffset(c744);
    column_major float4x4 draw_inverseViewProjection : packoffset(c745);
    float4 draw_sceneDepthParams : packoffset(c749);
    _Array_std140_vector_float_4_15 draw_cascadeShadow : packoffset(c750);
    _Array_std140_vector_float_4_2 draw_sceneEnv : packoffset(c765);
    float4 draw_lightmap : packoffset(c767);
    float4 draw_lightmapRect : packoffset(c768);
    column_major float4x4 draw_previousViewProjection : packoffset(c769);
    column_major float4x4 draw_previousModel : packoffset(c773);
    float4 draw_probeBoundsMin : packoffset(c777);
    float4 draw_probeBoundsMax : packoffset(c778);
    float4 draw_probeGrid : packoffset(c779);
    float4 draw_clusterParams : packoffset(c780);
    float4 draw_reflectionBoundsMin : packoffset(c781);
    float4 draw_reflectionBoundsMax : packoffset(c782);
    float4 draw_reflectionOrigin : packoffset(c783);
    _Array_std140_vector_float_4_2 draw_morphWeights : packoffset(c784);
    float4 draw_morphParams : packoffset(c786);
    float4 draw_clusterGridParams : packoffset(c787);
    float4 draw_clusterDepthParams : packoffset(c788);
    float4 draw_clusterViewZ : packoffset(c789);
    float4 draw_instanceParams : packoffset(c790);
};

cbuffer OceanWaterParameters_std140 : register(b9, space0)
{
    float parameters_waveScale : packoffset(c0);
    float parameters_foamDistance : packoffset(c0.y);
    float parameters_reflectionStrength : packoffset(c0.z);
    float parameters_clarity : packoffset(c0.w);
    float4 parameters_sweRegion : packoffset(c1);
    float4 parameters_swellParams : packoffset(c2);
    float4 parameters_shoreFocus : packoffset(c3);
    float4 parameters_windAndTime : packoffset(c4);
    float4 parameters_boatInvRow0 : packoffset(c5);
    float4 parameters_boatInvRow1 : packoffset(c6);
    float4 parameters_boatInvRow2 : packoffset(c7);
    float4 parameters_boatHull : packoffset(c8);
};

Texture2D<float4> morphTargetsImage : register(t13, space0);
SamplerState _morphTargetsImage_sampler : register(s13, space0);
Texture2D<float4> normalMap : register(t4, space0);
SamplerState _normalMap_sampler : register(s4, space0);

static float4 gl_Position;
static int gl_VertexIndex;
static int gl_InstanceIndex;
static float3 input_position;
static float2 input_uv;
static float4 input_jointIndices;
static float4 input_jointWeights;
static float2 input_uv1;
static float2 input_uv2;
static float2 input_uv3;
static float4 input_tangent;
static float4 input_instanceCol0;
static float4 input_instanceCol1;
static float4 input_instanceCol2;
static float4 input_instanceCol3;
static float3 entryPointParam_oceanWaterVertex_worldPosition;
static float3 entryPointParam_oceanWaterVertex_worldNormal;
static float2 entryPointParam_oceanWaterVertex_texcoord;
static float4 entryPointParam_oceanWaterVertex_vertexColor;
static float3 entryPointParam_oceanWaterVertex_objectPosition;
static float2 entryPointParam_oceanWaterVertex_texcoord1;
static float2 entryPointParam_oceanWaterVertex_texcoord2;
static float2 entryPointParam_oceanWaterVertex_texcoord3;
static float4 entryPointParam_oceanWaterVertex_worldTangent;
static float4 entryPointParam_oceanWaterVertex_currClip;
static float4 entryPointParam_oceanWaterVertex_prevClip;

struct SPIRV_Cross_Input
{
    float3 input_position : TEXCOORD0;
    float2 input_uv : TEXCOORD1;
    float4 input_jointIndices : TEXCOORD3;
    float4 input_jointWeights : TEXCOORD4;
    float2 input_uv1 : TEXCOORD6;
    float2 input_uv2 : TEXCOORD7;
    float2 input_uv3 : TEXCOORD8;
    float4 input_tangent : TEXCOORD9;
    float4 input_instanceCol0 : TEXCOORD10;
    float4 input_instanceCol1 : TEXCOORD11;
    float4 input_instanceCol2 : TEXCOORD12;
    float4 input_instanceCol3 : TEXCOORD13;
    uint gl_VertexIndex : SV_VertexID;
    uint gl_InstanceIndex : SV_InstanceID;
};

struct SPIRV_Cross_Output
{
    float3 entryPointParam_oceanWaterVertex_worldPosition : TEXCOORD0;
    float3 entryPointParam_oceanWaterVertex_worldNormal : TEXCOORD1;
    float2 entryPointParam_oceanWaterVertex_texcoord : TEXCOORD2;
    float4 entryPointParam_oceanWaterVertex_vertexColor : TEXCOORD3;
    float3 entryPointParam_oceanWaterVertex_objectPosition : TEXCOORD4;
    float2 entryPointParam_oceanWaterVertex_texcoord1 : TEXCOORD5;
    float2 entryPointParam_oceanWaterVertex_texcoord2 : TEXCOORD6;
    float2 entryPointParam_oceanWaterVertex_texcoord3 : TEXCOORD7;
    float4 entryPointParam_oceanWaterVertex_worldTangent : TEXCOORD8;
    float4 entryPointParam_oceanWaterVertex_currClip : TEXCOORD9;
    float4 entryPointParam_oceanWaterVertex_prevClip : TEXCOORD10;
    float4 gl_Position : SV_Position;
};

void vert_main()
{
    float2 _2400 = input_uv;
    float4 _2402 = input_jointIndices;
    float4 _2403 = input_jointWeights;
    float2 _2405 = input_uv1;
    float2 _2406 = input_uv2;
    float2 _2407 = input_uv3;
    float4 _2408 = input_tangent;
    float4 _2409 = input_instanceCol0;
    float4 _2410 = input_instanceCol1;
    float4 _2411 = input_instanceCol2;
    float4 _2412 = input_instanceCol3;
    int _1566 = int(draw_morphParams.x + 0.5f);
    float3 _1541;
    if (_1566 > 0)
    {
        int _1574 = max(int(draw_morphParams.y + 0.5f), 1);
        int _1579 = max(int(draw_morphParams.z + 0.5f), 1);
        int _1584 = max(int(draw_morphParams.w + 0.5f), 1);
        int _1586 = gl_VertexIndex - _1574 * (gl_VertexIndex / _1574);
        int _1587 = gl_VertexIndex / _1574;
        bool _1591 = draw_clusterParams.w > 0.5f;
        int _1544 = 0;
        _1541 = input_position;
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
                        _2031 = draw_morphWeights.data[0].x;
                        break;
                    }
                    if (_1544 == 1)
                    {
                        _2031 = draw_morphWeights.data[0].y;
                        break;
                    }
                    if (_1544 == 2)
                    {
                        _2031 = draw_morphWeights.data[0].z;
                        break;
                    }
                    if (_1544 == 3)
                    {
                        _2031 = draw_morphWeights.data[0].w;
                        break;
                    }
                    if (_1544 == 4)
                    {
                        _2031 = draw_morphWeights.data[1].x;
                        break;
                    }
                    if (_1544 == 5)
                    {
                        _2031 = draw_morphWeights.data[1].y;
                        break;
                    }
                    if (_1544 == 6)
                    {
                        _2031 = draw_morphWeights.data[1].z;
                        break;
                    }
                    _2031 = draw_morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2031) < 9.9999999747524270787835121154785e-07f)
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
                _1541 += (morphTargetsImage.Load(int3(int2(_1586, _1545), 0)).xyz * _2031);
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
        _1541 = input_position;
    }
    float4x4 _1549;
    if (draw_instanceParams.x > 0.5f)
    {
        _1549 = transpose(float4x4(_2409, _2410, _2411, _2412));
    }
    else
    {
        _1549 = draw_models.data[uint(gl_InstanceIndex)];
    }
    if (draw_attributes.w > 0.0f)
    {
        int4 _1717 = int4(_2402);
        int _1721 = _1717.x;
        int _1735 = _1717.y;
        int _1761 = _1717.z;
        int _1787 = _1717.w;
        _1549 = mul(_1549, float4x4((((draw_joints.data[_1721][0] * _2403.x) + (draw_joints.data[_1735][0] * _2403.y)) + (draw_joints.data[_1761][0] * _2403.z)) + (draw_joints.data[_1787][0] * _2403.w), (((draw_joints.data[_1721][1] * _2403.x) + (draw_joints.data[_1735][1] * _2403.y)) + (draw_joints.data[_1761][1] * _2403.z)) + (draw_joints.data[_1787][1] * _2403.w), (((draw_joints.data[_1721][2] * _2403.x) + (draw_joints.data[_1735][2] * _2403.y)) + (draw_joints.data[_1761][2] * _2403.z)) + (draw_joints.data[_1787][2] * _2403.w), (((draw_joints.data[_1721][3] * _2403.x) + (draw_joints.data[_1735][3] * _2403.y)) + (draw_joints.data[_1761][3] * _2403.z)) + (draw_joints.data[_1787][3] * _2403.w)));
    }
    else
    {
    }
    float3 _2301 = mul(_1549, float4(_1541, 1.0f)).xyz;
    float4 _2309;
    if (draw_probeGrid.w > 0.5f)
    {
        _2309 = float4(mul(_1549, float4(_2408.xyz, 0.0f)).xyz, _2408.w);
    }
    else
    {
        _2309 = float4(0.0f, 0.0f, 0.0f, 1.0f);
    }
    float2 _1551;
    if (draw_attributes.x > 0.0f)
    {
        _1551 = _2400;
    }
    else
    {
        _1551 = 0.0f.xx;
    }
    float2 _2303 = _1551;
    if (draw_attributes.x > 1.5f)
    {
        _1551 = _2405;
    }
    else
    {
        _1551 = _2303;
    }
    float2 _2306 = _1551;
    if (draw_attributes.x > 2.5f)
    {
        _1551 = _2406;
    }
    else
    {
        _1551 = _2303;
    }
    float2 _2307 = _1551;
    if (draw_attributes.x > 3.5f)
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
    float _2181 = max(parameters_shoreFocus.z, 1.0f);
    float _2193 = clamp((length(_2301.xz - parameters_shoreFocus.xy) - _2181) / (max(parameters_shoreFocus.w, _2181 + 1.0f) - _2181), 0.0f, 1.0f);
    float swellAmp = (max(parameters_swellParams.x, 0.0f) * max(parameters_waveScale, 0.20000000298023223876953125f)) * lerp(0.2800000011920928955078125f, 1.0f, (_2193 * _2193) * (3.0f - (2.0f * _2193)));
    float _1032 = clamp(parameters_swellParams.w, 0.0f, 1.5f);
    float3 _2199 = 0.0f.xxx;
    int _2200 = 0;
    float3 _2201 = float3(1.0f, 0.0f, 0.0f);
    float3 _2202 = float3(0.0f, 0.0f, 1.0f);
    float _2203 = 0.0f;
    for (;;)
    {
        if (!(_2200 < 6))
        {
            break;
        }
        int _2216 = _2200;
        float _2221 = 6.283185482025146484375f / _1077[_2216].z;
        float _2230 = _1077[_2216].w * swellAmp;
        float _2232 = clamp(_1032 * 0.23999999463558197021484375f, 0.0f, 0.4199999868869781494140625f);
        float _2241 = ((_2221 * dot(_1077[_2216].xy, _2301.xz)) - ((_2221 * (sqrt(1.5613100528717041015625f * _1077[_2216].z) * max(parameters_swellParams.y, 0.100000001490116119384765625f))) * parameters_windAndTime.w)) + _1133[_2216];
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
        _2203 += (max(_2242, 0.0f) * (_2230 * _2221));
        continue;
    }
    float3 waveNormal = normalize(cross(_2202, _2201));
    float4 _2299 = float4(_2199, clamp(_2203 * 1.4500000476837158203125f, 0.0f, 1.0f));
    _2363 += _2299.xyz;
    bool _19;
    if (parameters_sweRegion.w > 0.5f)
    {
        _19 = parameters_sweRegion.z > 0.00999999977648258209228515625f;
    }
    else
    {
        _19 = false;
    }
    if (_19)
    {
        float2 sweUV = (_2363.xz - parameters_sweRegion.xy) / parameters_sweRegion.z.xx;
        float2 _1241 = min(sweUV, 1.0f.xx - sweUV);
        float _1245 = smoothstep(0.00999999977648258209228515625f, 0.14000000059604644775390625f, min(_1241.x, _1241.y));
        if (_1245 > 0.001000000047497451305389404296875f)
        {
            float3 _2455 = _2363;
            _2455.y = _2455.y + ((((normalMap.SampleLevel(_normalMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 2.0f) - 1.0f) * 0.36000001430511474609375f) * _1245);
            _2363 = _2455;
        }
    }
    float sideSign;
    if (parameters_boatHull.w > 0.5f)
    {
        float3 _1276 = _2363;
        float4 wp4 = float4(_1276, 1.0f);
        float _1280 = dot(parameters_boatInvRow0, wp4);
        float _1283 = dot(parameters_boatInvRow1, wp4);
        float _1286 = dot(parameters_boatInvRow2, wp4);
        float _1289 = max(parameters_boatHull.x, 0.5f);
        float _1292 = max(parameters_boatHull.y, 0.100000001490116119384765625f);
        float _1295 = abs(_1286);
        if (_1295 < (_1289 + 1.35000002384185791015625f))
        {
            _19 = abs(_1280) < (_1292 + 1.64999997615814208984375f);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 > (-0.449999988079071044921875f);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 < (parameters_boatHull.z + 0.75f);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            float _1328 = clamp(_1295 / _1289, 0.0f, 1.0f);
            float canoeW = _1292 * pow(max(1.0f - (_1328 * _1328), 0.0f), 0.4199999868869781494140625f);
            float _1337 = abs(_1280);
            float _1340 = _1289 * 0.85000002384185791015625f;
            float insideMask = (1.0f - smoothstep(canoeW * 0.7200000286102294921875f, canoeW + 0.1599999964237213134765625f, _1337)) * (1.0f - smoothstep(_1340, _1289 + 0.1599999964237213134765625f, _1295));
            if (insideMask > 0.001000000047497451305389404296875f)
            {
                float3 _2461 = _2363;
                _2461.y = _2461.y - (max(_1283 + 0.07999999821186065673828125f, 0.0f) * insideMask);
                _2363 = _2461;
                sideSign = 0.0f;
            }
            else
            {
                float collar = exp(-pow(max(_1337 - canoeW, max(_1295 - _1289, 0.0f)) * 1.53846156597137451171875f, 2.0f)) * (1.0f - smoothstep(_1340, _1289 + 1.25f, _1295));
                float3 _2458 = _2363;
                _2458.y = _2458.y + (((0.04500000178813934326171875f * collar) * lerp(0.550000011920928955078125f, 1.25f, clamp((_1289 - _1286) / (2.0f * _1289), 0.0f, 1.0f))) * smoothstep(-0.3499999940395355224609375f, 0.1500000059604644775390625f, _1283));
                _2363 = _2458;
                if (_1280 >= 0.0f)
                {
                    sideSign = 1.0f;
                }
                else
                {
                    sideSign = -1.0f;
                }
                float2 outXZ = float2(parameters_boatInvRow0.x, parameters_boatInvRow0.z) * sideSign;
                waveNormal = normalize(waveNormal + (float3(outXZ.x, 0.0f, outXZ.y) * (0.119999997317790985107421875f * collar)));
                sideSign = collar * 0.14000000059604644775390625f;
            }
        }
        else
        {
            sideSign = 0.0f;
        }
        float _1422 = abs(abs(_1280) - 2.2999999523162841796875f);
        if (_1422 < 0.300000011920928955078125f)
        {
            _19 = _1295 < 2.349999904632568359375f;
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 > (-0.25f);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 < 0.550000011920928955078125f;
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            float3 _2464 = _2363;
            _2464.y = _2464.y - ((max(_1283 + 0.0199999995529651641845703125f, 0.0f) * ((1.0f - smoothstep(0.100000001490116119384765625f, 0.2599999904632568359375f, _1422)) * (1.0f - smoothstep(1.9500000476837158203125f, 2.2999999523162841796875f, _1295)))) * 0.85000002384185791015625f);
            _2363 = _2464;
        }
    }
    else
    {
        sideSign = 0.0f;
    }
    float4 _1485 = mul(draw_viewProjection, float4(_2363, 1.0f));
    gl_Position = _1485;
    entryPointParam_oceanWaterVertex_worldPosition = _2363;
    entryPointParam_oceanWaterVertex_worldNormal = waveNormal;
    entryPointParam_oceanWaterVertex_texcoord = _2365;
    entryPointParam_oceanWaterVertex_vertexColor = float4(clamp(_2299.w + (sideSign * 0.3499999940395355224609375f), 0.0f, 1.0f), swellAmp, 0.0f, 1.0f);
    entryPointParam_oceanWaterVertex_objectPosition = _2367;
    entryPointParam_oceanWaterVertex_texcoord1 = _2368;
    entryPointParam_oceanWaterVertex_texcoord2 = _2369;
    entryPointParam_oceanWaterVertex_texcoord3 = _2370;
    entryPointParam_oceanWaterVertex_worldTangent = _2371;
    entryPointParam_oceanWaterVertex_currClip = _1485;
    entryPointParam_oceanWaterVertex_prevClip = _1485;
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_VertexIndex = int(stage_input.gl_VertexIndex);
    gl_InstanceIndex = int(stage_input.gl_InstanceIndex);
    input_position = stage_input.input_position;
    input_uv = stage_input.input_uv;
    input_jointIndices = stage_input.input_jointIndices;
    input_jointWeights = stage_input.input_jointWeights;
    input_uv1 = stage_input.input_uv1;
    input_uv2 = stage_input.input_uv2;
    input_uv3 = stage_input.input_uv3;
    input_tangent = stage_input.input_tangent;
    input_instanceCol0 = stage_input.input_instanceCol0;
    input_instanceCol1 = stage_input.input_instanceCol1;
    input_instanceCol2 = stage_input.input_instanceCol2;
    input_instanceCol3 = stage_input.input_instanceCol3;
    vert_main();
    SPIRV_Cross_Output stage_output;
    stage_output.gl_Position = gl_Position;
    stage_output.entryPointParam_oceanWaterVertex_worldPosition = entryPointParam_oceanWaterVertex_worldPosition;
    stage_output.entryPointParam_oceanWaterVertex_worldNormal = entryPointParam_oceanWaterVertex_worldNormal;
    stage_output.entryPointParam_oceanWaterVertex_texcoord = entryPointParam_oceanWaterVertex_texcoord;
    stage_output.entryPointParam_oceanWaterVertex_vertexColor = entryPointParam_oceanWaterVertex_vertexColor;
    stage_output.entryPointParam_oceanWaterVertex_objectPosition = entryPointParam_oceanWaterVertex_objectPosition;
    stage_output.entryPointParam_oceanWaterVertex_texcoord1 = entryPointParam_oceanWaterVertex_texcoord1;
    stage_output.entryPointParam_oceanWaterVertex_texcoord2 = entryPointParam_oceanWaterVertex_texcoord2;
    stage_output.entryPointParam_oceanWaterVertex_texcoord3 = entryPointParam_oceanWaterVertex_texcoord3;
    stage_output.entryPointParam_oceanWaterVertex_worldTangent = entryPointParam_oceanWaterVertex_worldTangent;
    stage_output.entryPointParam_oceanWaterVertex_currClip = entryPointParam_oceanWaterVertex_currClip;
    stage_output.entryPointParam_oceanWaterVertex_prevClip = entryPointParam_oceanWaterVertex_prevClip;
    return stage_output;
}
