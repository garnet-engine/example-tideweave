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

static const float4 _1171[7] = { float4(0.847999989986419677734375f, 0.5299999713897705078125f, 34.0f, 0.3400000035762786865234375f), float4(0.4230000078678131103515625f, 0.90600001811981201171875f, 22.5f, 0.23999999463558197021484375f), float4(-0.545000016689300537109375f, 0.8389999866485595703125f, 15.0f, 0.1599999964237213134765625f), float4(0.939999997615814208984375f, -0.34200000762939453125f, 10.5f, 0.100000001490116119384765625f), float4(-0.865999996662139892578125f, 0.5f, 7.19999980926513671875f, 0.0599999986588954925537109375f), float4(0.259000003337860107421875f, -0.966000020503997802734375f, 4.80000019073486328125f, 0.0350000001490116119384765625f), float4(0.60000002384185791015625f, -0.800000011920928955078125f, 57.0f, 0.3300000131130218505859375f) };
static const float _1240[7] = { 0.4000000059604644775390625f, 1.89999997615814208984375f, 3.2999999523162841796875f, 0.800000011920928955078125f, 2.5f, 4.69999980926513671875f, 2.099999904632568359375f };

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
    float4 parameters_squall : packoffset(c7);
    float4 parameters_boatInvRow0 : packoffset(c8);
    float4 parameters_boatInvRow1 : packoffset(c9);
    float4 parameters_boatInvRow2 : packoffset(c10);
    float4 parameters_boatHull : packoffset(c11);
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
    float2 _2690 = input_uv;
    float4 _2692 = input_jointIndices;
    float4 _2693 = input_jointWeights;
    float2 _2695 = input_uv1;
    float2 _2696 = input_uv2;
    float2 _2697 = input_uv3;
    float4 _2698 = input_tangent;
    float4 _2699 = input_instanceCol0;
    float4 _2700 = input_instanceCol1;
    float4 _2701 = input_instanceCol2;
    float4 _2702 = input_instanceCol3;
    int _1802 = int(draw_morphParams.x + 0.5f);
    float3 _1777;
    if (_1802 > 0)
    {
        int _1810 = max(int(draw_morphParams.y + 0.5f), 1);
        int _1815 = max(int(draw_morphParams.z + 0.5f), 1);
        int _1820 = max(int(draw_morphParams.w + 0.5f), 1);
        int _1822 = gl_VertexIndex - _1810 * (gl_VertexIndex / _1810);
        int _1823 = gl_VertexIndex / _1810;
        bool _1827 = draw_clusterParams.w > 0.5f;
        int _1780 = 0;
        _1777 = input_position;
        int _1781;
        float _2267;
        for (;;)
        {
            bool _1830_ladder_break = false;
            do
            {
                if (!(_1780 < 8))
                {
                    _1830_ladder_break = true;
                    break;
                }
                if (_1780 >= _1802)
                {
                    _1830_ladder_break = true;
                    break;
                }
                do
                {
                    if (_1780 == 0)
                    {
                        _2267 = draw_morphWeights.data[0].x;
                        break;
                    }
                    if (_1780 == 1)
                    {
                        _2267 = draw_morphWeights.data[0].y;
                        break;
                    }
                    if (_1780 == 2)
                    {
                        _2267 = draw_morphWeights.data[0].z;
                        break;
                    }
                    if (_1780 == 3)
                    {
                        _2267 = draw_morphWeights.data[0].w;
                        break;
                    }
                    if (_1780 == 4)
                    {
                        _2267 = draw_morphWeights.data[1].x;
                        break;
                    }
                    if (_1780 == 5)
                    {
                        _2267 = draw_morphWeights.data[1].y;
                        break;
                    }
                    if (_1780 == 6)
                    {
                        _2267 = draw_morphWeights.data[1].z;
                        break;
                    }
                    _2267 = draw_morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2267) < 9.9999999747524270787835121154785e-07f)
                {
                    break;
                }
                int _1850 = ((_1780 * 2) * _1815) + _1823;
                if (_1827)
                {
                    _1781 = (_1820 - 1) - _1850;
                }
                else
                {
                    _1781 = _1850;
                }
                _1777 += (morphTargetsImage.Load(int3(int2(_1822, _1781), 0)).xyz * _2267);
                break;
            } while(false);
            if (_1830_ladder_break)
            {
                break;
            }
            _1780++;
            continue;
        }
    }
    else
    {
        _1777 = input_position;
    }
    float4x4 _1785;
    if (draw_instanceParams.x > 0.5f)
    {
        _1785 = transpose(float4x4(_2699, _2700, _2701, _2702));
    }
    else
    {
        _1785 = draw_models.data[uint(gl_InstanceIndex)];
    }
    if (draw_attributes.w > 0.0f)
    {
        int4 _1953 = int4(_2692);
        int _1957 = _1953.x;
        int _1971 = _1953.y;
        int _1997 = _1953.z;
        int _2023 = _1953.w;
        _1785 = mul(_1785, float4x4((((draw_joints.data[_1957][0] * _2693.x) + (draw_joints.data[_1971][0] * _2693.y)) + (draw_joints.data[_1997][0] * _2693.z)) + (draw_joints.data[_2023][0] * _2693.w), (((draw_joints.data[_1957][1] * _2693.x) + (draw_joints.data[_1971][1] * _2693.y)) + (draw_joints.data[_1997][1] * _2693.z)) + (draw_joints.data[_2023][1] * _2693.w), (((draw_joints.data[_1957][2] * _2693.x) + (draw_joints.data[_1971][2] * _2693.y)) + (draw_joints.data[_1997][2] * _2693.z)) + (draw_joints.data[_2023][2] * _2693.w), (((draw_joints.data[_1957][3] * _2693.x) + (draw_joints.data[_1971][3] * _2693.y)) + (draw_joints.data[_1997][3] * _2693.z)) + (draw_joints.data[_2023][3] * _2693.w)));
    }
    else
    {
    }
    float3 _2591 = mul(_1785, float4(_1777, 1.0f)).xyz;
    float4 _2599;
    if (draw_probeGrid.w > 0.5f)
    {
        _2599 = float4(mul(_1785, float4(_2698.xyz, 0.0f)).xyz, _2698.w);
    }
    else
    {
        _2599 = float4(0.0f, 0.0f, 0.0f, 1.0f);
    }
    float2 _1787;
    if (draw_attributes.x > 0.0f)
    {
        _1787 = _2690;
    }
    else
    {
        _1787 = 0.0f.xx;
    }
    float2 _2593 = _1787;
    if (draw_attributes.x > 1.5f)
    {
        _1787 = _2695;
    }
    else
    {
        _1787 = _2593;
    }
    float2 _2596 = _1787;
    if (draw_attributes.x > 2.5f)
    {
        _1787 = _2696;
    }
    else
    {
        _1787 = _2593;
    }
    float2 _2597 = _1787;
    if (draw_attributes.x > 3.5f)
    {
        _1787 = _2697;
    }
    else
    {
        _1787 = _2593;
    }
    float2 _2598 = _1787;
    float3 _2595 = _1777;
    float3 _2653 = _2591;
    float2 _2655 = _2593;
    float3 _2657 = _2595;
    float2 _2658 = _2596;
    float2 _2659 = _2597;
    float2 _2660 = _2598;
    float4 _2661 = _2599;
    float _2412;
    if (parameters_shelf.w > 0.0f)
    {
        _2412 = length((_2591.xz - parameters_shelf.xy) * float2(parameters_shelf.w, 1.0f)) - parameters_shelf.z;
    }
    else
    {
        _2412 = 0.0f;
    }
    if (parameters_otherShelf.w > 0.0f)
    {
        _2412 = min(_2412, length((_2591.xz - parameters_otherShelf.xy) * float2(parameters_otherShelf.w, 1.0f)) - parameters_otherShelf.z);
    }
    float _2435 = smoothstep(22.0f, 322.0f, _2412);
    float exposure = _2435;
    float _2439 = max(parameters_shoreFocus.z, 1.0f);
    float _2451 = clamp((length(_2591.xz - parameters_shoreFocus.xy) - _2439) / (max(parameters_shoreFocus.w, _2439 + 1.0f) - _2439), 0.0f, 1.0f);
    float _2460 = min(lerp(0.2800000011920928955078125f, 1.0f, (_2451 * _2451) * (3.0f - (2.0f * _2451))), lerp(0.2700000107288360595703125f, 1.0f, smoothstep(-40.0f, 0.0f, _2412)));
    float3 _1080 = _2653;
    float storm = (smoothstep(0.60000002384185791015625f, 0.984000027179718017578125f, cos(parameters_squall.x - dot(_1080.xz, parameters_squall.yz))) * _2435) * parameters_squall.w;
    float swellAmp = ((max(parameters_swellParams.x, 0.0f) * max(parameters_waveScale, 0.20000000298023223876953125f)) * _2460) * ((1.0f + (0.920000016689300537109375f * _2435)) + (0.550000011920928955078125f * storm));
    float _1119 = clamp(parameters_swellParams.w + (storm * 0.699999988079071044921875f), 0.0f, 1.75f);
    float3 _2481 = 0.0f.xxx;
    int _2482 = 0;
    float3 _2483 = float3(1.0f, 0.0f, 0.0f);
    float3 _2484 = float3(0.0f, 0.0f, 1.0f);
    float _2485 = 0.0f;
    float _2487;
    for (;;)
    {
        if (!(_2482 < 7))
        {
            break;
        }
        int _2499 = _2482;
        float _2504 = 6.283185482025146484375f / _1171[_2499].z;
        if (_2499 == 6)
        {
            _2487 = _2435;
        }
        else
        {
            _2487 = 1.0f;
        }
        float _2520 = (_1171[_2499].w * swellAmp) * _2487;
        float _2522 = clamp(_1119 * 0.23999999463558197021484375f, 0.0f, 0.4199999868869781494140625f);
        int _2528 = _2482;
        float _2531 = ((_2504 * dot(_1171[_2499].xy, _1080.xz)) - ((_2504 * (sqrt(1.5613100528717041015625f * _1171[_2499].z) * max(parameters_swellParams.y, 0.100000001490116119384765625f))) * parameters_windAndTime.w)) + _1240[_2528];
        float _2532 = sin(_2531);
        float _2533 = cos(_2531);
        float _2537 = (_2522 * _2520) * _2533;
        float3 _2737 = _2481;
        _2737.x = _2737.x + (_1171[_2499].x * _2537);
        _2737.y = _2737.y + (_2520 * _2532);
        _2737.z = _2737.z + (_1171[_2499].y * _2537);
        _2481 = _2737;
        float _2550 = _2504 * _2520;
        float _2551 = -_1171[_2499].x;
        float _2554 = (_2522 * _2550) * _2532;
        float _2556 = _2550 * _2533;
        float _2559 = (_2551 * _1171[_2499].y) * _2554;
        _2482++;
        _2483 += float3((_2551 * _1171[_2499].x) * _2554, _1171[_2499].x * _2556, _2559);
        _2484 += float3(_2559, _1171[_2499].y * _2556, ((-_1171[_2499].y) * _1171[_2499].y) * _2554);
        _2485 += (max(_2532, 0.0f) * (_2520 * _2504));
        continue;
    }
    float3 waveNormal = normalize(cross(_2484, _2483));
    float4 _2589 = float4(_2481, clamp(_2485 * 1.4500000476837158203125f, 0.0f, 1.0f));
    float4 gerstner = _2589;
    _2653 += _2589.xyz;
    if (storm > 0.0f)
    {
        float3 _1326 = _2653;
        float _1328 = dot(float2(0.99277400970458984375f, -0.119999997317790985107421875f), _1326.xz);
        float2 bend = (float2(0.090999998152256011962890625f, 0.1809999942779541015625f) * _1328) + (float2(-0.4199999868869781494140625f, 0.63999998569488525390625f) * parameters_windAndTime.w);
        float packet = (0.1270000040531158447265625f * _1328) + (0.564999997615814208984375f * parameters_windAndTime.w);
        float group = 0.839999973773956298828125f + (0.1599999964237213134765625f * cos(packet));
        float f = ((0.349065840244293212890625f * dot(float2(0.119999997317790985107421875f, 0.99277400970458984375f), _1326.xz)) - (1.85000002384185791015625f * parameters_windAndTime.w)) + dot(sin(bend), float2(0.7200000286102294921875f, 0.310000002384185791015625f));
        float a = (1.85000002384185791015625f * storm) * group;
        float _1368 = sin(f);
        float _1369 = cos(f);
        float _1374 = (2.0f * _1368) * _1368;
        float slope = (((0.349065840244293212890625f * a) * _1369) * (1.0f + (0.87999999523162841796875f * _1368))) / (1.0f + ((0.3281219005584716796875f * a) * ((0.4199999868869781494140625f * (1.0f - _1374)) - _1368)));
        float _1392 = 1.0f + (0.4199999868869781494140625f * _1368);
        float2 _1395 = _1326.xz + (float2(0.119999997317790985107421875f, 0.99277400970458984375f) * (((0.939999997615814208984375f * a) * _1369) * _1392));
        float3 _2747 = _1326;
        _2747.x = _1395.x;
        _2747.z = _1395.y;
        float profile = _1368 + (0.2199999988079071044921875f * (_1374 - 1.0f));
        float da = ((-0.037592001259326934814453125f) * storm) * sin(packet);
        float2 gradient = (float2(0.119999997317790985107421875f, 0.99277400970458984375f) * slope) + (float2(0.99277400970458984375f, -0.119999997317790985107421875f) * ((profile * da) + (slope * ((dot(cos(bend), float2(0.06552000343799591064453125f, 0.0561099983751773834228515625f)) * 2.86478900909423828125f) - (((0.939999997615814208984375f * _1369) * _1392) * da)))));
        _2747.y = _2747.y + (a * profile);
        _2653 = _2747;
        waveNormal = normalize(waveNormal - (float3(gradient.x, 0.0f, gradient.y) * waveNormal.y));
        float4 _1441 = gerstner;
        _1441.w = max(_1441.w, (storm * group) * smoothstep(0.4900000095367431640625f, 0.9700000286102294921875f, _1368));
        gerstner = _1441;
    }
    bool _23;
    if (parameters_sweRegion.w > 0.5f)
    {
        _23 = parameters_sweRegion.z > 0.00999999977648258209228515625f;
    }
    else
    {
        _23 = false;
    }
    if (_23)
    {
        float2 sweUV = (_2653.xz - parameters_sweRegion.xy) / parameters_sweRegion.z.xx;
        float2 _1477 = min(sweUV, 1.0f.xx - sweUV);
        float _1481 = smoothstep(0.00999999977648258209228515625f, 0.14000000059604644775390625f, min(_1477.x, _1477.y));
        if (_1481 > 0.001000000047497451305389404296875f)
        {
            float3 _2755 = _2653;
            _2755.y = _2755.y + ((((normalMap.SampleLevel(_normalMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 2.0f) - 1.0f) * 0.36000001430511474609375f) * _1481);
            _2653 = _2755;
        }
    }
    float sideSign;
    if (parameters_boatHull.w > 0.5f)
    {
        float3 _1513 = _2653;
        float4 wp4 = float4(_1513, 1.0f);
        float _1517 = dot(parameters_boatInvRow0, wp4);
        float _1520 = dot(parameters_boatInvRow1, wp4);
        float _1523 = dot(parameters_boatInvRow2, wp4);
        float _1526 = max(parameters_boatHull.x, 0.5f);
        float _1529 = max(parameters_boatHull.y, 0.100000001490116119384765625f);
        float _1532 = abs(_1523);
        if (_1532 < (_1526 + 1.35000002384185791015625f))
        {
            _23 = abs(_1517) < (_1529 + 1.64999997615814208984375f);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 > (-0.449999988079071044921875f);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 < (parameters_boatHull.z + 0.75f);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            float _1565 = clamp(_1532 / _1526, 0.0f, 1.0f);
            float canoeW = _1529 * pow(max(1.0f - (_1565 * _1565), 0.0f), 0.4199999868869781494140625f);
            float _1573 = abs(_1517);
            float _1576 = _1526 * 0.85000002384185791015625f;
            float insideMask = (1.0f - smoothstep(canoeW * 0.7200000286102294921875f, canoeW + 0.1599999964237213134765625f, _1573)) * (1.0f - smoothstep(_1576, _1526 + 0.1599999964237213134765625f, _1532));
            if (insideMask > 0.001000000047497451305389404296875f)
            {
                float3 _2761 = _2653;
                _2761.y = _2761.y - (max(_1520 + 0.07999999821186065673828125f, 0.0f) * insideMask);
                _2653 = _2761;
                sideSign = 0.0f;
            }
            else
            {
                float collar = exp(-pow(max(_1573 - canoeW, max(_1532 - _1526, 0.0f)) * 1.53846156597137451171875f, 2.0f)) * (1.0f - smoothstep(_1576, _1526 + 1.25f, _1532));
                float3 _2758 = _2653;
                _2758.y = _2758.y + (((0.04500000178813934326171875f * collar) * lerp(0.550000011920928955078125f, 1.25f, clamp((_1526 - _1523) / (2.0f * _1526), 0.0f, 1.0f))) * smoothstep(-0.3499999940395355224609375f, 0.1500000059604644775390625f, _1520));
                _2653 = _2758;
                if (_1517 >= 0.0f)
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
        float _1656 = abs(abs(_1517) - 2.2999999523162841796875f);
        if (_1656 < 0.300000011920928955078125f)
        {
            _23 = _1532 < 2.349999904632568359375f;
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 > (-0.25f);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 < 0.550000011920928955078125f;
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            float3 _2764 = _2653;
            _2764.y = _2764.y - ((max(_1520 + 0.0199999995529651641845703125f, 0.0f) * ((1.0f - smoothstep(0.100000001490116119384765625f, 0.2599999904632568359375f, _1656)) * (1.0f - smoothstep(1.9500000476837158203125f, 2.2999999523162841796875f, _1532)))) * 0.85000002384185791015625f);
            _2653 = _2764;
        }
    }
    else
    {
        sideSign = 0.0f;
    }
    float4 _1721 = mul(draw_viewProjection, float4(_2653, 1.0f));
    gl_Position = _1721;
    entryPointParam_oceanWaterVertex_worldPosition = _2653;
    entryPointParam_oceanWaterVertex_worldNormal = waveNormal;
    entryPointParam_oceanWaterVertex_texcoord = _2655;
    entryPointParam_oceanWaterVertex_vertexColor = float4(clamp(gerstner.w + (sideSign * 0.3499999940395355224609375f), 0.0f, 1.0f), _2460, exposure, storm);
    entryPointParam_oceanWaterVertex_objectPosition = _2657;
    entryPointParam_oceanWaterVertex_texcoord1 = _2658;
    entryPointParam_oceanWaterVertex_texcoord2 = _2659;
    entryPointParam_oceanWaterVertex_texcoord3 = _2660;
    entryPointParam_oceanWaterVertex_worldTangent = _2661;
    entryPointParam_oceanWaterVertex_currClip = _1721;
    entryPointParam_oceanWaterVertex_prevClip = _1721;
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
