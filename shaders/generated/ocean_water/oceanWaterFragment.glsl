#version 330

struct _Array_std140_matrix_float_4_4_32
{
    mat4 data[32];
};

struct _Array_std140_vector_float_4_23
{
    vec4 data[23];
};

struct _Array_std140_matrix_float_4_4_128
{
    mat4 data[128];
};

struct _Array_std140_vector_float_4_6
{
    vec4 data[6];
};

struct _Array_std140_vector_float_4_8
{
    vec4 data[8];
};

struct _Array_std140_vector_float_4_48
{
    vec4 data[48];
};

struct _Array_std140_vector_float_4_15
{
    vec4 data[15];
};

struct _Array_std140_vector_float_4_2
{
    vec4 data[2];
};

layout(std140) uniform garnet_block2
{
    layout(row_major) mat4 viewProjection;
    layout(row_major) _Array_std140_matrix_float_4_4_32 models;
    vec4 tint;
    vec4 material;
    vec4 attributes;
    vec4 uvU;
    vec4 uvV;
    _Array_std140_vector_float_4_23 environment;
    vec4 options;
    layout(row_major) mat4 shadowView;
    vec4 shadow;
    layout(row_major) _Array_std140_matrix_float_4_4_128 joints;
    vec4 physical;
    vec4 emission;
    vec4 mapFlags;
    _Array_std140_vector_float_4_6 diffuseProbe;
    _Array_std140_vector_float_4_8 spotCones;
    _Array_std140_vector_float_4_48 boundShadow;
    vec4 outline;
    vec4 clipPlane;
    layout(row_major) mat4 inverseViewProjection;
    vec4 sceneDepthParams;
    _Array_std140_vector_float_4_15 cascadeShadow;
    _Array_std140_vector_float_4_2 sceneEnv;
    vec4 lightmap;
    vec4 lightmapRect;
    layout(row_major) mat4 previousViewProjection;
    layout(row_major) mat4 previousModel;
    vec4 probeBoundsMin;
    vec4 probeBoundsMax;
    vec4 probeGrid;
    vec4 clusterParams;
    vec4 reflectionBoundsMin;
    vec4 reflectionBoundsMax;
    vec4 reflectionOrigin;
    _Array_std140_vector_float_4_2 morphWeights;
    vec4 morphParams;
    vec4 clusterGridParams;
    vec4 clusterDepthParams;
    vec4 clusterViewZ;
    vec4 instanceParams;
} draw;

layout(std140) uniform garnet_block9
{
    float waveScale;
    float foamDistance;
    float reflectionStrength;
    float clarity;
    vec4 sweRegion;
    vec4 swellParams;
    vec4 shoreFocus;
    vec4 shelf;
    vec4 otherShelf;
    vec4 windAndTime;
    vec4 boatInvRow0;
    vec4 boatInvRow1;
    vec4 boatInvRow2;
    vec4 boatHull;
} parameters;

uniform sampler2D garnet_sampler4;
uniform sampler2D garnet_sampler8;
uniform sampler2D garnet_sampler5;
uniform sampler2D garnet_sampler1;
uniform sampler2D garnet_sampler0;

in vec3 garnet_varying0;
in vec3 garnet_varying1;
in vec4 garnet_varying3;
layout(location = 0) out vec4 entryPointParam_oceanWaterFragment;

mat4 spvWorkaroundRowMajor(mat4 wrap) { return wrap; }

void main()
{
    bool _3806 = false;
    if ((dot(draw.clipPlane.xyz, garnet_varying0) + draw.clipPlane.w) < 0.0)
    {
        discard;
    }
    bool _7;
    float hullContactFoam;
    if (parameters.boatHull.w > 0.5)
    {
        vec4 wp4 = vec4(garnet_varying0, 1.0);
        float _160 = dot(parameters.boatInvRow0, wp4);
        float _164 = dot(parameters.boatInvRow1, wp4);
        float _171 = max(parameters.boatHull.x, 0.5);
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
            float _201 = clamp(_179 / _171, 0.0, 1.0);
            float canoeHalfW = max(parameters.boatHull.y, 0.100000001490116119384765625) * pow(max(1.0 - (_201 * _201), 0.0), 0.4199999868869781494140625);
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
            hullContactFoam = (1.0 - smoothstep(0.0, 0.23999999463558197021484375, max(abs(_160) - canoeHalfW, max(_179 - _171, 0.0)))) * smoothstep(-0.25, 0.1599999964237213134765625, _164);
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
    float _247 = max(parameters.waveScale, 0.20000000298023223876953125);
    vec3 N;
    if (length(garnet_varying1) > 9.9999997473787516355514526367188e-05)
    {
        N = normalize(garnet_varying1);
    }
    else
    {
        N = vec3(0.0, 1.0, 0.0);
    }
    vec2 windDir;
    if (length(parameters.windAndTime.xy) > 9.9999997473787516355514526367188e-05)
    {
        windDir = normalize(parameters.windAndTime.xy);
    }
    else
    {
        windDir = vec2(0.75, 0.660000026226043701171875);
    }
    vec2 _289 = ((garnet_varying0.xz * 0.64999997615814208984375) * _247) + (windDir * ((parameters.windAndTime.w * 0.4799999892711639404296875) * clamp(parameters.windAndTime.z, 0.20000000298023223876953125, 2.5)));
    vec2 _2204 = floor(_289);
    vec2 _2205 = fract(_289);
    vec2 _2210 = (_2205 * _2205) * (vec2(3.0) - (_2205 * 2.0));
    vec2 _2226 = fract(_2204 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2231 = _2226 + vec2(dot(_2226, _2226 + vec2(45.31999969482421875)));
    vec2 _2239 = fract((_2204 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2244 = _2239 + vec2(dot(_2239, _2239 + vec2(45.31999969482421875)));
    vec2 _2252 = fract((_2204 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2257 = _2252 + vec2(dot(_2252, _2252 + vec2(45.31999969482421875)));
    vec2 _2265 = fract((_2204 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2270 = _2265 + vec2(dot(_2265, _2265 + vec2(45.31999969482421875)));
    float _2218 = _2210.x;
    float r1 = (mix(mix(fract(_2231.x * _2231.y), fract(_2244.x * _2244.y), _2218), mix(fract(_2257.x * _2257.y), fract(_2270.x * _2270.y), _2218), _2210.y) * 2.0) - 1.0;
    vec2 _353 = ((garnet_varying0.xz * 1.4500000476837158203125) * _247) - (vec2(windDir.y, -windDir.x) * (parameters.windAndTime.w * 0.62000000476837158203125));
    vec2 _2277 = floor(_353);
    vec2 _2278 = fract(_353);
    vec2 _2283 = (_2278 * _2278) * (vec2(3.0) - (_2278 * 2.0));
    vec2 _2299 = fract(_2277 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2304 = _2299 + vec2(dot(_2299, _2299 + vec2(45.31999969482421875)));
    vec2 _2312 = fract((_2277 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2317 = _2312 + vec2(dot(_2312, _2312 + vec2(45.31999969482421875)));
    vec2 _2325 = fract((_2277 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2330 = _2325 + vec2(dot(_2325, _2325 + vec2(45.31999969482421875)));
    vec2 _2338 = fract((_2277 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2343 = _2338 + vec2(dot(_2338, _2338 + vec2(45.31999969482421875)));
    float _2291 = _2283.x;
    float r2 = (mix(mix(fract(_2304.x * _2304.y), fract(_2317.x * _2317.y), _2291), mix(fract(_2330.x * _2330.y), fract(_2343.x * _2343.y), _2291), _2283.y) * 2.0) - 1.0;
    vec3 _385 = N;
    vec3 _387 = normalize(_385 + vec3((((r1 * 0.04500000178813934326171875) + (r2 * 0.0320000015199184417724609375)) + (sin((_247 * ((garnet_varying0.x * 1.89999997615814208984375) + (garnet_varying0.z * 1.2999999523162841796875))) + (parameters.windAndTime.w * 2.2000000476837158203125)) * 0.0089999996125698089599609375)) * _247, 0.0, ((r2 * 0.04500000178813934326171875) - (r1 * 0.0320000015199184417724609375)) * _247));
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
    vec2 sweUV;
    if (_7)
    {
        vec2 sweUV_1 = (garnet_varying0.xz - parameters.sweRegion.xy) / vec2(parameters.sweRegion.z);
        vec2 _413 = min(sweUV_1, vec2(1.0) - sweUV_1);
        float _417 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, min(_413.x, _413.y));
        if (_417 > 0.001000000047497451305389404296875)
        {
            vec4 _sampled = textureLod(garnet_sampler4, clamp(sweUV_1, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0);
            vec2 sweGrad = (((_sampled.yz * 2.0) - vec2(1.0)) * 0.920000016689300537109375) * _417;
            N = normalize(vec3(_387.x + sweGrad.x, max(_387.y, 0.2199999988079071044921875), _387.z + sweGrad.y));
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
        sweUV = vec2(0.5);
        N = _387;
        sweFoam = 0.0;
        sweFoam_1 = 0.0;
    }
    vec3 _496 = normalize(draw.environment.data[2].xyz - garnet_varying0);
    float _2356;
    do
    {
        uvec2 _2412 = uvec2(textureSize(garnet_sampler8, 0));
        vec4 _2403 = texelFetch(garnet_sampler8, ivec3(clamp(ivec2(floor(gl_FragCoord.xy)), ivec2(0), ivec2(vec2(float(_2412.x), float(_2412.y))) - ivec2(1)), 0).xy, 0);
        float _2405 = _2403.x;
        if (_2405 >= 1.0)
        {
            _2356 = 1000000.0;
            break;
        }
        vec2 _2371 = ((gl_FragCoord.xy * draw.sceneDepthParams.xy) * 2.0) - vec2(1.0);
        _2371.y = _2371.y * draw.sceneDepthParams.w;
        vec4 _2381 = vec4(_2371, _2405, 1.0) * spvWorkaroundRowMajor(draw.inverseViewProjection);
        _2356 = length((_2381.xyz / vec3(_2381.w)) - garnet_varying0);
        break;
    } while(false);
    float _587 = max(_2356, 0.0);
    float _594 = -(_587 / max(parameters.clarity, 0.25));
    float _601 = exp(_594);
    float absorb = 1.0 - _601;
    vec3 deepCol;
    if (length(draw.emission.xyz) > 0.001000000047497451305389404296875)
    {
        deepCol = draw.emission.xyz;
    }
    else
    {
        deepCol = draw.tint.xyz * 0.20000000298023223876953125;
    }
    float _624 = smoothstep(0.00999999977648258209228515625, 0.10999999940395355224609375, garnet_varying3.z);
    float _632 = max(_624, smoothstep(0.319999992847442626953125, 0.949999988079071044921875, garnet_varying3.y) * absorb);
    vec2 _639 = (garnet_varying0.xz * 0.06599999964237213134765625) - (windDir * (parameters.windAndTime.w * 0.07999999821186065673828125));
    vec2 _2422 = floor(_639);
    vec2 _2423 = fract(_639);
    vec2 _2428 = (_2423 * _2423) * (vec2(3.0) - (_2423 * 2.0));
    vec2 _2444 = fract(_2422 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2449 = _2444 + vec2(dot(_2444, _2444 + vec2(45.31999969482421875)));
    vec2 _2457 = fract((_2422 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2462 = _2457 + vec2(dot(_2457, _2457 + vec2(45.31999969482421875)));
    vec2 _2470 = fract((_2422 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2475 = _2470 + vec2(dot(_2470, _2470 + vec2(45.31999969482421875)));
    vec2 _2483 = fract((_2422 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2488 = _2483 + vec2(dot(_2483, _2483 + vec2(45.31999969482421875)));
    float _2436 = _2428.x;
    vec2 _665 = (garnet_varying0.xz * 0.920000016689300537109375) + vec2(parameters.windAndTime.w * 0.3400000035762786865234375, parameters.windAndTime.w * 0.20999999344348907470703125);
    vec2 _2495 = floor(_665);
    vec2 _2496 = fract(_665);
    vec2 _2501 = (_2496 * _2496) * (vec2(3.0) - (_2496 * 2.0));
    vec2 _2517 = fract(_2495 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2522 = _2517 + vec2(dot(_2517, _2517 + vec2(45.31999969482421875)));
    vec2 _2530 = fract((_2495 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2535 = _2530 + vec2(dot(_2530, _2530 + vec2(45.31999969482421875)));
    vec2 _2543 = fract((_2495 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2548 = _2543 + vec2(dot(_2543, _2543 + vec2(45.31999969482421875)));
    vec2 _2556 = fract((_2495 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2561 = _2556 + vec2(dot(_2556, _2556 + vec2(45.31999969482421875)));
    float _2509 = _2501.x;
    vec2 _675 = (garnet_varying0.xz * 1.37999999523162841796875) - vec2(parameters.windAndTime.w * 0.2700000107288360595703125, parameters.windAndTime.w * (-0.310000002384185791015625));
    vec2 _2568 = floor(_675);
    vec2 _2569 = fract(_675);
    vec2 _2574 = (_2569 * _2569) * (vec2(3.0) - (_2569 * 2.0));
    vec2 _2590 = fract(_2568 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2595 = _2590 + vec2(dot(_2590, _2590 + vec2(45.31999969482421875)));
    vec2 _2603 = fract((_2568 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2608 = _2603 + vec2(dot(_2603, _2603 + vec2(45.31999969482421875)));
    vec2 _2616 = fract((_2568 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2621 = _2616 + vec2(dot(_2616, _2616 + vec2(45.31999969482421875)));
    vec2 _2629 = fract((_2568 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2634 = _2629 + vec2(dot(_2629, _2629 + vec2(45.31999969482421875)));
    float _2582 = _2574.x;
    float _678 = pow(mix(mix(fract(_2522.x * _2522.y), fract(_2535.x * _2535.y), _2509), mix(fract(_2548.x * _2548.y), fract(_2561.x * _2561.y), _2509), _2501.y) * mix(mix(fract(_2595.x * _2595.y), fract(_2608.x * _2608.y), _2582), mix(fract(_2621.x * _2621.y), fract(_2634.x * _2634.y), _2582), _2574.y), 1.4500000476837158203125);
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
        causticVal = mix(_678, (max((textureLod(garnet_sampler5, clamp(sweUV, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0).x * 3.2000000476837158203125) - 0.64999997615814208984375, 0.0) * 0.949999988079071044921875) + (_678 * 0.25), sweHeight);
    }
    else
    {
        causticVal = _678;
    }
    vec3 sunDir = normalize(vec3(0.4000000059604644775390625, 0.800000011920928955078125, 0.4000000059604644775390625));
    vec3 sunRad = vec3(1.0);
    int _2646 = int(draw.environment.data[0].w);
    int i = 0;
    float vis;
    vec3 _2657;
    float _2658;
    float _2715;
    bool _2716;
    int _2717;
    int _2718;
    float _2719;
    float _2720;
    mat4 _2721;
    bool _2722;
    bool _2723;
    bool _2724;
    float _2725;
    mat4 _2726;
    float _3122;
    bool _3123;
    float _3325;
    bool _3326;
    vec2 _3527;
    for (;;)
    {
        if (!(i < 8))
        {
            vis = 1.0;
            break;
        }
        if (i >= _2646)
        {
            vis = 1.0;
            break;
        }
        if (draw.environment.data[4 + (2 * i)].w == 0.0)
        {
            int _2661 = 2 * i;
            int _2662 = 4 + _2661;
            bool _2667 = draw.environment.data[_2662].w > 0.0;
            if (_2667)
            {
                _2657 = draw.environment.data[_2662].xyz - garnet_varying0;
            }
            else
            {
                _2657 = draw.environment.data[_2662].xyz;
            }
            float _2676 = max(length(_2657), 9.9999999747524270787835121154785e-07);
            sunDir = _2657 / vec3(_2676);
            if (_2667)
            {
                _2658 = max(1.0 - (_2676 / draw.environment.data[_2662].w), 0.0);
            }
            else
            {
                _2658 = 1.0;
            }
            if (dot(draw.spotCones.data[i].xyz, draw.spotCones.data[i].xyz) > 0.0)
            {
                _2658 *= smoothstep(draw.spotCones.data[i].w, draw.environment.data[5 + _2661].w, dot(-sunDir, draw.spotCones.data[i].xyz));
            }
            sunRad = (draw.environment.data[5 + _2661].xyz * _2658) * _2658;
            do
            {
                float _2731 = clamp(sunDir.y, 0.0, 1.0);
                float _2733 = fract(52.98291778564453125 * fract(dot(gl_FragCoord.xy, vec2(0.067110560834407806396484375, 0.005837149918079376220703125)))) * 6.283185482025146484375;
                if (draw.shadow.w == 4.0)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = draw.shadow.w == 5.0;
                }
                if (_2716)
                {
                    int _2751 = int(draw.cascadeShadow.data[13].x);
                    if (_2751 < 2)
                    {
                        _2715 = 1.0;
                        break;
                    }
                    mat4 _3112 = transpose(mat4(draw.cascadeShadow.data[0], draw.cascadeShadow.data[1], draw.cascadeShadow.data[2], draw.cascadeShadow.data[3]));
                    mat4 _3116 = transpose(mat4(draw.cascadeShadow.data[4], draw.cascadeShadow.data[5], draw.cascadeShadow.data[6], draw.cascadeShadow.data[7]));
                    mat4 _3120 = transpose(mat4(draw.cascadeShadow.data[8], draw.cascadeShadow.data[9], draw.cascadeShadow.data[10], draw.cascadeShadow.data[11]));
                    float _2782 = 1.0 - _2731;
                    vec3 _2786 = garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (0.0599999986588954925537109375 + (0.10999999940395355224609375 * _2782)));
                    _2717 = 0;
                    for (;;)
                    {
                        if (!(_2717 < 3))
                        {
                            _2718 = -1;
                            _2719 = 0.0;
                            break;
                        }
                        if (_2717 >= _2751)
                        {
                            _2718 = -1;
                            _2719 = 0.0;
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
                        vec4 _2811 = vec4(_2786, 1.0) * _2721;
                        float _2813 = _2811.w;
                        vec3 _2815 = _2811.xyz / vec3(_2813);
                        if (_2813 > 0.0)
                        {
                            _2716 = abs(_2815.x) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2716 = false;
                        }
                        if (_2716)
                        {
                            _2722 = abs(_2815.y) <= 0.9900000095367431640625;
                        }
                        else
                        {
                            _2722 = false;
                        }
                        if (_2722)
                        {
                            _2723 = _2815.z >= 0.0;
                        }
                        else
                        {
                            _2723 = false;
                        }
                        if (_2723)
                        {
                            _2724 = _2815.z <= 1.0;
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
                        _2715 = 1.0;
                        break;
                    }
                    float _2865 = draw.cascadeShadow.data[14].z / float(_2751);
                    float _2870 = draw.cascadeShadow.data[13].y * (1.0 + (1.35000002384185791015625 * _2782));
                    bool _2874 = _2718 == 0;
                    if (_2874)
                    {
                        _2720 = 1.0;
                    }
                    else
                    {
                        if (_2718 == 1)
                        {
                            _2720 = 1.85000002384185791015625;
                        }
                        else
                        {
                            _2720 = 3.0;
                        }
                    }
                    float _2884 = 0.054999999701976776123046875 + (0.0949999988079071044921875 * _2782);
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
                    vec4 _2904 = vec4(draw.cascadeShadow.data[14].x + (float(_2718) * _2865), draw.cascadeShadow.data[14].y, _2865, draw.cascadeShadow.data[14].w);
                    float _2906 = _2870 * _2720;
                    do
                    {
                        vec4 _3134 = vec4(garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (_2884 * _2720)), 1.0) * _2721;
                        float _3136 = _3134.w;
                        vec3 _3138 = _3134.xyz / vec3(_3136);
                        if (_3136 <= 0.0)
                        {
                            _3123 = true;
                        }
                        else
                        {
                            _3123 = any(greaterThan(abs(_3138.xy), vec2(0.99500000476837158203125)));
                        }
                        if (_3123)
                        {
                            _3123 = true;
                        }
                        else
                        {
                            _3123 = _3138.z < 0.0;
                        }
                        if (_3123)
                        {
                            _3123 = true;
                        }
                        else
                        {
                            _3123 = _3138.z > 1.0;
                        }
                        if (_3123)
                        {
                            _3122 = 1.0;
                            break;
                        }
                        uvec2 _3284 = uvec2(textureSize(garnet_sampler1, 0));
                        vec2 _3291 = vec2(float(_3284.x), float(_3284.y));
                        vec2 _3164 = _2904.zw * _3291;
                        vec2 _3169 = ((_3138.xy * vec2(0.5, -0.5)) + vec2(0.5)) * _3164;
                        int _3124 = 0;
                        float _3126 = 0.0;
                        int _3125 = 0;
                        for (;;)
                        {
                            if (!(_3124 < 8))
                            {
                                break;
                            }
                            float _3294 = float(_3124);
                            float _3300 = (_3294 * 2.3999631404876708984375) + _2733;
                            vec2 _3190 = _2904.xy + (clamp(_3169 + ((vec2(cos(_3300), sin(_3300)) * sqrt((_3294 + 0.5) * 0.125)) * 5.5), vec2(0.5), _3164 - vec2(0.5)) / _3291);
                            float _3192 = _3190.y;
                            _3190.y = mix(_3192, 1.0 - _3192, draw.options.z);
                            float _3307 = dot(textureLod(garnet_sampler1, _3190, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                            _3122 = 1.0;
                            break;
                        }
                        float _3224 = _3138.z;
                        float _3229 = clamp(1.14999997615814208984375 + (max(_3224 - (_3126 / float(_3125)), 0.0) * (130.0 / _2720)), 1.14999997615814208984375, 7.5);
                        _3124 = 0;
                        float _3128 = 0.0;
                        for (;;)
                        {
                            if (!(_3124 < 16))
                            {
                                break;
                            }
                            float _3310 = float(_3124);
                            float _3316 = (_3310 * 2.3999631404876708984375) + _2733;
                            vec2 _3247 = _2904.xy + (clamp(_3169 + ((vec2(cos(_3316), sin(_3316)) * sqrt((_3310 + 0.5) * 0.0625)) * _3229), vec2(0.5), _3164 - vec2(0.5)) / _3291);
                            float _3249 = _3247.y;
                            _3247.y = mix(_3249, 1.0 - _3249, draw.options.z);
                            if ((_3224 - _2906) > dot(textureLod(garnet_sampler1, _3247, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                            {
                                _3126 = 1.0;
                            }
                            else
                            {
                                _3126 = 0.0;
                            }
                            _3124++;
                            _3128 += _3126;
                            continue;
                        }
                        _3122 = 1.0 - (draw.cascadeShadow.data[13].z * (_3128 * 0.0625));
                        break;
                    } while(false);
                    if (draw.cascadeShadow.data[12].w > 0.0)
                    {
                        _2716 = (_2718 + 1) < _2751;
                    }
                    else
                    {
                        _2716 = false;
                    }
                    if (_2716)
                    {
                        float _2925 = smoothstep(1.0 - draw.cascadeShadow.data[12].w, 1.0, _2719);
                        if (_2925 > 0.0)
                        {
                            int _2929 = _2718 + 1;
                            bool _2930 = _2929 == 1;
                            if (_2930)
                            {
                                _2725 = 1.85000002384185791015625;
                            }
                            else
                            {
                                _2725 = 3.0;
                            }
                            if (_2930)
                            {
                                _2726 = _3116;
                            }
                            else
                            {
                                _2726 = _3120;
                            }
                            vec4 _2944 = vec4(draw.cascadeShadow.data[14].x + (float(_2929) * _2865), draw.cascadeShadow.data[14].y, _2865, draw.cascadeShadow.data[14].w);
                            float _2946 = _2870 * _2725;
                            do
                            {
                                vec4 _3337 = vec4(garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (_2884 * _2725)), 1.0) * _2726;
                                float _3339 = _3337.w;
                                vec3 _3341 = _3337.xyz / vec3(_3339);
                                if (_3339 <= 0.0)
                                {
                                    _3326 = true;
                                }
                                else
                                {
                                    _3326 = any(greaterThan(abs(_3341.xy), vec2(0.99500000476837158203125)));
                                }
                                if (_3326)
                                {
                                    _3326 = true;
                                }
                                else
                                {
                                    _3326 = _3341.z < 0.0;
                                }
                                if (_3326)
                                {
                                    _3326 = true;
                                }
                                else
                                {
                                    _3326 = _3341.z > 1.0;
                                }
                                if (_3326)
                                {
                                    _3325 = 1.0;
                                    break;
                                }
                                uvec2 _3487 = uvec2(textureSize(garnet_sampler1, 0));
                                vec2 _3494 = vec2(float(_3487.x), float(_3487.y));
                                vec2 _3367 = _2944.zw * _3494;
                                vec2 _3372 = ((_3341.xy * vec2(0.5, -0.5)) + vec2(0.5)) * _3367;
                                int _3327 = 0;
                                float _3329 = 0.0;
                                int _3328 = 0;
                                for (;;)
                                {
                                    if (!(_3327 < 8))
                                    {
                                        break;
                                    }
                                    float _3497 = float(_3327);
                                    float _3503 = (_3497 * 2.3999631404876708984375) + _2733;
                                    vec2 _3393 = _2944.xy + (clamp(_3372 + ((vec2(cos(_3503), sin(_3503)) * sqrt((_3497 + 0.5) * 0.125)) * 5.5), vec2(0.5), _3367 - vec2(0.5)) / _3494);
                                    float _3395 = _3393.y;
                                    _3393.y = mix(_3395, 1.0 - _3395, draw.options.z);
                                    float _3510 = dot(textureLod(garnet_sampler1, _3393, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                                    _3325 = 1.0;
                                    break;
                                }
                                float _3427 = _3341.z;
                                float _3432 = clamp(1.14999997615814208984375 + (max(_3427 - (_3329 / float(_3328)), 0.0) * (130.0 / _2725)), 1.14999997615814208984375, 7.5);
                                _3327 = 0;
                                float _3331 = 0.0;
                                for (;;)
                                {
                                    if (!(_3327 < 16))
                                    {
                                        break;
                                    }
                                    float _3513 = float(_3327);
                                    float _3519 = (_3513 * 2.3999631404876708984375) + _2733;
                                    vec2 _3450 = _2944.xy + (clamp(_3372 + ((vec2(cos(_3519), sin(_3519)) * sqrt((_3513 + 0.5) * 0.0625)) * _3432), vec2(0.5), _3367 - vec2(0.5)) / _3494);
                                    float _3452 = _3450.y;
                                    _3450.y = mix(_3452, 1.0 - _3452, draw.options.z);
                                    if ((_3427 - _2946) > dot(textureLod(garnet_sampler1, _3450, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                                    {
                                        _3329 = 1.0;
                                    }
                                    else
                                    {
                                        _3329 = 0.0;
                                    }
                                    _3327++;
                                    _3331 += _3329;
                                    continue;
                                }
                                _3325 = 1.0 - (draw.cascadeShadow.data[13].z * (_3331 * 0.0625));
                                break;
                            } while(false);
                            _2715 = mix(_3122, _3325, _2925);
                            break;
                        }
                    }
                    _2715 = _3122;
                    break;
                }
                if (draw.shadow.w == 1.0)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = draw.shadow.w == 3.0;
                }
                if (!_2716)
                {
                    _2715 = 1.0;
                    break;
                }
                float _2968 = 1.0 - _2731;
                float _2977 = draw.shadow.x * (1.0 + (1.35000002384185791015625 * _2968));
                vec4 _2981 = vec4(garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (0.054999999701976776123046875 + (0.0949999988079071044921875 * _2968))), 1.0) * spvWorkaroundRowMajor(draw.shadowView);
                float _2983 = _2981.w;
                vec3 _2985 = _2981.xyz / vec3(_2983);
                if (_2983 <= 0.0)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = any(greaterThan(abs(_2985.xy), vec2(0.99500000476837158203125)));
                }
                if (_2716)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = _2985.z < 0.0;
                }
                if (_2716)
                {
                    _2716 = true;
                }
                else
                {
                    _2716 = _2985.z > 1.0;
                }
                if (_2716)
                {
                    _2715 = 1.0;
                    break;
                }
                vec2 _3532 = (_2985.xy * vec2(0.5, -0.5)) + vec2(0.5);
                if (draw.options.z > 0.0)
                {
                    _3527 = vec2(_3532.x, 1.0 - _3532.y);
                }
                else
                {
                    _3527 = _3532;
                }
                uvec2 _3551 = uvec2(textureSize(garnet_sampler1, 0));
                vec2 _3013 = vec2(1.0) / vec2(float(_3551.x), float(_3551.y));
                _2717 = 0;
                _2719 = 0.0;
                _2718 = 0;
                for (;;)
                {
                    if (!(_2717 < 8))
                    {
                        break;
                    }
                    float _3561 = float(_2717);
                    float _3567 = (_3561 * 2.3999631404876708984375) + _2733;
                    float _3574 = dot(textureLod(garnet_sampler1, clamp(_3527 + (((vec2(cos(_3567), sin(_3567)) * sqrt((_3561 + 0.5) * 0.125)) * 6.5) * _3013), vec2(0.001000000047497451305389404296875), vec2(0.999000012874603271484375)), 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                    _2715 = 1.0;
                    break;
                }
                float _3052 = _2985.z;
                float _3061 = clamp(1.25 + (max(_3052 - (_2719 / float(_2718)), 0.0) * 140.0), 1.25, 8.5);
                _2717 = 0;
                _2720 = 0.0;
                for (;;)
                {
                    if (!(_2717 < 16))
                    {
                        break;
                    }
                    float _3577 = float(_2717);
                    float _3583 = (_3577 * 2.3999631404876708984375) + _2733;
                    if ((_3052 - _2977) > dot(textureLod(garnet_sampler1, clamp(_3527 + (((vec2(cos(_3583), sin(_3583)) * sqrt((_3577 + 0.5) * 0.0625)) * _3061) * _3013), vec2(0.001000000047497451305389404296875), vec2(0.999000012874603271484375)), 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
                    {
                        _2719 = 1.0;
                    }
                    else
                    {
                        _2719 = 0.0;
                    }
                    _2717++;
                    _2720 += _2719;
                    continue;
                }
                _2715 = 1.0 - (draw.shadow.y * (_2720 * 0.0625));
                break;
            } while(false);
            vis = _2715;
            break;
        }
        i++;
        continue;
    }
    float _1755 = max(dot(N, sunDir), 0.0);
    float _1780 = clamp(garnet_varying3.x + (max(sweFoam, 0.0) * 0.75), 0.0, 1.0);
    vec3 waterCol = ((mix(deepCol * mix(vec3(1.0), vec3(0.36000001430511474609375, 0.5299999713897705078125, 0.810000002384185791015625) * (0.7200000286102294921875 + (mix(mix(fract(_2449.x * _2449.y), fract(_2462.x * _2462.y), _2436), mix(fract(_2475.x * _2475.y), fract(_2488.x * _2488.y), _2436), _2428.y) * 0.5099999904632568359375)), vec3(_632)), draw.tint.xyz, exp(vec3(1.17999994754791259765625, 0.4600000083446502685546875, 0.2800000011920928955078125) * _594) * (1.0 - (0.839999973773956298828125 * _624))) + ((((((draw.tint.xyz * 0.85000002384185791015625) + vec3(0.25, 0.4799999892711639404296875, 0.519999980926513671875)) * causticVal) * _601) * (1.0 - (0.87999999523162841796875 * _624))) * 1.14999997615814208984375)) * (draw.environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625 + (0.579999983310699462890625 * _1755))) * vis))) + (((mix(draw.tint.xyz, vec3(0.180000007152557373046875, 0.86000001430511474609375, 0.819999992847442626953125), vec3(0.449999988079071044921875)) * sunRad) * ((pow(clamp(dot(_496, (N * 0.550000011920928955078125) - sunDir), 0.0, 1.0), 3.0) * (0.300000011920928955078125 + (0.699999988079071044921875 * _1780))) * vis)) * 0.62000000476837158203125);
    float fresnel = 0.02500000037252902984619140625 + (0.97500002384185791015625 * pow(1.0 - max(dot(N, _496), 0.0), 4.5));
    vec4 _sampled_1 = texture(garnet_sampler0, clamp((gl_FragCoord.xy * draw.sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625), vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)));
    float reflAlpha;
    if (parameters.reflectionStrength > 0.0)
    {
        reflAlpha = clamp(_sampled_1.w, 0.0, 1.0);
    }
    else
    {
        reflAlpha = 0.0;
    }
    vec3 skyFallback = (draw.environment.data[0].xyz * vec3(0.2599999904632568359375, 0.62000000476837158203125, 0.959999978542327880859375)) + (sunRad * vec3(0.0280000008642673492431640625, 0.09399999678134918212890625, 0.1500000059604644775390625));
    vec3 reflRgb;
    if (reflAlpha > 0.004999999888241291046142578125)
    {
        reflRgb = _sampled_1.xyz / vec3(reflAlpha);
    }
    else
    {
        reflRgb = skyFallback;
    }
    float reflected = reflAlpha * mix(1.0, 0.2199999988079071044921875, _632);
    float _1901 = max(dot(N, normalize(sunDir + _496)), 0.0);
    vec2 _1923 = (garnet_varying0.xz * 2.099999904632568359375) + (windDir * (parameters.windAndTime.w * 0.319999992847442626953125));
    vec2 _3600 = floor(_1923);
    vec2 _3601 = fract(_1923);
    vec2 _3606 = (_3601 * _3601) * (vec2(3.0) - (_3601 * 2.0));
    vec2 _3622 = fract(_3600 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3627 = _3622 + vec2(dot(_3622, _3622 + vec2(45.31999969482421875)));
    vec2 _3635 = fract((_3600 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3640 = _3635 + vec2(dot(_3635, _3635 + vec2(45.31999969482421875)));
    vec2 _3648 = fract((_3600 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3653 = _3648 + vec2(dot(_3648, _3648 + vec2(45.31999969482421875)));
    vec2 _3661 = fract((_3600 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3666 = _3661 + vec2(dot(_3661, _3661 + vec2(45.31999969482421875)));
    float _3614 = _3606.x;
    float _3618 = mix(mix(fract(_3627.x * _3627.y), fract(_3640.x * _3640.y), _3614), mix(fract(_3653.x * _3653.y), fract(_3666.x * _3666.y), _3614), _3606.y);
    vec2 _1930 = (garnet_varying0.xz * 5.19999980926513671875) - (windDir * (parameters.windAndTime.w * 0.449999988079071044921875));
    vec2 _3673 = floor(_1930);
    vec2 _3674 = fract(_1930);
    vec2 _3679 = (_3674 * _3674) * (vec2(3.0) - (_3674 * 2.0));
    vec2 _3695 = fract(_3673 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3700 = _3695 + vec2(dot(_3695, _3695 + vec2(45.31999969482421875)));
    vec2 _3708 = fract((_3673 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3713 = _3708 + vec2(dot(_3708, _3708 + vec2(45.31999969482421875)));
    vec2 _3721 = fract((_3673 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3726 = _3721 + vec2(dot(_3721, _3721 + vec2(45.31999969482421875)));
    vec2 _3734 = fract((_3673 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3739 = _3734 + vec2(dot(_3734, _3734 + vec2(45.31999969482421875)));
    float _3687 = _3679.x;
    float foamLace = _3618 * (0.449999988079071044921875 + (0.75 * mix(mix(fract(_3700.x * _3700.y), fract(_3713.x * _3713.y), _3687), mix(fract(_3726.x * _3726.y), fract(_3739.x * _3739.y), _3687), _3679.y)));
    float _1936 = max(parameters.foamDistance, 0.0500000007450580596923828125) * 0.85000002384185791015625;
    float _1977 = clamp(max(max((((1.0 - _624) * (1.0 - smoothstep(0.0, _1936, _587))) * smoothstep(0.300000011920928955078125, 0.699999988079071044921875, _3618 + ((1.0 - (_587 / max(_1936, 0.0500000007450580596923828125))) * 0.449999988079071044921875))) * 0.800000011920928955078125, (hullContactFoam * smoothstep(0.23999999463558197021484375, 0.680000007152557373046875, foamLace + 0.2599999904632568359375)) * 0.4799999892711639404296875), max(smoothstep(0.1599999964237213134765625, 0.7400000095367431640625, sweFoam_1 * (0.550000011920928955078125 + (0.949999988079071044921875 * foamLace))) * 0.680000007152557373046875, smoothstep(0.7200000286102294921875 - (0.310000002384185791015625 * garnet_varying3.z), 1.019999980926513671875 - (0.2599999904632568359375 * garnet_varying3.z), _1780 + (foamLace * 0.2199999988079071044921875)) * 0.519999980926513671875)), 0.0, 0.87999999523162841796875);
    float _1997 = clamp((mix(mix(0.36000001430511474609375, 0.14000000059604644775390625, _624), 0.9700000286102294921875, absorb) + (_1977 * 0.680000007152557373046875)) + (fresnel * 0.2800000011920928955078125), 0.0, 1.0);
    vec3 _3756 = garnet_varying0 - draw.environment.data[2].xyz;
    float _3760 = length(_3756);
    float _3768 = (draw.environment.data[1].w * _3760) * exp(clamp((-(garnet_varying0.y - draw.environment.data[3].x)) * draw.environment.data[2].w, -20.0, 20.0));
    vec3 _3771 = _3756 / vec3(max(_3760, 9.9999999747524270787835121154785e-07));
    _3806 = false;
    vec3 _3807;
    do
    {
        if (draw.environment.data[3].y <= 0.0)
        {
            _3806 = true;
            _3807 = draw.environment.data[1].xyz;
            break;
        }
        int _3808 = 0;
        vec3 _3809;
        for (;;)
        {
            bool _3826_ladder_break = false;
            do
            {
                if (!(_3808 < int(draw.environment.data[0].w)))
                {
                    _3826_ladder_break = true;
                    break;
                }
                int _3837 = 2 * _3808;
                int _3838 = 4 + _3837;
                if (draw.environment.data[_3838].w != 0.0)
                {
                    break;
                }
                if (length(draw.environment.data[22].xyz) > 0.0)
                {
                    _3809 = draw.environment.data[22].xyz;
                }
                else
                {
                    _3809 = draw.environment.data[_3838].xyz;
                }
                float _3861 = draw.environment.data[3].z * draw.environment.data[3].z;
                _3806 = true;
                _3807 = draw.environment.data[1].xyz + ((draw.environment.data[5 + _3837].xyz * draw.environment.data[3].y) * ((1.0 - _3861) / pow(max((1.0 + _3861) - ((2.0 * draw.environment.data[3].z) * dot(_3771, normalize(_3809))), 9.9999997473787516355514526367188e-05), 1.5)));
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
        _3807 = draw.environment.data[1].xyz;
        break;
    } while(false);
    float _3797 = (draw.environment.data[20].w * length(garnet_varying0 - draw.environment.data[2].xyz)) * exp(clamp((-(garnet_varying0.y - draw.environment.data[21].x)) * draw.environment.data[21].y, -20.0, 20.0));
    vec3 _2163 = mix(mix(mix(mix(waterCol, mix(skyFallback, reflRgb, vec3(reflected)) * mix(vec3(1.0), vec3(0.23999999463558197021484375, 0.64999997615814208984375, 0.939999997615814208984375), vec3(_632 * (1.0 - smoothstep(0.660000026226043701171875, 1.0, fresnel)))), vec3(clamp((mix(0.034000001847743988037109375, 0.12999999523162841796875, reflected) + (fresnel * max(0.319999992847442626953125, parameters.reflectionStrength))) * smoothstep(0.02999999932944774627685546875, 0.319999992847442626953125, _587), 0.0, 0.839999973773956298828125))) + (sunRad * (((pow(_1901, 220.0) * 3.2000000476837158203125) + (pow(_1901, 36.0) * 0.2800000011920928955078125)) * vis)), vec3(0.949999988079071044921875, 0.980000019073486328125, 1.0) * (draw.environment.data[0].xyz + ((sunRad * (0.680000007152557373046875 + (0.23999999463558197021484375 * _1755))) * vis)), vec3(_1977)), _3807, vec3(1.0 - exp((-_3768) * _3768))), draw.environment.data[20].xyz, vec3(1.0 - exp((-_3797) * _3797))) * _1997;
    entryPointParam_oceanWaterFragment = vec4(_2163, _1997);
}

