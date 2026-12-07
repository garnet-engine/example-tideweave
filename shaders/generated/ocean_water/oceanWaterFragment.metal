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
    bool _3664 = false;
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
            hullContactFoam = (1.0 - smoothstep(0.0, 0.1599999964237213134765625, precise::max(abs(_155) - canoeHalfW, precise::max(_174 - _166, 0.0)))) * smoothstep(-0.20000000298023223876953125, 0.180000007152557373046875, _159);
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
    float2 _2135 = floor(_284);
    float2 _2136 = fract(_284);
    float2 _2141 = (_2136 * _2136) * (float2(3.0) - (_2136 * 2.0));
    float2 _2157 = fract(_2135 * float2(123.339996337890625, 456.209991455078125));
    float2 _2162 = _2157 + float2(dot(_2157, _2157 + float2(45.31999969482421875)));
    float2 _2170 = fract((_2135 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2175 = _2170 + float2(dot(_2170, _2170 + float2(45.31999969482421875)));
    float2 _2183 = fract((_2135 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2188 = _2183 + float2(dot(_2183, _2183 + float2(45.31999969482421875)));
    float2 _2196 = fract((_2135 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2201 = _2196 + float2(dot(_2196, _2196 + float2(45.31999969482421875)));
    float _2149 = _2141.x;
    float r1 = (mix(mix(fract(_2162.x * _2162.y), fract(_2175.x * _2175.y), _2149), mix(fract(_2188.x * _2188.y), fract(_2201.x * _2201.y), _2149), _2141.y) * 2.0) - 1.0;
    float2 _348 = ((in.input_worldPosition.xz * 1.4500000476837158203125) * _242) - (float2(windDir.y, -windDir.x) * (parameters.windAndTime.w * 0.62000000476837158203125));
    float2 _2208 = floor(_348);
    float2 _2209 = fract(_348);
    float2 _2214 = (_2209 * _2209) * (float2(3.0) - (_2209 * 2.0));
    float2 _2230 = fract(_2208 * float2(123.339996337890625, 456.209991455078125));
    float2 _2235 = _2230 + float2(dot(_2230, _2230 + float2(45.31999969482421875)));
    float2 _2243 = fract((_2208 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2248 = _2243 + float2(dot(_2243, _2243 + float2(45.31999969482421875)));
    float2 _2256 = fract((_2208 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2261 = _2256 + float2(dot(_2256, _2256 + float2(45.31999969482421875)));
    float2 _2269 = fract((_2208 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2274 = _2269 + float2(dot(_2269, _2269 + float2(45.31999969482421875)));
    float _2222 = _2214.x;
    float r2 = (mix(mix(fract(_2235.x * _2235.y), fract(_2248.x * _2248.y), _2222), mix(fract(_2261.x * _2261.y), fract(_2274.x * _2274.y), _2222), _2214.y) * 2.0) - 1.0;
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
            float2 sweGrad = (((_sampled.yz * 2.0) - float2(1.0)) * 1.9500000476837158203125) * _412;
            N = fast::normalize(float3(_382.x + sweGrad.x, precise::max(_382.y, 0.1599999964237213134765625), _382.z + sweGrad.y));
            sweHeight = (((_sampled.x * 2.0) - 1.0) * 0.920000016689300537109375) * _412;
            sweFoam = _sampled.w * _412;
        }
        else
        {
            N = _382;
            sweHeight = 0.0;
            sweFoam = 0.0;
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
        sweHeight = 0.0;
        sweUV = float2(0.5);
        N = _382;
        sweFoam = 0.0;
        sweFoam_1 = 0.0;
    }
    float3 _489 = fast::normalize(draw.environment.data[2].xyz - in.input_worldPosition);
    float _2287;
    do
    {
        uint2 _2343 = uint2(sceneDepthImage.get_width(), sceneDepthImage.get_height());
        float4 _2334 = sceneDepthImage.read(uint2(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0), int2(float2(float(_2343.x), float(_2343.y))) - int2(1)), 0).xy), 0);
        float _2336 = _2334.x;
        if (_2336 >= 1.0)
        {
            _2287 = 1000000.0;
            break;
        }
        float2 _2302 = ((gl_FragCoord.xy * draw.sceneDepthParams.xy) * 2.0) - float2(1.0);
        _2302.y = _2302.y * draw.sceneDepthParams.w;
        float4 _2312 = draw.inverseViewProjection * float4(_2302, _2336, 1.0);
        _2287 = length((_2312.xyz / float3(_2312.w)) - in.input_worldPosition);
        break;
    } while(false);
    float _580 = precise::max(_2287, 0.0);
    float _587 = -(_580 / precise::max(parameters.clarity, 0.25));
    float _594 = exp(_587);
    float3 deepCol;
    if (length(draw.emission.xyz) > 0.001000000047497451305389404296875)
    {
        deepCol = draw.emission.xyz;
    }
    else
    {
        deepCol = draw.tint.xyz * 0.20000000298023223876953125;
    }
    float2 _623 = (in.input_worldPosition.xz * 0.920000016689300537109375) + float2(parameters.windAndTime.w * 0.3400000035762786865234375, parameters.windAndTime.w * 0.20999999344348907470703125);
    float2 _2353 = floor(_623);
    float2 _2354 = fract(_623);
    float2 _2359 = (_2354 * _2354) * (float2(3.0) - (_2354 * 2.0));
    float2 _2375 = fract(_2353 * float2(123.339996337890625, 456.209991455078125));
    float2 _2380 = _2375 + float2(dot(_2375, _2375 + float2(45.31999969482421875)));
    float2 _2388 = fract((_2353 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2393 = _2388 + float2(dot(_2388, _2388 + float2(45.31999969482421875)));
    float2 _2401 = fract((_2353 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2406 = _2401 + float2(dot(_2401, _2401 + float2(45.31999969482421875)));
    float2 _2414 = fract((_2353 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2419 = _2414 + float2(dot(_2414, _2414 + float2(45.31999969482421875)));
    float _2367 = _2359.x;
    float2 _633 = (in.input_worldPosition.xz * 1.37999999523162841796875) - float2(parameters.windAndTime.w * 0.2700000107288360595703125, parameters.windAndTime.w * (-0.310000002384185791015625));
    float2 _2426 = floor(_633);
    float2 _2427 = fract(_633);
    float2 _2432 = (_2427 * _2427) * (float2(3.0) - (_2427 * 2.0));
    float2 _2448 = fract(_2426 * float2(123.339996337890625, 456.209991455078125));
    float2 _2453 = _2448 + float2(dot(_2448, _2448 + float2(45.31999969482421875)));
    float2 _2461 = fract((_2426 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2466 = _2461 + float2(dot(_2461, _2461 + float2(45.31999969482421875)));
    float2 _2474 = fract((_2426 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2479 = _2474 + float2(dot(_2474, _2474 + float2(45.31999969482421875)));
    float2 _2487 = fract((_2426 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2492 = _2487 + float2(dot(_2487, _2487 + float2(45.31999969482421875)));
    float _2440 = _2432.x;
    float _636 = powr(mix(mix(fract(_2380.x * _2380.y), fract(_2393.x * _2393.y), _2367), mix(fract(_2406.x * _2406.y), fract(_2419.x * _2419.y), _2367), _2359.y) * mix(mix(fract(_2453.x * _2453.y), fract(_2466.x * _2466.y), _2440), mix(fract(_2479.x * _2479.y), fract(_2492.x * _2492.y), _2440), _2432.y), 1.4500000476837158203125);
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
        causticVal = mix(_636, (precise::max((occlusionMap.sample(occlusionMapSmplr, fast::clamp(sweUV, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0)).x * 3.2000000476837158203125) - 0.64999997615814208984375, 0.0) * 0.949999988079071044921875) + (_636 * 0.25), sweHeight);
    }
    else
    {
        causticVal = _636;
    }
    float3 _674 = draw.tint.xyz * 0.85000002384185791015625;
    float3 sunDir = fast::normalize(float3(0.4000000059604644775390625, 0.800000011920928955078125, 0.4000000059604644775390625));
    float3 sunRad = float3(1.0);
    int _2504 = int(draw.environment.data[0].w);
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
            vis = 1.0;
            break;
        }
        if (i >= _2504)
        {
            vis = 1.0;
            break;
        }
        if (draw.environment.data[4 + (2 * i)].w == 0.0)
        {
            int _2519 = 2 * i;
            int _2520 = 4 + _2519;
            bool _2525 = draw.environment.data[_2520].w > 0.0;
            if (_2525)
            {
                _2515 = draw.environment.data[_2520].xyz - in.input_worldPosition;
            }
            else
            {
                _2515 = draw.environment.data[_2520].xyz;
            }
            float _2534 = precise::max(length(_2515), 9.9999999747524270787835121154785e-07);
            sunDir = _2515 / float3(_2534);
            if (_2525)
            {
                _2516 = precise::max(1.0 - (_2534 / draw.environment.data[_2520].w), 0.0);
            }
            else
            {
                _2516 = 1.0;
            }
            if (dot(draw.spotCones.data[i].xyz, draw.spotCones.data[i].xyz) > 0.0)
            {
                _2516 *= smoothstep(draw.spotCones.data[i].w, draw.environment.data[5 + _2519].w, dot(-sunDir, draw.spotCones.data[i].xyz));
            }
            sunRad = (draw.environment.data[5 + _2519].xyz * _2516) * _2516;
            do
            {
                float _2589 = fast::clamp(sunDir.y, 0.0, 1.0);
                float _2591 = fract(52.98291778564453125 * fract(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375, 0.005837149918079376220703125)))) * 6.283185482025146484375;
                if (draw.shadow.w == 4.0)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = draw.shadow.w == 5.0;
                }
                if (_2574)
                {
                    int _2609 = int(draw.cascadeShadow.data[13].x);
                    if (_2609 < 2)
                    {
                        _2573 = 1.0;
                        break;
                    }
                    float4x4 _2970 = transpose(float4x4(draw.cascadeShadow.data[0], draw.cascadeShadow.data[1], draw.cascadeShadow.data[2], draw.cascadeShadow.data[3]));
                    float4x4 _2974 = transpose(float4x4(draw.cascadeShadow.data[4], draw.cascadeShadow.data[5], draw.cascadeShadow.data[6], draw.cascadeShadow.data[7]));
                    float4x4 _2978 = transpose(float4x4(draw.cascadeShadow.data[8], draw.cascadeShadow.data[9], draw.cascadeShadow.data[10], draw.cascadeShadow.data[11]));
                    float _2640 = 1.0 - _2589;
                    float3 _2644 = in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (0.0599999986588954925537109375 + (0.10999999940395355224609375 * _2640)));
                    _2575 = 0;
                    for (;;)
                    {
                        if (!(_2575 < 3))
                        {
                            _2576 = -1;
                            _2577 = 0.0;
                            break;
                        }
                        if (_2575 >= _2609)
                        {
                            _2576 = -1;
                            _2577 = 0.0;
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
                        float4 _2669 = float4(_2644, 1.0) * _2579;
                        float _2671 = _2669.w;
                        float3 _2673 = _2669.xyz / float3(_2671);
                        if (_2671 > 0.0)
                        {
                            _2574 = abs(_2673.x) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2574 = false;
                        }
                        if (_2574)
                        {
                            _2580 = abs(_2673.y) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2580 = false;
                        }
                        if (_2580)
                        {
                            _2581 = _2673.z >= 0.0;
                        }
                        else
                        {
                            _2581 = false;
                        }
                        if (_2581)
                        {
                            _2582 = _2673.z <= 1.0;
                        }
                        else
                        {
                            _2582 = false;
                        }
                        if (_2582)
                        {
                            _2576 = _2575;
                            _2577 = precise::max(abs(_2673.x), abs(_2673.y));
                            break;
                        }
                        _2575++;
                        continue;
                    }
                    if (_2576 < 0)
                    {
                        _2573 = 1.0;
                        break;
                    }
                    float _2723 = draw.cascadeShadow.data[14].z / float(_2609);
                    float _2728 = draw.cascadeShadow.data[13].y * (1.0 + (1.35000002384185791015625 * _2640));
                    bool _2732 = _2576 == 0;
                    if (_2732)
                    {
                        _2578 = 1.0;
                    }
                    else
                    {
                        if (_2576 == 1)
                        {
                            _2578 = 1.85000002384185791015625;
                        }
                        else
                        {
                            _2578 = 3.0;
                        }
                    }
                    float _2742 = 0.054999999701976776123046875 + (0.0949999988079071044921875 * _2640);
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
                    float4 _2762 = float4(draw.cascadeShadow.data[14].x + (float(_2576) * _2723), draw.cascadeShadow.data[14].y, _2723, draw.cascadeShadow.data[14].w);
                    float _2764 = _2728 * _2578;
                    do
                    {
                        float4 _2992 = float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (_2742 * _2578)), 1.0) * _2579;
                        float _2994 = _2992.w;
                        float3 _2996 = _2992.xyz / float3(_2994);
                        if (_2994 <= 0.0)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            _2981 = any(abs(_2996.xy) > float2(0.99500000476837158203125));
                        }
                        if (_2981)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            _2981 = _2996.z < 0.0;
                        }
                        if (_2981)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            _2981 = _2996.z > 1.0;
                        }
                        if (_2981)
                        {
                            _2980 = 1.0;
                            break;
                        }
                        uint2 _3142 = uint2(shadowImage.get_width(), shadowImage.get_height());
                        float2 _3149 = float2(float(_3142.x), float(_3142.y));
                        float2 _3022 = _2762.zw * _3149;
                        float2 _3027 = ((_2996.xy * float2(0.5, -0.5)) + float2(0.5)) * _3022;
                        int _2982 = 0;
                        float _2984 = 0.0;
                        int _2983 = 0;
                        for (;;)
                        {
                            if (!(_2982 < 8))
                            {
                                break;
                            }
                            float _3152 = float(_2982);
                            float _3158 = (_3152 * 2.3999631404876708984375) + _2591;
                            float2 _3048 = _2762.xy + (fast::clamp(_3027 + ((float2(cos(_3158), sin(_3158)) * sqrt((_3152 + 0.5) * 0.125)) * 5.5), float2(0.5), _3022 - float2(0.5)) / _3149);
                            float _3050 = _3048.y;
                            _3048.y = mix(_3050, 1.0 - _3050, draw.options.z);
                            float _3165 = dot(shadowImage.sample(shadowImageSmplr, _3048, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                            _2980 = 1.0;
                            break;
                        }
                        float _3082 = _2996.z;
                        float _3087 = fast::clamp(1.14999997615814208984375 + (precise::max(_3082 - (_2984 / float(_2983)), 0.0) * (130.0 / _2578)), 1.14999997615814208984375, 7.5);
                        _2982 = 0;
                        float _2986 = 0.0;
                        for (;;)
                        {
                            if (!(_2982 < 16))
                            {
                                break;
                            }
                            float _3168 = float(_2982);
                            float _3174 = (_3168 * 2.3999631404876708984375) + _2591;
                            float2 _3105 = _2762.xy + (fast::clamp(_3027 + ((float2(cos(_3174), sin(_3174)) * sqrt((_3168 + 0.5) * 0.0625)) * _3087), float2(0.5), _3022 - float2(0.5)) / _3149);
                            float _3107 = _3105.y;
                            _3105.y = mix(_3107, 1.0 - _3107, draw.options.z);
                            if ((_3082 - _2764) > dot(shadowImage.sample(shadowImageSmplr, _3105, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                            {
                                _2984 = 1.0;
                            }
                            else
                            {
                                _2984 = 0.0;
                            }
                            _2982++;
                            _2986 += _2984;
                            continue;
                        }
                        _2980 = 1.0 - (draw.cascadeShadow.data[13].z * (_2986 * 0.0625));
                        break;
                    } while(false);
                    if (draw.cascadeShadow.data[12].w > 0.0)
                    {
                        _2574 = (_2576 + 1) < _2609;
                    }
                    else
                    {
                        _2574 = false;
                    }
                    if (_2574)
                    {
                        float _2783 = smoothstep(1.0 - draw.cascadeShadow.data[12].w, 1.0, _2577);
                        if (_2783 > 0.0)
                        {
                            int _2787 = _2576 + 1;
                            bool _2788 = _2787 == 1;
                            if (_2788)
                            {
                                _2583 = 1.85000002384185791015625;
                            }
                            else
                            {
                                _2583 = 3.0;
                            }
                            if (_2788)
                            {
                                _2584 = _2974;
                            }
                            else
                            {
                                _2584 = _2978;
                            }
                            float4 _2802 = float4(draw.cascadeShadow.data[14].x + (float(_2787) * _2723), draw.cascadeShadow.data[14].y, _2723, draw.cascadeShadow.data[14].w);
                            float _2804 = _2728 * _2583;
                            do
                            {
                                float4 _3195 = float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (_2742 * _2583)), 1.0) * _2584;
                                float _3197 = _3195.w;
                                float3 _3199 = _3195.xyz / float3(_3197);
                                if (_3197 <= 0.0)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    _3184 = any(abs(_3199.xy) > float2(0.99500000476837158203125));
                                }
                                if (_3184)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    _3184 = _3199.z < 0.0;
                                }
                                if (_3184)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    _3184 = _3199.z > 1.0;
                                }
                                if (_3184)
                                {
                                    _3183 = 1.0;
                                    break;
                                }
                                uint2 _3345 = uint2(shadowImage.get_width(), shadowImage.get_height());
                                float2 _3352 = float2(float(_3345.x), float(_3345.y));
                                float2 _3225 = _2802.zw * _3352;
                                float2 _3230 = ((_3199.xy * float2(0.5, -0.5)) + float2(0.5)) * _3225;
                                int _3185 = 0;
                                float _3187 = 0.0;
                                int _3186 = 0;
                                for (;;)
                                {
                                    if (!(_3185 < 8))
                                    {
                                        break;
                                    }
                                    float _3355 = float(_3185);
                                    float _3361 = (_3355 * 2.3999631404876708984375) + _2591;
                                    float2 _3251 = _2802.xy + (fast::clamp(_3230 + ((float2(cos(_3361), sin(_3361)) * sqrt((_3355 + 0.5) * 0.125)) * 5.5), float2(0.5), _3225 - float2(0.5)) / _3352);
                                    float _3253 = _3251.y;
                                    _3251.y = mix(_3253, 1.0 - _3253, draw.options.z);
                                    float _3368 = dot(shadowImage.sample(shadowImageSmplr, _3251, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                                    _3183 = 1.0;
                                    break;
                                }
                                float _3285 = _3199.z;
                                float _3290 = fast::clamp(1.14999997615814208984375 + (precise::max(_3285 - (_3187 / float(_3186)), 0.0) * (130.0 / _2583)), 1.14999997615814208984375, 7.5);
                                _3185 = 0;
                                float _3189 = 0.0;
                                for (;;)
                                {
                                    if (!(_3185 < 16))
                                    {
                                        break;
                                    }
                                    float _3371 = float(_3185);
                                    float _3377 = (_3371 * 2.3999631404876708984375) + _2591;
                                    float2 _3308 = _2802.xy + (fast::clamp(_3230 + ((float2(cos(_3377), sin(_3377)) * sqrt((_3371 + 0.5) * 0.0625)) * _3290), float2(0.5), _3225 - float2(0.5)) / _3352);
                                    float _3310 = _3308.y;
                                    _3308.y = mix(_3310, 1.0 - _3310, draw.options.z);
                                    if ((_3285 - _2804) > dot(shadowImage.sample(shadowImageSmplr, _3308, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                                    {
                                        _3187 = 1.0;
                                    }
                                    else
                                    {
                                        _3187 = 0.0;
                                    }
                                    _3185++;
                                    _3189 += _3187;
                                    continue;
                                }
                                _3183 = 1.0 - (draw.cascadeShadow.data[13].z * (_3189 * 0.0625));
                                break;
                            } while(false);
                            _2573 = mix(_2980, _3183, _2783);
                            break;
                        }
                    }
                    _2573 = _2980;
                    break;
                }
                if (draw.shadow.w == 1.0)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = draw.shadow.w == 3.0;
                }
                if (!_2574)
                {
                    _2573 = 1.0;
                    break;
                }
                float _2826 = 1.0 - _2589;
                float _2835 = draw.shadow.x * (1.0 + (1.35000002384185791015625 * _2826));
                float4 _2839 = draw.shadowView * float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (0.054999999701976776123046875 + (0.0949999988079071044921875 * _2826))), 1.0);
                float _2841 = _2839.w;
                float3 _2843 = _2839.xyz / float3(_2841);
                if (_2841 <= 0.0)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = any(abs(_2843.xy) > float2(0.99500000476837158203125));
                }
                if (_2574)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = _2843.z < 0.0;
                }
                if (_2574)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = _2843.z > 1.0;
                }
                if (_2574)
                {
                    _2573 = 1.0;
                    break;
                }
                float2 _3390 = (_2843.xy * float2(0.5, -0.5)) + float2(0.5);
                if (draw.options.z > 0.0)
                {
                    _3385 = float2(_3390.x, 1.0 - _3390.y);
                }
                else
                {
                    _3385 = _3390;
                }
                uint2 _3409 = uint2(shadowImage.get_width(), shadowImage.get_height());
                float2 _2871 = float2(1.0) / float2(float(_3409.x), float(_3409.y));
                _2575 = 0;
                _2577 = 0.0;
                _2576 = 0;
                for (;;)
                {
                    if (!(_2575 < 8))
                    {
                        break;
                    }
                    float _3419 = float(_2575);
                    float _3425 = (_3419 * 2.3999631404876708984375) + _2591;
                    float _3432 = dot(shadowImage.sample(shadowImageSmplr, fast::clamp(_3385 + (((float2(cos(_3425), sin(_3425)) * sqrt((_3419 + 0.5) * 0.125)) * 6.5) * _2871), float2(0.001000000047497451305389404296875), float2(0.999000012874603271484375)), level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                    _2573 = 1.0;
                    break;
                }
                float _2910 = _2843.z;
                float _2919 = fast::clamp(1.25 + (precise::max(_2910 - (_2577 / float(_2576)), 0.0) * 140.0), 1.25, 8.5);
                _2575 = 0;
                _2578 = 0.0;
                for (;;)
                {
                    if (!(_2575 < 16))
                    {
                        break;
                    }
                    float _3435 = float(_2575);
                    float _3441 = (_3435 * 2.3999631404876708984375) + _2591;
                    if ((_2910 - _2835) > dot(shadowImage.sample(shadowImageSmplr, fast::clamp(_3385 + (((float2(cos(_3441), sin(_3441)) * sqrt((_3435 + 0.5) * 0.0625)) * _2919) * _2871), float2(0.001000000047497451305389404296875), float2(0.999000012874603271484375)), level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                    {
                        _2577 = 1.0;
                    }
                    else
                    {
                        _2577 = 0.0;
                    }
                    _2575++;
                    _2578 += _2577;
                    continue;
                }
                _2573 = 1.0 - (draw.shadow.y * (_2578 * 0.0625));
                break;
            } while(false);
            vis = _2573;
            break;
        }
        i++;
        continue;
    }
    float _1713 = precise::max(dot(N, sunDir), 0.0);
    float _1739 = fast::clamp(in.input_vertexColor.x + (precise::max(sweFoam, 0.0) * 0.75), 0.0, 1.0);
    float fresnel = 0.02500000037252902984619140625 + (0.97500002384185791015625 * powr(1.0 - precise::max(dot(N, _489), 0.0), 4.5));
    float4 _sampled_1 = base.sample(baseSmplr, fast::clamp((gl_FragCoord.xy * draw.sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625), float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)));
    float _1795 = fast::clamp(_sampled_1.w, 0.0, 1.0);
    float3 _1803 = mix((draw.environment.data[0].xyz * 1.89999997615814208984375) + float3(0.14000000059604644775390625, 0.2800000011920928955078125, 0.439999997615814208984375), _674 + (sunRad * 0.4199999868869781494140625), float3(0.519999980926513671875));
    float3 reflRgb;
    if (_1795 > 0.004999999888241291046142578125)
    {
        reflRgb = _sampled_1.xyz / float3(_1795);
    }
    else
    {
        reflRgb = _1803;
    }
    float _1838 = precise::max(dot(N, fast::normalize(sunDir + _489)), 0.0);
    float3 lit = mix(((mix(deepCol, draw.tint.xyz, exp(float3(1.17999994754791259765625, 0.4600000083446502685546875, 0.2800000011920928955078125) * _587)) + ((((_674 + float3(0.25, 0.4799999892711639404296875, 0.519999980926513671875)) * causticVal) * _594) * 1.14999997615814208984375)) * (draw.environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625 + (0.579999983310699462890625 * _1713))) * vis))) + (((mix(draw.tint.xyz, float3(0.180000007152557373046875, 0.86000001430511474609375, 0.819999992847442626953125), float3(0.449999988079071044921875)) * sunRad) * ((powr(fast::clamp(dot(_489, (N * 0.550000011920928955078125) - sunDir), 0.0, 1.0), 3.0) * (0.300000011920928955078125 + (0.699999988079071044921875 * _1739))) * vis)) * 0.62000000476837158203125), mix(_1803, reflRgb, float3(_1795)), float3(fast::clamp((mix(0.0500000007450580596923828125, 0.2599999904632568359375, _1795) + (fresnel * parameters.reflectionStrength)) * smoothstep(0.02999999932944774627685546875, 0.319999992847442626953125, _580), 0.0, 0.839999973773956298828125))) + (sunRad * (((powr(_1838, 220.0) * 3.2000000476837158203125) + (powr(_1838, 36.0) * 0.2800000011920928955078125)) * vis));
    float2 _1859 = (in.input_worldPosition.xz * 2.099999904632568359375) + (windDir * (parameters.windAndTime.w * 0.319999992847442626953125));
    float2 _3458 = floor(_1859);
    float2 _3459 = fract(_1859);
    float2 _3464 = (_3459 * _3459) * (float2(3.0) - (_3459 * 2.0));
    float2 _3480 = fract(_3458 * float2(123.339996337890625, 456.209991455078125));
    float2 _3485 = _3480 + float2(dot(_3480, _3480 + float2(45.31999969482421875)));
    float2 _3493 = fract((_3458 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3498 = _3493 + float2(dot(_3493, _3493 + float2(45.31999969482421875)));
    float2 _3506 = fract((_3458 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3511 = _3506 + float2(dot(_3506, _3506 + float2(45.31999969482421875)));
    float2 _3519 = fract((_3458 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3524 = _3519 + float2(dot(_3519, _3519 + float2(45.31999969482421875)));
    float _3472 = _3464.x;
    float _3476 = mix(mix(fract(_3485.x * _3485.y), fract(_3498.x * _3498.y), _3472), mix(fract(_3511.x * _3511.y), fract(_3524.x * _3524.y), _3472), _3464.y);
    float2 _1866 = (in.input_worldPosition.xz * 5.19999980926513671875) - (windDir * (parameters.windAndTime.w * 0.449999988079071044921875));
    float2 _3531 = floor(_1866);
    float2 _3532 = fract(_1866);
    float2 _3537 = (_3532 * _3532) * (float2(3.0) - (_3532 * 2.0));
    float2 _3553 = fract(_3531 * float2(123.339996337890625, 456.209991455078125));
    float2 _3558 = _3553 + float2(dot(_3553, _3553 + float2(45.31999969482421875)));
    float2 _3566 = fract((_3531 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3571 = _3566 + float2(dot(_3566, _3566 + float2(45.31999969482421875)));
    float2 _3579 = fract((_3531 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3584 = _3579 + float2(dot(_3579, _3579 + float2(45.31999969482421875)));
    float2 _3592 = fract((_3531 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3597 = _3592 + float2(dot(_3592, _3592 + float2(45.31999969482421875)));
    float _3545 = _3537.x;
    float foamLace = _3476 * (0.449999988079071044921875 + (0.75 * mix(mix(fract(_3558.x * _3558.y), fract(_3571.x * _3571.y), _3545), mix(fract(_3584.x * _3584.y), fract(_3597.x * _3597.y), _3545), _3537.y)));
    float _1871 = precise::max(parameters.foamDistance, 0.0500000007450580596923828125) * 0.85000002384185791015625;
    float _1906 = fast::clamp(precise::max(precise::max(((1.0 - smoothstep(0.0, _1871, _580)) * smoothstep(0.319999992847442626953125, 0.7200000286102294921875, _3476 + ((1.0 - (_580 / precise::max(_1871, 0.0500000007450580596923828125))) * 0.449999988079071044921875))) * 0.7799999713897705078125, (hullContactFoam * smoothstep(0.300000011920928955078125, 0.7200000286102294921875, foamLace + 0.25)) * 0.37999999523162841796875), precise::max(smoothstep(0.20000000298023223876953125, 0.819999992847442626953125, sweFoam_1 * (0.550000011920928955078125 + (0.949999988079071044921875 * foamLace))) * 0.62000000476837158203125, smoothstep(0.7599999904632568359375, 1.03999996185302734375, _1739 + (foamLace * 0.2199999988079071044921875)) * 0.3400000035762786865234375)), 0.0, 0.85000002384185791015625);
    float _1928 = fast::clamp((mix(0.36000001430511474609375, 0.9700000286102294921875, 1.0 - _594) + (_1906 * 0.680000007152557373046875)) + (fresnel * 0.2800000011920928955078125), 0.0, 1.0);
    float3 _3614 = in.input_worldPosition - draw.environment.data[2].xyz;
    float _3618 = length(_3614);
    float _3626 = (draw.environment.data[1].w * _3618) * exp(fast::clamp((-(in.input_worldPosition.y - draw.environment.data[3].x)) * draw.environment.data[2].w, -20.0, 20.0));
    float3 _3629 = _3614 / float3(precise::max(_3618, 9.9999999747524270787835121154785e-07));
    _3664 = false;
    float3 _3665;
    do
    {
        if (draw.environment.data[3].y <= 0.0)
        {
            _3664 = true;
            _3665 = draw.environment.data[1].xyz;
            break;
        }
        int _3666 = 0;
        float3 _3667;
        for (;;)
        {
            bool _3684_ladder_break = false;
            do
            {
                if (!(_3666 < int(draw.environment.data[0].w)))
                {
                    _3684_ladder_break = true;
                    break;
                }
                int _3695 = 2 * _3666;
                int _3696 = 4 + _3695;
                if (draw.environment.data[_3696].w != 0.0)
                {
                    break;
                }
                if (length(draw.environment.data[22].xyz) > 0.0)
                {
                    _3667 = draw.environment.data[22].xyz;
                }
                else
                {
                    _3667 = draw.environment.data[_3696].xyz;
                }
                float _3719 = draw.environment.data[3].z * draw.environment.data[3].z;
                _3664 = true;
                _3665 = draw.environment.data[1].xyz + ((draw.environment.data[5 + _3695].xyz * draw.environment.data[3].y) * ((1.0 - _3719) / powr(precise::max((1.0 + _3719) - ((2.0 * draw.environment.data[3].z) * dot(_3629, fast::normalize(_3667))), 9.9999997473787516355514526367188e-05), 1.5)));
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
        _3665 = draw.environment.data[1].xyz;
        break;
    } while(false);
    float _3655 = (draw.environment.data[20].w * length(in.input_worldPosition - draw.environment.data[2].xyz)) * exp(fast::clamp((-(in.input_worldPosition.y - draw.environment.data[21].x)) * draw.environment.data[21].y, -20.0, 20.0));
    out.entryPointParam_oceanWaterFragment = float4(mix(mix(mix(lit, float3(0.949999988079071044921875, 0.980000019073486328125, 1.0) * (draw.environment.data[0].xyz + ((sunRad * (0.680000007152557373046875 + (0.23999999463558197021484375 * _1713))) * vis)), float3(_1906)), _3665, float3(1.0 - exp((-_3626) * _3626))), draw.environment.data[20].xyz, float3(1.0 - exp((-_3655) * _3655))) * _1928, _1928);
    return out;
}

