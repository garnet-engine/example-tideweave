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

static const float4 _1143[7] = { float4(0.847999989986419677734375f, 0.5299999713897705078125f, 34.0f, 0.3400000035762786865234375f), float4(0.4230000078678131103515625f, 0.90600001811981201171875f, 22.5f, 0.23999999463558197021484375f), float4(-0.545000016689300537109375f, 0.8389999866485595703125f, 15.0f, 0.1599999964237213134765625f), float4(0.939999997615814208984375f, -0.34200000762939453125f, 10.5f, 0.100000001490116119384765625f), float4(-0.865999996662139892578125f, 0.5f, 7.19999980926513671875f, 0.0599999986588954925537109375f), float4(0.259000003337860107421875f, -0.966000020503997802734375f, 4.80000019073486328125f, 0.0350000001490116119384765625f), float4(0.60000002384185791015625f, -0.800000011920928955078125f, 57.0f, 0.3300000131130218505859375f) };
static const float _1213[7] = { 0.4000000059604644775390625f, 1.89999997615814208984375f, 3.2999999523162841796875f, 0.800000011920928955078125f, 2.5f, 4.69999980926513671875f, 2.099999904632568359375f };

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
    float4 parameters_shelf : packoffset(c4);
    float4 parameters_otherShelf : packoffset(c5);
    float4 parameters_windAndTime : packoffset(c6);
    float4 parameters_boatInvRow0 : packoffset(c7);
    float4 parameters_boatInvRow1 : packoffset(c8);
    float4 parameters_boatInvRow2 : packoffset(c9);
    float4 parameters_boatHull : packoffset(c10);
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
    float2 _2536 = input_uv;
    float4 _2538 = input_jointIndices;
    float4 _2539 = input_jointWeights;
    float2 _2541 = input_uv1;
    float2 _2542 = input_uv2;
    float2 _2543 = input_uv3;
    float4 _2544 = input_tangent;
    float4 _2545 = input_instanceCol0;
    float4 _2546 = input_instanceCol1;
    float4 _2547 = input_instanceCol2;
    float4 _2548 = input_instanceCol3;
    int _1648 = int(draw_morphParams.x + 0.5f);
    float3 _1623;
    if (_1648 > 0)
    {
        int _1656 = max(int(draw_morphParams.y + 0.5f), 1);
        int _1661 = max(int(draw_morphParams.z + 0.5f), 1);
        int _1666 = max(int(draw_morphParams.w + 0.5f), 1);
        int _1668 = gl_VertexIndex - _1656 * (gl_VertexIndex / _1656);
        int _1669 = gl_VertexIndex / _1656;
        bool _1673 = draw_clusterParams.w > 0.5f;
        int _1626 = 0;
        _1623 = input_position;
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
                        _2113 = draw_morphWeights.data[0].x;
                        break;
                    }
                    if (_1626 == 1)
                    {
                        _2113 = draw_morphWeights.data[0].y;
                        break;
                    }
                    if (_1626 == 2)
                    {
                        _2113 = draw_morphWeights.data[0].z;
                        break;
                    }
                    if (_1626 == 3)
                    {
                        _2113 = draw_morphWeights.data[0].w;
                        break;
                    }
                    if (_1626 == 4)
                    {
                        _2113 = draw_morphWeights.data[1].x;
                        break;
                    }
                    if (_1626 == 5)
                    {
                        _2113 = draw_morphWeights.data[1].y;
                        break;
                    }
                    if (_1626 == 6)
                    {
                        _2113 = draw_morphWeights.data[1].z;
                        break;
                    }
                    _2113 = draw_morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2113) < 9.9999999747524270787835121154785e-07f)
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
                _1623 += (morphTargetsImage.Load(int3(int2(_1668, _1627), 0)).xyz * _2113);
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
        _1623 = input_position;
    }
    float4x4 _1631;
    if (draw_instanceParams.x > 0.5f)
    {
        _1631 = transpose(float4x4(_2545, _2546, _2547, _2548));
    }
    else
    {
        _1631 = draw_models.data[uint(gl_InstanceIndex)];
    }
    if (draw_attributes.w > 0.0f)
    {
        int4 _1799 = int4(_2538);
        int _1803 = _1799.x;
        int _1817 = _1799.y;
        int _1843 = _1799.z;
        int _1869 = _1799.w;
        _1631 = mul(_1631, float4x4((((draw_joints.data[_1803][0] * _2539.x) + (draw_joints.data[_1817][0] * _2539.y)) + (draw_joints.data[_1843][0] * _2539.z)) + (draw_joints.data[_1869][0] * _2539.w), (((draw_joints.data[_1803][1] * _2539.x) + (draw_joints.data[_1817][1] * _2539.y)) + (draw_joints.data[_1843][1] * _2539.z)) + (draw_joints.data[_1869][1] * _2539.w), (((draw_joints.data[_1803][2] * _2539.x) + (draw_joints.data[_1817][2] * _2539.y)) + (draw_joints.data[_1843][2] * _2539.z)) + (draw_joints.data[_1869][2] * _2539.w), (((draw_joints.data[_1803][3] * _2539.x) + (draw_joints.data[_1817][3] * _2539.y)) + (draw_joints.data[_1843][3] * _2539.z)) + (draw_joints.data[_1869][3] * _2539.w)));
    }
    else
    {
    }
    float3 _2437 = mul(_1631, float4(_1623, 1.0f)).xyz;
    float4 _2445;
    if (draw_probeGrid.w > 0.5f)
    {
        _2445 = float4(mul(_1631, float4(_2544.xyz, 0.0f)).xyz, _2544.w);
    }
    else
    {
        _2445 = float4(0.0f, 0.0f, 0.0f, 1.0f);
    }
    float2 _1633;
    if (draw_attributes.x > 0.0f)
    {
        _1633 = _2536;
    }
    else
    {
        _1633 = 0.0f.xx;
    }
    float2 _2439 = _1633;
    if (draw_attributes.x > 1.5f)
    {
        _1633 = _2541;
    }
    else
    {
        _1633 = _2439;
    }
    float2 _2442 = _1633;
    if (draw_attributes.x > 2.5f)
    {
        _1633 = _2542;
    }
    else
    {
        _1633 = _2439;
    }
    float2 _2443 = _1633;
    if (draw_attributes.x > 3.5f)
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
    if (parameters_shelf.w > 0.0f)
    {
        _2258 = length((_2437.xz - parameters_shelf.xy) * float2(parameters_shelf.w, 1.0f)) - parameters_shelf.z;
    }
    else
    {
        _2258 = 0.0f;
    }
    if (parameters_otherShelf.w > 0.0f)
    {
        _2258 = min(_2258, length((_2437.xz - parameters_otherShelf.xy) * float2(parameters_otherShelf.w, 1.0f)) - parameters_otherShelf.z);
    }
    float _2281 = smoothstep(22.0f, 322.0f, _2258);
    float exposure = _2281;
    float _2285 = max(parameters_shoreFocus.z, 1.0f);
    float _2297 = clamp((length(_2437.xz - parameters_shoreFocus.xy) - _2285) / (max(parameters_shoreFocus.w, _2285 + 1.0f) - _2285), 0.0f, 1.0f);
    float _2306 = min(lerp(0.2800000011920928955078125f, 1.0f, (_2297 * _2297) * (3.0f - (2.0f * _2297))), lerp(0.2700000107288360595703125f, 1.0f, smoothstep(-40.0f, 0.0f, _2258)));
    float swellAmp = ((max(parameters_swellParams.x, 0.0f) * max(parameters_waveScale, 0.20000000298023223876953125f)) * _2306) * (1.0f + (0.920000016689300537109375f * _2281));
    float _1092 = clamp(parameters_swellParams.w, 0.0f, 1.5f);
    float3 _2327 = 0.0f.xxx;
    int _2328 = 0;
    float3 _2329 = float3(1.0f, 0.0f, 0.0f);
    float3 _2330 = float3(0.0f, 0.0f, 1.0f);
    float _2331 = 0.0f;
    float _2333;
    for (;;)
    {
        if (!(_2328 < 7))
        {
            break;
        }
        int _2345 = _2328;
        float _2350 = 6.283185482025146484375f / _1143[_2345].z;
        if (_2345 == 6)
        {
            _2333 = _2281;
        }
        else
        {
            _2333 = 1.0f;
        }
        float _2366 = (_1143[_2345].w * swellAmp) * _2333;
        float _2368 = clamp(_1092 * 0.23999999463558197021484375f, 0.0f, 0.4199999868869781494140625f);
        float _2377 = ((_2350 * dot(_1143[_2345].xy, _2499.xz)) - ((_2350 * (sqrt(1.5613100528717041015625f * _1143[_2345].z) * max(parameters_swellParams.y, 0.100000001490116119384765625f))) * parameters_windAndTime.w)) + _1213[_2328];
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
        _2331 += (max(_2378, 0.0f) * (_2366 * _2350));
        continue;
    }
    float3 waveNormal = normalize(cross(_2330, _2329));
    float4 _2435 = float4(_2327, clamp(_2331 * 1.4500000476837158203125f, 0.0f, 1.0f));
    _2499 += _2435.xyz;
    bool _21;
    if (parameters_sweRegion.w > 0.5f)
    {
        _21 = parameters_sweRegion.z > 0.00999999977648258209228515625f;
    }
    else
    {
        _21 = false;
    }
    if (_21)
    {
        float2 sweUV = (_2499.xz - parameters_sweRegion.xy) / parameters_sweRegion.z.xx;
        float2 _1322 = min(sweUV, 1.0f.xx - sweUV);
        float _1326 = smoothstep(0.00999999977648258209228515625f, 0.14000000059604644775390625f, min(_1322.x, _1322.y));
        if (_1326 > 0.001000000047497451305389404296875f)
        {
            float3 _2591 = _2499;
            _2591.y = _2591.y + ((((normalMap.SampleLevel(_normalMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 2.0f) - 1.0f) * 0.36000001430511474609375f) * _1326);
            _2499 = _2591;
        }
    }
    float sideSign;
    if (parameters_boatHull.w > 0.5f)
    {
        float3 _1357 = _2499;
        float4 wp4 = float4(_1357, 1.0f);
        float _1361 = dot(parameters_boatInvRow0, wp4);
        float _1364 = dot(parameters_boatInvRow1, wp4);
        float _1367 = dot(parameters_boatInvRow2, wp4);
        float _1370 = max(parameters_boatHull.x, 0.5f);
        float _1373 = max(parameters_boatHull.y, 0.100000001490116119384765625f);
        float _1376 = abs(_1367);
        if (_1376 < (_1370 + 1.35000002384185791015625f))
        {
            _21 = abs(_1361) < (_1373 + 1.64999997615814208984375f);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 > (-0.449999988079071044921875f);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 < (parameters_boatHull.z + 0.75f);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            float _1409 = clamp(_1376 / _1370, 0.0f, 1.0f);
            float canoeW = _1373 * pow(max(1.0f - (_1409 * _1409), 0.0f), 0.4199999868869781494140625f);
            float _1418 = abs(_1361);
            float _1421 = _1370 * 0.85000002384185791015625f;
            float insideMask = (1.0f - smoothstep(canoeW * 0.7200000286102294921875f, canoeW + 0.1599999964237213134765625f, _1418)) * (1.0f - smoothstep(_1421, _1370 + 0.1599999964237213134765625f, _1376));
            if (insideMask > 0.001000000047497451305389404296875f)
            {
                float3 _2597 = _2499;
                _2597.y = _2597.y - (max(_1364 + 0.07999999821186065673828125f, 0.0f) * insideMask);
                _2499 = _2597;
                sideSign = 0.0f;
            }
            else
            {
                float collar = exp(-pow(max(_1418 - canoeW, max(_1376 - _1370, 0.0f)) * 1.53846156597137451171875f, 2.0f)) * (1.0f - smoothstep(_1421, _1370 + 1.25f, _1376));
                float3 _2594 = _2499;
                _2594.y = _2594.y + (((0.04500000178813934326171875f * collar) * lerp(0.550000011920928955078125f, 1.25f, clamp((_1370 - _1367) / (2.0f * _1370), 0.0f, 1.0f))) * smoothstep(-0.3499999940395355224609375f, 0.1500000059604644775390625f, _1364));
                _2499 = _2594;
                if (_1361 >= 0.0f)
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
        float _1503 = abs(abs(_1361) - 2.2999999523162841796875f);
        if (_1503 < 0.300000011920928955078125f)
        {
            _21 = _1376 < 2.349999904632568359375f;
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 > (-0.25f);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 < 0.550000011920928955078125f;
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            float3 _2600 = _2499;
            _2600.y = _2600.y - ((max(_1364 + 0.0199999995529651641845703125f, 0.0f) * ((1.0f - smoothstep(0.100000001490116119384765625f, 0.2599999904632568359375f, _1503)) * (1.0f - smoothstep(1.9500000476837158203125f, 2.2999999523162841796875f, _1376)))) * 0.85000002384185791015625f);
            _2499 = _2600;
        }
    }
    else
    {
        sideSign = 0.0f;
    }
    float4 _1567 = mul(draw_viewProjection, float4(_2499, 1.0f));
    gl_Position = _1567;
    entryPointParam_oceanWaterVertex_worldPosition = _2499;
    entryPointParam_oceanWaterVertex_worldNormal = waveNormal;
    entryPointParam_oceanWaterVertex_texcoord = _2501;
    entryPointParam_oceanWaterVertex_vertexColor = float4(clamp(_2435.w + (sideSign * 0.3499999940395355224609375f), 0.0f, 1.0f), _2306, exposure, 1.0f);
    entryPointParam_oceanWaterVertex_objectPosition = _2503;
    entryPointParam_oceanWaterVertex_texcoord1 = _2504;
    entryPointParam_oceanWaterVertex_texcoord2 = _2505;
    entryPointParam_oceanWaterVertex_texcoord3 = _2506;
    entryPointParam_oceanWaterVertex_worldTangent = _2507;
    entryPointParam_oceanWaterVertex_currClip = _1567;
    entryPointParam_oceanWaterVertex_prevClip = _1567;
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
