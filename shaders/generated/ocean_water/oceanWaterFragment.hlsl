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
    float4 parameters_squall : packoffset(c7);
    float4 parameters_boatInvRow0 : packoffset(c8);
    float4 parameters_boatInvRow1 : packoffset(c9);
    float4 parameters_boatInvRow2 : packoffset(c10);
    float4 parameters_boatHull : packoffset(c11);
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
    bool _3919 = false;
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
    float2 _2244 = floor(_289);
    float2 _2245 = frac(_289);
    float2 _2250 = (_2245 * _2245) * (3.0f.xx - (_2245 * 2.0f));
    float2 _2266 = frac(_2244 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2271 = _2266 + dot(_2266, _2266 + 45.31999969482421875f.xx).xx;
    float2 _2279 = frac((_2244 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2284 = _2279 + dot(_2279, _2279 + 45.31999969482421875f.xx).xx;
    float2 _2292 = frac((_2244 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2297 = _2292 + dot(_2292, _2292 + 45.31999969482421875f.xx).xx;
    float2 _2305 = frac((_2244 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2310 = _2305 + dot(_2305, _2305 + 45.31999969482421875f.xx).xx;
    float _2258 = _2250.x;
    float r1 = (lerp(lerp(frac(_2271.x * _2271.y), frac(_2284.x * _2284.y), _2258), lerp(frac(_2297.x * _2297.y), frac(_2310.x * _2310.y), _2258), _2250.y) * 2.0f) - 1.0f;
    float2 _353 = ((input_worldPosition.xz * 1.4500000476837158203125f) * _247) - (float2(windDir.y, -windDir.x) * (parameters_windAndTime.w * 0.62000000476837158203125f));
    float2 _2317 = floor(_353);
    float2 _2318 = frac(_353);
    float2 _2323 = (_2318 * _2318) * (3.0f.xx - (_2318 * 2.0f));
    float2 _2339 = frac(_2317 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2344 = _2339 + dot(_2339, _2339 + 45.31999969482421875f.xx).xx;
    float2 _2352 = frac((_2317 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2357 = _2352 + dot(_2352, _2352 + 45.31999969482421875f.xx).xx;
    float2 _2365 = frac((_2317 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2370 = _2365 + dot(_2365, _2365 + 45.31999969482421875f.xx).xx;
    float2 _2378 = frac((_2317 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2383 = _2378 + dot(_2378, _2378 + 45.31999969482421875f.xx).xx;
    float _2331 = _2323.x;
    float r2 = (lerp(lerp(frac(_2344.x * _2344.y), frac(_2357.x * _2357.y), _2331), lerp(frac(_2370.x * _2370.y), frac(_2383.x * _2383.y), _2331), _2323.y) * 2.0f) - 1.0f;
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
    float _2396;
    do
    {
        uint _2452_dummy_parameter;
        uint2 _2452 = spvTextureSize(sceneDepthImage, uint(0), _2452_dummy_parameter);
        float4 _2443 = sceneDepthImage.Load(int3(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0, 0), int2(float2(float(_2452.x), float(_2452.y))) - int2(1, 1)), 0).xy, 0));
        float _2445 = _2443.x;
        if (_2445 >= 1.0f)
        {
            _2396 = 1000000.0f;
            break;
        }
        float2 _2411 = ((gl_FragCoord.xy * draw_sceneDepthParams.xy) * 2.0f) - 1.0f.xx;
        _2411.y = _2411.y * draw_sceneDepthParams.w;
        float4 _2421 = mul(draw_inverseViewProjection, float4(_2411, _2445, 1.0f));
        _2396 = length((_2421.xyz / _2421.w.xxx) - input_worldPosition);
        break;
    } while(false);
    float _587 = max(_2396, 0.0f);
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
    float _634 = max(_624, smoothstep(0.319999992847442626953125f, 0.949999988079071044921875f, input_vertexColor.y) * absorb);
    float2 _641 = (input_worldPosition.xz * 0.06599999964237213134765625f) - (windDir * (parameters_windAndTime.w * 0.07999999821186065673828125f));
    float2 _2462 = floor(_641);
    float2 _2463 = frac(_641);
    float2 _2468 = (_2463 * _2463) * (3.0f.xx - (_2463 * 2.0f));
    float2 _2484 = frac(_2462 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2489 = _2484 + dot(_2484, _2484 + 45.31999969482421875f.xx).xx;
    float2 _2497 = frac((_2462 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2502 = _2497 + dot(_2497, _2497 + 45.31999969482421875f.xx).xx;
    float2 _2510 = frac((_2462 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2515 = _2510 + dot(_2510, _2510 + 45.31999969482421875f.xx).xx;
    float2 _2523 = frac((_2462 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2528 = _2523 + dot(_2523, _2523 + 45.31999969482421875f.xx).xx;
    float _2476 = _2468.x;
    float2 _672 = (input_worldPosition.xz * 0.920000016689300537109375f) + float2(parameters_windAndTime.w * 0.3400000035762786865234375f, parameters_windAndTime.w * 0.20999999344348907470703125f);
    float2 _2535 = floor(_672);
    float2 _2536 = frac(_672);
    float2 _2541 = (_2536 * _2536) * (3.0f.xx - (_2536 * 2.0f));
    float2 _2557 = frac(_2535 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2562 = _2557 + dot(_2557, _2557 + 45.31999969482421875f.xx).xx;
    float2 _2570 = frac((_2535 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2575 = _2570 + dot(_2570, _2570 + 45.31999969482421875f.xx).xx;
    float2 _2583 = frac((_2535 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2588 = _2583 + dot(_2583, _2583 + 45.31999969482421875f.xx).xx;
    float2 _2596 = frac((_2535 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2601 = _2596 + dot(_2596, _2596 + 45.31999969482421875f.xx).xx;
    float _2549 = _2541.x;
    float2 _682 = (input_worldPosition.xz * 1.37999999523162841796875f) - float2(parameters_windAndTime.w * 0.2700000107288360595703125f, parameters_windAndTime.w * (-0.310000002384185791015625f));
    float2 _2608 = floor(_682);
    float2 _2609 = frac(_682);
    float2 _2614 = (_2609 * _2609) * (3.0f.xx - (_2609 * 2.0f));
    float2 _2630 = frac(_2608 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2635 = _2630 + dot(_2630, _2630 + 45.31999969482421875f.xx).xx;
    float2 _2643 = frac((_2608 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2648 = _2643 + dot(_2643, _2643 + 45.31999969482421875f.xx).xx;
    float2 _2656 = frac((_2608 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2661 = _2656 + dot(_2656, _2656 + 45.31999969482421875f.xx).xx;
    float2 _2669 = frac((_2608 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2674 = _2669 + dot(_2669, _2669 + 45.31999969482421875f.xx).xx;
    float _2622 = _2614.x;
    float _685 = pow(lerp(lerp(frac(_2562.x * _2562.y), frac(_2575.x * _2575.y), _2549), lerp(frac(_2588.x * _2588.y), frac(_2601.x * _2601.y), _2549), _2541.y) * lerp(lerp(frac(_2635.x * _2635.y), frac(_2648.x * _2648.y), _2622), lerp(frac(_2661.x * _2661.y), frac(_2674.x * _2674.y), _2622), _2614.y), 1.4500000476837158203125f);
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
        causticVal = lerp(_685, (max((occlusionMap.SampleLevel(_occlusionMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 3.2000000476837158203125f) - 0.64999997615814208984375f, 0.0f) * 0.949999988079071044921875f) + (_685 * 0.25f), sweHeight);
    }
    else
    {
        causticVal = _685;
    }
    float3 sunDir = normalize(float3(0.4000000059604644775390625f, 0.800000011920928955078125f, 0.4000000059604644775390625f));
    float3 sunRad = 1.0f.xxx;
    int _2686 = int(draw_environment.data[0].w);
    int i = 0;
    float vis;
    float3 _2697;
    float _2698;
    float _2755;
    bool _2756;
    int _2757;
    int _2758;
    float _2759;
    float _2760;
    float4x4 _2761;
    bool _2762;
    bool _2763;
    bool _2764;
    float _2765;
    float4x4 _2766;
    float _3162;
    bool _3163;
    float _3365;
    bool _3366;
    float2 _3567;
    for (;;)
    {
        if (!(i < 8))
        {
            vis = 1.0f;
            break;
        }
        if (i >= _2686)
        {
            vis = 1.0f;
            break;
        }
        if (draw_environment.data[4 + (2 * i)].w == 0.0f)
        {
            int _2701 = 2 * i;
            int _2702 = 4 + _2701;
            bool _2707 = draw_environment.data[_2702].w > 0.0f;
            if (_2707)
            {
                _2697 = draw_environment.data[_2702].xyz - input_worldPosition;
            }
            else
            {
                _2697 = draw_environment.data[_2702].xyz;
            }
            float _2716 = max(length(_2697), 9.9999999747524270787835121154785e-07f);
            sunDir = _2697 / _2716.xxx;
            if (_2707)
            {
                _2698 = max(1.0f - (_2716 / draw_environment.data[_2702].w), 0.0f);
            }
            else
            {
                _2698 = 1.0f;
            }
            if (dot(draw_spotCones.data[i].xyz, draw_spotCones.data[i].xyz) > 0.0f)
            {
                _2698 *= smoothstep(draw_spotCones.data[i].w, draw_environment.data[5 + _2701].w, dot(-sunDir, draw_spotCones.data[i].xyz));
            }
            sunRad = (draw_environment.data[5 + _2701].xyz * _2698) * _2698;
            do
            {
                float _2771 = clamp(sunDir.y, 0.0f, 1.0f);
                float _2773 = frac(52.98291778564453125f * frac(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375f, 0.005837149918079376220703125f)))) * 6.283185482025146484375f;
                if (draw_shadow.w == 4.0f)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = draw_shadow.w == 5.0f;
                }
                if (_2756)
                {
                    int _2791 = int(draw_cascadeShadow.data[13].x);
                    if (_2791 < 2)
                    {
                        _2755 = 1.0f;
                        break;
                    }
                    float4x4 _3152 = transpose(float4x4(draw_cascadeShadow.data[0], draw_cascadeShadow.data[1], draw_cascadeShadow.data[2], draw_cascadeShadow.data[3]));
                    float4x4 _3156 = transpose(float4x4(draw_cascadeShadow.data[4], draw_cascadeShadow.data[5], draw_cascadeShadow.data[6], draw_cascadeShadow.data[7]));
                    float4x4 _3160 = transpose(float4x4(draw_cascadeShadow.data[8], draw_cascadeShadow.data[9], draw_cascadeShadow.data[10], draw_cascadeShadow.data[11]));
                    float _2822 = 1.0f - _2771;
                    float3 _2826 = input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.0599999986588954925537109375f + (0.10999999940395355224609375f * _2822)));
                    _2757 = 0;
                    for (;;)
                    {
                        if (!(_2757 < 3))
                        {
                            _2758 = -1;
                            _2759 = 0.0f;
                            break;
                        }
                        if (_2757 >= _2791)
                        {
                            _2758 = -1;
                            _2759 = 0.0f;
                            break;
                        }
                        if (_2757 == 0)
                        {
                            _2761 = _3152;
                        }
                        else
                        {
                            if (_2757 == 1)
                            {
                                _2761 = _3156;
                            }
                            else
                            {
                                _2761 = _3160;
                            }
                        }
                        float4 _2851 = mul(_2761, float4(_2826, 1.0f));
                        float _2853 = _2851.w;
                        float3 _2855 = _2851.xyz / _2853.xxx;
                        if (_2853 > 0.0f)
                        {
                            _2756 = abs(_2855.x) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2756 = false;
                        }
                        if (_2756)
                        {
                            _2762 = abs(_2855.y) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2762 = false;
                        }
                        if (_2762)
                        {
                            _2763 = _2855.z >= 0.0f;
                        }
                        else
                        {
                            _2763 = false;
                        }
                        if (_2763)
                        {
                            _2764 = _2855.z <= 1.0f;
                        }
                        else
                        {
                            _2764 = false;
                        }
                        if (_2764)
                        {
                            _2758 = _2757;
                            _2759 = max(abs(_2855.x), abs(_2855.y));
                            break;
                        }
                        _2757++;
                        continue;
                    }
                    if (_2758 < 0)
                    {
                        _2755 = 1.0f;
                        break;
                    }
                    float _2905 = draw_cascadeShadow.data[14].z / float(_2791);
                    float _2910 = draw_cascadeShadow.data[13].y * (1.0f + (1.35000002384185791015625f * _2822));
                    bool _2914 = _2758 == 0;
                    if (_2914)
                    {
                        _2760 = 1.0f;
                    }
                    else
                    {
                        if (_2758 == 1)
                        {
                            _2760 = 1.85000002384185791015625f;
                        }
                        else
                        {
                            _2760 = 3.0f;
                        }
                    }
                    float _2924 = 0.054999999701976776123046875f + (0.0949999988079071044921875f * _2822);
                    if (_2914)
                    {
                        _2761 = _3152;
                    }
                    else
                    {
                        if (_2758 == 1)
                        {
                            _2761 = _3156;
                        }
                        else
                        {
                            _2761 = _3160;
                        }
                    }
                    float4 _2944 = float4(draw_cascadeShadow.data[14].x + (float(_2758) * _2905), draw_cascadeShadow.data[14].y, _2905, draw_cascadeShadow.data[14].w);
                    float _2946 = _2910 * _2760;
                    do
                    {
                        float4 _3174 = mul(_2761, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2924 * _2760)), 1.0f));
                        float _3176 = _3174.w;
                        float3 _3178 = _3174.xyz / _3176.xxx;
                        if (_3176 <= 0.0f)
                        {
                            _3163 = true;
                        }
                        else
                        {
                            float2 _3182 = abs(_3178.xy);
                            _3163 = any(bool2(_3182.x > 0.99500000476837158203125f.xx.x, _3182.y > 0.99500000476837158203125f.xx.y));
                        }
                        if (_3163)
                        {
                            _3163 = true;
                        }
                        else
                        {
                            _3163 = _3178.z < 0.0f;
                        }
                        if (_3163)
                        {
                            _3163 = true;
                        }
                        else
                        {
                            _3163 = _3178.z > 1.0f;
                        }
                        if (_3163)
                        {
                            _3162 = 1.0f;
                            break;
                        }
                        uint _3324_dummy_parameter;
                        uint2 _3324 = spvTextureSize(shadowImage, uint(0), _3324_dummy_parameter);
                        float2 _3331 = float2(float(_3324.x), float(_3324.y));
                        float2 _3204 = _2944.zw * _3331;
                        float2 _3209 = ((_3178.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3204;
                        int _3164 = 0;
                        float _3166 = 0.0f;
                        int _3165 = 0;
                        for (;;)
                        {
                            if (!(_3164 < 8))
                            {
                                break;
                            }
                            float _3334 = float(_3164);
                            float _3340 = (_3334 * 2.3999631404876708984375f) + _2773;
                            float2 _3230 = _2944.xy + (clamp(_3209 + ((float2(cos(_3340), sin(_3340)) * sqrt((_3334 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3204 - 0.5f.xx) / _3331);
                            float _3232 = _3230.y;
                            _3230.y = lerp(_3232, 1.0f - _3232, draw_options.z);
                            float _3347 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3230, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                            if (_3347 < (_3178.z - _2946))
                            {
                                _3166 += _3347;
                                _3165++;
                            }
                            _3164++;
                            continue;
                        }
                        if (_3165 == 0)
                        {
                            _3162 = 1.0f;
                            break;
                        }
                        float _3264 = _3178.z;
                        float _3269 = clamp(1.14999997615814208984375f + (max(_3264 - (_3166 / float(_3165)), 0.0f) * (130.0f / _2760)), 1.14999997615814208984375f, 7.5f);
                        _3164 = 0;
                        float _3168 = 0.0f;
                        for (;;)
                        {
                            if (!(_3164 < 16))
                            {
                                break;
                            }
                            float _3350 = float(_3164);
                            float _3356 = (_3350 * 2.3999631404876708984375f) + _2773;
                            float2 _3287 = _2944.xy + (clamp(_3209 + ((float2(cos(_3356), sin(_3356)) * sqrt((_3350 + 0.5f) * 0.0625f)) * _3269), 0.5f.xx, _3204 - 0.5f.xx) / _3331);
                            float _3289 = _3287.y;
                            _3287.y = lerp(_3289, 1.0f - _3289, draw_options.z);
                            if ((_3264 - _2946) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3287, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                            {
                                _3166 = 1.0f;
                            }
                            else
                            {
                                _3166 = 0.0f;
                            }
                            _3164++;
                            _3168 += _3166;
                            continue;
                        }
                        _3162 = 1.0f - (draw_cascadeShadow.data[13].z * (_3168 * 0.0625f));
                        break;
                    } while(false);
                    if (draw_cascadeShadow.data[12].w > 0.0f)
                    {
                        _2756 = (_2758 + 1) < _2791;
                    }
                    else
                    {
                        _2756 = false;
                    }
                    if (_2756)
                    {
                        float _2965 = smoothstep(1.0f - draw_cascadeShadow.data[12].w, 1.0f, _2759);
                        if (_2965 > 0.0f)
                        {
                            int _2969 = _2758 + 1;
                            bool _2970 = _2969 == 1;
                            if (_2970)
                            {
                                _2765 = 1.85000002384185791015625f;
                            }
                            else
                            {
                                _2765 = 3.0f;
                            }
                            if (_2970)
                            {
                                _2766 = _3156;
                            }
                            else
                            {
                                _2766 = _3160;
                            }
                            float4 _2984 = float4(draw_cascadeShadow.data[14].x + (float(_2969) * _2905), draw_cascadeShadow.data[14].y, _2905, draw_cascadeShadow.data[14].w);
                            float _2986 = _2910 * _2765;
                            do
                            {
                                float4 _3377 = mul(_2766, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2924 * _2765)), 1.0f));
                                float _3379 = _3377.w;
                                float3 _3381 = _3377.xyz / _3379.xxx;
                                if (_3379 <= 0.0f)
                                {
                                    _3366 = true;
                                }
                                else
                                {
                                    float2 _3385 = abs(_3381.xy);
                                    _3366 = any(bool2(_3385.x > 0.99500000476837158203125f.xx.x, _3385.y > 0.99500000476837158203125f.xx.y));
                                }
                                if (_3366)
                                {
                                    _3366 = true;
                                }
                                else
                                {
                                    _3366 = _3381.z < 0.0f;
                                }
                                if (_3366)
                                {
                                    _3366 = true;
                                }
                                else
                                {
                                    _3366 = _3381.z > 1.0f;
                                }
                                if (_3366)
                                {
                                    _3365 = 1.0f;
                                    break;
                                }
                                uint _3527_dummy_parameter;
                                uint2 _3527 = spvTextureSize(shadowImage, uint(0), _3527_dummy_parameter);
                                float2 _3534 = float2(float(_3527.x), float(_3527.y));
                                float2 _3407 = _2984.zw * _3534;
                                float2 _3412 = ((_3381.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3407;
                                int _3367 = 0;
                                float _3369 = 0.0f;
                                int _3368 = 0;
                                for (;;)
                                {
                                    if (!(_3367 < 8))
                                    {
                                        break;
                                    }
                                    float _3537 = float(_3367);
                                    float _3543 = (_3537 * 2.3999631404876708984375f) + _2773;
                                    float2 _3433 = _2984.xy + (clamp(_3412 + ((float2(cos(_3543), sin(_3543)) * sqrt((_3537 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3407 - 0.5f.xx) / _3534);
                                    float _3435 = _3433.y;
                                    _3433.y = lerp(_3435, 1.0f - _3435, draw_options.z);
                                    float _3550 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3433, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                                    if (_3550 < (_3381.z - _2986))
                                    {
                                        _3369 += _3550;
                                        _3368++;
                                    }
                                    _3367++;
                                    continue;
                                }
                                if (_3368 == 0)
                                {
                                    _3365 = 1.0f;
                                    break;
                                }
                                float _3467 = _3381.z;
                                float _3472 = clamp(1.14999997615814208984375f + (max(_3467 - (_3369 / float(_3368)), 0.0f) * (130.0f / _2765)), 1.14999997615814208984375f, 7.5f);
                                _3367 = 0;
                                float _3371 = 0.0f;
                                for (;;)
                                {
                                    if (!(_3367 < 16))
                                    {
                                        break;
                                    }
                                    float _3553 = float(_3367);
                                    float _3559 = (_3553 * 2.3999631404876708984375f) + _2773;
                                    float2 _3490 = _2984.xy + (clamp(_3412 + ((float2(cos(_3559), sin(_3559)) * sqrt((_3553 + 0.5f) * 0.0625f)) * _3472), 0.5f.xx, _3407 - 0.5f.xx) / _3534);
                                    float _3492 = _3490.y;
                                    _3490.y = lerp(_3492, 1.0f - _3492, draw_options.z);
                                    if ((_3467 - _2986) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3490, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                                    {
                                        _3369 = 1.0f;
                                    }
                                    else
                                    {
                                        _3369 = 0.0f;
                                    }
                                    _3367++;
                                    _3371 += _3369;
                                    continue;
                                }
                                _3365 = 1.0f - (draw_cascadeShadow.data[13].z * (_3371 * 0.0625f));
                                break;
                            } while(false);
                            _2755 = lerp(_3162, _3365, _2965);
                            break;
                        }
                    }
                    _2755 = _3162;
                    break;
                }
                if (draw_shadow.w == 1.0f)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = draw_shadow.w == 3.0f;
                }
                if (!_2756)
                {
                    _2755 = 1.0f;
                    break;
                }
                float _3008 = 1.0f - _2771;
                float _3017 = draw_shadow.x * (1.0f + (1.35000002384185791015625f * _3008));
                float4 _3021 = mul(draw_shadowView, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.054999999701976776123046875f + (0.0949999988079071044921875f * _3008))), 1.0f));
                float _3023 = _3021.w;
                float3 _3025 = _3021.xyz / _3023.xxx;
                if (_3023 <= 0.0f)
                {
                    _2756 = true;
                }
                else
                {
                    float2 _3029 = abs(_3025.xy);
                    _2756 = any(bool2(_3029.x > 0.99500000476837158203125f.xx.x, _3029.y > 0.99500000476837158203125f.xx.y));
                }
                if (_2756)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = _3025.z < 0.0f;
                }
                if (_2756)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = _3025.z > 1.0f;
                }
                if (_2756)
                {
                    _2755 = 1.0f;
                    break;
                }
                float2 _3572 = (_3025.xy * float2(0.5f, -0.5f)) + 0.5f.xx;
                if (draw_options.z > 0.0f)
                {
                    _3567 = float2(_3572.x, 1.0f - _3572.y);
                }
                else
                {
                    _3567 = _3572;
                }
                uint _3591_dummy_parameter;
                uint2 _3591 = spvTextureSize(shadowImage, uint(0), _3591_dummy_parameter);
                float2 _3053 = 1.0f.xx / float2(float(_3591.x), float(_3591.y));
                _2757 = 0;
                _2759 = 0.0f;
                _2758 = 0;
                for (;;)
                {
                    if (!(_2757 < 8))
                    {
                        break;
                    }
                    float _3601 = float(_2757);
                    float _3607 = (_3601 * 2.3999631404876708984375f) + _2773;
                    float _3614 = dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3567 + (((float2(cos(_3607), sin(_3607)) * sqrt((_3601 + 0.5f) * 0.125f)) * 6.5f) * _3053), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                    if (_3614 < (_3025.z - _3017))
                    {
                        _2759 += _3614;
                        _2758++;
                    }
                    _2757++;
                    continue;
                }
                if (_2758 == 0)
                {
                    _2755 = 1.0f;
                    break;
                }
                float _3092 = _3025.z;
                float _3101 = clamp(1.25f + (max(_3092 - (_2759 / float(_2758)), 0.0f) * 140.0f), 1.25f, 8.5f);
                _2757 = 0;
                _2760 = 0.0f;
                for (;;)
                {
                    if (!(_2757 < 16))
                    {
                        break;
                    }
                    float _3617 = float(_2757);
                    float _3623 = (_3617 * 2.3999631404876708984375f) + _2773;
                    if ((_3092 - _3017) > dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3567 + (((float2(cos(_3623), sin(_3623)) * sqrt((_3617 + 0.5f) * 0.0625f)) * _3101) * _3053), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                    {
                        _2759 = 1.0f;
                    }
                    else
                    {
                        _2759 = 0.0f;
                    }
                    _2757++;
                    _2760 += _2759;
                    continue;
                }
                _2755 = 1.0f - (draw_shadow.y * (_2760 * 0.0625f));
                break;
            } while(false);
            vis = _2755;
            break;
        }
        i++;
        continue;
    }
    float _1762 = max(dot(N, sunDir), 0.0f);
    float _1787 = clamp(input_vertexColor.x + (max(sweFoam, 0.0f) * 0.75f), 0.0f, 1.0f);
    float3 waterCol = ((lerp((deepCol * lerp(1.0f.xxx, float3(0.36000001430511474609375f, 0.5299999713897705078125f, 0.810000002384185791015625f) * (0.7200000286102294921875f + (lerp(lerp(frac(_2489.x * _2489.y), frac(_2502.x * _2502.y), _2476), lerp(frac(_2515.x * _2515.y), frac(_2528.x * _2528.y), _2476), _2468.y) * 0.5099999904632568359375f)), _634.xxx)) * lerp(1.0f.xxx, float3(0.23999999463558197021484375f, 0.4799999892711639404296875f, 0.589999973773956298828125f), input_vertexColor.w.xxx), draw_tint.xyz, exp(float3(1.17999994754791259765625f, 0.4600000083446502685546875f, 0.2800000011920928955078125f) * _594) * (1.0f - (0.839999973773956298828125f * _624))) + ((((((draw_tint.xyz * 0.85000002384185791015625f) + float3(0.25f, 0.4799999892711639404296875f, 0.519999980926513671875f)) * causticVal) * _601) * (1.0f - (0.87999999523162841796875f * _624))) * 1.14999997615814208984375f)) * (draw_environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625f + (0.579999983310699462890625f * _1762))) * vis))) + (((lerp(draw_tint.xyz, float3(0.180000007152557373046875f, 0.86000001430511474609375f, 0.819999992847442626953125f), 0.449999988079071044921875f.xxx) * sunRad) * ((pow(clamp(dot(_496, (N * 0.550000011920928955078125f) - sunDir), 0.0f, 1.0f), 3.0f) * (0.300000011920928955078125f + (0.699999988079071044921875f * _1787))) * vis)) * 0.62000000476837158203125f);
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
    float reflected = reflAlpha * lerp(1.0f, 0.2199999988079071044921875f, _634);
    float _1908 = max(dot(N, normalize(sunDir + _496)), 0.0f);
    float2 _1930 = (input_worldPosition.xz * 2.099999904632568359375f) + (windDir * (parameters_windAndTime.w * 0.319999992847442626953125f));
    float2 _3640 = floor(_1930);
    float2 _3641 = frac(_1930);
    float2 _3646 = (_3641 * _3641) * (3.0f.xx - (_3641 * 2.0f));
    float2 _3662 = frac(_3640 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3667 = _3662 + dot(_3662, _3662 + 45.31999969482421875f.xx).xx;
    float2 _3675 = frac((_3640 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3680 = _3675 + dot(_3675, _3675 + 45.31999969482421875f.xx).xx;
    float2 _3688 = frac((_3640 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3693 = _3688 + dot(_3688, _3688 + 45.31999969482421875f.xx).xx;
    float2 _3701 = frac((_3640 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3706 = _3701 + dot(_3701, _3701 + 45.31999969482421875f.xx).xx;
    float _3654 = _3646.x;
    float _3658 = lerp(lerp(frac(_3667.x * _3667.y), frac(_3680.x * _3680.y), _3654), lerp(frac(_3693.x * _3693.y), frac(_3706.x * _3706.y), _3654), _3646.y);
    float2 _1937 = (input_worldPosition.xz * 5.19999980926513671875f) - (windDir * (parameters_windAndTime.w * 0.449999988079071044921875f));
    float2 _3713 = floor(_1937);
    float2 _3714 = frac(_1937);
    float2 _3719 = (_3714 * _3714) * (3.0f.xx - (_3714 * 2.0f));
    float2 _3735 = frac(_3713 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3740 = _3735 + dot(_3735, _3735 + 45.31999969482421875f.xx).xx;
    float2 _3748 = frac((_3713 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3753 = _3748 + dot(_3748, _3748 + 45.31999969482421875f.xx).xx;
    float2 _3761 = frac((_3713 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3766 = _3761 + dot(_3761, _3761 + 45.31999969482421875f.xx).xx;
    float2 _3774 = frac((_3713 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3779 = _3774 + dot(_3774, _3774 + 45.31999969482421875f.xx).xx;
    float _3727 = _3719.x;
    float _3731 = lerp(lerp(frac(_3740.x * _3740.y), frac(_3753.x * _3753.y), _3727), lerp(frac(_3766.x * _3766.y), frac(_3779.x * _3779.y), _3727), _3719.y);
    float foamLace = _3658 * (0.449999988079071044921875f + (0.75f * _3731));
    float _1943 = max(parameters_foamDistance, 0.0500000007450580596923828125f) * 0.85000002384185791015625f;
    float2 _1978 = (input_worldPosition.xz * float2(0.3400000035762786865234375f, 0.699999988079071044921875f)) - ((windDir * parameters_windAndTime.w) * 1.4500000476837158203125f);
    float2 _3786 = floor(_1978);
    float2 _3787 = frac(_1978);
    float2 _3792 = (_3787 * _3787) * (3.0f.xx - (_3787 * 2.0f));
    float2 _3808 = frac(_3786 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3813 = _3808 + dot(_3808, _3808 + 45.31999969482421875f.xx).xx;
    float2 _3821 = frac((_3786 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3826 = _3821 + dot(_3821, _3821 + 45.31999969482421875f.xx).xx;
    float2 _3834 = frac((_3786 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3839 = _3834 + dot(_3834, _3834 + 45.31999969482421875f.xx).xx;
    float2 _3847 = frac((_3786 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3852 = _3847 + dot(_3847, _3847 + 45.31999969482421875f.xx).xx;
    float _3800 = _3792.x;
    float _2016 = max(max((((1.0f - _624) * (1.0f - smoothstep(0.0f, _1943, _587))) * smoothstep(0.300000011920928955078125f, 0.699999988079071044921875f, _3658 + ((1.0f - (_587 / max(_1943, 0.0500000007450580596923828125f))) * 0.449999988079071044921875f))) * 0.800000011920928955078125f, (hullContactFoam * smoothstep(0.23999999463558197021484375f, 0.680000007152557373046875f, foamLace + 0.2599999904632568359375f)) * 0.4799999892711639404296875f), max(smoothstep(0.1599999964237213134765625f, 0.7400000095367431640625f, sweFoam_1 * (0.550000011920928955078125f + (0.949999988079071044921875f * foamLace))) * 0.680000007152557373046875f, max(smoothstep(0.7200000286102294921875f - (0.310000002384185791015625f * input_vertexColor.z), 1.019999980926513671875f - (0.2599999904632568359375f * input_vertexColor.z), _1787 + (foamLace * 0.2199999988079071044921875f)) * 0.519999980926513671875f, (smoothstep(0.660000026226043701171875f, 1.019999980926513671875f, _1787 + (foamLace * 0.2899999916553497314453125f)) * input_vertexColor.w) * (0.4799999892711639404296875f + (0.569999992847442626953125f * _3731))) * (1.0f - ((input_vertexColor.w * (0.790000021457672119140625f - (0.560000002384185791015625f * (input_vertexColor.w * smoothstep(0.680000007152557373046875f, 0.959999978542327880859375f, _1787))))) * (1.0f - smoothstep(0.319999992847442626953125f, 0.7599999904632568359375f, lerp(lerp(frac(_3813.x * _3813.y), frac(_3826.x * _3826.y), _3800), lerp(frac(_3839.x * _3839.y), frac(_3852.x * _3852.y), _3800), _3792.y) + (foamLace * 0.3300000131130218505859375f)))))));
    float _2017 = clamp(_2016, 0.0f, 0.87999999523162841796875f);
    float _2037 = clamp((lerp(lerp(0.36000001430511474609375f, 0.14000000059604644775390625f, _624), 0.9700000286102294921875f, absorb) + (_2017 * 0.680000007152557373046875f)) + (fresnel * 0.2800000011920928955078125f), 0.0f, 1.0f);
    float3 _3869 = input_worldPosition - draw_environment.data[2].xyz;
    float _3873 = length(_3869);
    float _3881 = (draw_environment.data[1].w * _3873) * exp(clamp((-(input_worldPosition.y - draw_environment.data[3].x)) * draw_environment.data[2].w, -20.0f, 20.0f));
    float3 _3884 = _3869 / max(_3873, 9.9999999747524270787835121154785e-07f).xxx;
    _3919 = false;
    float3 _3920;
    do
    {
        if (draw_environment.data[3].y <= 0.0f)
        {
            _3919 = true;
            _3920 = draw_environment.data[1].xyz;
            break;
        }
        int _3921 = 0;
        float3 _3922;
        for (;;)
        {
            bool _3939_ladder_break = false;
            do
            {
                if (!(_3921 < int(draw_environment.data[0].w)))
                {
                    _3939_ladder_break = true;
                    break;
                }
                int _3950 = 2 * _3921;
                int _3951 = 4 + _3950;
                if (draw_environment.data[_3951].w != 0.0f)
                {
                    break;
                }
                if (length(draw_environment.data[22].xyz) > 0.0f)
                {
                    _3922 = draw_environment.data[22].xyz;
                }
                else
                {
                    _3922 = draw_environment.data[_3951].xyz;
                }
                float _3974 = draw_environment.data[3].z * draw_environment.data[3].z;
                _3919 = true;
                _3920 = draw_environment.data[1].xyz + ((draw_environment.data[5 + _3950].xyz * draw_environment.data[3].y) * ((1.0f - _3974) / pow(max((1.0f + _3974) - ((2.0f * draw_environment.data[3].z) * dot(_3884, normalize(_3922))), 9.9999997473787516355514526367188e-05f), 1.5f)));
                _3939_ladder_break = true;
                break;
            } while(false);
            if (_3939_ladder_break)
            {
                break;
            }
            _3921++;
            continue;
        }
        if (_3919)
        {
            break;
        }
        _3919 = true;
        _3920 = draw_environment.data[1].xyz;
        break;
    } while(false);
    float _3910 = (draw_environment.data[20].w * length(input_worldPosition - draw_environment.data[2].xyz)) * exp(clamp((-(input_worldPosition.y - draw_environment.data[21].x)) * draw_environment.data[21].y, -20.0f, 20.0f));
    float3 _2203 = lerp(lerp(lerp(lerp(waterCol, lerp(skyFallback, reflRgb, reflected.xxx) * lerp(1.0f.xxx, float3(0.23999999463558197021484375f, 0.64999997615814208984375f, 0.939999997615814208984375f), (_634 * (1.0f - smoothstep(0.660000026226043701171875f, 1.0f, fresnel))).xxx), clamp((lerp(0.034000001847743988037109375f, 0.12999999523162841796875f, reflected) + (fresnel * max(0.319999992847442626953125f, parameters_reflectionStrength))) * smoothstep(0.02999999932944774627685546875f, 0.319999992847442626953125f, _587), 0.0f, 0.839999973773956298828125f).xxx) + (sunRad * (((pow(_1908, 220.0f) * 3.2000000476837158203125f) + (pow(_1908, 36.0f) * 0.2800000011920928955078125f)) * vis)), float3(0.949999988079071044921875f, 0.980000019073486328125f, 1.0f) * (draw_environment.data[0].xyz + ((sunRad * (0.680000007152557373046875f + (0.23999999463558197021484375f * _1762))) * vis)), _2017.xxx), _3920, (1.0f - exp((-_3881) * _3881)).xxx), draw_environment.data[20].xyz, (1.0f - exp((-_3910) * _3910)).xxx) * _2037;
    entryPointParam_oceanWaterFragment = float4(_2203, _2037);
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
