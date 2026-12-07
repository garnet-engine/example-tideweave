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
    bool _3664 = false;
    if ((dot(draw.clipPlane.xyz, garnet_varying0) + draw.clipPlane.w) < 0.0)
    {
        discard;
    }
    bool _7;
    float hullContactFoam;
    if (parameters.boatHull.w > 0.5)
    {
        vec4 wp4 = vec4(garnet_varying0, 1.0);
        float _155 = dot(parameters.boatInvRow0, wp4);
        float _159 = dot(parameters.boatInvRow1, wp4);
        float _166 = max(parameters.boatHull.x, 0.5);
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
            float _196 = clamp(_174 / _166, 0.0, 1.0);
            float canoeHalfW = max(parameters.boatHull.y, 0.100000001490116119384765625) * pow(max(1.0 - (_196 * _196), 0.0), 0.4199999868869781494140625);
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
            hullContactFoam = (1.0 - smoothstep(0.0, 0.1599999964237213134765625, max(abs(_155) - canoeHalfW, max(_174 - _166, 0.0)))) * smoothstep(-0.20000000298023223876953125, 0.180000007152557373046875, _159);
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
    float _242 = max(parameters.waveScale, 0.20000000298023223876953125);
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
    vec2 _284 = ((garnet_varying0.xz * 0.64999997615814208984375) * _242) + (windDir * ((parameters.windAndTime.w * 0.4799999892711639404296875) * clamp(parameters.windAndTime.z, 0.20000000298023223876953125, 2.5)));
    vec2 _2135 = floor(_284);
    vec2 _2136 = fract(_284);
    vec2 _2141 = (_2136 * _2136) * (vec2(3.0) - (_2136 * 2.0));
    vec2 _2157 = fract(_2135 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2162 = _2157 + vec2(dot(_2157, _2157 + vec2(45.31999969482421875)));
    vec2 _2170 = fract((_2135 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2175 = _2170 + vec2(dot(_2170, _2170 + vec2(45.31999969482421875)));
    vec2 _2183 = fract((_2135 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2188 = _2183 + vec2(dot(_2183, _2183 + vec2(45.31999969482421875)));
    vec2 _2196 = fract((_2135 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2201 = _2196 + vec2(dot(_2196, _2196 + vec2(45.31999969482421875)));
    float _2149 = _2141.x;
    float r1 = (mix(mix(fract(_2162.x * _2162.y), fract(_2175.x * _2175.y), _2149), mix(fract(_2188.x * _2188.y), fract(_2201.x * _2201.y), _2149), _2141.y) * 2.0) - 1.0;
    vec2 _348 = ((garnet_varying0.xz * 1.4500000476837158203125) * _242) - (vec2(windDir.y, -windDir.x) * (parameters.windAndTime.w * 0.62000000476837158203125));
    vec2 _2208 = floor(_348);
    vec2 _2209 = fract(_348);
    vec2 _2214 = (_2209 * _2209) * (vec2(3.0) - (_2209 * 2.0));
    vec2 _2230 = fract(_2208 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2235 = _2230 + vec2(dot(_2230, _2230 + vec2(45.31999969482421875)));
    vec2 _2243 = fract((_2208 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2248 = _2243 + vec2(dot(_2243, _2243 + vec2(45.31999969482421875)));
    vec2 _2256 = fract((_2208 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2261 = _2256 + vec2(dot(_2256, _2256 + vec2(45.31999969482421875)));
    vec2 _2269 = fract((_2208 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2274 = _2269 + vec2(dot(_2269, _2269 + vec2(45.31999969482421875)));
    float _2222 = _2214.x;
    float r2 = (mix(mix(fract(_2235.x * _2235.y), fract(_2248.x * _2248.y), _2222), mix(fract(_2261.x * _2261.y), fract(_2274.x * _2274.y), _2222), _2214.y) * 2.0) - 1.0;
    vec3 _380 = N;
    vec3 _382 = normalize(_380 + vec3((((r1 * 0.04500000178813934326171875) + (r2 * 0.0320000015199184417724609375)) + (sin((_242 * ((garnet_varying0.x * 1.89999997615814208984375) + (garnet_varying0.z * 1.2999999523162841796875))) + (parameters.windAndTime.w * 2.2000000476837158203125)) * 0.0089999996125698089599609375)) * _242, 0.0, ((r2 * 0.04500000178813934326171875) - (r1 * 0.0320000015199184417724609375)) * _242));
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
        vec2 _408 = min(sweUV_1, vec2(1.0) - sweUV_1);
        float _412 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, min(_408.x, _408.y));
        if (_412 > 0.001000000047497451305389404296875)
        {
            vec4 _sampled = textureLod(garnet_sampler4, clamp(sweUV_1, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0);
            vec2 sweGrad = (((_sampled.yz * 2.0) - vec2(1.0)) * 1.9500000476837158203125) * _412;
            N = normalize(vec3(_382.x + sweGrad.x, max(_382.y, 0.1599999964237213134765625), _382.z + sweGrad.y));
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
        sweUV = vec2(0.5);
        N = _382;
        sweFoam = 0.0;
        sweFoam_1 = 0.0;
    }
    vec3 _489 = normalize(draw.environment.data[2].xyz - garnet_varying0);
    float _2287;
    do
    {
        uvec2 _2343 = uvec2(textureSize(garnet_sampler8, 0));
        vec4 _2334 = texelFetch(garnet_sampler8, ivec3(clamp(ivec2(floor(gl_FragCoord.xy)), ivec2(0), ivec2(vec2(float(_2343.x), float(_2343.y))) - ivec2(1)), 0).xy, 0);
        float _2336 = _2334.x;
        if (_2336 >= 1.0)
        {
            _2287 = 1000000.0;
            break;
        }
        vec2 _2302 = ((gl_FragCoord.xy * draw.sceneDepthParams.xy) * 2.0) - vec2(1.0);
        _2302.y = _2302.y * draw.sceneDepthParams.w;
        vec4 _2312 = vec4(_2302, _2336, 1.0) * spvWorkaroundRowMajor(draw.inverseViewProjection);
        _2287 = length((_2312.xyz / vec3(_2312.w)) - garnet_varying0);
        break;
    } while(false);
    float _580 = max(_2287, 0.0);
    float _587 = -(_580 / max(parameters.clarity, 0.25));
    float _594 = exp(_587);
    vec3 deepCol;
    if (length(draw.emission.xyz) > 0.001000000047497451305389404296875)
    {
        deepCol = draw.emission.xyz;
    }
    else
    {
        deepCol = draw.tint.xyz * 0.20000000298023223876953125;
    }
    vec2 _623 = (garnet_varying0.xz * 0.920000016689300537109375) + vec2(parameters.windAndTime.w * 0.3400000035762786865234375, parameters.windAndTime.w * 0.20999999344348907470703125);
    vec2 _2353 = floor(_623);
    vec2 _2354 = fract(_623);
    vec2 _2359 = (_2354 * _2354) * (vec2(3.0) - (_2354 * 2.0));
    vec2 _2375 = fract(_2353 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2380 = _2375 + vec2(dot(_2375, _2375 + vec2(45.31999969482421875)));
    vec2 _2388 = fract((_2353 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2393 = _2388 + vec2(dot(_2388, _2388 + vec2(45.31999969482421875)));
    vec2 _2401 = fract((_2353 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2406 = _2401 + vec2(dot(_2401, _2401 + vec2(45.31999969482421875)));
    vec2 _2414 = fract((_2353 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2419 = _2414 + vec2(dot(_2414, _2414 + vec2(45.31999969482421875)));
    float _2367 = _2359.x;
    vec2 _633 = (garnet_varying0.xz * 1.37999999523162841796875) - vec2(parameters.windAndTime.w * 0.2700000107288360595703125, parameters.windAndTime.w * (-0.310000002384185791015625));
    vec2 _2426 = floor(_633);
    vec2 _2427 = fract(_633);
    vec2 _2432 = (_2427 * _2427) * (vec2(3.0) - (_2427 * 2.0));
    vec2 _2448 = fract(_2426 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2453 = _2448 + vec2(dot(_2448, _2448 + vec2(45.31999969482421875)));
    vec2 _2461 = fract((_2426 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2466 = _2461 + vec2(dot(_2461, _2461 + vec2(45.31999969482421875)));
    vec2 _2474 = fract((_2426 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2479 = _2474 + vec2(dot(_2474, _2474 + vec2(45.31999969482421875)));
    vec2 _2487 = fract((_2426 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _2492 = _2487 + vec2(dot(_2487, _2487 + vec2(45.31999969482421875)));
    float _2440 = _2432.x;
    float _636 = pow(mix(mix(fract(_2380.x * _2380.y), fract(_2393.x * _2393.y), _2367), mix(fract(_2406.x * _2406.y), fract(_2419.x * _2419.y), _2367), _2359.y) * mix(mix(fract(_2453.x * _2453.y), fract(_2466.x * _2466.y), _2440), mix(fract(_2479.x * _2479.y), fract(_2492.x * _2492.y), _2440), _2432.y), 1.4500000476837158203125);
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
        causticVal = mix(_636, (max((textureLod(garnet_sampler5, clamp(sweUV, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0).x * 3.2000000476837158203125) - 0.64999997615814208984375, 0.0) * 0.949999988079071044921875) + (_636 * 0.25), sweHeight);
    }
    else
    {
        causticVal = _636;
    }
    vec3 _674 = draw.tint.xyz * 0.85000002384185791015625;
    vec3 sunDir = normalize(vec3(0.4000000059604644775390625, 0.800000011920928955078125, 0.4000000059604644775390625));
    vec3 sunRad = vec3(1.0);
    int _2504 = int(draw.environment.data[0].w);
    int i = 0;
    float vis;
    vec3 _2515;
    float _2516;
    float _2573;
    bool _2574;
    int _2575;
    int _2576;
    float _2577;
    float _2578;
    mat4 _2579;
    bool _2580;
    bool _2581;
    bool _2582;
    float _2583;
    mat4 _2584;
    float _2980;
    bool _2981;
    float _3183;
    bool _3184;
    vec2 _3385;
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
                _2515 = draw.environment.data[_2520].xyz - garnet_varying0;
            }
            else
            {
                _2515 = draw.environment.data[_2520].xyz;
            }
            float _2534 = max(length(_2515), 9.9999999747524270787835121154785e-07);
            sunDir = _2515 / vec3(_2534);
            if (_2525)
            {
                _2516 = max(1.0 - (_2534 / draw.environment.data[_2520].w), 0.0);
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
                float _2589 = clamp(sunDir.y, 0.0, 1.0);
                float _2591 = fract(52.98291778564453125 * fract(dot(gl_FragCoord.xy, vec2(0.067110560834407806396484375, 0.005837149918079376220703125)))) * 6.283185482025146484375;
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
                    mat4 _2970 = transpose(mat4(draw.cascadeShadow.data[0], draw.cascadeShadow.data[1], draw.cascadeShadow.data[2], draw.cascadeShadow.data[3]));
                    mat4 _2974 = transpose(mat4(draw.cascadeShadow.data[4], draw.cascadeShadow.data[5], draw.cascadeShadow.data[6], draw.cascadeShadow.data[7]));
                    mat4 _2978 = transpose(mat4(draw.cascadeShadow.data[8], draw.cascadeShadow.data[9], draw.cascadeShadow.data[10], draw.cascadeShadow.data[11]));
                    float _2640 = 1.0 - _2589;
                    vec3 _2644 = garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (0.0599999986588954925537109375 + (0.10999999940395355224609375 * _2640)));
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
                        vec4 _2669 = vec4(_2644, 1.0) * _2579;
                        float _2671 = _2669.w;
                        vec3 _2673 = _2669.xyz / vec3(_2671);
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
                            _2577 = max(abs(_2673.x), abs(_2673.y));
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
                    vec4 _2762 = vec4(draw.cascadeShadow.data[14].x + (float(_2576) * _2723), draw.cascadeShadow.data[14].y, _2723, draw.cascadeShadow.data[14].w);
                    float _2764 = _2728 * _2578;
                    do
                    {
                        vec4 _2992 = vec4(garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (_2742 * _2578)), 1.0) * _2579;
                        float _2994 = _2992.w;
                        vec3 _2996 = _2992.xyz / vec3(_2994);
                        if (_2994 <= 0.0)
                        {
                            _2981 = true;
                        }
                        else
                        {
                            _2981 = any(greaterThan(abs(_2996.xy), vec2(0.99500000476837158203125)));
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
                        uvec2 _3142 = uvec2(textureSize(garnet_sampler1, 0));
                        vec2 _3149 = vec2(float(_3142.x), float(_3142.y));
                        vec2 _3022 = _2762.zw * _3149;
                        vec2 _3027 = ((_2996.xy * vec2(0.5, -0.5)) + vec2(0.5)) * _3022;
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
                            vec2 _3048 = _2762.xy + (clamp(_3027 + ((vec2(cos(_3158), sin(_3158)) * sqrt((_3152 + 0.5) * 0.125)) * 5.5), vec2(0.5), _3022 - vec2(0.5)) / _3149);
                            float _3050 = _3048.y;
                            _3048.y = mix(_3050, 1.0 - _3050, draw.options.z);
                            float _3165 = dot(textureLod(garnet_sampler1, _3048, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                        float _3087 = clamp(1.14999997615814208984375 + (max(_3082 - (_2984 / float(_2983)), 0.0) * (130.0 / _2578)), 1.14999997615814208984375, 7.5);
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
                            vec2 _3105 = _2762.xy + (clamp(_3027 + ((vec2(cos(_3174), sin(_3174)) * sqrt((_3168 + 0.5) * 0.0625)) * _3087), vec2(0.5), _3022 - vec2(0.5)) / _3149);
                            float _3107 = _3105.y;
                            _3105.y = mix(_3107, 1.0 - _3107, draw.options.z);
                            if ((_3082 - _2764) > dot(textureLod(garnet_sampler1, _3105, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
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
                            vec4 _2802 = vec4(draw.cascadeShadow.data[14].x + (float(_2787) * _2723), draw.cascadeShadow.data[14].y, _2723, draw.cascadeShadow.data[14].w);
                            float _2804 = _2728 * _2583;
                            do
                            {
                                vec4 _3195 = vec4(garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (_2742 * _2583)), 1.0) * _2584;
                                float _3197 = _3195.w;
                                vec3 _3199 = _3195.xyz / vec3(_3197);
                                if (_3197 <= 0.0)
                                {
                                    _3184 = true;
                                }
                                else
                                {
                                    _3184 = any(greaterThan(abs(_3199.xy), vec2(0.99500000476837158203125)));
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
                                uvec2 _3345 = uvec2(textureSize(garnet_sampler1, 0));
                                vec2 _3352 = vec2(float(_3345.x), float(_3345.y));
                                vec2 _3225 = _2802.zw * _3352;
                                vec2 _3230 = ((_3199.xy * vec2(0.5, -0.5)) + vec2(0.5)) * _3225;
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
                                    vec2 _3251 = _2802.xy + (clamp(_3230 + ((vec2(cos(_3361), sin(_3361)) * sqrt((_3355 + 0.5) * 0.125)) * 5.5), vec2(0.5), _3225 - vec2(0.5)) / _3352);
                                    float _3253 = _3251.y;
                                    _3251.y = mix(_3253, 1.0 - _3253, draw.options.z);
                                    float _3368 = dot(textureLod(garnet_sampler1, _3251, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                                float _3290 = clamp(1.14999997615814208984375 + (max(_3285 - (_3187 / float(_3186)), 0.0) * (130.0 / _2583)), 1.14999997615814208984375, 7.5);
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
                                    vec2 _3308 = _2802.xy + (clamp(_3230 + ((vec2(cos(_3377), sin(_3377)) * sqrt((_3371 + 0.5) * 0.0625)) * _3290), vec2(0.5), _3225 - vec2(0.5)) / _3352);
                                    float _3310 = _3308.y;
                                    _3308.y = mix(_3310, 1.0 - _3310, draw.options.z);
                                    if ((_3285 - _2804) > dot(textureLod(garnet_sampler1, _3308, 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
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
                vec4 _2839 = vec4(garnet_varying0 + (vec3(0.0, 1.0, 0.0) * (0.054999999701976776123046875 + (0.0949999988079071044921875 * _2826))), 1.0) * spvWorkaroundRowMajor(draw.shadowView);
                float _2841 = _2839.w;
                vec3 _2843 = _2839.xyz / vec3(_2841);
                if (_2841 <= 0.0)
                {
                    _2574 = true;
                }
                else
                {
                    _2574 = any(greaterThan(abs(_2843.xy), vec2(0.99500000476837158203125)));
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
                vec2 _3390 = (_2843.xy * vec2(0.5, -0.5)) + vec2(0.5);
                if (draw.options.z > 0.0)
                {
                    _3385 = vec2(_3390.x, 1.0 - _3390.y);
                }
                else
                {
                    _3385 = _3390;
                }
                uvec2 _3409 = uvec2(textureSize(garnet_sampler1, 0));
                vec2 _2871 = vec2(1.0) / vec2(float(_3409.x), float(_3409.y));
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
                    float _3432 = dot(textureLod(garnet_sampler1, clamp(_3385 + (((vec2(cos(_3425), sin(_3425)) * sqrt((_3419 + 0.5) * 0.125)) * 6.5) * _2871), vec2(0.001000000047497451305389404296875), vec2(0.999000012874603271484375)), 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05));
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
                float _2919 = clamp(1.25 + (max(_2910 - (_2577 / float(_2576)), 0.0) * 140.0), 1.25, 8.5);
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
                    if ((_2910 - _2835) > dot(textureLod(garnet_sampler1, clamp(_3385 + (((vec2(cos(_3441), sin(_3441)) * sqrt((_3435 + 0.5) * 0.0625)) * _2919) * _2871), vec2(0.001000000047497451305389404296875), vec2(0.999000012874603271484375)), 0.0).xyz, vec3(1.0, 0.0039215688593685626983642578125, 1.5378700481960549950599670410156e-05)))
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
    float _1713 = max(dot(N, sunDir), 0.0);
    float _1739 = clamp(garnet_varying3.x + (max(sweFoam, 0.0) * 0.75), 0.0, 1.0);
    float fresnel = 0.02500000037252902984619140625 + (0.97500002384185791015625 * pow(1.0 - max(dot(N, _489), 0.0), 4.5));
    vec4 _sampled_1 = texture(garnet_sampler0, clamp((gl_FragCoord.xy * draw.sceneDepthParams.xy) + (N.xz * 0.0419999994337558746337890625), vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)));
    float _1795 = clamp(_sampled_1.w, 0.0, 1.0);
    vec3 _1803 = mix((draw.environment.data[0].xyz * 1.89999997615814208984375) + vec3(0.14000000059604644775390625, 0.2800000011920928955078125, 0.439999997615814208984375), _674 + (sunRad * 0.4199999868869781494140625), vec3(0.519999980926513671875));
    vec3 reflRgb;
    if (_1795 > 0.004999999888241291046142578125)
    {
        reflRgb = _sampled_1.xyz / vec3(_1795);
    }
    else
    {
        reflRgb = _1803;
    }
    float _1838 = max(dot(N, normalize(sunDir + _489)), 0.0);
    vec3 lit = mix(((mix(deepCol, draw.tint.xyz, exp(vec3(1.17999994754791259765625, 0.4600000083446502685546875, 0.2800000011920928955078125) * _587)) + ((((_674 + vec3(0.25, 0.4799999892711639404296875, 0.519999980926513671875)) * causticVal) * _594) * 1.14999997615814208984375)) * (draw.environment.data[0].xyz + ((sunRad * (0.4199999868869781494140625 + (0.579999983310699462890625 * _1713))) * vis))) + (((mix(draw.tint.xyz, vec3(0.180000007152557373046875, 0.86000001430511474609375, 0.819999992847442626953125), vec3(0.449999988079071044921875)) * sunRad) * ((pow(clamp(dot(_489, (N * 0.550000011920928955078125) - sunDir), 0.0, 1.0), 3.0) * (0.300000011920928955078125 + (0.699999988079071044921875 * _1739))) * vis)) * 0.62000000476837158203125), mix(_1803, reflRgb, vec3(_1795)), vec3(clamp((mix(0.0500000007450580596923828125, 0.2599999904632568359375, _1795) + (fresnel * parameters.reflectionStrength)) * smoothstep(0.02999999932944774627685546875, 0.319999992847442626953125, _580), 0.0, 0.839999973773956298828125))) + (sunRad * (((pow(_1838, 220.0) * 3.2000000476837158203125) + (pow(_1838, 36.0) * 0.2800000011920928955078125)) * vis));
    vec2 _1859 = (garnet_varying0.xz * 2.099999904632568359375) + (windDir * (parameters.windAndTime.w * 0.319999992847442626953125));
    vec2 _3458 = floor(_1859);
    vec2 _3459 = fract(_1859);
    vec2 _3464 = (_3459 * _3459) * (vec2(3.0) - (_3459 * 2.0));
    vec2 _3480 = fract(_3458 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3485 = _3480 + vec2(dot(_3480, _3480 + vec2(45.31999969482421875)));
    vec2 _3493 = fract((_3458 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3498 = _3493 + vec2(dot(_3493, _3493 + vec2(45.31999969482421875)));
    vec2 _3506 = fract((_3458 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3511 = _3506 + vec2(dot(_3506, _3506 + vec2(45.31999969482421875)));
    vec2 _3519 = fract((_3458 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3524 = _3519 + vec2(dot(_3519, _3519 + vec2(45.31999969482421875)));
    float _3472 = _3464.x;
    float _3476 = mix(mix(fract(_3485.x * _3485.y), fract(_3498.x * _3498.y), _3472), mix(fract(_3511.x * _3511.y), fract(_3524.x * _3524.y), _3472), _3464.y);
    vec2 _1866 = (garnet_varying0.xz * 5.19999980926513671875) - (windDir * (parameters.windAndTime.w * 0.449999988079071044921875));
    vec2 _3531 = floor(_1866);
    vec2 _3532 = fract(_1866);
    vec2 _3537 = (_3532 * _3532) * (vec2(3.0) - (_3532 * 2.0));
    vec2 _3553 = fract(_3531 * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3558 = _3553 + vec2(dot(_3553, _3553 + vec2(45.31999969482421875)));
    vec2 _3566 = fract((_3531 + vec2(1.0, 0.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3571 = _3566 + vec2(dot(_3566, _3566 + vec2(45.31999969482421875)));
    vec2 _3579 = fract((_3531 + vec2(0.0, 1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3584 = _3579 + vec2(dot(_3579, _3579 + vec2(45.31999969482421875)));
    vec2 _3592 = fract((_3531 + vec2(1.0)) * vec2(123.339996337890625, 456.209991455078125));
    vec2 _3597 = _3592 + vec2(dot(_3592, _3592 + vec2(45.31999969482421875)));
    float _3545 = _3537.x;
    float foamLace = _3476 * (0.449999988079071044921875 + (0.75 * mix(mix(fract(_3558.x * _3558.y), fract(_3571.x * _3571.y), _3545), mix(fract(_3584.x * _3584.y), fract(_3597.x * _3597.y), _3545), _3537.y)));
    float _1871 = max(parameters.foamDistance, 0.0500000007450580596923828125) * 0.85000002384185791015625;
    float _1906 = clamp(max(max(((1.0 - smoothstep(0.0, _1871, _580)) * smoothstep(0.319999992847442626953125, 0.7200000286102294921875, _3476 + ((1.0 - (_580 / max(_1871, 0.0500000007450580596923828125))) * 0.449999988079071044921875))) * 0.7799999713897705078125, (hullContactFoam * smoothstep(0.300000011920928955078125, 0.7200000286102294921875, foamLace + 0.25)) * 0.37999999523162841796875), max(smoothstep(0.20000000298023223876953125, 0.819999992847442626953125, sweFoam_1 * (0.550000011920928955078125 + (0.949999988079071044921875 * foamLace))) * 0.62000000476837158203125, smoothstep(0.7599999904632568359375, 1.03999996185302734375, _1739 + (foamLace * 0.2199999988079071044921875)) * 0.3400000035762786865234375)), 0.0, 0.85000002384185791015625);
    float _1928 = clamp((mix(0.36000001430511474609375, 0.9700000286102294921875, 1.0 - _594) + (_1906 * 0.680000007152557373046875)) + (fresnel * 0.2800000011920928955078125), 0.0, 1.0);
    vec3 _3614 = garnet_varying0 - draw.environment.data[2].xyz;
    float _3618 = length(_3614);
    float _3626 = (draw.environment.data[1].w * _3618) * exp(clamp((-(garnet_varying0.y - draw.environment.data[3].x)) * draw.environment.data[2].w, -20.0, 20.0));
    vec3 _3629 = _3614 / vec3(max(_3618, 9.9999999747524270787835121154785e-07));
    _3664 = false;
    vec3 _3665;
    do
    {
        if (draw.environment.data[3].y <= 0.0)
        {
            _3664 = true;
            _3665 = draw.environment.data[1].xyz;
            break;
        }
        int _3666 = 0;
        vec3 _3667;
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
                _3665 = draw.environment.data[1].xyz + ((draw.environment.data[5 + _3695].xyz * draw.environment.data[3].y) * ((1.0 - _3719) / pow(max((1.0 + _3719) - ((2.0 * draw.environment.data[3].z) * dot(_3629, normalize(_3667))), 9.9999997473787516355514526367188e-05), 1.5)));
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
    float _3655 = (draw.environment.data[20].w * length(garnet_varying0 - draw.environment.data[2].xyz)) * exp(clamp((-(garnet_varying0.y - draw.environment.data[21].x)) * draw.environment.data[21].y, -20.0, 20.0));
    entryPointParam_oceanWaterFragment = vec4(mix(mix(mix(lit, vec3(0.949999988079071044921875, 0.980000019073486328125, 1.0) * (draw.environment.data[0].xyz + ((sunRad * (0.680000007152557373046875 + (0.23999999463558197021484375 * _1713))) * vis)), vec3(_1906)), _3665, vec3(1.0 - exp((-_3626) * _3626))), draw.environment.data[20].xyz, vec3(1.0 - exp((-_3655) * _3655))) * _1928, _1928);
}

