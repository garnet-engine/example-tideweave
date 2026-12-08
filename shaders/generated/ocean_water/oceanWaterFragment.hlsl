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
    float4 parameters_windAndTime : packoffset(c4);
    float4 parameters_boatInvRow0 : packoffset(c5);
    float4 parameters_boatInvRow1 : packoffset(c6);
    float4 parameters_boatInvRow2 : packoffset(c7);
    float4 parameters_boatHull : packoffset(c8);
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
    bool _3663 = false;
    if ((dot(draw_clipPlane.xyz, input_worldPosition) + draw_clipPlane.w) < 0.0f)
    {
        discard;
    }
    bool _7;
    float hullContactFoam;
    if (parameters_boatHull.w > 0.5f)
    {
        float4 wp4 = float4(input_worldPosition, 1.0f);
        float _155 = dot(parameters_boatInvRow0, wp4);
        float _159 = dot(parameters_boatInvRow1, wp4);
        float _166 = max(parameters_boatHull.x, 0.5f);
        float _174 = abs(dot(parameters_boatInvRow2, wp4));
        if (_174 < (_166 + 0.449999988079071044921875f))
        {
            _7 = _159 > (-0.64999997615814208984375f);
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            _7 = _159 < parameters_boatHull.z;
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            float _196 = clamp(_174 / _166, 0.0f, 1.0f);
            float canoeHalfW = max(parameters_boatHull.y, 0.100000001490116119384765625f) * pow(max(1.0f - (_196 * _196), 0.0f), 0.4199999868869781494140625f);
            if (_174 < _166)
            {
                _7 = abs(_155) < canoeHalfW;
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                discard;
            }
            hullContactFoam = (1.0f - smoothstep(0.0f, 0.23999999463558197021484375f, max(abs(_155) - canoeHalfW, max(_174 - _166, 0.0f)))) * smoothstep(-0.25f, 0.1599999964237213134765625f, _159);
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
    float _242 = max(parameters_waveScale, 0.20000000298023223876953125f);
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
    float2 _284 = ((input_worldPosition.xz * 0.64999997615814208984375f) * _242) + (windDir * ((parameters_windAndTime.w * 0.4799999892711639404296875f) * clamp(parameters_windAndTime.z, 0.20000000298023223876953125f, 2.5f)));
    float2 _2134 = floor(_284);
    float2 _2135 = frac(_284);
    float2 _2140 = (_2135 * _2135) * (3.0f.xx - (_2135 * 2.0f));
    float2 _2156 = frac(_2134 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2161 = _2156 + dot(_2156, _2156 + 45.31999969482421875f.xx).xx;
    float2 _2169 = frac((_2134 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2174 = _2169 + dot(_2169, _2169 + 45.31999969482421875f.xx).xx;
    float2 _2182 = frac((_2134 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2187 = _2182 + dot(_2182, _2182 + 45.31999969482421875f.xx).xx;
    float2 _2195 = frac((_2134 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2200 = _2195 + dot(_2195, _2195 + 45.31999969482421875f.xx).xx;
    float _2148 = _2140.x;
    float r1 = (lerp(lerp(frac(_2161.x * _2161.y), frac(_2174.x * _2174.y), _2148), lerp(frac(_2187.x * _2187.y), frac(_2200.x * _2200.y), _2148), _2140.y) * 2.0f) - 1.0f;
    float2 _348 = ((input_worldPosition.xz * 1.4500000476837158203125f) * _242) - (float2(windDir.y, -windDir.x) * (parameters_windAndTime.w * 0.62000000476837158203125f));
    float2 _2207 = floor(_348);
    float2 _2208 = frac(_348);
    float2 _2213 = (_2208 * _2208) * (3.0f.xx - (_2208 * 2.0f));
    float2 _2229 = frac(_2207 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2234 = _2229 + dot(_2229, _2229 + 45.31999969482421875f.xx).xx;
    float2 _2242 = frac((_2207 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2247 = _2242 + dot(_2242, _2242 + 45.31999969482421875f.xx).xx;
    float2 _2255 = frac((_2207 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2260 = _2255 + dot(_2255, _2255 + 45.31999969482421875f.xx).xx;
    float2 _2268 = frac((_2207 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2273 = _2268 + dot(_2268, _2268 + 45.31999969482421875f.xx).xx;
    float _2221 = _2213.x;
    float r2 = (lerp(lerp(frac(_2234.x * _2234.y), frac(_2247.x * _2247.y), _2221), lerp(frac(_2260.x * _2260.y), frac(_2273.x * _2273.y), _2221), _2213.y) * 2.0f) - 1.0f;
    float3 _380 = N;
    float3 _382 = normalize(_380 + float3((((r1 * 0.04500000178813934326171875f) + (r2 * 0.0320000015199184417724609375f)) + (sin((_242 * ((input_worldPosition.x * 1.89999997615814208984375f) + (input_worldPosition.z * 1.2999999523162841796875f))) + (parameters_windAndTime.w * 2.2000000476837158203125f)) * 0.0089999996125698089599609375f)) * _242, 0.0f, ((r2 * 0.04500000178813934326171875f) - (r1 * 0.0320000015199184417724609375f)) * _242));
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
        float2 _408 = min(sweUV_1, 1.0f.xx - sweUV_1);
        float _412 = smoothstep(0.00999999977648258209228515625f, 0.14000000059604644775390625f, min(_408.x, _408.y));
        if (_412 > 0.001000000047497451305389404296875f)
        {
            float4 _sampled = normalMap.SampleLevel(_normalMap_sampler, clamp(sweUV_1, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f);
            float2 sweGrad = (((_sampled.yz * 2.0f) - 1.0f.xx) * 0.920000016689300537109375f) * _412;
            N = normalize(float3(_382.x + sweGrad.x, max(_382.y, 0.2199999988079071044921875f), _382.z + sweGrad.y));
            sweHeight = (((_sampled.x * 2.0f) - 1.0f) * 0.36000001430511474609375f) * _412;
            sweFoam = _sampled.w * _412;
        }
        else
        {
            N = _382;
            sweHeight = 0.0f;
            sweFoam = 0.0f;
        }
        float _463 = sweHeight;
        float _464 = sweFoam;
        sweHeight = _412;
        sweUV = sweUV_1;
        sweFoam = _463;
        sweFoam_1 = _464;
    }
    else
    {
        sweHeight = 0.0f;
        sweUV = 0.5f.xx;
        N = _382;
        sweFoam = 0.0f;
        sweFoam_1 = 0.0f;
    }
    float3 _490 = normalize(draw_environment.data[2].xyz - input_worldPosition);
    float _2286;
    do
    {
        uint _2342_dummy_parameter;
        uint2 _2342 = spvTextureSize(sceneDepthImage, uint(0), _2342_dummy_parameter);
        float4 _2333 = sceneDepthImage.Load(int3(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0, 0), int2(float2(float(_2342.x), float(_2342.y))) - int2(1, 1)), 0).xy, 0));
        float _2335 = _2333.x;
        if (_2335 >= 1.0f)
        {
            _2286 = 1000000.0f;
            break;
        }
        float2 _2301 = ((gl_FragCoord.xy * draw_sceneDepthParams.xy) * 2.0f) - 1.0f.xx;
        _2301.y = _2301.y * draw_sceneDepthParams.w;
        float4 _2311 = mul(draw_inverseViewProjection, float4(_2301, _2335, 1.0f));
        _2286 = length((_2311.xyz / _2311.w.xxx) - input_worldPosition);
        break;
    } while(false);
    float _581 = max(_2286, 0.0f);
    float _588 = -(_581 / max(parameters_clarity, 0.25f));
    float _595 = exp(_588);
    float3 deepCol;
    if (length(draw_emission.xyz) > 0.001000000047497451305389404296875f)
    {
        deepCol = draw_emission.xyz;
    }
    else
    {
        deepCol = draw_tint.xyz * 0.20000000298023223876953125f;
    }
    float2 _624 = (input_worldPosition.xz * 0.920000016689300537109375f) + float2(parameters_windAndTime.w * 0.3400000035762786865234375f, parameters_windAndTime.w * 0.20999999344348907470703125f);
    float2 _2352 = floor(_624);
    float2 _2353 = frac(_624);
    float2 _2358 = (_2353 * _2353) * (3.0f.xx - (_2353 * 2.0f));
    float2 _2374 = frac(_2352 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2379 = _2374 + dot(_2374, _2374 + 45.31999969482421875f.xx).xx;
    float2 _2387 = frac((_2352 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2392 = _2387 + dot(_2387, _2387 + 45.31999969482421875f.xx).xx;
    float2 _2400 = frac((_2352 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2405 = _2400 + dot(_2400, _2400 + 45.31999969482421875f.xx).xx;
    float2 _2413 = frac((_2352 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2418 = _2413 + dot(_2413, _2413 + 45.31999969482421875f.xx).xx;
    float _2366 = _2358.x;
    float2 _634 = (input_worldPosition.xz * 1.37999999523162841796875f) - float2(parameters_windAndTime.w * 0.2700000107288360595703125f, parameters_windAndTime.w * (-0.310000002384185791015625f));
    float2 _2425 = floor(_634);
    float2 _2426 = frac(_634);
    float2 _2431 = (_2426 * _2426) * (3.0f.xx - (_2426 * 2.0f));
    float2 _2447 = frac(_2425 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2452 = _2447 + dot(_2447, _2447 + 45.31999969482421875f.xx).xx;
    float2 _2460 = frac((_2425 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2465 = _2460 + dot(_2460, _2460 + 45.31999969482421875f.xx).xx;
    float2 _2473 = frac((_2425 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2478 = _2473 + dot(_2473, _2473 + 45.31999969482421875f.xx).xx;
    float2 _2486 = frac((_2425 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2491 = _2486 + dot(_2486, _2486 + 45.31999969482421875f.xx).xx;
    float _2439 = _2431.x;
    float _637 = pow(lerp(lerp(frac(_2379.x * _2379.y), frac(_2392.x * _2392.y), _2366), lerp(frac(_2405.x * _2405.y), frac(_2418.x * _2418.y), _2366), _2358.y) * lerp(lerp(frac(_2452.x * _2452.y), frac(_2465.x * _2465.y), _2439), lerp(frac(_2478.x * _2478.y), frac(_2491.x * _2491.y), _2439), _2431.y), 1.4500000476837158203125f);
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
        causticVal = lerp(_637, (max((occlusionMap.SampleLevel(_occlusionMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 3.2000000476837158203125f) - 0.64999997615814208984375f, 0.0f) * 0.949999988079071044921875f) + (_637 * 0.25f), sweHeight);
    }
    else
    {
        causticVal = _637;
    }
    float3 _675 = draw_tint.xyz * 0.85000002384185791015625f;
    float3 sunDir = normalize(float3(0.4000000059604644775390625f, 0.800000011920928955078125f, 0.4000000059604644775390625f));
    float3 sunRad = 1.0f.xxx;
    int _2503 = int(draw_environment.data[0].w);
    int i = 0;
    float vis;
    float3 _2514;
    float _2515;
    float _2572;
    bool _2573;
    int _2574;
    int _2575;
    float _2576;
    float _2577;
    float4x4 _2578;
    bool _2579;
    bool _2580;
    bool _2581;
    float _2582;
    float4x4 _2583;
    float _2979;
    bool _2980;
    float _3182;
    bool _3183;
    float2 _3384;
    for (;;)
    {
        if (!(i < 8))
        {
            vis = 1.0f;
            break;
        }
        if (i >= _2503)
        {
            vis = 1.0f;
            break;
        }
        if (draw_environment.data[4 + (2 * i)].w == 0.0f)
        {
            int _2518 = 2 * i;
            int _2519 = 4 + _2518;
            bool _2524 = draw_environment.data[_2519].w > 0.0f;
            if (_2524)
            {
                _2514 = draw_environment.data[_2519].xyz - input_worldPosition;
            }
            else
            {
                _2514 = draw_environment.data[_2519].xyz;
            }
            float _2533 = max(length(_2514), 9.9999999747524270787835121154785e-07f);
            sunDir = _2514 / _2533.xxx;
            if (_2524)
            {
                _2515 = max(1.0f - (_2533 / draw_environment.data[_2519].w), 0.0f);
            }
            else
            {
                _2515 = 1.0f;
            }
            if (dot(draw_spotCones.data[i].xyz, draw_spotCones.data[i].xyz) > 0.0f)
            {
                _2515 *= smoothstep(draw_spotCones.data[i].w, draw_environment.data[5 + _2518].w, dot(-sunDir, draw_spotCones.data[i].xyz));
            }
            sunRad = (draw_environment.data[5 + _2518].xyz * _2515) * _2515;
            do
            {
                float _2588 = clamp(sunDir.y, 0.0f, 1.0f);
                float _2590 = frac(52.98291778564453125f * frac(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375f, 0.005837149918079376220703125f)))) * 6.283185482025146484375f;
                if (draw_shadow.w == 4.0f)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = draw_shadow.w == 5.0f;
                }
                if (_2573)
                {
                    int _2608 = int(draw_cascadeShadow.data[13].x);
                    if (_2608 < 2)
                    {
                        _2572 = 1.0f;
                        break;
                    }
                    float4x4 _2969 = transpose(float4x4(draw_cascadeShadow.data[0], draw_cascadeShadow.data[1], draw_cascadeShadow.data[2], draw_cascadeShadow.data[3]));
                    float4x4 _2973 = transpose(float4x4(draw_cascadeShadow.data[4], draw_cascadeShadow.data[5], draw_cascadeShadow.data[6], draw_cascadeShadow.data[7]));
                    float4x4 _2977 = transpose(float4x4(draw_cascadeShadow.data[8], draw_cascadeShadow.data[9], draw_cascadeShadow.data[10], draw_cascadeShadow.data[11]));
                    float _2639 = 1.0f - _2588;
                    float3 _2643 = input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.0599999986588954925537109375f + (0.10999999940395355224609375f * _2639)));
                    _2574 = 0;
                    for (;;)
                    {
                        if (!(_2574 < 3))
                        {
                            _2575 = -1;
                            _2576 = 0.0f;
                            break;
                        }
                        if (_2574 >= _2608)
                        {
                            _2575 = -1;
                            _2576 = 0.0f;
                            break;
                        }
                        if (_2574 == 0)
                        {
                            _2578 = _2969;
                        }
                        else
                        {
                            if (_2574 == 1)
                            {
                                _2578 = _2973;
                            }
                            else
                            {
                                _2578 = _2977;
                            }
                        }
                        float4 _2668 = mul(_2578, float4(_2643, 1.0f));
                        float _2670 = _2668.w;
                        float3 _2672 = _2668.xyz / _2670.xxx;
                        if (_2670 > 0.0f)
                        {
                            _2573 = abs(_2672.x) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2573 = false;
                        }
                        if (_2573)
                        {
                            _2579 = abs(_2672.y) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2579 = false;
                        }
                        if (_2579)
                        {
                            _2580 = _2672.z >= 0.0f;
                        }
                        else
                        {
                            _2580 = false;
                        }
                        if (_2580)
                        {
                            _2581 = _2672.z <= 1.0f;
                        }
                        else
                        {
                            _2581 = false;
                        }
                        if (_2581)
                        {
                            _2575 = _2574;
                            _2576 = max(abs(_2672.x), abs(_2672.y));
                            break;
                        }
                        _2574++;
                        continue;
                    }
                    if (_2575 < 0)
                    {
                        _2572 = 1.0f;
                        break;
                    }
                    float _2722 = draw_cascadeShadow.data[14].z / float(_2608);
                    float _2727 = draw_cascadeShadow.data[13].y * (1.0f + (1.35000002384185791015625f * _2639));
                    bool _2731 = _2575 == 0;
                    if (_2731)
                    {
                        _2577 = 1.0f;
                    }
                    else
                    {
                        if (_2575 == 1)
                        {
                            _2577 = 1.85000002384185791015625f;
                        }
                        else
                        {
                            _2577 = 3.0f;
                        }
                    }
                    float _2741 = 0.054999999701976776123046875f + (0.0949999988079071044921875f * _2639);
                    if (_2731)
                    {
                        _2578 = _2969;
                    }
                    else
                    {
                        if (_2575 == 1)
                        {
                            _2578 = _2973;
                        }
                        else
                        {
                            _2578 = _2977;
                        }
                    }
                    float4 _2761 = float4(draw_cascadeShadow.data[14].x + (float(_2575) * _2722), draw_cascadeShadow.data[14].y, _2722, draw_cascadeShadow.data[14].w);
                    float _2763 = _2727 * _2577;
                    do
                    {
                        float4 _2991 = mul(_2578, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2741 * _2577)), 1.0f));
                        float _2993 = _2991.w;
                        float3 _2995 = _2991.xyz / _2993.xxx;
                        if (_2993 <= 0.0f)
                        {
                            _2980 = true;
                        }
                        else
                        {
                            float2 _2999 = abs(_2995.xy);
                            _2980 = any(bool2(_2999.x > 0.99500000476837158203125f.xx.x, _2999.y > 0.99500000476837158203125f.xx.y));
                        }
                        if (_2980)
                        {
                            _2980 = true;
                        }
                        else
                        {
                            _2980 = _2995.z < 0.0f;
                        }
                        if (_2980)
                        {
                            _2980 = true;
                        }
                        else
                        {
                            _2980 = _2995.z > 1.0f;
                        }
                        if (_2980)
                        {
                            _2979 = 1.0f;
                            break;
                        }
                        uint _3141_dummy_parameter;
                        uint2 _3141 = spvTextureSize(shadowImage, uint(0), _3141_dummy_parameter);
                        float2 _3148 = float2(float(_3141.x), float(_3141.y));
                        float2 _3021 = _2761.zw * _3148;
                        float2 _3026 = ((_2995.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3021;
                        int _2981 = 0;
                        float _2983 = 0.0f;
                        int _2982 = 0;
                        for (;;)
                        {
                            if (!(_2981 < 8))
                            {
                                break;
                            }
                            float _3151 = float(_2981);
                            float _3157 = (_3151 * 2.3999631404876708984375f) + _2590;
                            float2 _3047 = _2761.xy + (clamp(_3026 + ((float2(cos(_3157), sin(_3157)) * sqrt((_3151 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3021 - 0.5f.xx) / _3148);
                            float _3049 = _3047.y;
                            _3047.y = lerp(_3049, 1.0f - _3049, draw_options.z);
                            float _3164 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3047, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                            if (_3164 < (_2995.z - _2763))
                            {
                                _2983 += _3164;
                                _2982++;
                            }
                            _2981++;
                            continue;
                        }
                        if (_2982 == 0)
                        {
                            _2979 = 1.0f;
                            break;
                        }
                        float _3081 = _2995.z;
                        float _3086 = clamp(1.14999997615814208984375f + (max(_3081 - (_2983 / float(_2982)), 0.0f) * (130.0f / _2577)), 1.14999997615814208984375f, 7.5f);
                        _2981 = 0;
                        float _2985 = 0.0f;
                        for (;;)
                        {
                            if (!(_2981 < 16))
                            {
                                break;
                            }
                            float _3167 = float(_2981);
                            float _3173 = (_3167 * 2.3999631404876708984375f) + _2590;
                            float2 _3104 = _2761.xy + (clamp(_3026 + ((float2(cos(_3173), sin(_3173)) * sqrt((_3167 + 0.5f) * 0.0625f)) * _3086), 0.5f.xx, _3021 - 0.5f.xx) / _3148);
                            float _3106 = _3104.y;
                            _3104.y = lerp(_3106, 1.0f - _3106, draw_options.z);
                            if ((_3081 - _2763) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3104, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                            {
                                _2983 = 1.0f;
                            }
                            else
                            {
                                _2983 = 0.0f;
                            }
                            _2981++;
                            _2985 += _2983;
                            continue;
                        }
                        _2979 = 1.0f - (draw_cascadeShadow.data[13].z * (_2985 * 0.0625f));
                        break;
                    } while(false);
                    if (draw_cascadeShadow.data[12].w > 0.0f)
                    {
                        _2573 = (_2575 + 1) < _2608;
                    }
                    else
                    {
                        _2573 = false;
                    }
                    if (_2573)
                    {
                        float _2782 = smoothstep(1.0f - draw_cascadeShadow.data[12].w, 1.0f, _2576);
                        if (_2782 > 0.0f)
                        {
                            int _2786 = _2575 + 1;
                            bool _2787 = _2786 == 1;
                            if (_2787)
                            {
                                _2582 = 1.85000002384185791015625f;
                            }
                            else
                            {
                                _2582 = 3.0f;
                            }
                            if (_2787)
                            {
                                _2583 = _2973;
                            }
                            else
                            {
                                _2583 = _2977;
                            }
                            float4 _2801 = float4(draw_cascadeShadow.data[14].x + (float(_2786) * _2722), draw_cascadeShadow.data[14].y, _2722, draw_cascadeShadow.data[14].w);
                            float _2803 = _2727 * _2582;
                            do
                            {
                                float4 _3194 = mul(_2583, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2741 * _2582)), 1.0f));
                                float _3196 = _3194.w;
                                float3 _3198 = _3194.xyz / _3196.xxx;
                                if (_3196 <= 0.0f)
                                {
                                    _3183 = true;
                                }
                                else
                                {
                                    float2 _3202 = abs(_3198.xy);
                                    _3183 = any(bool2(_3202.x > 0.99500000476837158203125f.xx.x, _3202.y > 0.99500000476837158203125f.xx.y));
                                }
                                if (_3183)
                                {
                                    _3183 = true;
                                }
                                else
                                {
                                    _3183 = _3198.z < 0.0f;
                                }
                                if (_3183)
                                {
                                    _3183 = true;
                                }
                                else
                                {
                                    _3183 = _3198.z > 1.0f;
                                }
                                if (_3183)
                                {
                                    _3182 = 1.0f;
                                    break;
                                }
                                uint _3344_dummy_parameter;
                                uint2 _3344 = spvTextureSize(shadowImage, uint(0), _3344_dummy_parameter);
                                float2 _3351 = float2(float(_3344.x), float(_3344.y));
                                float2 _3224 = _2801.zw * _3351;
                                float2 _3229 = ((_3198.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3224;
                                int _3184 = 0;
                                float _3186 = 0.0f;
                                int _3185 = 0;
                                for (;;)
                                {
                                    if (!(_3184 < 8))
                                    {
                                        break;
                                    }
                                    float _3354 = float(_3184);
                                    float _3360 = (_3354 * 2.3999631404876708984375f) + _2590;
                                    float2 _3250 = _2801.xy + (clamp(_3229 + ((float2(cos(_3360), sin(_3360)) * sqrt((_3354 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3224 - 0.5f.xx) / _3351);
                                    float _3252 = _3250.y;
                                    _3250.y = lerp(_3252, 1.0f - _3252, draw_options.z);
                                    float _3367 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3250, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                                    if (_3367 < (_3198.z - _2803))
                                    {
                                        _3186 += _3367;
                                        _3185++;
                                    }
                                    _3184++;
                                    continue;
                                }
                                if (_3185 == 0)
                                {
                                    _3182 = 1.0f;
                                    break;
                                }
                                float _3284 = _3198.z;
                                float _3289 = clamp(1.14999997615814208984375f + (max(_3284 - (_3186 / float(_3185)), 0.0f) * (130.0f / _2582)), 1.14999997615814208984375f, 7.5f);
                                _3184 = 0;
                                float _3188 = 0.0f;
                                for (;;)
                                {
                                    if (!(_3184 < 16))
                                    {
                                        break;
                                    }
                                    float _3370 = float(_3184);
                                    float _3376 = (_3370 * 2.3999631404876708984375f) + _2590;
                                    float2 _3307 = _2801.xy + (clamp(_3229 + ((float2(cos(_3376), sin(_3376)) * sqrt((_3370 + 0.5f) * 0.0625f)) * _3289), 0.5f.xx, _3224 - 0.5f.xx) / _3351);
                                    float _3309 = _3307.y;
                                    _3307.y = lerp(_3309, 1.0f - _3309, draw_options.z);
                                    if ((_3284 - _2803) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3307, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                                    {
                                        _3186 = 1.0f;
                                    }
                                    else
                                    {
                                        _3186 = 0.0f;
                                    }
                                    _3184++;
                                    _3188 += _3186;
                                    continue;
                                }
                                _3182 = 1.0f - (draw_cascadeShadow.data[13].z * (_3188 * 0.0625f));
                                break;
                            } while(false);
                            _2572 = lerp(_2979, _3182, _2782);
                            break;
                        }
                    }
                    _2572 = _2979;
                    break;
                }
                if (draw_shadow.w == 1.0f)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = draw_shadow.w == 3.0f;
                }
                if (!_2573)
                {
                    _2572 = 1.0f;
                    break;
                }
                float _2825 = 1.0f - _2588;
                float _2834 = draw_shadow.x * (1.0f + (1.35000002384185791015625f * _2825));
                float4 _2838 = mul(draw_shadowView, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.054999999701976776123046875f + (0.0949999988079071044921875f * _2825))), 1.0f));
                float _2840 = _2838.w;
                float3 _2842 = _2838.xyz / _2840.xxx;
                if (_2840 <= 0.0f)
                {
                    _2573 = true;
                }
                else
                {
                    float2 _2846 = abs(_2842.xy);
                    _2573 = any(bool2(_2846.x > 0.99500000476837158203125f.xx.x, _2846.y > 0.99500000476837158203125f.xx.y));
                }
                if (_2573)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = _2842.z < 0.0f;
                }
                if (_2573)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = _2842.z > 1.0f;
                }
                if (_2573)
                {
                    _2572 = 1.0f;
                    break;
                }
                float2 _3389 = (_2842.xy * float2(0.5f, -0.5f)) + 0.5f.xx;
                if (draw_options.z > 0.0f)
                {
                    _3384 = float2(_3389.x, 1.0f - _3389.y);
                }
                else
                {
                    _3384 = _3389;
                }
                uint _3408_dummy_parameter;
                uint2 _3408 = spvTextureSize(shadowImage, uint(0), _3408_dummy_parameter);
                float2 _2870 = 1.0f.xx / float2(float(_3408.x), float(_3408.y));
                _2574 = 0;
                _2576 = 0.0f;
                _2575 = 0;
                for (;;)
                {
                    if (!(_2574 < 8))
                    {
                        break;
                    }
                    float _3418 = float(_2574);
                    float _3424 = (_3418 * 2.3999631404876708984375f) + _2590;
                    float _3431 = dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3384 + (((float2(cos(_3424), sin(_3424)) * sqrt((_3418 + 0.5f) * 0.125f)) * 6.5f) * _2870), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                    if (_3431 < (_2842.z - _2834))
                    {
                        _2576 += _3431;
                        _2575++;
                    }
                    _2574++;
                    continue;
                }
                if (_2575 == 0)
                {
                    _2572 = 1.0f;
                    break;
                }
                float _2909 = _2842.z;
                float _2918 = clamp(1.25f + (max(_2909 - (_2576 / float(_2575)), 0.0f) * 140.0f), 1.25f, 8.5f);
                _2574 = 0;
                _2577 = 0.0f;
                for (;;)
                {
                    if (!(_2574 < 16))
                    {
                        break;
                    }
                    float _3434 = float(_2574);
                    float _3440 = (_3434 * 2.3999631404876708984375f) + _2590;
                    if ((_2909 - _2834) > dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3384 + (((float2(cos(_3440), sin(_3440)) * sqrt((_3434 + 0.5f) * 0.0625f)) * _2918) * _2870), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                    {
                        _2576 = 1.0f;
                    }
                    else
                    {
                        _2576 = 0.0f;
                    }
                    _2574++;
                    _2577 += _2576;
                    continue;
                }
                _2572 = 1.0f - (draw_shadow.y * (_2577 * 0.0625f));
                break;
            } while(false);
            vis = _2572;
            break;
        }
        i++;
        continue;
    }
    float _1714 = max(dot(N, sunDir), 0.0f);
    float _1740 = clamp(input_vertexColor.x + (max(sweFoam, 0.0f) * 0.75f), 0.0f, 1.0f);
    float fresnel = 0.02500000037252902984619140625f + (0.97500002384185791015625f * pow(1.0f - max(dot(N, _490), 0.0f), 4.5f));
    float4 _sampled_1 = base.Sample(_base_sampler, clamp((gl_FragCoord.xy * draw_sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625f), 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx));
    float _1797 = clamp(_sampled_1.w, 0.0f, 1.0f);
    float3 _1805 = lerp((draw_environment.data[0].xyz * 1.89999997615814208984375f) + float3(0.14000000059604644775390625f, 0.2800000011920928955078125f, 0.439999997615814208984375f), _675 + (sunRad * 0.4199999868869781494140625f), 0.519999980926513671875f.xxx);
    float3 reflRgb;
    if (_1797 > 0.004999999888241291046142578125f)
    {
        reflRgb = _sampled_1.xyz / _1797.xxx;
    }
    else
    {
        reflRgb = _1805;
    }
    float _1840 = max(dot(N, normalize(sunDir + _490)), 0.0f);
    float3 lit = lerp(((lerp(deepCol, draw_tint.xyz, exp(float3(1.17999994754791259765625f, 0.4600000083446502685546875f, 0.2800000011920928955078125f) * _588)) + ((((_675 + float3(0.25f, 0.4799999892711639404296875f, 0.519999980926513671875f)) * causticVal) * _595) * 1.14999997615814208984375f)) * (draw_environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625f + (0.579999983310699462890625f * _1714))) * vis))) + (((lerp(draw_tint.xyz, float3(0.180000007152557373046875f, 0.86000001430511474609375f, 0.819999992847442626953125f), 0.449999988079071044921875f.xxx) * sunRad) * ((pow(clamp(dot(_490, (N * 0.550000011920928955078125f) - sunDir), 0.0f, 1.0f), 3.0f) * (0.300000011920928955078125f + (0.699999988079071044921875f * _1740))) * vis)) * 0.62000000476837158203125f), lerp(_1805, reflRgb, _1797.xxx), clamp((lerp(0.0500000007450580596923828125f, 0.2599999904632568359375f, _1797) + (fresnel * parameters_reflectionStrength)) * smoothstep(0.02999999932944774627685546875f, 0.319999992847442626953125f, _581), 0.0f, 0.839999973773956298828125f).xxx) + (sunRad * (((pow(_1840, 220.0f) * 3.2000000476837158203125f) + (pow(_1840, 36.0f) * 0.2800000011920928955078125f)) * vis));
    float2 _1861 = (input_worldPosition.xz * 2.099999904632568359375f) + (windDir * (parameters_windAndTime.w * 0.319999992847442626953125f));
    float2 _3457 = floor(_1861);
    float2 _3458 = frac(_1861);
    float2 _3463 = (_3458 * _3458) * (3.0f.xx - (_3458 * 2.0f));
    float2 _3479 = frac(_3457 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3484 = _3479 + dot(_3479, _3479 + 45.31999969482421875f.xx).xx;
    float2 _3492 = frac((_3457 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3497 = _3492 + dot(_3492, _3492 + 45.31999969482421875f.xx).xx;
    float2 _3505 = frac((_3457 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3510 = _3505 + dot(_3505, _3505 + 45.31999969482421875f.xx).xx;
    float2 _3518 = frac((_3457 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3523 = _3518 + dot(_3518, _3518 + 45.31999969482421875f.xx).xx;
    float _3471 = _3463.x;
    float _3475 = lerp(lerp(frac(_3484.x * _3484.y), frac(_3497.x * _3497.y), _3471), lerp(frac(_3510.x * _3510.y), frac(_3523.x * _3523.y), _3471), _3463.y);
    float2 _1868 = (input_worldPosition.xz * 5.19999980926513671875f) - (windDir * (parameters_windAndTime.w * 0.449999988079071044921875f));
    float2 _3530 = floor(_1868);
    float2 _3531 = frac(_1868);
    float2 _3536 = (_3531 * _3531) * (3.0f.xx - (_3531 * 2.0f));
    float2 _3552 = frac(_3530 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3557 = _3552 + dot(_3552, _3552 + 45.31999969482421875f.xx).xx;
    float2 _3565 = frac((_3530 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3570 = _3565 + dot(_3565, _3565 + 45.31999969482421875f.xx).xx;
    float2 _3578 = frac((_3530 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3583 = _3578 + dot(_3578, _3578 + 45.31999969482421875f.xx).xx;
    float2 _3591 = frac((_3530 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3596 = _3591 + dot(_3591, _3591 + 45.31999969482421875f.xx).xx;
    float _3544 = _3536.x;
    float foamLace = _3475 * (0.449999988079071044921875f + (0.75f * lerp(lerp(frac(_3557.x * _3557.y), frac(_3570.x * _3570.y), _3544), lerp(frac(_3583.x * _3583.y), frac(_3596.x * _3596.y), _3544), _3536.y)));
    float _1873 = max(parameters_foamDistance, 0.0500000007450580596923828125f) * 0.85000002384185791015625f;
    float _1907 = clamp(max(max(((1.0f - smoothstep(0.0f, _1873, _581)) * smoothstep(0.300000011920928955078125f, 0.699999988079071044921875f, _3475 + ((1.0f - (_581 / max(_1873, 0.0500000007450580596923828125f))) * 0.449999988079071044921875f))) * 0.800000011920928955078125f, (hullContactFoam * smoothstep(0.23999999463558197021484375f, 0.680000007152557373046875f, foamLace + 0.2599999904632568359375f)) * 0.4799999892711639404296875f), max(smoothstep(0.1599999964237213134765625f, 0.7400000095367431640625f, sweFoam_1 * (0.550000011920928955078125f + (0.949999988079071044921875f * foamLace))) * 0.680000007152557373046875f, smoothstep(0.7200000286102294921875f, 1.019999980926513671875f, _1740 + (foamLace * 0.2199999988079071044921875f)) * 0.37999999523162841796875f)), 0.0f, 0.87999999523162841796875f);
    float _1927 = clamp((lerp(0.36000001430511474609375f, 0.9700000286102294921875f, 1.0f - _595) + (_1907 * 0.680000007152557373046875f)) + (fresnel * 0.2800000011920928955078125f), 0.0f, 1.0f);
    float3 _3613 = input_worldPosition - draw_environment.data[2].xyz;
    float _3617 = length(_3613);
    float _3625 = (draw_environment.data[1].w * _3617) * exp(clamp((-(input_worldPosition.y - draw_environment.data[3].x)) * draw_environment.data[2].w, -20.0f, 20.0f));
    float3 _3628 = _3613 / max(_3617, 9.9999999747524270787835121154785e-07f).xxx;
    _3663 = false;
    float3 _3664;
    do
    {
        if (draw_environment.data[3].y <= 0.0f)
        {
            _3663 = true;
            _3664 = draw_environment.data[1].xyz;
            break;
        }
        int _3665 = 0;
        float3 _3666;
        for (;;)
        {
            bool _3683_ladder_break = false;
            do
            {
                if (!(_3665 < int(draw_environment.data[0].w)))
                {
                    _3683_ladder_break = true;
                    break;
                }
                int _3694 = 2 * _3665;
                int _3695 = 4 + _3694;
                if (draw_environment.data[_3695].w != 0.0f)
                {
                    break;
                }
                if (length(draw_environment.data[22].xyz) > 0.0f)
                {
                    _3666 = draw_environment.data[22].xyz;
                }
                else
                {
                    _3666 = draw_environment.data[_3695].xyz;
                }
                float _3718 = draw_environment.data[3].z * draw_environment.data[3].z;
                _3663 = true;
                _3664 = draw_environment.data[1].xyz + ((draw_environment.data[5 + _3694].xyz * draw_environment.data[3].y) * ((1.0f - _3718) / pow(max((1.0f + _3718) - ((2.0f * draw_environment.data[3].z) * dot(_3628, normalize(_3666))), 9.9999997473787516355514526367188e-05f), 1.5f)));
                _3683_ladder_break = true;
                break;
            } while(false);
            if (_3683_ladder_break)
            {
                break;
            }
            _3665++;
            continue;
        }
        if (_3663)
        {
            break;
        }
        _3663 = true;
        _3664 = draw_environment.data[1].xyz;
        break;
    } while(false);
    float _3654 = (draw_environment.data[20].w * length(input_worldPosition - draw_environment.data[2].xyz)) * exp(clamp((-(input_worldPosition.y - draw_environment.data[21].x)) * draw_environment.data[21].y, -20.0f, 20.0f));
    entryPointParam_oceanWaterFragment = float4(lerp(lerp(lerp(lit, float3(0.949999988079071044921875f, 0.980000019073486328125f, 1.0f) * (draw_environment.data[0].xyz + ((sunRad * (0.680000007152557373046875f + (0.23999999463558197021484375f * _1714))) * vis)), _1907.xxx), _3664, (1.0f - exp((-_3625) * _3625)).xxx), draw_environment.data[20].xyz, (1.0f - exp((-_3654) * _3654)).xxx) * _1927, _1927);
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
