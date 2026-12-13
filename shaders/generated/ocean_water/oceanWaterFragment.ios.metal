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
    float4 shelf;
    float4 otherShelf;
    float4 windAndTime;
    float4 squall;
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
    bool _3919 = false;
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
        float _160 = dot(parameters.boatInvRow0, wp4);
        float _164 = dot(parameters.boatInvRow1, wp4);
        float _171 = precise::max(parameters.boatHull.x, 0.5);
        float _179 = abs(dot(parameters.boatInvRow2, wp4));
        if (_179 < (_171 + 0.449999988079071044921875))
        {
            _7 = _164 > (-0.64999997615814208984375);
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            _7 = _164 < parameters.boatHull.z;
        }
        else
        {
            _7 = false;
        }
        if (_7)
        {
            float _201 = fast::clamp(_179 / _171, 0.0, 1.0);
            float canoeHalfW = precise::max(parameters.boatHull.y, 0.100000001490116119384765625) * powr(precise::max(1.0 - (_201 * _201), 0.0), 0.4199999868869781494140625);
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
                discard_fragment();
            }
            hullContactFoam = (1.0 - smoothstep(0.0, 0.23999999463558197021484375, precise::max(abs(_160) - canoeHalfW, precise::max(_179 - _171, 0.0)))) * smoothstep(-0.25, 0.1599999964237213134765625, _164);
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
    float _247 = precise::max(parameters.waveScale, 0.20000000298023223876953125);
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
    float2 _289 = ((in.input_worldPosition.xz * 0.64999997615814208984375) * _247) + (windDir * ((parameters.windAndTime.w * 0.4799999892711639404296875) * fast::clamp(parameters.windAndTime.z, 0.20000000298023223876953125, 2.5)));
    float2 _2244 = floor(_289);
    float2 _2245 = fract(_289);
    float2 _2250 = (_2245 * _2245) * (float2(3.0) - (_2245 * 2.0));
    float2 _2266 = fract(_2244 * float2(123.339996337890625, 456.209991455078125));
    float2 _2271 = _2266 + float2(dot(_2266, _2266 + float2(45.31999969482421875)));
    float2 _2279 = fract((_2244 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2284 = _2279 + float2(dot(_2279, _2279 + float2(45.31999969482421875)));
    float2 _2292 = fract((_2244 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2297 = _2292 + float2(dot(_2292, _2292 + float2(45.31999969482421875)));
    float2 _2305 = fract((_2244 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2310 = _2305 + float2(dot(_2305, _2305 + float2(45.31999969482421875)));
    float _2258 = _2250.x;
    float r1 = (mix(mix(fract(_2271.x * _2271.y), fract(_2284.x * _2284.y), _2258), mix(fract(_2297.x * _2297.y), fract(_2310.x * _2310.y), _2258), _2250.y) * 2.0) - 1.0;
    float2 _353 = ((in.input_worldPosition.xz * 1.4500000476837158203125) * _247) - (float2(windDir.y, -windDir.x) * (parameters.windAndTime.w * 0.62000000476837158203125));
    float2 _2317 = floor(_353);
    float2 _2318 = fract(_353);
    float2 _2323 = (_2318 * _2318) * (float2(3.0) - (_2318 * 2.0));
    float2 _2339 = fract(_2317 * float2(123.339996337890625, 456.209991455078125));
    float2 _2344 = _2339 + float2(dot(_2339, _2339 + float2(45.31999969482421875)));
    float2 _2352 = fract((_2317 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2357 = _2352 + float2(dot(_2352, _2352 + float2(45.31999969482421875)));
    float2 _2365 = fract((_2317 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2370 = _2365 + float2(dot(_2365, _2365 + float2(45.31999969482421875)));
    float2 _2378 = fract((_2317 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2383 = _2378 + float2(dot(_2378, _2378 + float2(45.31999969482421875)));
    float _2331 = _2323.x;
    float r2 = (mix(mix(fract(_2344.x * _2344.y), fract(_2357.x * _2357.y), _2331), mix(fract(_2370.x * _2370.y), fract(_2383.x * _2383.y), _2331), _2323.y) * 2.0) - 1.0;
    float3 _385 = N;
    float3 _387 = fast::normalize(_385 + float3((((r1 * 0.04500000178813934326171875) + (r2 * 0.0320000015199184417724609375)) + (sin((_247 * ((in.input_worldPosition.x * 1.89999997615814208984375) + (in.input_worldPosition.z * 1.2999999523162841796875))) + (parameters.windAndTime.w * 2.2000000476837158203125)) * 0.0089999996125698089599609375)) * _247, 0.0, ((r2 * 0.04500000178813934326171875) - (r1 * 0.0320000015199184417724609375)) * _247));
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
        float2 _413 = precise::min(sweUV_1, float2(1.0) - sweUV_1);
        float _417 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, precise::min(_413.x, _413.y));
        if (_417 > 0.001000000047497451305389404296875)
        {
            float4 _sampled = normalMap.sample(normalMapSmplr, fast::clamp(sweUV_1, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0));
            float2 sweGrad = (((_sampled.yz * 2.0) - float2(1.0)) * 0.920000016689300537109375) * _417;
            N = fast::normalize(float3(_387.x + sweGrad.x, precise::max(_387.y, 0.2199999988079071044921875), _387.z + sweGrad.y));
            sweHeight = (((_sampled.x * 2.0) - 1.0) * 0.36000001430511474609375) * _417;
            sweFoam = _sampled.w * _417;
        }
        else
        {
            N = _387;
            sweHeight = 0.0;
            sweFoam = 0.0;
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
        sweHeight = 0.0;
        sweUV = float2(0.5);
        N = _387;
        sweFoam = 0.0;
        sweFoam_1 = 0.0;
    }
    float3 _496 = fast::normalize(draw.environment.data[2].xyz - in.input_worldPosition);
    float _2396;
    do
    {
        uint2 _2452 = uint2(sceneDepthImage.get_width(), sceneDepthImage.get_height());
        float4 _2443 = sceneDepthImage.read(uint2(int3(clamp(int2(floor(gl_FragCoord.xy)), int2(0), int2(float2(float(_2452.x), float(_2452.y))) - int2(1)), 0).xy), 0);
        float _2445 = _2443.x;
        if (_2445 >= 1.0)
        {
            _2396 = 1000000.0;
            break;
        }
        float2 _2411 = ((gl_FragCoord.xy * draw.sceneDepthParams.xy) * 2.0) - float2(1.0);
        _2411.y = _2411.y * draw.sceneDepthParams.w;
        float4 _2421 = draw.inverseViewProjection * float4(_2411, _2445, 1.0);
        _2396 = length((_2421.xyz / float3(_2421.w)) - in.input_worldPosition);
        break;
    } while(false);
    float _587 = precise::max(_2396, 0.0);
    float _594 = -(_587 / precise::max(parameters.clarity, 0.25));
    float _601 = exp(_594);
    float absorb = 1.0 - _601;
    float3 deepCol;
    if (length(draw.emission.xyz) > 0.001000000047497451305389404296875)
    {
        deepCol = draw.emission.xyz;
    }
    else
    {
        deepCol = draw.tint.xyz * 0.20000000298023223876953125;
    }
    float _624 = smoothstep(0.00999999977648258209228515625, 0.10999999940395355224609375, in.input_vertexColor.z);
    float _634 = precise::max(_624, smoothstep(0.319999992847442626953125, 0.949999988079071044921875, in.input_vertexColor.y) * absorb);
    float2 _641 = (in.input_worldPosition.xz * 0.06599999964237213134765625) - (windDir * (parameters.windAndTime.w * 0.07999999821186065673828125));
    float2 _2462 = floor(_641);
    float2 _2463 = fract(_641);
    float2 _2468 = (_2463 * _2463) * (float2(3.0) - (_2463 * 2.0));
    float2 _2484 = fract(_2462 * float2(123.339996337890625, 456.209991455078125));
    float2 _2489 = _2484 + float2(dot(_2484, _2484 + float2(45.31999969482421875)));
    float2 _2497 = fract((_2462 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2502 = _2497 + float2(dot(_2497, _2497 + float2(45.31999969482421875)));
    float2 _2510 = fract((_2462 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2515 = _2510 + float2(dot(_2510, _2510 + float2(45.31999969482421875)));
    float2 _2523 = fract((_2462 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2528 = _2523 + float2(dot(_2523, _2523 + float2(45.31999969482421875)));
    float _2476 = _2468.x;
    float2 _672 = (in.input_worldPosition.xz * 0.920000016689300537109375) + float2(parameters.windAndTime.w * 0.3400000035762786865234375, parameters.windAndTime.w * 0.20999999344348907470703125);
    float2 _2535 = floor(_672);
    float2 _2536 = fract(_672);
    float2 _2541 = (_2536 * _2536) * (float2(3.0) - (_2536 * 2.0));
    float2 _2557 = fract(_2535 * float2(123.339996337890625, 456.209991455078125));
    float2 _2562 = _2557 + float2(dot(_2557, _2557 + float2(45.31999969482421875)));
    float2 _2570 = fract((_2535 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2575 = _2570 + float2(dot(_2570, _2570 + float2(45.31999969482421875)));
    float2 _2583 = fract((_2535 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2588 = _2583 + float2(dot(_2583, _2583 + float2(45.31999969482421875)));
    float2 _2596 = fract((_2535 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2601 = _2596 + float2(dot(_2596, _2596 + float2(45.31999969482421875)));
    float _2549 = _2541.x;
    float2 _682 = (in.input_worldPosition.xz * 1.37999999523162841796875) - float2(parameters.windAndTime.w * 0.2700000107288360595703125, parameters.windAndTime.w * (-0.310000002384185791015625));
    float2 _2608 = floor(_682);
    float2 _2609 = fract(_682);
    float2 _2614 = (_2609 * _2609) * (float2(3.0) - (_2609 * 2.0));
    float2 _2630 = fract(_2608 * float2(123.339996337890625, 456.209991455078125));
    float2 _2635 = _2630 + float2(dot(_2630, _2630 + float2(45.31999969482421875)));
    float2 _2643 = fract((_2608 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2648 = _2643 + float2(dot(_2643, _2643 + float2(45.31999969482421875)));
    float2 _2656 = fract((_2608 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2661 = _2656 + float2(dot(_2656, _2656 + float2(45.31999969482421875)));
    float2 _2669 = fract((_2608 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _2674 = _2669 + float2(dot(_2669, _2669 + float2(45.31999969482421875)));
    float _2622 = _2614.x;
    float _685 = powr(mix(mix(fract(_2562.x * _2562.y), fract(_2575.x * _2575.y), _2549), mix(fract(_2588.x * _2588.y), fract(_2601.x * _2601.y), _2549), _2541.y) * mix(mix(fract(_2635.x * _2635.y), fract(_2648.x * _2648.y), _2622), mix(fract(_2661.x * _2661.y), fract(_2674.x * _2674.y), _2622), _2614.y), 1.4500000476837158203125);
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
        causticVal = mix(_685, (precise::max((occlusionMap.sample(occlusionMapSmplr, fast::clamp(sweUV, float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)), level(0.0)).x * 3.2000000476837158203125) - 0.64999997615814208984375, 0.0) * 0.949999988079071044921875) + (_685 * 0.25), sweHeight);
    }
    else
    {
        causticVal = _685;
    }
    float3 sunDir = fast::normalize(float3(0.4000000059604644775390625, 0.800000011920928955078125, 0.4000000059604644775390625));
    float3 sunRad = float3(1.0);
    int _2686 = int(draw.environment.data[0].w);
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
            vis = 1.0;
            break;
        }
        if (i >= _2686)
        {
            vis = 1.0;
            break;
        }
        if (draw.environment.data[4 + (2 * i)].w == 0.0)
        {
            int _2701 = 2 * i;
            int _2702 = 4 + _2701;
            bool _2707 = draw.environment.data[_2702].w > 0.0;
            if (_2707)
            {
                _2697 = draw.environment.data[_2702].xyz - in.input_worldPosition;
            }
            else
            {
                _2697 = draw.environment.data[_2702].xyz;
            }
            float _2716 = precise::max(length(_2697), 9.9999999747524270787835121154785e-07);
            sunDir = _2697 / float3(_2716);
            if (_2707)
            {
                _2698 = precise::max(1.0 - (_2716 / draw.environment.data[_2702].w), 0.0);
            }
            else
            {
                _2698 = 1.0;
            }
            if (dot(draw.spotCones.data[i].xyz, draw.spotCones.data[i].xyz) > 0.0)
            {
                _2698 *= smoothstep(draw.spotCones.data[i].w, draw.environment.data[5 + _2701].w, dot(-sunDir, draw.spotCones.data[i].xyz));
            }
            sunRad = (draw.environment.data[5 + _2701].xyz * _2698) * _2698;
            do
            {
                float _2771 = fast::clamp(sunDir.y, 0.0, 1.0);
                float _2773 = fract(52.98291778564453125 * fract(dot(gl_FragCoord.xy, float2(0.067110560834407806396484375, 0.005837149918079376220703125)))) * 6.283185482025146484375;
                if (draw.shadow.w == 4.0)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = draw.shadow.w == 5.0;
                }
                if (_2756)
                {
                    int _2791 = int(draw.cascadeShadow.data[13].x);
                    if (_2791 < 2)
                    {
                        _2755 = 1.0;
                        break;
                    }
                    float4x4 _3152 = transpose(float4x4(draw.cascadeShadow.data[0], draw.cascadeShadow.data[1], draw.cascadeShadow.data[2], draw.cascadeShadow.data[3]));
                    float4x4 _3156 = transpose(float4x4(draw.cascadeShadow.data[4], draw.cascadeShadow.data[5], draw.cascadeShadow.data[6], draw.cascadeShadow.data[7]));
                    float4x4 _3160 = transpose(float4x4(draw.cascadeShadow.data[8], draw.cascadeShadow.data[9], draw.cascadeShadow.data[10], draw.cascadeShadow.data[11]));
                    float _2822 = 1.0 - _2771;
                    float3 _2826 = in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (0.0599999986588954925537109375 + (0.10999999940395355224609375 * _2822)));
                    _2757 = 0;
                    for (;;)
                    {
                        if (!(_2757 < 3))
                        {
                            _2758 = -1;
                            _2759 = 0.0;
                            break;
                        }
                        if (_2757 >= _2791)
                        {
                            _2758 = -1;
                            _2759 = 0.0;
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
                        float4 _2851 = float4(_2826, 1.0) * _2761;
                        float _2853 = _2851.w;
                        float3 _2855 = _2851.xyz / float3(_2853);
                        if (_2853 > 0.0)
                        {
                            _2756 = abs(_2855.x) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2756 = false;
                        }
                        if (_2756)
                        {
                            _2762 = abs(_2855.y) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2762 = false;
                        }
                        if (_2762)
                        {
                            _2763 = _2855.z >= 0.0;
                        }
                        else
                        {
                            _2763 = false;
                        }
                        if (_2763)
                        {
                            _2764 = _2855.z <= 1.0;
                        }
                        else
                        {
                            _2764 = false;
                        }
                        if (_2764)
                        {
                            _2758 = _2757;
                            _2759 = precise::max(abs(_2855.x), abs(_2855.y));
                            break;
                        }
                        _2757++;
                        continue;
                    }
                    if (_2758 < 0)
                    {
                        _2755 = 1.0;
                        break;
                    }
                    float _2905 = draw.cascadeShadow.data[14].z / float(_2791);
                    float _2910 = draw.cascadeShadow.data[13].y * (1.0 + (1.35000002384185791015625 * _2822));
                    bool _2914 = _2758 == 0;
                    if (_2914)
                    {
                        _2760 = 1.0;
                    }
                    else
                    {
                        if (_2758 == 1)
                        {
                            _2760 = 1.85000002384185791015625;
                        }
                        else
                        {
                            _2760 = 3.0;
                        }
                    }
                    float _2924 = 0.054999999701976776123046875 + (0.0949999988079071044921875 * _2822);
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
                    float4 _2944 = float4(draw.cascadeShadow.data[14].x + (float(_2758) * _2905), draw.cascadeShadow.data[14].y, _2905, draw.cascadeShadow.data[14].w);
                    float _2946 = _2910 * _2760;
                    do
                    {
                        float4 _3174 = float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (_2924 * _2760)), 1.0) * _2761;
                        float _3176 = _3174.w;
                        float3 _3178 = _3174.xyz / float3(_3176);
                        if (_3176 <= 0.0)
                        {
                            _3163 = true;
                        }
                        else
                        {
                            _3163 = any(abs(_3178.xy) > float2(0.99500000476837158203125));
                        }
                        if (_3163)
                        {
                            _3163 = true;
                        }
                        else
                        {
                            _3163 = _3178.z < 0.0;
                        }
                        if (_3163)
                        {
                            _3163 = true;
                        }
                        else
                        {
                            _3163 = _3178.z > 1.0;
                        }
                        if (_3163)
                        {
                            _3162 = 1.0;
                            break;
                        }
                        uint2 _3324 = uint2(shadowImage.get_width(), shadowImage.get_height());
                        float2 _3331 = float2(float(_3324.x), float(_3324.y));
                        float2 _3204 = _2944.zw * _3331;
                        float2 _3209 = ((_3178.xy * float2(0.5, -0.5)) + float2(0.5)) * _3204;
                        int _3164 = 0;
                        float _3166 = 0.0;
                        int _3165 = 0;
                        for (;;)
                        {
                            if (!(_3164 < 8))
                            {
                                break;
                            }
                            float _3334 = float(_3164);
                            float _3340 = (_3334 * 2.3999631404876708984375) + _2773;
                            float2 _3230 = _2944.xy + (fast::clamp(_3209 + ((float2(cos(_3340), sin(_3340)) * sqrt((_3334 + 0.5) * 0.125)) * 5.5), float2(0.5), _3204 - float2(0.5)) / _3331);
                            float _3232 = _3230.y;
                            _3230.y = mix(_3232, 1.0 - _3232, draw.options.z);
                            float _3347 = dot(shadowImage.sample(shadowImageSmplr, _3230, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                            _3162 = 1.0;
                            break;
                        }
                        float _3264 = _3178.z;
                        float _3269 = fast::clamp(1.14999997615814208984375 + (precise::max(_3264 - (_3166 / float(_3165)), 0.0) * (130.0 / _2760)), 1.14999997615814208984375, 7.5);
                        _3164 = 0;
                        float _3168 = 0.0;
                        for (;;)
                        {
                            if (!(_3164 < 16))
                            {
                                break;
                            }
                            float _3350 = float(_3164);
                            float _3356 = (_3350 * 2.3999631404876708984375) + _2773;
                            float2 _3287 = _2944.xy + (fast::clamp(_3209 + ((float2(cos(_3356), sin(_3356)) * sqrt((_3350 + 0.5) * 0.0625)) * _3269), float2(0.5), _3204 - float2(0.5)) / _3331);
                            float _3289 = _3287.y;
                            _3287.y = mix(_3289, 1.0 - _3289, draw.options.z);
                            if ((_3264 - _2946) > dot(shadowImage.sample(shadowImageSmplr, _3287, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                            {
                                _3166 = 1.0;
                            }
                            else
                            {
                                _3166 = 0.0;
                            }
                            _3164++;
                            _3168 += _3166;
                            continue;
                        }
                        _3162 = 1.0 - (draw.cascadeShadow.data[13].z * (_3168 * 0.0625));
                        break;
                    } while(false);
                    if (draw.cascadeShadow.data[12].w > 0.0)
                    {
                        _2756 = (_2758 + 1) < _2791;
                    }
                    else
                    {
                        _2756 = false;
                    }
                    if (_2756)
                    {
                        float _2965 = smoothstep(1.0 - draw.cascadeShadow.data[12].w, 1.0, _2759);
                        if (_2965 > 0.0)
                        {
                            int _2969 = _2758 + 1;
                            bool _2970 = _2969 == 1;
                            if (_2970)
                            {
                                _2765 = 1.85000002384185791015625;
                            }
                            else
                            {
                                _2765 = 3.0;
                            }
                            if (_2970)
                            {
                                _2766 = _3156;
                            }
                            else
                            {
                                _2766 = _3160;
                            }
                            float4 _2984 = float4(draw.cascadeShadow.data[14].x + (float(_2969) * _2905), draw.cascadeShadow.data[14].y, _2905, draw.cascadeShadow.data[14].w);
                            float _2986 = _2910 * _2765;
                            do
                            {
                                float4 _3377 = float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (_2924 * _2765)), 1.0) * _2766;
                                float _3379 = _3377.w;
                                float3 _3381 = _3377.xyz / float3(_3379);
                                if (_3379 <= 0.0)
                                {
                                    _3366 = true;
                                }
                                else
                                {
                                    _3366 = any(abs(_3381.xy) > float2(0.99500000476837158203125));
                                }
                                if (_3366)
                                {
                                    _3366 = true;
                                }
                                else
                                {
                                    _3366 = _3381.z < 0.0;
                                }
                                if (_3366)
                                {
                                    _3366 = true;
                                }
                                else
                                {
                                    _3366 = _3381.z > 1.0;
                                }
                                if (_3366)
                                {
                                    _3365 = 1.0;
                                    break;
                                }
                                uint2 _3527 = uint2(shadowImage.get_width(), shadowImage.get_height());
                                float2 _3534 = float2(float(_3527.x), float(_3527.y));
                                float2 _3407 = _2984.zw * _3534;
                                float2 _3412 = ((_3381.xy * float2(0.5, -0.5)) + float2(0.5)) * _3407;
                                int _3367 = 0;
                                float _3369 = 0.0;
                                int _3368 = 0;
                                for (;;)
                                {
                                    if (!(_3367 < 8))
                                    {
                                        break;
                                    }
                                    float _3537 = float(_3367);
                                    float _3543 = (_3537 * 2.3999631404876708984375) + _2773;
                                    float2 _3433 = _2984.xy + (fast::clamp(_3412 + ((float2(cos(_3543), sin(_3543)) * sqrt((_3537 + 0.5) * 0.125)) * 5.5), float2(0.5), _3407 - float2(0.5)) / _3534);
                                    float _3435 = _3433.y;
                                    _3433.y = mix(_3435, 1.0 - _3435, draw.options.z);
                                    float _3550 = dot(shadowImage.sample(shadowImageSmplr, _3433, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                                    _3365 = 1.0;
                                    break;
                                }
                                float _3467 = _3381.z;
                                float _3472 = fast::clamp(1.14999997615814208984375 + (precise::max(_3467 - (_3369 / float(_3368)), 0.0) * (130.0 / _2765)), 1.14999997615814208984375, 7.5);
                                _3367 = 0;
                                float _3371 = 0.0;
                                for (;;)
                                {
                                    if (!(_3367 < 16))
                                    {
                                        break;
                                    }
                                    float _3553 = float(_3367);
                                    float _3559 = (_3553 * 2.3999631404876708984375) + _2773;
                                    float2 _3490 = _2984.xy + (fast::clamp(_3412 + ((float2(cos(_3559), sin(_3559)) * sqrt((_3553 + 0.5) * 0.0625)) * _3472), float2(0.5), _3407 - float2(0.5)) / _3534);
                                    float _3492 = _3490.y;
                                    _3490.y = mix(_3492, 1.0 - _3492, draw.options.z);
                                    if ((_3467 - _2986) > dot(shadowImage.sample(shadowImageSmplr, _3490, level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                                    {
                                        _3369 = 1.0;
                                    }
                                    else
                                    {
                                        _3369 = 0.0;
                                    }
                                    _3367++;
                                    _3371 += _3369;
                                    continue;
                                }
                                _3365 = 1.0 - (draw.cascadeShadow.data[13].z * (_3371 * 0.0625));
                                break;
                            } while(false);
                            _2755 = mix(_3162, _3365, _2965);
                            break;
                        }
                    }
                    _2755 = _3162;
                    break;
                }
                if (draw.shadow.w == 1.0)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = draw.shadow.w == 3.0;
                }
                if (!_2756)
                {
                    _2755 = 1.0;
                    break;
                }
                float _3008 = 1.0 - _2771;
                float _3017 = draw.shadow.x * (1.0 + (1.35000002384185791015625 * _3008));
                float4 _3021 = draw.shadowView * float4(in.input_worldPosition + (float3(0.0, 1.0, 0.0) * (0.054999999701976776123046875 + (0.0949999988079071044921875 * _3008))), 1.0);
                float _3023 = _3021.w;
                float3 _3025 = _3021.xyz / float3(_3023);
                if (_3023 <= 0.0)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = any(abs(_3025.xy) > float2(0.99500000476837158203125));
                }
                if (_2756)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = _3025.z < 0.0;
                }
                if (_2756)
                {
                    _2756 = true;
                }
                else
                {
                    _2756 = _3025.z > 1.0;
                }
                if (_2756)
                {
                    _2755 = 1.0;
                    break;
                }
                float2 _3572 = (_3025.xy * float2(0.5, -0.5)) + float2(0.5);
                if (draw.options.z > 0.0)
                {
                    _3567 = float2(_3572.x, 1.0 - _3572.y);
                }
                else
                {
                    _3567 = _3572;
                }
                uint2 _3591 = uint2(shadowImage.get_width(), shadowImage.get_height());
                float2 _3053 = float2(1.0) / float2(float(_3591.x), float(_3591.y));
                _2757 = 0;
                _2759 = 0.0;
                _2758 = 0;
                for (;;)
                {
                    if (!(_2757 < 8))
                    {
                        break;
                    }
                    float _3601 = float(_2757);
                    float _3607 = (_3601 * 2.3999631404876708984375) + _2773;
                    float _3614 = dot(shadowImage.sample(shadowImageSmplr, fast::clamp(_3567 + (((float2(cos(_3607), sin(_3607)) * sqrt((_3601 + 0.5) * 0.125)) * 6.5) * _3053), float2(0.001000000047497451305389404296875), float2(0.999000012874603271484375)), level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                    _2755 = 1.0;
                    break;
                }
                float _3092 = _3025.z;
                float _3101 = fast::clamp(1.25 + (precise::max(_3092 - (_2759 / float(_2758)), 0.0) * 140.0), 1.25, 8.5);
                _2757 = 0;
                _2760 = 0.0;
                for (;;)
                {
                    if (!(_2757 < 16))
                    {
                        break;
                    }
                    float _3617 = float(_2757);
                    float _3623 = (_3617 * 2.3999631404876708984375) + _2773;
                    if ((_3092 - _3017) > dot(shadowImage.sample(shadowImageSmplr, fast::clamp(_3567 + (((float2(cos(_3623), sin(_3623)) * sqrt((_3617 + 0.5) * 0.0625)) * _3101) * _3053), float2(0.001000000047497451305389404296875), float2(0.999000012874603271484375)), level(0.0)).xyz, float3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                    {
                        _2759 = 1.0;
                    }
                    else
                    {
                        _2759 = 0.0;
                    }
                    _2757++;
                    _2760 += _2759;
                    continue;
                }
                _2755 = 1.0 - (draw.shadow.y * (_2760 * 0.0625));
                break;
            } while(false);
            vis = _2755;
            break;
        }
        i++;
        continue;
    }
    float _1762 = precise::max(dot(N, sunDir), 0.0);
    float _1787 = fast::clamp(in.input_vertexColor.x + (precise::max(sweFoam, 0.0) * 0.75), 0.0, 1.0);
    float3 waterCol = ((mix((deepCol * mix(float3(1.0), float3(0.36000001430511474609375, 0.5299999713897705078125, 0.810000002384185791015625) * (0.7200000286102294921875 + (mix(mix(fract(_2489.x * _2489.y), fract(_2502.x * _2502.y), _2476), mix(fract(_2515.x * _2515.y), fract(_2528.x * _2528.y), _2476), _2468.y) * 0.5099999904632568359375)), float3(_634))) * mix(float3(1.0), float3(0.23999999463558197021484375, 0.4799999892711639404296875, 0.589999973773956298828125), float3(in.input_vertexColor.w)), draw.tint.xyz, exp(float3(1.17999994754791259765625, 0.4600000083446502685546875, 0.2800000011920928955078125) * _594) * (1.0 - (0.839999973773956298828125 * _624))) + ((((((draw.tint.xyz * 0.85000002384185791015625) + float3(0.25, 0.4799999892711639404296875, 0.519999980926513671875)) * causticVal) * _601) * (1.0 - (0.87999999523162841796875 * _624))) * 1.14999997615814208984375)) * (draw.environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625 + (0.579999983310699462890625 * _1762))) * vis))) + (((mix(draw.tint.xyz, float3(0.180000007152557373046875, 0.86000001430511474609375, 0.819999992847442626953125), float3(0.449999988079071044921875)) * sunRad) * ((powr(fast::clamp(dot(_496, (N * 0.550000011920928955078125) - sunDir), 0.0, 1.0), 3.0) * (0.300000011920928955078125 + (0.699999988079071044921875 * _1787))) * vis)) * 0.62000000476837158203125);
    float fresnel = 0.02500000037252902984619140625 + (0.97500002384185791015625 * powr(1.0 - precise::max(dot(N, _496), 0.0), 4.5));
    float4 _sampled_1 = base.sample(baseSmplr, fast::clamp((gl_FragCoord.xy * draw.sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625), float2(0.00200000009499490261077880859375), float2(0.99800002574920654296875)));
    float reflAlpha;
    if (parameters.reflectionStrength > 0.0)
    {
        reflAlpha = fast::clamp(_sampled_1.w, 0.0, 1.0);
    }
    else
    {
        reflAlpha = 0.0;
    }
    float3 skyFallback = (draw.environment.data[0].xyz * float3(0.2599999904632568359375, 0.62000000476837158203125, 0.959999978542327880859375)) + (sunRad * float3(0.0280000008642673492431640625, 0.09399999678134918212890625, 0.1500000059604644775390625));
    float3 reflRgb;
    if (reflAlpha > 0.004999999888241291046142578125)
    {
        reflRgb = _sampled_1.xyz / float3(reflAlpha);
    }
    else
    {
        reflRgb = skyFallback;
    }
    float reflected = reflAlpha * mix(1.0, 0.2199999988079071044921875, _634);
    float _1908 = precise::max(dot(N, fast::normalize(sunDir + _496)), 0.0);
    float2 _1930 = (in.input_worldPosition.xz * 2.099999904632568359375) + (windDir * (parameters.windAndTime.w * 0.319999992847442626953125));
    float2 _3640 = floor(_1930);
    float2 _3641 = fract(_1930);
    float2 _3646 = (_3641 * _3641) * (float2(3.0) - (_3641 * 2.0));
    float2 _3662 = fract(_3640 * float2(123.339996337890625, 456.209991455078125));
    float2 _3667 = _3662 + float2(dot(_3662, _3662 + float2(45.31999969482421875)));
    float2 _3675 = fract((_3640 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3680 = _3675 + float2(dot(_3675, _3675 + float2(45.31999969482421875)));
    float2 _3688 = fract((_3640 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3693 = _3688 + float2(dot(_3688, _3688 + float2(45.31999969482421875)));
    float2 _3701 = fract((_3640 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3706 = _3701 + float2(dot(_3701, _3701 + float2(45.31999969482421875)));
    float _3654 = _3646.x;
    float _3658 = mix(mix(fract(_3667.x * _3667.y), fract(_3680.x * _3680.y), _3654), mix(fract(_3693.x * _3693.y), fract(_3706.x * _3706.y), _3654), _3646.y);
    float2 _1937 = (in.input_worldPosition.xz * 5.19999980926513671875) - (windDir * (parameters.windAndTime.w * 0.449999988079071044921875));
    float2 _3713 = floor(_1937);
    float2 _3714 = fract(_1937);
    float2 _3719 = (_3714 * _3714) * (float2(3.0) - (_3714 * 2.0));
    float2 _3735 = fract(_3713 * float2(123.339996337890625, 456.209991455078125));
    float2 _3740 = _3735 + float2(dot(_3735, _3735 + float2(45.31999969482421875)));
    float2 _3748 = fract((_3713 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3753 = _3748 + float2(dot(_3748, _3748 + float2(45.31999969482421875)));
    float2 _3761 = fract((_3713 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3766 = _3761 + float2(dot(_3761, _3761 + float2(45.31999969482421875)));
    float2 _3774 = fract((_3713 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3779 = _3774 + float2(dot(_3774, _3774 + float2(45.31999969482421875)));
    float _3727 = _3719.x;
    float _3731 = mix(mix(fract(_3740.x * _3740.y), fract(_3753.x * _3753.y), _3727), mix(fract(_3766.x * _3766.y), fract(_3779.x * _3779.y), _3727), _3719.y);
    float foamLace = _3658 * (0.449999988079071044921875 + (0.75 * _3731));
    float _1943 = precise::max(parameters.foamDistance, 0.0500000007450580596923828125) * 0.85000002384185791015625;
    float2 _1978 = (in.input_worldPosition.xz * float2(0.3400000035762786865234375, 0.699999988079071044921875)) - ((windDir * parameters.windAndTime.w) * 1.4500000476837158203125);
    float2 _3786 = floor(_1978);
    float2 _3787 = fract(_1978);
    float2 _3792 = (_3787 * _3787) * (float2(3.0) - (_3787 * 2.0));
    float2 _3808 = fract(_3786 * float2(123.339996337890625, 456.209991455078125));
    float2 _3813 = _3808 + float2(dot(_3808, _3808 + float2(45.31999969482421875)));
    float2 _3821 = fract((_3786 + float2(1.0, 0.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3826 = _3821 + float2(dot(_3821, _3821 + float2(45.31999969482421875)));
    float2 _3834 = fract((_3786 + float2(0.0, 1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3839 = _3834 + float2(dot(_3834, _3834 + float2(45.31999969482421875)));
    float2 _3847 = fract((_3786 + float2(1.0)) * float2(123.339996337890625, 456.209991455078125));
    float2 _3852 = _3847 + float2(dot(_3847, _3847 + float2(45.31999969482421875)));
    float _3800 = _3792.x;
    float _2016 = precise::max(precise::max((((1.0 - _624) * (1.0 - smoothstep(0.0, _1943, _587))) * smoothstep(0.300000011920928955078125, 0.699999988079071044921875, _3658 + ((1.0 - (_587 / precise::max(_1943, 0.0500000007450580596923828125))) * 0.449999988079071044921875))) * 0.800000011920928955078125, (hullContactFoam * smoothstep(0.23999999463558197021484375, 0.680000007152557373046875, foamLace + 0.2599999904632568359375)) * 0.4799999892711639404296875), precise::max(smoothstep(0.1599999964237213134765625, 0.7400000095367431640625, sweFoam_1 * (0.550000011920928955078125 + (0.949999988079071044921875 * foamLace))) * 0.680000007152557373046875, precise::max(smoothstep(0.7200000286102294921875 - (0.310000002384185791015625 * in.input_vertexColor.z), 1.019999980926513671875 - (0.2599999904632568359375 * in.input_vertexColor.z), _1787 + (foamLace * 0.2199999988079071044921875)) * 0.519999980926513671875, (smoothstep(0.660000026226043701171875, 1.019999980926513671875, _1787 + (foamLace * 0.2899999916553497314453125)) * in.input_vertexColor.w) * (0.4799999892711639404296875 + (0.569999992847442626953125 * _3731))) * (1.0 - ((in.input_vertexColor.w * (0.790000021457672119140625 - (0.560000002384185791015625 * (in.input_vertexColor.w * smoothstep(0.680000007152557373046875, 0.959999978542327880859375, _1787))))) * (1.0 - smoothstep(0.319999992847442626953125, 0.7599999904632568359375, mix(mix(fract(_3813.x * _3813.y), fract(_3826.x * _3826.y), _3800), mix(fract(_3839.x * _3839.y), fract(_3852.x * _3852.y), _3800), _3792.y) + (foamLace * 0.3300000131130218505859375)))))));
    float _2017 = fast::clamp(_2016, 0.0, 0.87999999523162841796875);
    float _2037 = fast::clamp((mix(mix(0.36000001430511474609375, 0.14000000059604644775390625, _624), 0.9700000286102294921875, absorb) + (_2017 * 0.680000007152557373046875)) + (fresnel * 0.2800000011920928955078125), 0.0, 1.0);
    float3 _3869 = in.input_worldPosition - draw.environment.data[2].xyz;
    float _3873 = length(_3869);
    float _3881 = (draw.environment.data[1].w * _3873) * exp(fast::clamp((-(in.input_worldPosition.y - draw.environment.data[3].x)) * draw.environment.data[2].w, -20.0, 20.0));
    float3 _3884 = _3869 / float3(precise::max(_3873, 9.9999999747524270787835121154785e-07));
    _3919 = false;
    float3 _3920;
    do
    {
        if (draw.environment.data[3].y <= 0.0)
        {
            _3919 = true;
            _3920 = draw.environment.data[1].xyz;
            break;
        }
        int _3921 = 0;
        float3 _3922;
        for (;;)
        {
            bool _3939_ladder_break = false;
            do
            {
                if (!(_3921 < int(draw.environment.data[0].w)))
                {
                    _3939_ladder_break = true;
                    break;
                }
                int _3950 = 2 * _3921;
                int _3951 = 4 + _3950;
                if (draw.environment.data[_3951].w != 0.0)
                {
                    break;
                }
                if (length(draw.environment.data[22].xyz) > 0.0)
                {
                    _3922 = draw.environment.data[22].xyz;
                }
                else
                {
                    _3922 = draw.environment.data[_3951].xyz;
                }
                float _3974 = draw.environment.data[3].z * draw.environment.data[3].z;
                _3919 = true;
                _3920 = draw.environment.data[1].xyz + ((draw.environment.data[5 + _3950].xyz * draw.environment.data[3].y) * ((1.0 - _3974) / powr(precise::max((1.0 + _3974) - ((2.0 * draw.environment.data[3].z) * dot(_3884, fast::normalize(_3922))), 9.9999997473787516355514526367188e-05), 1.5)));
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
        _3920 = draw.environment.data[1].xyz;
        break;
    } while(false);
    float _3910 = (draw.environment.data[20].w * length(in.input_worldPosition - draw.environment.data[2].xyz)) * exp(fast::clamp((-(in.input_worldPosition.y - draw.environment.data[21].x)) * draw.environment.data[21].y, -20.0, 20.0));
    float3 _2203 = mix(mix(mix(mix(waterCol, mix(skyFallback, reflRgb, float3(reflected)) * mix(float3(1.0), float3(0.23999999463558197021484375, 0.64999997615814208984375, 0.939999997615814208984375), float3(_634 * (1.0 - smoothstep(0.660000026226043701171875, 1.0, fresnel)))), float3(fast::clamp((mix(0.034000001847743988037109375, 0.12999999523162841796875, reflected) + (fresnel * precise::max(0.319999992847442626953125, parameters.reflectionStrength))) * smoothstep(0.02999999932944774627685546875, 0.319999992847442626953125, _587), 0.0, 0.839999973773956298828125))) + (sunRad * (((powr(_1908, 220.0) * 3.2000000476837158203125) + (powr(_1908, 36.0) * 0.2800000011920928955078125)) * vis)), float3(0.949999988079071044921875, 0.980000019073486328125, 1.0) * (draw.environment.data[0].xyz + ((sunRad * (0.680000007152557373046875 + (0.23999999463558197021484375 * _1762))) * vis)), float3(_2017)), _3920, float3(1.0 - exp((-_3881) * _3881))), draw.environment.data[20].xyz, float3(1.0 - exp((-_3910) * _3910))) * _2037;
    out.entryPointParam_oceanWaterFragment = float4(_2203, _2037);
    return out;
}

