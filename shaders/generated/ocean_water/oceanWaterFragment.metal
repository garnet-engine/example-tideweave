#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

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

struct oceanWaterFragment_out
{
    float4 entryPointParam_oceanWaterFragment [[color(0)]];
};

struct oceanWaterFragment_in
{
    float3 input_worldPosition [[user(locn0)]];
    float3 input_worldNormal [[user(locn1)]];
    float4 input_vertexColor [[user(locn3)]];
};

fragment oceanWaterFragment_out oceanWaterFragment(oceanWaterFragment_in in [[stage_in]], constant Draw3D_std140& draw [[buffer(2)]], constant OceanWaterParameters_std140& parameters [[buffer(9)]], texture2d<float> base [[texture(0)]], texture2d<float> shadowImage [[texture(1)]], texture2d<float> normalMap [[texture(4)]], texture2d<float> occlusionMap [[texture(5)]], texture2d<float> sceneDepthImage [[texture(8)]], sampler baseSmplr [[sampler(0)]], sampler shadowImageSmplr [[sampler(1)]], sampler normalMapSmplr [[sampler(4)]], sampler occlusionMapSmplr [[sampler(5)]], sampler sceneDepthImageSmplr [[sampler(8)]], float4 gl_FragCoord [[position]])
{
    bool _3663 = false;
    oceanWaterFragment_out out = {};
    if ((dot(draw.clipPlane.xyz, in.input_worldPosition) + draw.clipPlane.w) < 0.0)
    {
        discard_fragment();
    }
    bool _7;
    float hullContactFoam;
    if (parameters.boatHull.w > 0.5)
    {
        float4 wp4 = float4(in.input_worldPosition, 1.0);
        float _155 = dot(parameters.boatInvRow0, wp4);
        float _159 = dot(parameters.boatInvRow1, wp4);
        float _166 = precise::max(parameters.boatHull.x, 0.5);
        float _174 = abs(dot(parameters.boatInvRow2, wp4));
        if (_174 < (_166 + 0.449999988079071044921875))
        {
            _7 = _159 > (-0.64999997615814208984375);
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            _7 = _159 < parameters.boatHull.z;
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            float _196 = fast::clamp(_174 / _166, 0.0, 1.0);
            float canoeHalfW = precise::max(parameters.boatHull.y, 0.100000001490116119384765625) * powr(precise::max(1.0 - (_196 * _196), 0.0), 0.4199999868869781494140625);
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
                discard_fragment();
            }
            hullContactFoam = (1.0 - smoothstep(0.0, 0.23999999463558197021484375, precise::max(abs(_155) - canoeHalfW, precise::max(_174 - _166, 0.0)))) * smoothstep(-0.25, 0.1599999964237213134765625, _159);
        }
        else
        {
            hullContactFoam = 0.0;
        }
    }
    else
    {
        hullContactFoam = 0.0;
    }
    float _242 = precise::max(parameters.waveScale, 0.20000000298023223876953125);
    float3 N;
    if (length(in.input_worldNormal) > 9.9999997473787516355514526367188e-05)
    {
        N = fast::normalize(in.input_worldNormal);
    }
    else
    {
        N = float3(0.0, 1.0, 0.0);
    }
    float2 windDir;
    if (length(parameters.windAndTime.xy) > 9.9999997473787516355514526367188e-05)
    {
        windDir = fast::normalize(parameters.windAndTime.xy);
    }
    else
    {
        windDir = float2(0.75, 0.660000026226043701171875);
    }
    float2 _284 = ((in.input_worldPosition.xz * 0.64999997615814208984375) * _242) + (windDir * ((parameters.windAndTime.w * 0.4799999892711639404296875) * fast::clamp(parameters.windAndTime.z, 0.20000000298023223876953125, 2.5)));
    float2 _2134 = floor(_284);
    float2 _2135 = fract(_284);
    float2 _2140 = (_2135 * _2135) * (float2(3.0) - (_2135 * 2.0));
    float2 _2156 = fract(_2134 * float2(123.339996337890625, 456.209991455078125));
    float2 _2161 = _2156 + float2(dot(_2156, _2156 + float2(45.31999969482421875)));
    float2 _2169 = fract((_2134 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2174 = _2169 + float2(dot(_2169, _2169 + float2(45.31999969482421875)));
    float2 _2182 = fract((_2134 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2187 = _2182 + float2(dot(_2182, _2182 + float2(45.31999969482421875)));
    float2 _2195 = fract((_2134 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2200 = _2195 + float2(dot(_2195, _2195 + float2(45.31999969482421875)));
    float _2148 = _2140.x;
    float r1 = (mix(mix(fract(_2161.x * _2161.y), fract(_2174.x * _2174.y), _2148), mix(fract(_2187.x * _2187.y), fract(_2200.x * _2200.y), _2148), _2140.y) * 2.0) - 1.0;
    float2 _348 = ((in.input_worldPosition.xz * 1.4500000476837158203125) * _242) - (float2(windDir.y, -windDir.x) * (parameters.windAndTime.w * 0.62000000476837158203125));
    float2 _2207 = floor(_348);
    float2 _2208 = fract(_348);
    float2 _2213 = (_2208 * _2208) * (float2(3.0) - (_2208 * 2.0));
    float2 _2229 = fract(_2207 * float2(123.339996337890625, 456.209991455078125));
    float2 _2234 = _2229 + float2(dot(_2229, _2229 + float2(45.31999969482421875)));
    float2 _2242 = fract((_2207 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2247 = _2242 + float2(dot(_2242, _2242 + float2(45.31999969482421875)));
    float2 _2255 = fract((_2207 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2260 = _2255 + float2(dot(_2255, _2255 + float2(45.31999969482421875)));
    float2 _2268 = fract((_2207 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2273 = _2268 + float2(dot(_2268, _2268 + float2(45.31999969482421875)));
    float _2221 = _2213.x;
    float r2 = (mix(mix(fract(_2234.x * _2234.y), fract(_2247.x * _2247.y), _2221), mix(fract(_2260.x * _2260.y), fract(_2273.x * _2273.y), _2221), _2213.y) * 2.0) - 1.0;
    float3 _380 = N;
    float3 _382 = fast::normalize(_380 + float3((((r1 * 0.04500000178813934326171875) + (r2 * 0.0320000015199184417724609375)) + (sin((_242 * ((in.input_worldPosition.x * 1.89999997615814208984375) + (in.input_worldPosition.z * 1.2999999523162841796875))) + (parameters.windAndTime.w * 2.2000000476837158203125)) * 0.0089999996125698089599609375)) * _242, 0.0, ((r2 * 0.04500000178813934326171875) - (r1 * 0.0320000015199184417724609375)) * _242));
    if (parameters.sweRegion.w > 0.5)
    {
        _7 = parameters.sweRegion.z > 0.00999999977648258209228515625;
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
        float2 sweUV_1 = (in.input_worldPosition.xz - parameters.sweRegion.xy) / float2(parameters.sweRegion.z);
        float2 _408 = precise::min(sweUV_1, float2(1.0) - sweUV_1);
        float _412 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, precise::min(_408.x, _408.y));
        if (_412 > 0.001000000047497451305389404296875)
        {
            float4 _sampled = normalMap.sample(normalMapSmplr, fast::clamp(sweUV_1, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0));
            float2 sweGrad = (((_sampled.yz * 2.0) - float2(1.0)) * 0.920000016689300537109375) * _412;
            N = fast::normalize(float3(_382.x + sweGrad.x, precise::max(_382.y, 0.2199999988079071044921875), _382.z + sweGrad.y));
            sweHeight = (((_sampled.x * 2.0) - 1.0) * 0.36000001430511474609375) * _412;
            sweFoam = _sampled.w * _412;
        }
        else
        {
            N = _382;
            sweHeight = 0.0;
            sweFoam = 0.0;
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
        sweHeight = 0.0;
        sweUV = float2(0.5);
        N = _382;
        sweFoam = 0.0;
        sweFoam_1 = 0.0;
    }
    float3 _490 = fast::normalize(draw.environment.data[2].xyz - in.input_worldPosition);
    float _2286;
    do
    {
        uint2 _2342 = uint2(sceneDepthImage.get_width(), sceneDepthImage.get_height());
        float4 _2333 = sceneDepthImage.read(uint2(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0), int2(float2(float(_2342.x), float(_2342.y))) - int2(1)), 0).xy), 0);
        float _2335 = _2333.x;
        if (_2335 >= 1.0)
        {
            _2286 = 1000000.0;
            break;
        }
        float2 _2301 = ((gl_FragCoord.xy * draw.sceneDepthParams.xy) * 2.0) - float2(1.0);
        _2301.y = _2301.y * draw.sceneDepthParams.w;
        float4 _2311 = draw.inverseViewProjection * float4(_2301, _2335, 1.0);
        _2286 = length((_2311.xyz / float3(_2311.w)) - in.input_worldPosition);
        break;
    } while(false);
    float _581 = precise::max(_2286, 0.0);
    float _588 = -(_581 / precise::max(parameters.clarity, 0.25));
    float _595 = exp(_588);
    float3 deepCol;
    if (length(draw.emission.xyz) > 0.001000000047497451305389404296875)
    {
        deepCol = draw.emission.xyz;
    }
    else
    {
        deepCol = draw.tint.xyz * 0.20000000298023223876953125;
    }
    float2 _624 = (in.input_worldPosition.xz * 0.920000016689300537109375) + float2(parameters.windAndTime.w * 0.3400000035762786865234375, parameters.windAndTime.w * 0.20999999344348907470703125);
    float2 _2352 = floor(_624);
    float2 _2353 = fract(_624);
    float2 _2358 = (_2353 * _2353) * (float2(3.0) - (_2353 * 2.0));
    float2 _2374 = fract(_2352 * float2(123.339996337890625, 456.209991455078125));
    float2 _2379 = _2374 + float2(dot(_2374, _2374 + float2(45.31999969482421875)));
    float2 _2387 = fract((_2352 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2392 = _2387 + float2(dot(_2387, _2387 + float2(45.31999969482421875)));
    float2 _2400 = fract((_2352 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2405 = _2400 + float2(dot(_2400, _2400 + float2(45.31999969482421875)));
    float2 _2413 = fract((_2352 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2418 = _2413 + float2(dot(_2413, _2413 + float2(45.31999969482421875)));
    float _2366 = _2358.x;
    float2 _634 = (in.input_worldPosition.xz * 1.37999999523162841796875) - float2(parameters.windAndTime.w * 0.2700000107288360595703125, parameters.windAndTime.w * (-0.310000002384185791015625));
    float2 _2425 = floor(_634);
    float2 _2426 = fract(_634);
    float2 _2431 = (_2426 * _2426) * (float2(3.0) - (_2426 * 2.0));
    float2 _2447 = fract(_2425 * float2(123.339996337890625, 456.209991455078125));
    float2 _2452 = _2447 + float2(dot(_2447, _2447 + float2(45.31999969482421875)));
    float2 _2460 = fract((_2425 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2465 = _2460 + float2(dot(_2460, _2460 + float2(45.31999969482421875)));
    float2 _2473 = fract((_2425 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2478 = _2473 + float2(dot(_2473, _2473 + float2(45.31999969482421875)));
    float2 _2486 = fract((_2425 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2491 = _2486 + float2(dot(_2486, _2486 + float2(45.31999969482421875)));
    float _2439 = _2431.x;
    float _637 = powr(mix(mix(fract(_2379.x * _2379.y), fract(_2392.x * _2392.y), _2366), mix(fract(_2405.x * _2405.y), fract(_2418.x * _2418.y), _2366), _2358.y) * mix(mix(fract(_2452.x * _2452.y), fract(_2465.x * _2465.y), _2439), mix(fract(_2478.x * _2478.y), fract(_2491.x * _2491.y), _2439), _2431.y), 1.4500000476837158203125);
    if (parameters.swellParams.z > 0.5)
    {
        _7 = sweHeight > 0.001000000047497451305389404296875;
    }
    else
    {
        _7 = false;
    }
    float causticVal;
    if (_7)
    {
        causticVal = mix(_637, (precise::max((occlusionMap.sample(occlusionMapSmplr, fast::clamp(sweUV, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0)).x * 3.2000000476837158203125) - 0.64999997615814208984375, 0.0) * 0.949999988079071044921875) + (_637 * 0.25), sweHeight);
    }
    else
    {
        causticVal = _637;
    }
    float3 _675 = draw.tint.xyz * 0.85000002384185791015625;
    float3 sunDir = fast::normalize(float3(0.4000000059604644775390625, 0.800000011920928955078125, 0.4000000059604644775390625));
    float3 sunRad = float3(1.0);
    int _2503 = int(draw.environment.data[0].w);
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
            vis = 1.0;
            break;
        }
        if (i >= _2503)
        {
            vis = 1.0;
            break;
        }
        if (draw.environment.data[4 + (2 * i)].w == 0.0)
        {
            int _2518 = 2 * i;
            int _2519 = 4 + _2518;
            bool _2524 = draw.environment.data[_2519].w > 0.0;
            if (_2524)
            {
                _2514 = draw.environment.data[_2519].xyz - in.input_worldPosition;
            }
            else
            {
                _2514 = draw.environment.data[_2519].xyz;
            }
            float _2533 = precise::max(length(_2514), 9.9999999747524270787835121154785e-07);
            sunDir = _2514 / float3(_2533);
            if (_2524)
            {
                _2515 = precise::max(1.0 - (_2533 / draw.environment.data[_2519].w), 0.0);
            }
            else
            {
                _2515 = 1.0;
            }
            if (dot(draw.spotCones.data[i].xyz, draw.spotCones.data[i].xyz) > 0.0)
            {
                _2515 *= smoothstep(draw.spotCones.data[i].w, draw.environment.data[5 + _2518].w, dot(-sunDir, draw.spotCones.data[i].xyz));
            }
            sunRad = (draw.environment.data[5 + _2518].xyz * _2515) * _2515;
            do
            {
                float _2588 = fast::clamp(sunDir.y, 0.0, 1.0);
                float _2590 = fract(52.98291778564453125 * fract(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375, 0.005837149918079376220703125)))) * 6.283185482025146484375;
                if (draw.shadow.w == 4.0)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = draw.shadow.w == 5.0;
                }
                if (_2573)
                {
                    int _2608 = int(draw.cascadeShadow.data[13].x);
                    if (_2608 < 2)
                    {
                        _2572 = 1.0;
                        break;
                    }
                    float4x4 _2969 = transpose(float4x4(draw.cascadeShadow.data[0], draw.cascadeShadow.data[1], draw.cascadeShadow.data[2], draw.cascadeShadow.data[3]));
                    float4x4 _2973 = transpose(float4x4(draw.cascadeShadow.data[4], draw.cascadeShadow.data[5], draw.cascadeShadow.data[6], draw.cascadeShadow.data[7]));
                    float4x4 _2977 = transpose(float4x4(draw.cascadeShadow.data[8], draw.cascadeShadow.data[9], draw.cascadeShadow.data[10], draw.cascadeShadow.data[11]));
                    float _2639 = 1.0 - _2588;
                    float3 _2643 = in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (0.0599999986588954925537109375 + (0.10999999940395355224609375 * _2639)));
                    _2574 = 0;
                    for (;;)
                    {
                        if (!(_2574 < 3))
                        {
                            _2575 = -1;
                            _2576 = 0.0;
                            break;
                        }
                        if (_2574 >= _2608)
                        {
                            _2575 = -1;
                            _2576 = 0.0;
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
                        float4 _2668 = float4(_2643, 1.0) * _2578;
                        float _2670 = _2668.w;
                        float3 _2672 = _2668.xyz / float3(_2670);
                        if (_2670 > 0.0)
                        {
                            _2573 = abs(_2672.x) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2573 = false;
                        }
                        if (_2573)
                        {
                            _2579 = abs(_2672.y) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2579 = false;
                        }
                        if (_2579)
                        {
                            _2580 = _2672.z >= 0.0;
                        }
                        else
                        {
                            _2580 = false;
                        }
                        if (_2580)
                        {
                            _2581 = _2672.z <= 1.0;
                        }
                        else
                        {
                            _2581 = false;
                        }
                        if (_2581)
                        {
                            _2575 = _2574;
                            _2576 = precise::max(abs(_2672.x), abs(_2672.y));
                            break;
                        }
                        _2574++;
                        continue;
                    }
                    if (_2575 < 0)
                    {
                        _2572 = 1.0;
                        break;
                    }
                    float _2722 = draw.cascadeShadow.data[14].z / float(_2608);
                    float _2727 = draw.cascadeShadow.data[13].y * (1.0 + (1.35000002384185791015625 * _2639));
                    bool _2731 = _2575 == 0;
                    if (_2731)
                    {
                        _2577 = 1.0;
                    }
                    else
                    {
                        if (_2575 == 1)
                        {
                            _2577 = 1.85000002384185791015625;
                        }
                        else
                        {
                            _2577 = 3.0;
                        }
                    }
                    float _2741 = 0.054999999701976776123046875 + (0.0949999988079071044921875 * _2639);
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
                    float4 _2761 = float4(draw.cascadeShadow.data[14].x + (float(_2575) * _2722), draw.cascadeShadow.data[14].y, _2722, draw.cascadeShadow.data[14].w);
                    float _2763 = _2727 * _2577;
                    do
                    {
                        float4 _2991 = float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (_2741 * _2577)), 1.0) * _2578;
                        float _2993 = _2991.w;
                        float3 _2995 = _2991.xyz / float3(_2993);
                        if (_2993 <= 0.0)
                        {
                            _2980 = true;
                        }
                        else
                        {
                            _2980 = any(abs(_2995.xy) > float2(0.99500000476837158203125));
                        }
                        if (_2980)
                        {
                            _2980 = true;
                        }
                        else
                        {
                            _2980 = _2995.z < 0.0;
                        }
                        if (_2980)
                        {
                            _2980 = true;
                        }
                        else
                        {
                            _2980 = _2995.z > 1.0;
                        }
                        if (_2980)
                        {
                            _2979 = 1.0;
                            break;
                        }
                        uint2 _3141 = uint2(shadowImage.get_width(), shadowImage.get_height());
                        float2 _3148 = float2(float(_3141.x), float(_3141.y));
                        float2 _3021 = _2761.zw * _3148;
                        float2 _3026 = ((_2995.xy * float2(0.5, -0.5)) + float2(0.5)) * _3021;
                        int _2981 = 0;
                        float _2983 = 0.0;
                        int _2982 = 0;
                        for (;;)
                        {
                            if (!(_2981 < 8))
                            {
                                break;
                            }
                            float _3151 = float(_2981);
                            float _3157 = (_3151 * 2.3999631404876708984375) + _2590;
                            float2 _3047 = _2761.xy + (fast::clamp(_3026 + ((float2(cos(_3157), sin(_3157)) * sqrt((_3151 + 0.5) * 0.125)) * 5.5), float2(0.5), _3021 - float2(0.5)) / _3148);
                            float _3049 = _3047.y;
                            _3047.y = mix(_3049, 1.0 - _3049, draw.options.z);
                            float _3164 = dot(shadowImage.sample(shadowImageSmplr, _3047, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                            _2979 = 1.0;
                            break;
                        }
                        float _3081 = _2995.z;
                        float _3086 = fast::clamp(1.14999997615814208984375 + (precise::max(_3081 - (_2983 / float(_2982)), 0.0) * (130.0 / _2577)), 1.14999997615814208984375, 7.5);
                        _2981 = 0;
                        float _2985 = 0.0;
                        for (;;)
                        {
                            if (!(_2981 < 16))
                            {
                                break;
                            }
                            float _3167 = float(_2981);
                            float _3173 = (_3167 * 2.3999631404876708984375) + _2590;
                            float2 _3104 = _2761.xy + (fast::clamp(_3026 + ((float2(cos(_3173), sin(_3173)) * sqrt((_3167 + 0.5) * 0.0625)) * _3086), float2(0.5), _3021 - float2(0.5)) / _3148);
                            float _3106 = _3104.y;
                            _3104.y = mix(_3106, 1.0 - _3106, draw.options.z);
                            if ((_3081 - _2763) > dot(shadowImage.sample(shadowImageSmplr, _3104, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                            {
                                _2983 = 1.0;
                            }
                            else
                            {
                                _2983 = 0.0;
                            }
                            _2981++;
                            _2985 += _2983;
                            continue;
                        }
                        _2979 = 1.0 - (draw.cascadeShadow.data[13].z * (_2985 * 0.0625));
                        break;
                    } while(false);
                    if (draw.cascadeShadow.data[12].w > 0.0)
                    {
                        _2573 = (_2575 + 1) < _2608;
                    }
                    else
                    {
                        _2573 = false;
                    }
                    if (_2573)
                    {
                        float _2782 = smoothstep(1.0 - draw.cascadeShadow.data[12].w, 1.0, _2576);
                        if (_2782 > 0.0)
                        {
                            int _2786 = _2575 + 1;
                            bool _2787 = _2786 == 1;
                            if (_2787)
                            {
                                _2582 = 1.85000002384185791015625;
                            }
                            else
                            {
                                _2582 = 3.0;
                            }
                            if (_2787)
                            {
                                _2583 = _2973;
                            }
                            else
                            {
                                _2583 = _2977;
                            }
                            float4 _2801 = float4(draw.cascadeShadow.data[14].x + (float(_2786) * _2722), draw.cascadeShadow.data[14].y, _2722, draw.cascadeShadow.data[14].w);
                            float _2803 = _2727 * _2582;
                            do
                            {
                                float4 _3194 = float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (_2741 * _2582)), 1.0) * _2583;
                                float _3196 = _3194.w;
                                float3 _3198 = _3194.xyz / float3(_3196);
                                if (_3196 <= 0.0)
                                {
                                    _3183 = true;
                                }
                                else
                                {
                                    _3183 = any(abs(_3198.xy) > float2(0.99500000476837158203125));
                                }
                                if (_3183)
                                {
                                    _3183 = true;
                                }
                                else
                                {
                                    _3183 = _3198.z < 0.0;
                                }
                                if (_3183)
                                {
                                    _3183 = true;
                                }
                                else
                                {
                                    _3183 = _3198.z > 1.0;
                                }
                                if (_3183)
                                {
                                    _3182 = 1.0;
                                    break;
                                }
                                uint2 _3344 = uint2(shadowImage.get_width(), shadowImage.get_height());
                                float2 _3351 = float2(float(_3344.x), float(_3344.y));
                                float2 _3224 = _2801.zw * _3351;
                                float2 _3229 = ((_3198.xy * float2(0.5, -0.5)) + float2(0.5)) * _3224;
                                int _3184 = 0;
                                float _3186 = 0.0;
                                int _3185 = 0;
                                for (;;)
                                {
                                    if (!(_3184 < 8))
                                    {
                                        break;
                                    }
                                    float _3354 = float(_3184);
                                    float _3360 = (_3354 * 2.3999631404876708984375) + _2590;
                                    float2 _3250 = _2801.xy + (fast::clamp(_3229 + ((float2(cos(_3360), sin(_3360)) * sqrt((_3354 + 0.5) * 0.125)) * 5.5), float2(0.5), _3224 - float2(0.5)) / _3351);
                                    float _3252 = _3250.y;
                                    _3250.y = mix(_3252, 1.0 - _3252, draw.options.z);
                                    float _3367 = dot(shadowImage.sample(shadowImageSmplr, _3250, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                                    _3182 = 1.0;
                                    break;
                                }
                                float _3284 = _3198.z;
                                float _3289 = fast::clamp(1.14999997615814208984375 + (precise::max(_3284 - (_3186 / float(_3185)), 0.0) * (130.0 / _2582)), 1.14999997615814208984375, 7.5);
                                _3184 = 0;
                                float _3188 = 0.0;
                                for (;;)
                                {
                                    if (!(_3184 < 16))
                                    {
                                        break;
                                    }
                                    float _3370 = float(_3184);
                                    float _3376 = (_3370 * 2.3999631404876708984375) + _2590;
                                    float2 _3307 = _2801.xy + (fast::clamp(_3229 + ((float2(cos(_3376), sin(_3376)) * sqrt((_3370 + 0.5) * 0.0625)) * _3289), float2(0.5), _3224 - float2(0.5)) / _3351);
                                    float _3309 = _3307.y;
                                    _3307.y = mix(_3309, 1.0 - _3309, draw.options.z);
                                    if ((_3284 - _2803) > dot(shadowImage.sample(shadowImageSmplr, _3307, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                                    {
                                        _3186 = 1.0;
                                    }
                                    else
                                    {
                                        _3186 = 0.0;
                                    }
                                    _3184++;
                                    _3188 += _3186;
                                    continue;
                                }
                                _3182 = 1.0 - (draw.cascadeShadow.data[13].z * (_3188 * 0.0625));
                                break;
                            } while(false);
                            _2572 = mix(_2979, _3182, _2782);
                            break;
                        }
                    }
                    _2572 = _2979;
                    break;
                }
                if (draw.shadow.w == 1.0)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = draw.shadow.w == 3.0;
                }
                if (!_2573)
                {
                    _2572 = 1.0;
                    break;
                }
                float _2825 = 1.0 - _2588;
                float _2834 = draw.shadow.x * (1.0 + (1.35000002384185791015625 * _2825));
                float4 _2838 = draw.shadowView * float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (0.054999999701976776123046875 + (0.0949999988079071044921875 * _2825))), 1.0);
                float _2840 = _2838.w;
                float3 _2842 = _2838.xyz / float3(_2840);
                if (_2840 <= 0.0)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = any(abs(_2842.xy) > float2(0.99500000476837158203125));
                }
                if (_2573)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = _2842.z < 0.0;
                }
                if (_2573)
                {
                    _2573 = true;
                }
                else
                {
                    _2573 = _2842.z > 1.0;
                }
                if (_2573)
                {
                    _2572 = 1.0;
                    break;
                }
                float2 _3389 = (_2842.xy * float2(0.5, -0.5)) + float2(0.5);
                if (draw.options.z > 0.0)
                {
                    _3384 = float2(_3389.x, 1.0 - _3389.y);
                }
                else
                {
                    _3384 = _3389;
                }
                uint2 _3408 = uint2(shadowImage.get_width(), shadowImage.get_height());
                float2 _2870 = float2(1.0) / float2(float(_3408.x), float(_3408.y));
                _2574 = 0;
                _2576 = 0.0;
                _2575 = 0;
                for (;;)
                {
                    if (!(_2574 < 8))
                    {
                        break;
                    }
                    float _3418 = float(_2574);
                    float _3424 = (_3418 * 2.3999631404876708984375) + _2590;
                    float _3431 = dot(shadowImage.sample(shadowImageSmplr, fast::clamp(_3384 + (((float2(cos(_3424), sin(_3424)) * sqrt((_3418 + 0.5) * 0.125)) * 6.5) * _2870), float2(0.001000000047497451305389404296875), float2(0.999000012874603271484375)), level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                    _2572 = 1.0;
                    break;
                }
                float _2909 = _2842.z;
                float _2918 = fast::clamp(1.25 + (precise::max(_2909 - (_2576 / float(_2575)), 0.0) * 140.0), 1.25, 8.5);
                _2574 = 0;
                _2577 = 0.0;
                for (;;)
                {
                    if (!(_2574 < 16))
                    {
                        break;
                    }
                    float _3434 = float(_2574);
                    float _3440 = (_3434 * 2.3999631404876708984375) + _2590;
                    if ((_2909 - _2834) > dot(shadowImage.sample(shadowImageSmplr, fast::clamp(_3384 + (((float2(cos(_3440), sin(_3440)) * sqrt((_3434 + 0.5) * 0.0625)) * _2918) * _2870), float2(0.001000000047497451305389404296875), float2(0.999000012874603271484375)), level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                    {
                        _2576 = 1.0;
                    }
                    else
                    {
                        _2576 = 0.0;
                    }
                    _2574++;
                    _2577 += _2576;
                    continue;
                }
                _2572 = 1.0 - (draw.shadow.y * (_2577 * 0.0625));
                break;
            } while(false);
            vis = _2572;
            break;
        }
        i++;
        continue;
    }
    float _1714 = precise::max(dot(N, sunDir), 0.0);
    float _1740 = fast::clamp(in.input_vertexColor.x + (precise::max(sweFoam, 0.0) * 0.75), 0.0, 1.0);
    float fresnel = 0.02500000037252902984619140625 + (0.97500002384185791015625 * powr(1.0 - precise::max(dot(N, _490), 0.0), 4.5));
    float4 _sampled_1 = base.sample(baseSmplr, fast::clamp((gl_FragCoord.xy * draw.sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625), float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)));
    float _1797 = fast::clamp(_sampled_1.w, 0.0, 1.0);
    float3 _1805 = mix((draw.environment.data[0].xyz * 1.89999997615814208984375) + float3(0.14000000059604644775390625, 0.2800000011920928955078125, 0.439999997615814208984375), _675 + (sunRad * 0.4199999868869781494140625), float3(0.519999980926513671875));
    float3 reflRgb;
    if (_1797 > 0.004999999888241291046142578125)
    {
        reflRgb = _sampled_1.xyz / float3(_1797);
    }
    else
    {
        reflRgb = _1805;
    }
    float _1840 = precise::max(dot(N, fast::normalize(sunDir + _490)), 0.0);
    float3 lit = mix(((mix(deepCol, draw.tint.xyz, exp(float3(1.17999994754791259765625, 0.4600000083446502685546875, 0.2800000011920928955078125) * _588)) + ((((_675 + float3(0.25, 0.4799999892711639404296875, 0.519999980926513671875)) * causticVal) * _595) * 1.14999997615814208984375)) * (draw.environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625 + (0.579999983310699462890625 * _1714))) * vis))) + (((mix(draw.tint.xyz, float3(0.180000007152557373046875, 0.86000001430511474609375, 0.819999992847442626953125), float3(0.449999988079071044921875)) * sunRad) * ((powr(fast::clamp(dot(_490, (N * 0.550000011920928955078125) - sunDir), 0.0, 1.0), 3.0) * (0.300000011920928955078125 + (0.699999988079071044921875 * _1740))) * vis)) * 0.62000000476837158203125), mix(_1805, reflRgb, float3(_1797)), float3(fast::clamp((mix(0.0500000007450580596923828125, 0.2599999904632568359375, _1797) + (fresnel * parameters.reflectionStrength)) * smoothstep(0.02999999932944774627685546875, 0.319999992847442626953125, _581), 0.0, 0.839999973773956298828125))) + (sunRad * (((powr(_1840, 220.0) * 3.2000000476837158203125) + (powr(_1840, 36.0) * 0.2800000011920928955078125)) * vis));
    float2 _1861 = (in.input_worldPosition.xz * 2.099999904632568359375) + (windDir * (parameters.windAndTime.w * 0.319999992847442626953125));
    float2 _3457 = floor(_1861);
    float2 _3458 = fract(_1861);
    float2 _3463 = (_3458 * _3458) * (float2(3.0) - (_3458 * 2.0));
    float2 _3479 = fract(_3457 * float2(123.339996337890625, 456.209991455078125));
    float2 _3484 = _3479 + float2(dot(_3479, _3479 + float2(45.31999969482421875)));
    float2 _3492 = fract((_3457 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3497 = _3492 + float2(dot(_3492, _3492 + float2(45.31999969482421875)));
    float2 _3505 = fract((_3457 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3510 = _3505 + float2(dot(_3505, _3505 + float2(45.31999969482421875)));
    float2 _3518 = fract((_3457 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3523 = _3518 + float2(dot(_3518, _3518 + float2(45.31999969482421875)));
    float _3471 = _3463.x;
    float _3475 = mix(mix(fract(_3484.x * _3484.y), fract(_3497.x * _3497.y), _3471), mix(fract(_3510.x * _3510.y), fract(_3523.x * _3523.y), _3471), _3463.y);
    float2 _1868 = (in.input_worldPosition.xz * 5.19999980926513671875) - (windDir * (parameters.windAndTime.w * 0.449999988079071044921875));
    float2 _3530 = floor(_1868);
    float2 _3531 = fract(_1868);
    float2 _3536 = (_3531 * _3531) * (float2(3.0) - (_3531 * 2.0));
    float2 _3552 = fract(_3530 * float2(123.339996337890625, 456.209991455078125));
    float2 _3557 = _3552 + float2(dot(_3552, _3552 + float2(45.31999969482421875)));
    float2 _3565 = fract((_3530 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3570 = _3565 + float2(dot(_3565, _3565 + float2(45.31999969482421875)));
    float2 _3578 = fract((_3530 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3583 = _3578 + float2(dot(_3578, _3578 + float2(45.31999969482421875)));
    float2 _3591 = fract((_3530 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3596 = _3591 + float2(dot(_3591, _3591 + float2(45.31999969482421875)));
    float _3544 = _3536.x;
    float foamLace = _3475 * (0.449999988079071044921875 + (0.75 * mix(mix(fract(_3557.x * _3557.y), fract(_3570.x * _3570.y), _3544), mix(fract(_3583.x * _3583.y), fract(_3596.x * _3596.y), _3544), _3536.y)));
    float _1873 = precise::max(parameters.foamDistance, 0.0500000007450580596923828125) * 0.85000002384185791015625;
    float _1907 = fast::clamp(precise::max(precise::max(((1.0 - smoothstep(0.0, _1873, _581)) * smoothstep(0.300000011920928955078125, 0.699999988079071044921875, _3475 + ((1.0 - (_581 / precise::max(_1873, 0.0500000007450580596923828125))) * 0.449999988079071044921875))) * 0.800000011920928955078125, (hullContactFoam * smoothstep(0.23999999463558197021484375, 0.680000007152557373046875, foamLace + 0.2599999904632568359375)) * 0.4799999892711639404296875), precise::max(smoothstep(0.1599999964237213134765625, 0.7400000095367431640625, sweFoam_1 * (0.550000011920928955078125 + (0.949999988079071044921875 * foamLace))) * 0.680000007152557373046875, smoothstep(0.7200000286102294921875, 1.019999980926513671875, _1740 + (foamLace * 0.2199999988079071044921875)) * 0.37999999523162841796875)), 0.0, 0.87999999523162841796875);
    float _1927 = fast::clamp((mix(0.36000001430511474609375, 0.9700000286102294921875, 1.0 - _595) + (_1907 * 0.680000007152557373046875)) + (fresnel * 0.2800000011920928955078125), 0.0, 1.0);
    float3 _3613 = in.input_worldPosition - draw.environment.data[2].xyz;
    float _3617 = length(_3613);
    float _3625 = (draw.environment.data[1].w * _3617) * exp(fast::clamp((-(in.input_worldPosition.y - draw.environment.data[3].x)) * draw.environment.data[2].w, -20.0, 20.0));
    float3 _3628 = _3613 / float3(precise::max(_3617, 9.9999999747524270787835121154785e-07));
    _3663 = false;
    float3 _3664;
    do
    {
        if (draw.environment.data[3].y <= 0.0)
        {
            _3663 = true;
            _3664 = draw.environment.data[1].xyz;
            break;
        }
        int _3665 = 0;
        float3 _3666;
        for (;;)
        {
            bool _3683_ladder_break = false;
            do
            {
                if (!(_3665 < int(draw.environment.data[0].w)))
                {
                    _3683_ladder_break = true;
                    break;
                }
                int _3694 = 2 * _3665;
                int _3695 = 4 + _3694;
                if (draw.environment.data[_3695].w != 0.0)
                {
                    break;
                }
                if (length(draw.environment.data[22].xyz) > 0.0)
                {
                    _3666 = draw.environment.data[22].xyz;
                }
                else
                {
                    _3666 = draw.environment.data[_3695].xyz;
                }
                float _3718 = draw.environment.data[3].z * draw.environment.data[3].z;
                _3663 = true;
                _3664 = draw.environment.data[1].xyz + ((draw.environment.data[5 + _3694].xyz * draw.environment.data[3].y) * ((1.0 - _3718) / powr(precise::max((1.0 + _3718) - ((2.0 * draw.environment.data[3].z) * dot(_3628, fast::normalize(_3666))), 9.9999997473787516355514526367188e-05), 1.5)));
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
        _3664 = draw.environment.data[1].xyz;
        break;
    } while(false);
    float _3654 = (draw.environment.data[20].w * length(in.input_worldPosition - draw.environment.data[2].xyz)) * exp(fast::clamp((-(in.input_worldPosition.y - draw.environment.data[21].x)) * draw.environment.data[21].y, -20.0, 20.0));
    out.entryPointParam_oceanWaterFragment = float4(mix(mix(mix(lit, float3(0.949999988079071044921875, 0.980000019073486328125, 1.0) * (draw.environment.data[0].xyz + ((sunRad * (0.680000007152557373046875 + (0.23999999463558197021484375 * _1714))) * vis)), float3(_1907)), _3664, float3(1.0 - exp((-_3625) * _3625))), draw.environment.data[20].xyz, float3(1.0 - exp((-_3654) * _3654))) * _1927, _1927);
    return out;
}

