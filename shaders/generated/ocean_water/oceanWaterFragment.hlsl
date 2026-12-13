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

Texture2D<float4> normalMap : register(t4, space0);
SamplerState _normalMap_sampler : register(s4, space0);
Texture2D<float4> sceneDepthImage : register(t8, space0);
SamplerState _sceneDepthImage_sampler : register(s8, space0);
Texture2D<float4> occlusionMap : register(t5, space0);
SamplerState _occlusionMap_sampler : register(s5, space0);
Texture2D<float4> shadowImage : register(t1, space0);
SamplerState _shadowImage_sampler : register(s1, space0);
Texture2D<float4> base : register(t0, space0);
SamplerState _base_sampler : register(s0, space0);

static float4 gl_FragCoord;
static float3 input_worldPosition;
static float3 input_worldNormal;
static float4 input_vertexColor;
static float4 entryPointParam_oceanWaterFragment;

struct SPIRV_Cross_Input
{
    float3 input_worldPosition : TEXCOORD0;
    float3 input_worldNormal : TEXCOORD1;
    float2 garnet_link2 : TEXCOORD2;
    float4 input_vertexColor : TEXCOORD3;
    float3 garnet_link4 : TEXCOORD4;
    float2 garnet_link5 : TEXCOORD5;
    float2 garnet_link6 : TEXCOORD6;
    float2 garnet_link7 : TEXCOORD7;
    float4 garnet_link8 : TEXCOORD8;
    float4 garnet_link9 : TEXCOORD9;
    float4 garnet_link10 : TEXCOORD10;
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 entryPointParam_oceanWaterFragment : SV_Target0;
};

uint2 spvTextureSize(Texture2D<float4> Tex, uint Level, out uint Param)
{
    uint2 ret;
    Tex.GetDimensions(Level, ret.x, ret.y, Param);
    return ret;
}

void frag_main()
{
    bool _3806 = false;
    if ((dot(draw_clipPlane.xyz, input_worldPosition) + draw_clipPlane.w) < 0.0f)
    {
        discard;
    }
    bool _7;
    float hullContactFoam;
    if (parameters_boatHull.w > 0.5f)
    {
        float4 wp4 = float4(input_worldPosition, 1.0f);
        float _160 = dot(parameters_boatInvRow0, wp4);
        float _164 = dot(parameters_boatInvRow1, wp4);
        float _171 = max(parameters_boatHull.x, 0.5f);
        float _179 = abs(dot(parameters_boatInvRow2, wp4));
        if (_179 < (_171 + 0.449999988079071044921875f))
        {
            _7 = _164 > (-0.64999997615814208984375f);
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            _7 = _164 < parameters_boatHull.z;
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            float _201 = clamp(_179 / _171, 0.0f, 1.0f);
            float canoeHalfW = max(parameters_boatHull.y, 0.100000001490116119384765625f) * pow(max(1.0f - (_201 * _201), 0.0f), 0.4199999868869781494140625f);
            if (_179 < _171)
            {
                _7 = abs(_160) < canoeHalfW;
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                discard;
            }
            hullContactFoam = (1.0f - smoothstep(0.0f, 0.23999999463558197021484375f, max(abs(_160) - canoeHalfW, max(_179 - _171, 0.0f)))) * smoothstep(-0.25f, 0.1599999964237213134765625f, _164);
        }
        else
        {
            hullContactFoam = 0.0f;
        }
    }
    else
    {
        hullContactFoam = 0.0f;
    }
    float _247 = max(parameters_waveScale, 0.20000000298023223876953125f);
    float3 N;
    if (length(input_worldNormal) > 9.9999997473787516355514526367188e-05f)
    {
        N = normalize(input_worldNormal);
    }
    else
    {
        N = float3(0.0f, 1.0f, 0.0f);
    }
    float2 windDir;
    if (length(parameters_windAndTime.xy) > 9.9999997473787516355514526367188e-05f)
    {
        windDir = normalize(parameters_windAndTime.xy);
    }
    else
    {
        windDir = float2(0.75f, 0.660000026226043701171875f);
    }
    float2 _289 = ((input_worldPosition.xz * 0.64999997615814208984375f) * _247) + (windDir * ((parameters_windAndTime.w * 0.4799999892711639404296875f) * clamp(parameters_windAndTime.z, 0.20000000298023223876953125f, 2.5f)));
    float2 _2204 = floor(_289);
    float2 _2205 = frac(_289);
    float2 _2210 = (_2205 * _2205) * (3.0f.xx - (_2205 * 2.0f));
    float2 _2226 = frac(_2204 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2231 = _2226 + dot(_2226, _2226 + 45.31999969482421875f.xx).xx;
    float2 _2239 = frac((_2204 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2244 = _2239 + dot(_2239, _2239 + 45.31999969482421875f.xx).xx;
    float2 _2252 = frac((_2204 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2257 = _2252 + dot(_2252, _2252 + 45.31999969482421875f.xx).xx;
    float2 _2265 = frac((_2204 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2270 = _2265 + dot(_2265, _2265 + 45.31999969482421875f.xx).xx;
    float _2218 = _2210.x;
    float r1 = (lerp(lerp(frac(_2231.x * _2231.y), frac(_2244.x * _2244.y), _2218), lerp(frac(_2257.x * _2257.y), frac(_2270.x * _2270.y), _2218), _2210.y) * 2.0f) - 1.0f;
    float2 _353 = ((input_worldPosition.xz * 1.4500000476837158203125f) * _247) - (float2(windDir.y, -windDir.x) * (parameters_windAndTime.w * 0.62000000476837158203125f));
    float2 _2277 = floor(_353);
    float2 _2278 = frac(_353);
    float2 _2283 = (_2278 * _2278) * (3.0f.xx - (_2278 * 2.0f));
    float2 _2299 = frac(_2277 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2304 = _2299 + dot(_2299, _2299 + 45.31999969482421875f.xx).xx;
    float2 _2312 = frac((_2277 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2317 = _2312 + dot(_2312, _2312 + 45.31999969482421875f.xx).xx;
    float2 _2325 = frac((_2277 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2330 = _2325 + dot(_2325, _2325 + 45.31999969482421875f.xx).xx;
    float2 _2338 = frac((_2277 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2343 = _2338 + dot(_2338, _2338 + 45.31999969482421875f.xx).xx;
    float _2291 = _2283.x;
    float r2 = (lerp(lerp(frac(_2304.x * _2304.y), frac(_2317.x * _2317.y), _2291), lerp(frac(_2330.x * _2330.y), frac(_2343.x * _2343.y), _2291), _2283.y) * 2.0f) - 1.0f;
    float3 _385 = N;
    float3 _387 = normalize(_385 + float3((((r1 * 0.04500000178813934326171875f) + (r2 * 0.0320000015199184417724609375f)) + (sin((_247 * ((input_worldPosition.x * 1.89999997615814208984375f) + (input_worldPosition.z * 1.2999999523162841796875f))) + (parameters_windAndTime.w * 2.2000000476837158203125f)) * 0.0089999996125698089599609375f)) * _247, 0.0f, ((r2 * 0.04500000178813934326171875f) - (r1 * 0.0320000015199184417724609375f)) * _247));
    if (parameters_sweRegion.w > 0.5f)
    {
        _7 = parameters_sweRegion.z > 0.00999999977648258209228515625f;
    }
    else
    {
        _7 = false;
    }
    float sweHeight;
    float sweFoam;
    float sweFoam_1;
    float2 sweUV;
    if (_7)
    {
        float2 sweUV_1 = (input_worldPosition.xz - parameters_sweRegion.xy) / parameters_sweRegion.z.xx;
        float2 _413 = min(sweUV_1, 1.0f.xx - sweUV_1);
        float _417 = smoothstep(0.00999999977648258209228515625f, 0.14000000059604644775390625f, min(_413.x, _413.y));
        if (_417 > 0.001000000047497451305389404296875f)
        {
            float4 _sampled = normalMap.SampleLevel(_normalMap_sampler, clamp(sweUV_1, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f);
            float2 sweGrad = (((_sampled.yz * 2.0f) - 1.0f.xx) * 0.920000016689300537109375f) * _417;
            N = normalize(float3(_387.x + sweGrad.x, max(_387.y, 0.2199999988079071044921875f), _387.z + sweGrad.y));
            sweHeight = (((_sampled.x * 2.0f) - 1.0f) * 0.36000001430511474609375f) * _417;
            sweFoam = _sampled.w * _417;
        }
        else
        {
            N = _387;
            sweHeight = 0.0f;
            sweFoam = 0.0f;
        }
        float _468 = sweHeight;
        float _469 = sweFoam;
        sweHeight = _417;
        sweUV = sweUV_1;
        sweFoam = _468;
        sweFoam_1 = _469;
    }
    else
    {
        sweHeight = 0.0f;
        sweUV = 0.5f.xx;
        N = _387;
        sweFoam = 0.0f;
        sweFoam_1 = 0.0f;
    }
    float3 _496 = normalize(draw_environment.data[2].xyz - input_worldPosition);
    float _2356;
    do
    {
        uint _2412_dummy_parameter;
        uint2 _2412 = spvTextureSize(sceneDepthImage, uint(0), _2412_dummy_parameter);
        float4 _2403 = sceneDepthImage.Load(int3(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0, 0), int2(float2(float(_2412.x), float(_2412.y))) - int2(1, 1)), 0).xy, 0));
        float _2405 = _2403.x;
        if (_2405 >= 1.0f)
        {
            _2356 = 1000000.0f;
            break;
        }
        float2 _2371 = ((gl_FragCoord.xy * draw_sceneDepthParams.xy) * 2.0f) - 1.0f.xx;
        _2371.y = _2371.y * draw_sceneDepthParams.w;
        float4 _2381 = mul(draw_inverseViewProjection, float4(_2371, _2405, 1.0f));
        _2356 = length((_2381.xyz / _2381.w.xxx) - input_worldPosition);
        break;
    } while(false);
    float _587 = max(_2356, 0.0f);
    float _594 = -(_587 / max(parameters_clarity, 0.25f));
    float _601 = exp(_594);
    float absorb = 1.0f - _601;
    float3 deepCol;
    if (length(draw_emission.xyz) > 0.001000000047497451305389404296875f)
    {
        deepCol = draw_emission.xyz;
    }
    else
    {
        deepCol = draw_tint.xyz * 0.20000000298023223876953125f;
    }
    float _624 = smoothstep(0.00999999977648258209228515625f, 0.10999999940395355224609375f, input_vertexColor.z);
    float _632 = max(_624, smoothstep(0.319999992847442626953125f, 0.949999988079071044921875f, input_vertexColor.y) * absorb);
    float2 _639 = (input_worldPosition.xz * 0.06599999964237213134765625f) - (windDir * (parameters_windAndTime.w * 0.07999999821186065673828125f));
    float2 _2422 = floor(_639);
    float2 _2423 = frac(_639);
    float2 _2428 = (_2423 * _2423) * (3.0f.xx - (_2423 * 2.0f));
    float2 _2444 = frac(_2422 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2449 = _2444 + dot(_2444, _2444 + 45.31999969482421875f.xx).xx;
    float2 _2457 = frac((_2422 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2462 = _2457 + dot(_2457, _2457 + 45.31999969482421875f.xx).xx;
    float2 _2470 = frac((_2422 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2475 = _2470 + dot(_2470, _2470 + 45.31999969482421875f.xx).xx;
    float2 _2483 = frac((_2422 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2488 = _2483 + dot(_2483, _2483 + 45.31999969482421875f.xx).xx;
    float _2436 = _2428.x;
    float2 _665 = (input_worldPosition.xz * 0.920000016689300537109375f) + float2(parameters_windAndTime.w * 0.3400000035762786865234375f, parameters_windAndTime.w * 0.20999999344348907470703125f);
    float2 _2495 = floor(_665);
    float2 _2496 = frac(_665);
    float2 _2501 = (_2496 * _2496) * (3.0f.xx - (_2496 * 2.0f));
    float2 _2517 = frac(_2495 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2522 = _2517 + dot(_2517, _2517 + 45.31999969482421875f.xx).xx;
    float2 _2530 = frac((_2495 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2535 = _2530 + dot(_2530, _2530 + 45.31999969482421875f.xx).xx;
    float2 _2543 = frac((_2495 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2548 = _2543 + dot(_2543, _2543 + 45.31999969482421875f.xx).xx;
    float2 _2556 = frac((_2495 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2561 = _2556 + dot(_2556, _2556 + 45.31999969482421875f.xx).xx;
    float _2509 = _2501.x;
    float2 _675 = (input_worldPosition.xz * 1.37999999523162841796875f) - float2(parameters_windAndTime.w * 0.2700000107288360595703125f, parameters_windAndTime.w * (-0.310000002384185791015625f));
    float2 _2568 = floor(_675);
    float2 _2569 = frac(_675);
    float2 _2574 = (_2569 * _2569) * (3.0f.xx - (_2569 * 2.0f));
    float2 _2590 = frac(_2568 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2595 = _2590 + dot(_2590, _2590 + 45.31999969482421875f.xx).xx;
    float2 _2603 = frac((_2568 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2608 = _2603 + dot(_2603, _2603 + 45.31999969482421875f.xx).xx;
    float2 _2616 = frac((_2568 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2621 = _2616 + dot(_2616, _2616 + 45.31999969482421875f.xx).xx;
    float2 _2629 = frac((_2568 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2634 = _2629 + dot(_2629, _2629 + 45.31999969482421875f.xx).xx;
    float _2582 = _2574.x;
    float _678 = pow(lerp(lerp(frac(_2522.x * _2522.y), frac(_2535.x * _2535.y), _2509), lerp(frac(_2548.x * _2548.y), frac(_2561.x * _2561.y), _2509), _2501.y) * lerp(lerp(frac(_2595.x * _2595.y), frac(_2608.x * _2608.y), _2582), lerp(frac(_2621.x * _2621.y), frac(_2634.x * _2634.y), _2582), _2574.y), 1.4500000476837158203125f);
    if (parameters_swellParams.z > 0.5f)
    {
        _7 = sweHeight > 0.001000000047497451305389404296875f;
    }
    else
    {
        _7 = false;
    }
    float causticVal;
    if (_7)
    {
        causticVal = lerp(_678, (max((occlusionMap.SampleLevel(_occlusionMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 3.2000000476837158203125f) - 0.64999997615814208984375f, 0.0f) * 0.949999988079071044921875f) + (_678 * 0.25f), sweHeight);
    }
    else
    {
        causticVal = _678;
    }
    float3 sunDir = normalize(float3(0.4000000059604644775390625f, 0.800000011920928955078125f, 0.4000000059604644775390625f));
    float3 sunRad = 1.0f.xxx;
    int _2646 = int(draw_environment.data[0].w);
    int i = 0;
    float vis;
    float3 _2657;
    float _2658;
    float _2715;
    bool _2716;
    int _2717;
    int _2718;
    float _2719;
    float _2720;
    float4x4 _2721;
    bool _2722;
    bool _2723;
    bool _2724;
    float _2725;
    float4x4 _2726;
    float _3122;
    bool _3123;
    float _3325;
    bool _3326;
    float2 _3527;
    for (;;)
    {
        if (!(i < 8))
        {
            vis = 1.0f;
            break;
        }
        if (i >= _2646)
        {
            vis = 1.0f;
            break;
        }
        if (draw_environment.data[4 + (2 * i)].w == 0.0f)
        {
            int _2661 = 2 * i;
            int _2662 = 4 + _2661;
            bool _2667 = draw_environment.data[_2662].w > 0.0f;
            if (_2667)
            {
                _2657 = draw_environment.data[_2662].xyz - input_worldPosition;
            }
            else
            {
                _2657 = draw_environment.data[_2662].xyz;
            }
            float _2676 = max(length(_2657), 9.9999999747524270787835121154785e-07f);
            sunDir = _2657 / _2676.xxx;
            if (_2667)
            {
                _2658 = max(1.0f - (_2676 / draw_environment.data[_2662].w), 0.0f);
            }
            else
            {
                _2658 = 1.0f;
            }
            if (dot(draw_spotCones.data[i].xyz, draw_spotCones.data[i].xyz) > 0.0f)
            {
                _2658 *= smoothstep(draw_spotCones.data[i].w, draw_environment.data[5 + _2661].w, dot(-sunDir, draw_spotCones.data[i].xyz));
            }
            sunRad = (draw_environment.data[5 + _2661].xyz * _2658) * _2658;
            do
            {
                float _2731 = clamp(sunDir.y, 0.0f, 1.0f);
                float _2733 = frac(52.98291778564453125f * frac(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375f, 0.005837149918079376220703125f)))) * 6.283185482025146484375f;
                if (draw_shadow.w == 4.0f)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = draw_shadow.w == 5.0f;
                }
                if (_2716)
                {
                    int _2751 = int(draw_cascadeShadow.data[13].x);
                    if (_2751 < 2)
                    {
                        _2715 = 1.0f;
                        break;
                    }
                    float4x4 _3112 = transpose(float4x4(draw_cascadeShadow.data[0], draw_cascadeShadow.data[1], draw_cascadeShadow.data[2], draw_cascadeShadow.data[3]));
                    float4x4 _3116 = transpose(float4x4(draw_cascadeShadow.data[4], draw_cascadeShadow.data[5], draw_cascadeShadow.data[6], draw_cascadeShadow.data[7]));
                    float4x4 _3120 = transpose(float4x4(draw_cascadeShadow.data[8], draw_cascadeShadow.data[9], draw_cascadeShadow.data[10], draw_cascadeShadow.data[11]));
                    float _2782 = 1.0f - _2731;
                    float3 _2786 = input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.0599999986588954925537109375f + (0.10999999940395355224609375f * _2782)));
                    _2717 = 0;
                    for (;;)
                    {
                        if (!(_2717 < 3))
                        {
                            _2718 = -1;
                            _2719 = 0.0f;
                            break;
                        }
                        if (_2717 >= _2751)
                        {
                            _2718 = -1;
                            _2719 = 0.0f;
                            break;
                        }
                        if (_2717 == 0)
                        {
                            _2721 = _3112;
                        }
                        else
                        {
                            if (_2717 == 1)
                            {
                                _2721 = _3116;
                            }
                            else
                            {
                                _2721 = _3120;
                            }
                        }
                        float4 _2811 = mul(_2721, float4(_2786, 1.0f));
                        float _2813 = _2811.w;
                        float3 _2815 = _2811.xyz / _2813.xxx;
                        if (_2813 > 0.0f)
                        {
                            _2716 = abs(_2815.x) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2716 = false;
                        }
                        if (_2716)
                        {
                            _2722 = abs(_2815.y) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2722 = false;
                        }
                        if (_2722)
                        {
                            _2723 = _2815.z >= 0.0f;
                        }
                        else
                        {
                            _2723 = false;
                        }
                        if (_2723)
                        {
                            _2724 = _2815.z <= 1.0f;
                        }
                        else
                        {
                            _2724 = false;
                        }
                        if (_2724)
                        {
                            _2718 = _2717;
                            _2719 = max(abs(_2815.x), abs(_2815.y));
                            break;
                        }
                        _2717++;
                        continue;
                    }
                    if (_2718 < 0)
                    {
                        _2715 = 1.0f;
                        break;
                    }
                    float _2865 = draw_cascadeShadow.data[14].z / float(_2751);
                    float _2870 = draw_cascadeShadow.data[13].y * (1.0f + (1.35000002384185791015625f * _2782));
                    bool _2874 = _2718 == 0;
                    if (_2874)
                    {
                        _2720 = 1.0f;
                    }
                    else
                    {
                        if (_2718 == 1)
                        {
                            _2720 = 1.85000002384185791015625f;
                        }
                        else
                        {
                            _2720 = 3.0f;
                        }
                    }
                    float _2884 = 0.054999999701976776123046875f + (0.0949999988079071044921875f * _2782);
                    if (_2874)
                    {
                        _2721 = _3112;
                    }
                    else
                    {
                        if (_2718 == 1)
                        {
                            _2721 = _3116;
                        }
                        else
                        {
                            _2721 = _3120;
                        }
                    }
                    float4 _2904 = float4(draw_cascadeShadow.data[14].x + (float(_2718) * _2865), draw_cascadeShadow.data[14].y, _2865, draw_cascadeShadow.data[14].w);
                    float _2906 = _2870 * _2720;
                    do
                    {
                        float4 _3134 = mul(_2721, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2884 * _2720)), 1.0f));
                        float _3136 = _3134.w;
                        float3 _3138 = _3134.xyz / _3136.xxx;
                        if (_3136 <= 0.0f)
                        {
                            _3123 = true;
                        }
                        else
                        {
                            float2 _3142 = abs(_3138.xy);
                            _3123 = any(bool2(_3142.x > 0.99500000476837158203125f.xx.x, _3142.y > 0.99500000476837158203125f.xx.y));
                        }
                        if (_3123)
                        {
                            _3123 = true;
                        }
                        else
                        {
                            _3123 = _3138.z < 0.0f;
                        }
                        if (_3123)
                        {
                            _3123 = true;
                        }
                        else
                        {
                            _3123 = _3138.z > 1.0f;
                        }
                        if (_3123)
                        {
                            _3122 = 1.0f;
                            break;
                        }
                        uint _3284_dummy_parameter;
                        uint2 _3284 = spvTextureSize(shadowImage, uint(0), _3284_dummy_parameter);
                        float2 _3291 = float2(float(_3284.x), float(_3284.y));
                        float2 _3164 = _2904.zw * _3291;
                        float2 _3169 = ((_3138.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3164;
                        int _3124 = 0;
                        float _3126 = 0.0f;
                        int _3125 = 0;
                        for (;;)
                        {
                            if (!(_3124 < 8))
                            {
                                break;
                            }
                            float _3294 = float(_3124);
                            float _3300 = (_3294 * 2.3999631404876708984375f) + _2733;
                            float2 _3190 = _2904.xy + (clamp(_3169 + ((float2(cos(_3300), sin(_3300)) * sqrt((_3294 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3164 - 0.5f.xx) / _3291);
                            float _3192 = _3190.y;
                            _3190.y = lerp(_3192, 1.0f - _3192, draw_options.z);
                            float _3307 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3190, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                            if (_3307 < (_3138.z - _2906))
                            {
                                _3126 += _3307;
                                _3125++;
                            }
                            _3124++;
                            continue;
                        }
                        if (_3125 == 0)
                        {
                            _3122 = 1.0f;
                            break;
                        }
                        float _3224 = _3138.z;
                        float _3229 = clamp(1.14999997615814208984375f + (max(_3224 - (_3126 / float(_3125)), 0.0f) * (130.0f / _2720)), 1.14999997615814208984375f, 7.5f);
                        _3124 = 0;
                        float _3128 = 0.0f;
                        for (;;)
                        {
                            if (!(_3124 < 16))
                            {
                                break;
                            }
                            float _3310 = float(_3124);
                            float _3316 = (_3310 * 2.3999631404876708984375f) + _2733;
                            float2 _3247 = _2904.xy + (clamp(_3169 + ((float2(cos(_3316), sin(_3316)) * sqrt((_3310 + 0.5f) * 0.0625f)) * _3229), 0.5f.xx, _3164 - 0.5f.xx) / _3291);
                            float _3249 = _3247.y;
                            _3247.y = lerp(_3249, 1.0f - _3249, draw_options.z);
                            if ((_3224 - _2906) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3247, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                            {
                                _3126 = 1.0f;
                            }
                            else
                            {
                                _3126 = 0.0f;
                            }
                            _3124++;
                            _3128 += _3126;
                            continue;
                        }
                        _3122 = 1.0f - (draw_cascadeShadow.data[13].z * (_3128 * 0.0625f));
                        break;
                    } while(false);
                    if (draw_cascadeShadow.data[12].w > 0.0f)
                    {
                        _2716 = (_2718 + 1) < _2751;
                    }
                    else
                    {
                        _2716 = false;
                    }
                    if (_2716)
                    {
                        float _2925 = smoothstep(1.0f - draw_cascadeShadow.data[12].w, 1.0f, _2719);
                        if (_2925 > 0.0f)
                        {
                            int _2929 = _2718 + 1;
                            bool _2930 = _2929 == 1;
                            if (_2930)
                            {
                                _2725 = 1.85000002384185791015625f;
                            }
                            else
                            {
                                _2725 = 3.0f;
                            }
                            if (_2930)
                            {
                                _2726 = _3116;
                            }
                            else
                            {
                                _2726 = _3120;
                            }
                            float4 _2944 = float4(draw_cascadeShadow.data[14].x + (float(_2929) * _2865), draw_cascadeShadow.data[14].y, _2865, draw_cascadeShadow.data[14].w);
                            float _2946 = _2870 * _2725;
                            do
                            {
                                float4 _3337 = mul(_2726, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2884 * _2725)), 1.0f));
                                float _3339 = _3337.w;
                                float3 _3341 = _3337.xyz / _3339.xxx;
                                if (_3339 <= 0.0f)
                                {
                                    _3326 = true;
                                }
                                else
                                {
                                    float2 _3345 = abs(_3341.xy);
                                    _3326 = any(bool2(_3345.x > 0.99500000476837158203125f.xx.x, _3345.y > 0.99500000476837158203125f.xx.y));
                                }
                                if (_3326)
                                {
                                    _3326 = true;
                                }
                                else
                                {
                                    _3326 = _3341.z < 0.0f;
                                }
                                if (_3326)
                                {
                                    _3326 = true;
                                }
                                else
                                {
                                    _3326 = _3341.z > 1.0f;
                                }
                                if (_3326)
                                {
                                    _3325 = 1.0f;
                                    break;
                                }
                                uint _3487_dummy_parameter;
                                uint2 _3487 = spvTextureSize(shadowImage, uint(0), _3487_dummy_parameter);
                                float2 _3494 = float2(float(_3487.x), float(_3487.y));
                                float2 _3367 = _2944.zw * _3494;
                                float2 _3372 = ((_3341.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3367;
                                int _3327 = 0;
                                float _3329 = 0.0f;
                                int _3328 = 0;
                                for (;;)
                                {
                                    if (!(_3327 < 8))
                                    {
                                        break;
                                    }
                                    float _3497 = float(_3327);
                                    float _3503 = (_3497 * 2.3999631404876708984375f) + _2733;
                                    float2 _3393 = _2944.xy + (clamp(_3372 + ((float2(cos(_3503), sin(_3503)) * sqrt((_3497 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3367 - 0.5f.xx) / _3494);
                                    float _3395 = _3393.y;
                                    _3393.y = lerp(_3395, 1.0f - _3395, draw_options.z);
                                    float _3510 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3393, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                                    if (_3510 < (_3341.z - _2946))
                                    {
                                        _3329 += _3510;
                                        _3328++;
                                    }
                                    _3327++;
                                    continue;
                                }
                                if (_3328 == 0)
                                {
                                    _3325 = 1.0f;
                                    break;
                                }
                                float _3427 = _3341.z;
                                float _3432 = clamp(1.14999997615814208984375f + (max(_3427 - (_3329 / float(_3328)), 0.0f) * (130.0f / _2725)), 1.14999997615814208984375f, 7.5f);
                                _3327 = 0;
                                float _3331 = 0.0f;
                                for (;;)
                                {
                                    if (!(_3327 < 16))
                                    {
                                        break;
                                    }
                                    float _3513 = float(_3327);
                                    float _3519 = (_3513 * 2.3999631404876708984375f) + _2733;
                                    float2 _3450 = _2944.xy + (clamp(_3372 + ((float2(cos(_3519), sin(_3519)) * sqrt((_3513 + 0.5f) * 0.0625f)) * _3432), 0.5f.xx, _3367 - 0.5f.xx) / _3494);
                                    float _3452 = _3450.y;
                                    _3450.y = lerp(_3452, 1.0f - _3452, draw_options.z);
                                    if ((_3427 - _2946) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3450, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                                    {
                                        _3329 = 1.0f;
                                    }
                                    else
                                    {
                                        _3329 = 0.0f;
                                    }
                                    _3327++;
                                    _3331 += _3329;
                                    continue;
                                }
                                _3325 = 1.0f - (draw_cascadeShadow.data[13].z * (_3331 * 0.0625f));
                                break;
                            } while(false);
                            _2715 = lerp(_3122, _3325, _2925);
                            break;
                        }
                    }
                    _2715 = _3122;
                    break;
                }
                if (draw_shadow.w == 1.0f)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = draw_shadow.w == 3.0f;
                }
                if (!_2716)
                {
                    _2715 = 1.0f;
                    break;
                }
                float _2968 = 1.0f - _2731;
                float _2977 = draw_shadow.x * (1.0f + (1.35000002384185791015625f * _2968));
                float4 _2981 = mul(draw_shadowView, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.054999999701976776123046875f + (0.0949999988079071044921875f * _2968))), 1.0f));
                float _2983 = _2981.w;
                float3 _2985 = _2981.xyz / _2983.xxx;
                if (_2983 <= 0.0f)
                {
                    _2716 = true;
                }
                else
                {
                    float2 _2989 = abs(_2985.xy);
                    _2716 = any(bool2(_2989.x > 0.99500000476837158203125f.xx.x, _2989.y > 0.99500000476837158203125f.xx.y));
                }
                if (_2716)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = _2985.z < 0.0f;
                }
                if (_2716)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = _2985.z > 1.0f;
                }
                if (_2716)
                {
                    _2715 = 1.0f;
                    break;
                }
                float2 _3532 = (_2985.xy * float2(0.5f, -0.5f)) + 0.5f.xx;
                if (draw_options.z > 0.0f)
                {
                    _3527 = float2(_3532.x, 1.0f - _3532.y);
                }
                else
                {
                    _3527 = _3532;
                }
                uint _3551_dummy_parameter;
                uint2 _3551 = spvTextureSize(shadowImage, uint(0), _3551_dummy_parameter);
                float2 _3013 = 1.0f.xx / float2(float(_3551.x), float(_3551.y));
                _2717 = 0;
                _2719 = 0.0f;
                _2718 = 0;
                for (;;)
                {
                    if (!(_2717 < 8))
                    {
                        break;
                    }
                    float _3561 = float(_2717);
                    float _3567 = (_3561 * 2.3999631404876708984375f) + _2733;
                    float _3574 = dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3527 + (((float2(cos(_3567), sin(_3567)) * sqrt((_3561 + 0.5f) * 0.125f)) * 6.5f) * _3013), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                    if (_3574 < (_2985.z - _2977))
                    {
                        _2719 += _3574;
                        _2718++;
                    }
                    _2717++;
                    continue;
                }
                if (_2718 == 0)
                {
                    _2715 = 1.0f;
                    break;
                }
                float _3052 = _2985.z;
                float _3061 = clamp(1.25f + (max(_3052 - (_2719 / float(_2718)), 0.0f) * 140.0f), 1.25f, 8.5f);
                _2717 = 0;
                _2720 = 0.0f;
                for (;;)
                {
                    if (!(_2717 < 16))
                    {
                        break;
                    }
                    float _3577 = float(_2717);
                    float _3583 = (_3577 * 2.3999631404876708984375f) + _2733;
                    if ((_3052 - _2977) > dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3527 + (((float2(cos(_3583), sin(_3583)) * sqrt((_3577 + 0.5f) * 0.0625f)) * _3061) * _3013), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                    {
                        _2719 = 1.0f;
                    }
                    else
                    {
                        _2719 = 0.0f;
                    }
                    _2717++;
                    _2720 += _2719;
                    continue;
                }
                _2715 = 1.0f - (draw_shadow.y * (_2720 * 0.0625f));
                break;
            } while(false);
            vis = _2715;
            break;
        }
        i++;
        continue;
    }
    float _1755 = max(dot(N, sunDir), 0.0f);
    float _1780 = clamp(input_vertexColor.x + (max(sweFoam, 0.0f) * 0.75f), 0.0f, 1.0f);
    float3 waterCol = ((lerp(deepCol * lerp(1.0f.xxx, float3(0.36000001430511474609375f, 0.5299999713897705078125f, 0.810000002384185791015625f) * (0.7200000286102294921875f + (lerp(lerp(frac(_2449.x * _2449.y), frac(_2462.x * _2462.y), _2436), lerp(frac(_2475.x * _2475.y), frac(_2488.x * _2488.y), _2436), _2428.y) * 0.5099999904632568359375f)), _632.xxx), draw_tint.xyz, exp(float3(1.17999994754791259765625f, 0.4600000083446502685546875f, 0.2800000011920928955078125f) * _594) * (1.0f - (0.839999973773956298828125f * _624))) + ((((((draw_tint.xyz * 0.85000002384185791015625f) + float3(0.25f, 0.4799999892711639404296875f, 0.519999980926513671875f)) * causticVal) * _601) * (1.0f - (0.87999999523162841796875f * _624))) * 1.14999997615814208984375f)) * (draw_environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625f + (0.579999983310699462890625f * _1755))) * vis))) + (((lerp(draw_tint.xyz, float3(0.180000007152557373046875f, 0.86000001430511474609375f, 0.819999992847442626953125f), 0.449999988079071044921875f.xxx) * sunRad) * ((pow(clamp(dot(_496, (N * 0.550000011920928955078125f) - sunDir), 0.0f, 1.0f), 3.0f) * (0.300000011920928955078125f + (0.699999988079071044921875f * _1780))) * vis)) * 0.62000000476837158203125f);
    float fresnel = 0.02500000037252902984619140625f + (0.97500002384185791015625f * pow(1.0f - max(dot(N, _496), 0.0f), 4.5f));
    float4 _sampled_1 = base.Sample(_base_sampler, clamp((gl_FragCoord.xy * draw_sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625f), 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx));
    float reflAlpha;
    if (parameters_reflectionStrength > 0.0f)
    {
        reflAlpha = clamp(_sampled_1.w, 0.0f, 1.0f);
    }
    else
    {
        reflAlpha = 0.0f;
    }
    float3 skyFallback = (draw_environment.data[0].xyz * float3(0.2599999904632568359375f, 0.62000000476837158203125f, 0.959999978542327880859375f)) + (sunRad * float3(0.0280000008642673492431640625f, 0.09399999678134918212890625f, 0.1500000059604644775390625f));
    float3 reflRgb;
    if (reflAlpha > 0.004999999888241291046142578125f)
    {
        reflRgb = _sampled_1.xyz / reflAlpha.xxx;
    }
    else
    {
        reflRgb = skyFallback;
    }
    float reflected = reflAlpha * lerp(1.0f, 0.2199999988079071044921875f, _632);
    float _1901 = max(dot(N, normalize(sunDir + _496)), 0.0f);
    float2 _1923 = (input_worldPosition.xz * 2.099999904632568359375f) + (windDir * (parameters_windAndTime.w * 0.319999992847442626953125f));
    float2 _3600 = floor(_1923);
    float2 _3601 = frac(_1923);
    float2 _3606 = (_3601 * _3601) * (3.0f.xx - (_3601 * 2.0f));
    float2 _3622 = frac(_3600 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3627 = _3622 + dot(_3622, _3622 + 45.31999969482421875f.xx).xx;
    float2 _3635 = frac((_3600 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3640 = _3635 + dot(_3635, _3635 + 45.31999969482421875f.xx).xx;
    float2 _3648 = frac((_3600 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3653 = _3648 + dot(_3648, _3648 + 45.31999969482421875f.xx).xx;
    float2 _3661 = frac((_3600 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3666 = _3661 + dot(_3661, _3661 + 45.31999969482421875f.xx).xx;
    float _3614 = _3606.x;
    float _3618 = lerp(lerp(frac(_3627.x * _3627.y), frac(_3640.x * _3640.y), _3614), lerp(frac(_3653.x * _3653.y), frac(_3666.x * _3666.y), _3614), _3606.y);
    float2 _1930 = (input_worldPosition.xz * 5.19999980926513671875f) - (windDir * (parameters_windAndTime.w * 0.449999988079071044921875f));
    float2 _3673 = floor(_1930);
    float2 _3674 = frac(_1930);
    float2 _3679 = (_3674 * _3674) * (3.0f.xx - (_3674 * 2.0f));
    float2 _3695 = frac(_3673 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3700 = _3695 + dot(_3695, _3695 + 45.31999969482421875f.xx).xx;
    float2 _3708 = frac((_3673 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3713 = _3708 + dot(_3708, _3708 + 45.31999969482421875f.xx).xx;
    float2 _3721 = frac((_3673 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3726 = _3721 + dot(_3721, _3721 + 45.31999969482421875f.xx).xx;
    float2 _3734 = frac((_3673 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3739 = _3734 + dot(_3734, _3734 + 45.31999969482421875f.xx).xx;
    float _3687 = _3679.x;
    float foamLace = _3618 * (0.449999988079071044921875f + (0.75f * lerp(lerp(frac(_3700.x * _3700.y), frac(_3713.x * _3713.y), _3687), lerp(frac(_3726.x * _3726.y), frac(_3739.x * _3739.y), _3687), _3679.y)));
    float _1936 = max(parameters_foamDistance, 0.0500000007450580596923828125f) * 0.85000002384185791015625f;
    float _1977 = clamp(max(max((((1.0f - _624) * (1.0f - smoothstep(0.0f, _1936, _587))) * smoothstep(0.300000011920928955078125f, 0.699999988079071044921875f, _3618 + ((1.0f - (_587 / max(_1936, 0.0500000007450580596923828125f))) * 0.449999988079071044921875f))) * 0.800000011920928955078125f, (hullContactFoam * smoothstep(0.23999999463558197021484375f, 0.680000007152557373046875f, foamLace + 0.2599999904632568359375f)) * 0.4799999892711639404296875f), max(smoothstep(0.1599999964237213134765625f, 0.7400000095367431640625f, sweFoam_1 * (0.550000011920928955078125f + (0.949999988079071044921875f * foamLace))) * 0.680000007152557373046875f, smoothstep(0.7200000286102294921875f - (0.310000002384185791015625f * input_vertexColor.z), 1.019999980926513671875f - (0.2599999904632568359375f * input_vertexColor.z), _1780 + (foamLace * 0.2199999988079071044921875f)) * 0.519999980926513671875f)), 0.0f, 0.87999999523162841796875f);
    float _1997 = clamp((lerp(lerp(0.36000001430511474609375f, 0.14000000059604644775390625f, _624), 0.9700000286102294921875f, absorb) + (_1977 * 0.680000007152557373046875f)) + (fresnel * 0.2800000011920928955078125f), 0.0f, 1.0f);
    float3 _3756 = input_worldPosition - draw_environment.data[2].xyz;
    float _3760 = length(_3756);
    float _3768 = (draw_environment.data[1].w * _3760) * exp(clamp((-(input_worldPosition.y - draw_environment.data[3].x)) * draw_environment.data[2].w, -20.0f, 20.0f));
    float3 _3771 = _3756 / max(_3760, 9.9999999747524270787835121154785e-07f).xxx;
    _3806 = false;
    float3 _3807;
    do
    {
        if (draw_environment.data[3].y <= 0.0f)
        {
            _3806 = true;
            _3807 = draw_environment.data[1].xyz;
            break;
        }
        int _3808 = 0;
        float3 _3809;
        for (;;)
        {
            bool _3826_ladder_break = false;
            do
            {
                if (!(_3808 < int(draw_environment.data[0].w)))
                {
                    _3826_ladder_break = true;
                    break;
                }
                int _3837 = 2 * _3808;
                int _3838 = 4 + _3837;
                if (draw_environment.data[_3838].w != 0.0f)
                {
                    break;
                }
                if (length(draw_environment.data[22].xyz) > 0.0f)
                {
                    _3809 = draw_environment.data[22].xyz;
                }
                else
                {
                    _3809 = draw_environment.data[_3838].xyz;
                }
                float _3861 = draw_environment.data[3].z * draw_environment.data[3].z;
                _3806 = true;
                _3807 = draw_environment.data[1].xyz + ((draw_environment.data[5 + _3837].xyz * draw_environment.data[3].y) * ((1.0f - _3861) / pow(max((1.0f + _3861) - ((2.0f * draw_environment.data[3].z) * dot(_3771, normalize(_3809))), 9.9999997473787516355514526367188e-05f), 1.5f)));
                _3826_ladder_break = true;
                break;
            } while(false);
            if (_3826_ladder_break)
            {
                break;
            }
            _3808++;
            continue;
        }
        if (_3806)
        {
            break;
        }
        _3806 = true;
        _3807 = draw_environment.data[1].xyz;
        break;
    } while(false);
    float _3797 = (draw_environment.data[20].w * length(input_worldPosition - draw_environment.data[2].xyz)) * exp(clamp((-(input_worldPosition.y - draw_environment.data[21].x)) * draw_environment.data[21].y, -20.0f, 20.0f));
    float3 _2163 = lerp(lerp(lerp(lerp(waterCol, lerp(skyFallback, reflRgb, reflected.xxx) * lerp(1.0f.xxx, float3(0.23999999463558197021484375f, 0.64999997615814208984375f, 0.939999997615814208984375f), (_632 * (1.0f - smoothstep(0.660000026226043701171875f, 1.0f, fresnel))).xxx), clamp((lerp(0.034000001847743988037109375f, 0.12999999523162841796875f, reflected) + (fresnel * max(0.319999992847442626953125f, parameters_reflectionStrength))) * smoothstep(0.02999999932944774627685546875f, 0.319999992847442626953125f, _587), 0.0f, 0.839999973773956298828125f).xxx) + (sunRad * (((pow(_1901, 220.0f) * 3.2000000476837158203125f) + (pow(_1901, 36.0f) * 0.2800000011920928955078125f)) * vis)), float3(0.949999988079071044921875f, 0.980000019073486328125f, 1.0f) * (draw_environment.data[0].xyz + ((sunRad * (0.680000007152557373046875f + (0.23999999463558197021484375f * _1755))) * vis)), _1977.xxx), _3807, (1.0f - exp((-_3768) * _3768)).xxx), draw_environment.data[20].xyz, (1.0f - exp((-_3797) * _3797)).xxx) * _1997;
    entryPointParam_oceanWaterFragment = float4(_2163, _1997);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    input_worldPosition = stage_input.input_worldPosition;
    input_worldNormal = stage_input.input_worldNormal;
    input_vertexColor = stage_input.input_vertexColor;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.entryPointParam_oceanWaterFragment = entryPointParam_oceanWaterFragment;
    return stage_output;
}
