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
    bool _3664 = false;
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
            hullContactFoam = (1.0f - smoothstep(0.0f, 0.1599999964237213134765625f, max(abs(_155) - canoeHalfW, max(_174 - _166, 0.0f)))) * smoothstep(-0.20000000298023223876953125f, 0.180000007152557373046875f, _159);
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
    float2 _2135 = floor(_284);
    float2 _2136 = frac(_284);
    float2 _2141 = (_2136 * _2136) * (3.0f.xx - (_2136 * 2.0f));
    float2 _2157 = frac(_2135 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2162 = _2157 + dot(_2157, _2157 + 45.31999969482421875f.xx).xx;
    float2 _2170 = frac((_2135 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2175 = _2170 + dot(_2170, _2170 + 45.31999969482421875f.xx).xx;
    float2 _2183 = frac((_2135 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2188 = _2183 + dot(_2183, _2183 + 45.31999969482421875f.xx).xx;
    float2 _2196 = frac((_2135 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2201 = _2196 + dot(_2196, _2196 + 45.31999969482421875f.xx).xx;
    float _2149 = _2141.x;
    float r1 = (lerp(lerp(frac(_2162.x * _2162.y), frac(_2175.x * _2175.y), _2149), lerp(frac(_2188.x * _2188.y), frac(_2201.x * _2201.y), _2149), _2141.y) * 2.0f) - 1.0f;
    float2 _348 = ((input_worldPosition.xz * 1.4500000476837158203125f) * _242) - (float2(windDir.y, -windDir.x) * (parameters_windAndTime.w * 0.62000000476837158203125f));
    float2 _2208 = floor(_348);
    float2 _2209 = frac(_348);
    float2 _2214 = (_2209 * _2209) * (3.0f.xx - (_2209 * 2.0f));
    float2 _2230 = frac(_2208 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2235 = _2230 + dot(_2230, _2230 + 45.31999969482421875f.xx).xx;
    float2 _2243 = frac((_2208 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2248 = _2243 + dot(_2243, _2243 + 45.31999969482421875f.xx).xx;
    float2 _2256 = frac((_2208 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2261 = _2256 + dot(_2256, _2256 + 45.31999969482421875f.xx).xx;
    float2 _2269 = frac((_2208 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2274 = _2269 + dot(_2269, _2269 + 45.31999969482421875f.xx).xx;
    float _2222 = _2214.x;
    float r2 = (lerp(lerp(frac(_2235.x * _2235.y), frac(_2248.x * _2248.y), _2222), lerp(frac(_2261.x * _2261.y), frac(_2274.x * _2274.y), _2222), _2214.y) * 2.0f) - 1.0f;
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
            float2 sweGrad = (((_sampled.yz * 2.0f) - 1.0f.xx) * 1.9500000476837158203125f) * _412;
            N = normalize(float3(_382.x + sweGrad.x, max(_382.y, 0.1599999964237213134765625f), _382.z + sweGrad.y));
            sweHeight = (((_sampled.x * 2.0f) - 1.0f) * 0.920000016689300537109375f) * _412;
            sweFoam = _sampled.w * _412;
        }
        else
        {
            N = _382;
            sweHeight = 0.0f;
            sweFoam = 0.0f;
        }
        float _462 = sweHeight;
        float _463 = sweFoam;
        sweHeight = _412;
        sweUV = sweUV_1;
        sweFoam = _462;
        sweFoam_1 = _463;
    }
    else
    {
        sweHeight = 0.0f;
        sweUV = 0.5f.xx;
        N = _382;
        sweFoam = 0.0f;
        sweFoam_1 = 0.0f;
    }
    float3 _489 = normalize(draw_environment.data[2].xyz - input_worldPosition);
    float _2287;
    do
    {
        uint _2343_dummy_parameter;
        uint2 _2343 = spvTextureSize(sceneDepthImage, uint(0), _2343_dummy_parameter);
        float4 _2334 = sceneDepthImage.Load(int3(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0, 0), int2(float2(float(_2343.x), float(_2343.y))) - int2(1, 1)), 0).xy, 0));
        float _2336 = _2334.x;
        if (_2336 >= 1.0f)
        {
            _2287 = 1000000.0f;
            break;
        }
        float2 _2302 = ((gl_FragCoord.xy * draw_sceneDepthParams.xy) * 2.0f) - 1.0f.xx;
        _2302.y = _2302.y * draw_sceneDepthParams.w;
        float4 _2312 = mul(draw_inverseViewProjection, float4(_2302, _2336, 1.0f));
        _2287 = length((_2312.xyz / _2312.w.xxx) - input_worldPosition);
        break;
    } while(false);
    float _580 = max(_2287, 0.0f);
    float _587 = -(_580 / max(parameters_clarity, 0.25f));
    float _594 = exp(_587);
    float3 deepCol;
    if (length(draw_emission.xyz) > 0.001000000047497451305389404296875f)
    {
        deepCol = draw_emission.xyz;
    }
    else
    {
        deepCol = draw_tint.xyz * 0.20000000298023223876953125f;
    }
    float2 _623 = (input_worldPosition.xz * 0.920000016689300537109375f) + float2(parameters_windAndTime.w * 0.3400000035762786865234375f, parameters_windAndTime.w * 0.20999999344348907470703125f);
    float2 _2353 = floor(_623);
    float2 _2354 = frac(_623);
    float2 _2359 = (_2354 * _2354) * (3.0f.xx - (_2354 * 2.0f));
    float2 _2375 = frac(_2353 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2380 = _2375 + dot(_2375, _2375 + 45.31999969482421875f.xx).xx;
    float2 _2388 = frac((_2353 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2393 = _2388 + dot(_2388, _2388 + 45.31999969482421875f.xx).xx;
    float2 _2401 = frac((_2353 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2406 = _2401 + dot(_2401, _2401 + 45.31999969482421875f.xx).xx;
    float2 _2414 = frac((_2353 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2419 = _2414 + dot(_2414, _2414 + 45.31999969482421875f.xx).xx;
    float _2367 = _2359.x;
    float2 _633 = (input_worldPosition.xz * 1.37999999523162841796875f) - float2(parameters_windAndTime.w * 0.2700000107288360595703125f, parameters_windAndTime.w * (-0.310000002384185791015625f));
    float2 _2426 = floor(_633);
    float2 _2427 = frac(_633);
    float2 _2432 = (_2427 * _2427) * (3.0f.xx - (_2427 * 2.0f));
    float2 _2448 = frac(_2426 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2453 = _2448 + dot(_2448, _2448 + 45.31999969482421875f.xx).xx;
    float2 _2461 = frac((_2426 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2466 = _2461 + dot(_2461, _2461 + 45.31999969482421875f.xx).xx;
    float2 _2474 = frac((_2426 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2479 = _2474 + dot(_2474, _2474 + 45.31999969482421875f.xx).xx;
    float2 _2487 = frac((_2426 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _2492 = _2487 + dot(_2487, _2487 + 45.31999969482421875f.xx).xx;
    float _2440 = _2432.x;
    float _636 = pow(lerp(lerp(frac(_2380.x * _2380.y), frac(_2393.x * _2393.y), _2367), lerp(frac(_2406.x * _2406.y), frac(_2419.x * _2419.y), _2367), _2359.y) * lerp(lerp(frac(_2453.x * _2453.y), frac(_2466.x * _2466.y), _2440), lerp(frac(_2479.x * _2479.y), frac(_2492.x * _2492.y), _2440), _2432.y), 1.4500000476837158203125f);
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
        causticVal = lerp(_636, (max((occlusionMap.SampleLevel(_occlusionMap_sampler, clamp(sweUV, 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx), 0.0f).x * 3.2000000476837158203125f) - 0.64999997615814208984375f, 0.0f) * 0.949999988079071044921875f) + (_636 * 0.25f), sweHeight);
    }
    else
    {
        causticVal = _636;
    }
    float3 _674 = draw_tint.xyz * 0.85000002384185791015625f;
    float3 sunDir = normalize(float3(0.4000000059604644775390625f, 0.800000011920928955078125f, 0.4000000059604644775390625f));
    float3 sunRad = 1.0f.xxx;
    int _2504 = int(draw_environment.data[0].w);
    int i = 0;
    float vis;
    float3 _2515;
    float _2516;
    float _2573;
    bool _2574;
    int _2575;
    int _2576;
    float _2577;
    float _2578;
    float4x4 _2579;
    bool _2580;
    bool _2581;
    bool _2582;
    float _2583;
    float4x4 _2584;
    float _2980;
    bool _2981;
    float _3183;
    bool _3184;
    float2 _3385;
    for (;;)
    {
        if (!(i < 8))
        {
            vis = 1.0f;
            break;
        }
        if (i >= _2504)
        {
            vis = 1.0f;
            break;
        }
        if (draw_environment.data[4 + (2 * i)].w == 0.0f)
        {
            int _2519 = 2 * i;
            int _2520 = 4 + _2519;
            bool _2525 = draw_environment.data[_2520].w > 0.0f;
            if (_2525)
            {
                _2515 = draw_environment.data[_2520].xyz - input_worldPosition;
            }
            else
            {
                _2515 = draw_environment.data[_2520].xyz;
            }
            float _2534 = max(length(_2515), 9.9999999747524270787835121154785e-07f);
            sunDir = _2515 / _2534.xxx;
            if (_2525)
            {
                _2516 = max(1.0f - (_2534 / draw_environment.data[_2520].w), 0.0f);
            }
            else
            {
                _2516 = 1.0f;
            }
            if (dot(draw_spotCones.data[i].xyz, draw_spotCones.data[i].xyz) > 0.0f)
            {
                _2516 *= smoothstep(draw_spotCones.data[i].w, draw_environment.data[5 + _2519].w, dot(-sunDir, draw_spotCones.data[i].xyz));
            }
            sunRad = (draw_environment.data[5 + _2519].xyz * _2516) * _2516;
            do
            {
                float _2589 = clamp(sunDir.y, 0.0f, 1.0f);
                float _2591 = frac(52.98291778564453125f * frac(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375f, 0.005837149918079376220703125f)))) * 6.283185482025146484375f;
                if (draw_shadow.w == 4.0f)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = draw_shadow.w == 5.0f;
                }
                if (_2574)
                {
                    int _2609 = int(draw_cascadeShadow.data[13].x);
                    if (_2609 < 2)
                    {
                        _2573 = 1.0f;
                        break;
                    }
                    float4x4 _2970 = transpose(float4x4(draw_cascadeShadow.data[0], draw_cascadeShadow.data[1], draw_cascadeShadow.data[2], draw_cascadeShadow.data[3]));
                    float4x4 _2974 = transpose(float4x4(draw_cascadeShadow.data[4], draw_cascadeShadow.data[5], draw_cascadeShadow.data[6], draw_cascadeShadow.data[7]));
                    float4x4 _2978 = transpose(float4x4(draw_cascadeShadow.data[8], draw_cascadeShadow.data[9], draw_cascadeShadow.data[10], draw_cascadeShadow.data[11]));
                    float _2640 = 1.0f - _2589;
                    float3 _2644 = input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.0599999986588954925537109375f + (0.10999999940395355224609375f * _2640)));
                    _2575 = 0;
                    for (;;)
                    {
                        if (!(_2575 < 3))
                        {
                            _2576 = -1;
                            _2577 = 0.0f;
                            break;
                        }
                        if (_2575 >= _2609)
                        {
                            _2576 = -1;
                            _2577 = 0.0f;
                            break;
                        }
                        if (_2575 == 0)
                        {
                            _2579 = _2970;
                        }
                        else
                        {
                            if (_2575 == 1)
                            {
                                _2579 = _2974;
                            }
                            else
                            {
                                _2579 = _2978;
                            }
                        }
                        float4 _2669 = mul(_2579, float4(_2644, 1.0f));
                        float _2671 = _2669.w;
                        float3 _2673 = _2669.xyz / _2671.xxx;
                        if (_2671 > 0.0f)
                        {
                            _2574 = abs(_2673.x) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2574 = false;
                        }
                        if (_2574)
                        {
                            _2580 = abs(_2673.y) <= 0.9900000095367431640625f;
                        }
                        else
                        {
                            _2580 = false;
                        }
                        if (_2580)
                        {
                            _2581 = _2673.z >= 0.0f;
                        }
                        else
                        {
                            _2581 = false;
                        }
                        if (_2581)
                        {
                            _2582 = _2673.z <= 1.0f;
                        }
                        else
                        {
                            _2582 = false;
                        }
                        if (_2582)
                        {
                            _2576 = _2575;
                            _2577 = max(abs(_2673.x), abs(_2673.y));
                            break;
                        }
                        _2575++;
                        continue;
                    }
                    if (_2576 < 0)
                    {
                        _2573 = 1.0f;
                        break;
                    }
                    float _2723 = draw_cascadeShadow.data[14].z / float(_2609);
                    float _2728 = draw_cascadeShadow.data[13].y * (1.0f + (1.35000002384185791015625f * _2640));
                    bool _2732 = _2576 == 0;
                    if (_2732)
                    {
                        _2578 = 1.0f;
                    }
                    else
                    {
                        if (_2576 == 1)
                        {
                            _2578 = 1.85000002384185791015625f;
                        }
                        else
                        {
                            _2578 = 3.0f;
                        }
                    }
                    float _2742 = 0.054999999701976776123046875f + (0.0949999988079071044921875f * _2640);
                    if (_2732)
                    {
                        _2579 = _2970;
                    }
                    else
                    {
                        if (_2576 == 1)
                        {
                            _2579 = _2974;
                        }
                        else
                        {
                            _2579 = _2978;
                        }
                    }
                    float4 _2762 = float4(draw_cascadeShadow.data[14].x + (float(_2576) * _2723), draw_cascadeShadow.data[14].y, _2723, draw_cascadeShadow.data[14].w);
                    float _2764 = _2728 * _2578;
                    do
                    {
                        float4 _2992 = mul(_2579, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2742 * _2578)), 1.0f));
                        float _2994 = _2992.w;
                        float3 _2996 = _2992.xyz / _2994.xxx;
                        if (_2994 <= 0.0f)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            float2 _3000 = abs(_2996.xy);
                            _2981 = any(bool2(_3000.x > 0.99500000476837158203125f.xx.x, _3000.y > 0.99500000476837158203125f.xx.y));
                        }
                        if (_2981)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            _2981 = _2996.z < 0.0f;
                        }
                        if (_2981)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            _2981 = _2996.z > 1.0f;
                        }
                        if (_2981)
                        {
                            _2980 = 1.0f;
                            break;
                        }
                        uint _3142_dummy_parameter;
                        uint2 _3142 = spvTextureSize(shadowImage, uint(0), _3142_dummy_parameter);
                        float2 _3149 = float2(float(_3142.x), float(_3142.y));
                        float2 _3022 = _2762.zw * _3149;
                        float2 _3027 = ((_2996.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3022;
                        int _2982 = 0;
                        float _2984 = 0.0f;
                        int _2983 = 0;
                        for (;;)
                        {
                            if (!(_2982 < 8))
                            {
                                break;
                            }
                            float _3152 = float(_2982);
                            float _3158 = (_3152 * 2.3999631404876708984375f) + _2591;
                            float2 _3048 = _2762.xy + (clamp(_3027 + ((float2(cos(_3158), sin(_3158)) * sqrt((_3152 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3022 - 0.5f.xx) / _3149);
                            float _3050 = _3048.y;
                            _3048.y = lerp(_3050, 1.0f - _3050, draw_options.z);
                            float _3165 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3048, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                            if (_3165 < (_2996.z - _2764))
                            {
                                _2984 += _3165;
                                _2983++;
                            }
                            _2982++;
                            continue;
                        }
                        if (_2983 == 0)
                        {
                            _2980 = 1.0f;
                            break;
                        }
                        float _3082 = _2996.z;
                        float _3087 = clamp(1.14999997615814208984375f + (max(_3082 - (_2984 / float(_2983)), 0.0f) * (130.0f / _2578)), 1.14999997615814208984375f, 7.5f);
                        _2982 = 0;
                        float _2986 = 0.0f;
                        for (;;)
                        {
                            if (!(_2982 < 16))
                            {
                                break;
                            }
                            float _3168 = float(_2982);
                            float _3174 = (_3168 * 2.3999631404876708984375f) + _2591;
                            float2 _3105 = _2762.xy + (clamp(_3027 + ((float2(cos(_3174), sin(_3174)) * sqrt((_3168 + 0.5f) * 0.0625f)) * _3087), 0.5f.xx, _3022 - 0.5f.xx) / _3149);
                            float _3107 = _3105.y;
                            _3105.y = lerp(_3107, 1.0f - _3107, draw_options.z);
                            if ((_3082 - _2764) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3105, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                            {
                                _2984 = 1.0f;
                            }
                            else
                            {
                                _2984 = 0.0f;
                            }
                            _2982++;
                            _2986 += _2984;
                            continue;
                        }
                        _2980 = 1.0f - (draw_cascadeShadow.data[13].z * (_2986 * 0.0625f));
                        break;
                    } while(false);
                    if (draw_cascadeShadow.data[12].w > 0.0f)
                    {
                        _2574 = (_2576 + 1) < _2609;
                    }
                    else
                    {
                        _2574 = false;
                    }
                    if (_2574)
                    {
                        float _2783 = smoothstep(1.0f - draw_cascadeShadow.data[12].w, 1.0f, _2577);
                        if (_2783 > 0.0f)
                        {
                            int _2787 = _2576 + 1;
                            bool _2788 = _2787 == 1;
                            if (_2788)
                            {
                                _2583 = 1.85000002384185791015625f;
                            }
                            else
                            {
                                _2583 = 3.0f;
                            }
                            if (_2788)
                            {
                                _2584 = _2974;
                            }
                            else
                            {
                                _2584 = _2978;
                            }
                            float4 _2802 = float4(draw_cascadeShadow.data[14].x + (float(_2787) * _2723), draw_cascadeShadow.data[14].y, _2723, draw_cascadeShadow.data[14].w);
                            float _2804 = _2728 * _2583;
                            do
                            {
                                float4 _3195 = mul(_2584, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (_2742 * _2583)), 1.0f));
                                float _3197 = _3195.w;
                                float3 _3199 = _3195.xyz / _3197.xxx;
                                if (_3197 <= 0.0f)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    float2 _3203 = abs(_3199.xy);
                                    _3184 = any(bool2(_3203.x > 0.99500000476837158203125f.xx.x, _3203.y > 0.99500000476837158203125f.xx.y));
                                }
                                if (_3184)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    _3184 = _3199.z < 0.0f;
                                }
                                if (_3184)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    _3184 = _3199.z > 1.0f;
                                }
                                if (_3184)
                                {
                                    _3183 = 1.0f;
                                    break;
                                }
                                uint _3345_dummy_parameter;
                                uint2 _3345 = spvTextureSize(shadowImage, uint(0), _3345_dummy_parameter);
                                float2 _3352 = float2(float(_3345.x), float(_3345.y));
                                float2 _3225 = _2802.zw * _3352;
                                float2 _3230 = ((_3199.xy * float2(0.5f, -0.5f)) + 0.5f.xx) * _3225;
                                int _3185 = 0;
                                float _3187 = 0.0f;
                                int _3186 = 0;
                                for (;;)
                                {
                                    if (!(_3185 < 8))
                                    {
                                        break;
                                    }
                                    float _3355 = float(_3185);
                                    float _3361 = (_3355 * 2.3999631404876708984375f) + _2591;
                                    float2 _3251 = _2802.xy + (clamp(_3230 + ((float2(cos(_3361), sin(_3361)) * sqrt((_3355 + 0.5f) * 0.125f)) * 5.5f), 0.5f.xx, _3225 - 0.5f.xx) / _3352);
                                    float _3253 = _3251.y;
                                    _3251.y = lerp(_3253, 1.0f - _3253, draw_options.z);
                                    float _3368 = dot(shadowImage.SampleLevel(_shadowImage_sampler, _3251, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                                    if (_3368 < (_3199.z - _2804))
                                    {
                                        _3187 += _3368;
                                        _3186++;
                                    }
                                    _3185++;
                                    continue;
                                }
                                if (_3186 == 0)
                                {
                                    _3183 = 1.0f;
                                    break;
                                }
                                float _3285 = _3199.z;
                                float _3290 = clamp(1.14999997615814208984375f + (max(_3285 - (_3187 / float(_3186)), 0.0f) * (130.0f / _2583)), 1.14999997615814208984375f, 7.5f);
                                _3185 = 0;
                                float _3189 = 0.0f;
                                for (;;)
                                {
                                    if (!(_3185 < 16))
                                    {
                                        break;
                                    }
                                    float _3371 = float(_3185);
                                    float _3377 = (_3371 * 2.3999631404876708984375f) + _2591;
                                    float2 _3308 = _2802.xy + (clamp(_3230 + ((float2(cos(_3377), sin(_3377)) * sqrt((_3371 + 0.5f) * 0.0625f)) * _3290), 0.5f.xx, _3225 - 0.5f.xx) / _3352);
                                    float _3310 = _3308.y;
                                    _3308.y = lerp(_3310, 1.0f - _3310, draw_options.z);
                                    if ((_3285 - _2804) > dot(shadowImage.SampleLevel(_shadowImage_sampler, _3308, 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                                    {
                                        _3187 = 1.0f;
                                    }
                                    else
                                    {
                                        _3187 = 0.0f;
                                    }
                                    _3185++;
                                    _3189 += _3187;
                                    continue;
                                }
                                _3183 = 1.0f - (draw_cascadeShadow.data[13].z * (_3189 * 0.0625f));
                                break;
                            } while(false);
                            _2573 = lerp(_2980, _3183, _2783);
                            break;
                        }
                    }
                    _2573 = _2980;
                    break;
                }
                if (draw_shadow.w == 1.0f)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = draw_shadow.w == 3.0f;
                }
                if (!_2574)
                {
                    _2573 = 1.0f;
                    break;
                }
                float _2826 = 1.0f - _2589;
                float _2835 = draw_shadow.x * (1.0f + (1.35000002384185791015625f * _2826));
                float4 _2839 = mul(draw_shadowView, float4(input_worldPosition + (float3(0.0f, 1.0f, 0.0f) * (0.054999999701976776123046875f + (0.0949999988079071044921875f * _2826))), 1.0f));
                float _2841 = _2839.w;
                float3 _2843 = _2839.xyz / _2841.xxx;
                if (_2841 <= 0.0f)
                {
                    _2574 = true;
                }
                else
                {
                    float2 _2847 = abs(_2843.xy);
                    _2574 = any(bool2(_2847.x > 0.99500000476837158203125f.xx.x, _2847.y > 0.99500000476837158203125f.xx.y));
                }
                if (_2574)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = _2843.z < 0.0f;
                }
                if (_2574)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = _2843.z > 1.0f;
                }
                if (_2574)
                {
                    _2573 = 1.0f;
                    break;
                }
                float2 _3390 = (_2843.xy * float2(0.5f, -0.5f)) + 0.5f.xx;
                if (draw_options.z > 0.0f)
                {
                    _3385 = float2(_3390.x, 1.0f - _3390.y);
                }
                else
                {
                    _3385 = _3390;
                }
                uint _3409_dummy_parameter;
                uint2 _3409 = spvTextureSize(shadowImage, uint(0), _3409_dummy_parameter);
                float2 _2871 = 1.0f.xx / float2(float(_3409.x), float(_3409.y));
                _2575 = 0;
                _2577 = 0.0f;
                _2576 = 0;
                for (;;)
                {
                    if (!(_2575 < 8))
                    {
                        break;
                    }
                    float _3419 = float(_2575);
                    float _3425 = (_3419 * 2.3999631404876708984375f) + _2591;
                    float _3432 = dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3385 + (((float2(cos(_3425), sin(_3425)) * sqrt((_3419 + 0.5f) * 0.125f)) * 6.5f) * _2871), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f));
                    if (_3432 < (_2843.z - _2835))
                    {
                        _2577 += _3432;
                        _2576++;
                    }
                    _2575++;
                    continue;
                }
                if (_2576 == 0)
                {
                    _2573 = 1.0f;
                    break;
                }
                float _2910 = _2843.z;
                float _2919 = clamp(1.25f + (max(_2910 - (_2577 / float(_2576)), 0.0f) * 140.0f), 1.25f, 8.5f);
                _2575 = 0;
                _2578 = 0.0f;
                for (;;)
                {
                    if (!(_2575 < 16))
                    {
                        break;
                    }
                    float _3435 = float(_2575);
                    float _3441 = (_3435 * 2.3999631404876708984375f) + _2591;
                    if ((_2910 - _2835) > dot(shadowImage.SampleLevel(_shadowImage_sampler, clamp(_3385 + (((float2(cos(_3441), sin(_3441)) * sqrt((_3435 + 0.5f) * 0.0625f)) * _2919) * _2871), 0.001000000047497451305389404296875f.xx, 0.999000012874603271484375f.xx), 0.0f).xyz, float3(1.0f, 0.0039215688593685626983642578125f, 1.5378700481960549950599670410156e-05f)))
                    {
                        _2577 = 1.0f;
                    }
                    else
                    {
                        _2577 = 0.0f;
                    }
                    _2575++;
                    _2578 += _2577;
                    continue;
                }
                _2573 = 1.0f - (draw_shadow.y * (_2578 * 0.0625f));
                break;
            } while(false);
            vis = _2573;
            break;
        }
        i++;
        continue;
    }
    float _1713 = max(dot(N, sunDir), 0.0f);
    float _1739 = clamp(input_vertexColor.x + (max(sweFoam, 0.0f) * 0.75f), 0.0f, 1.0f);
    float fresnel = 0.02500000037252902984619140625f + (0.97500002384185791015625f * pow(1.0f - max(dot(N, _489), 0.0f), 4.5f));
    float4 _sampled_1 = base.Sample(_base_sampler, clamp((gl_FragCoord.xy * draw_sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625f), 0.00200000009499490261077880859375f.xx, 0.99800002574920654296875f.xx));
    float _1795 = clamp(_sampled_1.w, 0.0f, 1.0f);
    float3 _1803 = lerp((draw_environment.data[0].xyz * 1.89999997615814208984375f) + float3(0.14000000059604644775390625f, 0.2800000011920928955078125f, 0.439999997615814208984375f), _674 + (sunRad * 0.4199999868869781494140625f), 0.519999980926513671875f.xxx);
    float3 reflRgb;
    if (_1795 > 0.004999999888241291046142578125f)
    {
        reflRgb = _sampled_1.xyz / _1795.xxx;
    }
    else
    {
        reflRgb = _1803;
    }
    float _1838 = max(dot(N, normalize(sunDir + _489)), 0.0f);
    float3 lit = lerp(((lerp(deepCol, draw_tint.xyz, exp(float3(1.17999994754791259765625f, 0.4600000083446502685546875f, 0.2800000011920928955078125f) * _587)) + ((((_674 + float3(0.25f, 0.4799999892711639404296875f, 0.519999980926513671875f)) * causticVal) * _594) * 1.14999997615814208984375f)) * (draw_environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625f + (0.579999983310699462890625f * _1713))) * vis))) + (((lerp(draw_tint.xyz, float3(0.180000007152557373046875f, 0.86000001430511474609375f, 0.819999992847442626953125f), 0.449999988079071044921875f.xxx) * sunRad) * ((pow(clamp(dot(_489, (N * 0.550000011920928955078125f) - sunDir), 0.0f, 1.0f), 3.0f) * (0.300000011920928955078125f + (0.699999988079071044921875f * _1739))) * vis)) * 0.62000000476837158203125f), lerp(_1803, reflRgb, _1795.xxx), clamp((lerp(0.0500000007450580596923828125f, 0.2599999904632568359375f, _1795) + (fresnel * parameters_reflectionStrength)) * smoothstep(0.02999999932944774627685546875f, 0.319999992847442626953125f, _580), 0.0f, 0.839999973773956298828125f).xxx) + (sunRad * (((pow(_1838, 220.0f) * 3.2000000476837158203125f) + (pow(_1838, 36.0f) * 0.2800000011920928955078125f)) * vis));
    float2 _1859 = (input_worldPosition.xz * 2.099999904632568359375f) + (windDir * (parameters_windAndTime.w * 0.319999992847442626953125f));
    float2 _3458 = floor(_1859);
    float2 _3459 = frac(_1859);
    float2 _3464 = (_3459 * _3459) * (3.0f.xx - (_3459 * 2.0f));
    float2 _3480 = frac(_3458 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3485 = _3480 + dot(_3480, _3480 + 45.31999969482421875f.xx).xx;
    float2 _3493 = frac((_3458 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3498 = _3493 + dot(_3493, _3493 + 45.31999969482421875f.xx).xx;
    float2 _3506 = frac((_3458 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3511 = _3506 + dot(_3506, _3506 + 45.31999969482421875f.xx).xx;
    float2 _3519 = frac((_3458 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3524 = _3519 + dot(_3519, _3519 + 45.31999969482421875f.xx).xx;
    float _3472 = _3464.x;
    float _3476 = lerp(lerp(frac(_3485.x * _3485.y), frac(_3498.x * _3498.y), _3472), lerp(frac(_3511.x * _3511.y), frac(_3524.x * _3524.y), _3472), _3464.y);
    float2 _1866 = (input_worldPosition.xz * 5.19999980926513671875f) - (windDir * (parameters_windAndTime.w * 0.449999988079071044921875f));
    float2 _3531 = floor(_1866);
    float2 _3532 = frac(_1866);
    float2 _3537 = (_3532 * _3532) * (3.0f.xx - (_3532 * 2.0f));
    float2 _3553 = frac(_3531 * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3558 = _3553 + dot(_3553, _3553 + 45.31999969482421875f.xx).xx;
    float2 _3566 = frac((_3531 + float2(1.0f, 0.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3571 = _3566 + dot(_3566, _3566 + 45.31999969482421875f.xx).xx;
    float2 _3579 = frac((_3531 + float2(0.0f, 1.0f)) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3584 = _3579 + dot(_3579, _3579 + 45.31999969482421875f.xx).xx;
    float2 _3592 = frac((_3531 + 1.0f.xx) * float2(123.339996337890625f, 456.209991455078125f));
    float2 _3597 = _3592 + dot(_3592, _3592 + 45.31999969482421875f.xx).xx;
    float _3545 = _3537.x;
    float foamLace = _3476 * (0.449999988079071044921875f + (0.75f * lerp(lerp(frac(_3558.x * _3558.y), frac(_3571.x * _3571.y), _3545), lerp(frac(_3584.x * _3584.y), frac(_3597.x * _3597.y), _3545), _3537.y)));
    float _1871 = max(parameters_foamDistance, 0.0500000007450580596923828125f) * 0.85000002384185791015625f;
    float _1906 = clamp(max(max(((1.0f - smoothstep(0.0f, _1871, _580)) * smoothstep(0.319999992847442626953125f, 0.7200000286102294921875f, _3476 + ((1.0f - (_580 / max(_1871, 0.0500000007450580596923828125f))) * 0.449999988079071044921875f))) * 0.7799999713897705078125f, (hullContactFoam * smoothstep(0.300000011920928955078125f, 0.7200000286102294921875f, foamLace + 0.25f)) * 0.37999999523162841796875f), max(smoothstep(0.20000000298023223876953125f, 0.819999992847442626953125f, sweFoam_1 * (0.550000011920928955078125f + (0.949999988079071044921875f * foamLace))) * 0.62000000476837158203125f, smoothstep(0.7599999904632568359375f, 1.03999996185302734375f, _1739 + (foamLace * 0.2199999988079071044921875f)) * 0.3400000035762786865234375f)), 0.0f, 0.85000002384185791015625f);
    float _1928 = clamp((lerp(0.36000001430511474609375f, 0.9700000286102294921875f, 1.0f - _594) + (_1906 * 0.680000007152557373046875f)) + (fresnel * 0.2800000011920928955078125f), 0.0f, 1.0f);
    float3 _3614 = input_worldPosition - draw_environment.data[2].xyz;
    float _3618 = length(_3614);
    float _3626 = (draw_environment.data[1].w * _3618) * exp(clamp((-(input_worldPosition.y - draw_environment.data[3].x)) * draw_environment.data[2].w, -20.0f, 20.0f));
    float3 _3629 = _3614 / max(_3618, 9.9999999747524270787835121154785e-07f).xxx;
    _3664 = false;
    float3 _3665;
    do
    {
        if (draw_environment.data[3].y <= 0.0f)
        {
            _3664 = true;
            _3665 = draw_environment.data[1].xyz;
            break;
        }
        int _3666 = 0;
        float3 _3667;
        for (;;)
        {
            bool _3684_ladder_break = false;
            do
            {
                if (!(_3666 < int(draw_environment.data[0].w)))
                {
                    _3684_ladder_break = true;
                    break;
                }
                int _3695 = 2 * _3666;
                int _3696 = 4 + _3695;
                if (draw_environment.data[_3696].w != 0.0f)
                {
                    break;
                }
                if (length(draw_environment.data[22].xyz) > 0.0f)
                {
                    _3667 = draw_environment.data[22].xyz;
                }
                else
                {
                    _3667 = draw_environment.data[_3696].xyz;
                }
                float _3719 = draw_environment.data[3].z * draw_environment.data[3].z;
                _3664 = true;
                _3665 = draw_environment.data[1].xyz + ((draw_environment.data[5 + _3695].xyz * draw_environment.data[3].y) * ((1.0f - _3719) / pow(max((1.0f + _3719) - ((2.0f * draw_environment.data[3].z) * dot(_3629, normalize(_3667))), 9.9999997473787516355514526367188e-05f), 1.5f)));
                _3684_ladder_break = true;
                break;
            } while(false);
            if (_3684_ladder_break)
            {
                break;
            }
            _3666++;
            continue;
        }
        if (_3664)
        {
            break;
        }
        _3664 = true;
        _3665 = draw_environment.data[1].xyz;
        break;
    } while(false);
    float _3655 = (draw_environment.data[20].w * length(input_worldPosition - draw_environment.data[2].xyz)) * exp(clamp((-(input_worldPosition.y - draw_environment.data[21].x)) * draw_environment.data[21].y, -20.0f, 20.0f));
    entryPointParam_oceanWaterFragment = float4(lerp(lerp(lerp(lit, float3(0.949999988079071044921875f, 0.980000019073486328125f, 1.0f) * (draw_environment.data[0].xyz + ((sunRad * (0.680000007152557373046875f + (0.23999999463558197021484375f * _1713))) * vis)), _1906.xxx), _3665, (1.0f - exp((-_3626) * _3626)).xxx), draw_environment.data[20].xyz, (1.0f - exp((-_3655) * _3655)).xxx) * _1928, _1928);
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
