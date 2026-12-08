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

const vec4 _1077[6] = vec4[](vec4(0.847999989986419677734375, 0.5299999713897705078125, 34.0, 0.3400000035762786865234375), vec4(0.4230000078678131103515625, 0.90600001811981201171875, 22.5, 0.23999999463558197021484375), vec4(-0.545000016689300537109375, 0.8389999866485595703125, 15.0, 0.1599999964237213134765625), vec4(0.939999997615814208984375, -0.34200000762939453125, 10.5, 0.100000001490116119384765625), vec4(-0.865999996662139892578125, 0.5, 7.19999980926513671875, 0.0599999986588954925537109375), vec4(0.259000003337860107421875, -0.966000020503997802734375, 4.80000019073486328125, 0.0350000001490116119384765625));
const float _1133[6] = float[](0.4000000059604644775390625, 1.89999997615814208984375, 3.2999999523162841796875, 0.800000011920928955078125, 2.5, 4.69999980926513671875);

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

uniform sampler2D garnet_sampler13;
uniform sampler2D garnet_sampler4;

layout(location = 0) in vec3 input_position;
layout(location = 1) in vec2 input_uv;
layout(location = 3) in vec4 input_jointIndices;
layout(location = 4) in vec4 input_jointWeights;
layout(location = 6) in vec2 input_uv1;
layout(location = 7) in vec2 input_uv2;
layout(location = 8) in vec2 input_uv3;
layout(location = 9) in vec4 input_tangent;
layout(location = 10) in vec4 input_instanceCol0;
layout(location = 11) in vec4 input_instanceCol1;
layout(location = 12) in vec4 input_instanceCol2;
layout(location = 13) in vec4 input_instanceCol3;
out vec3 garnet_varying0;
out vec3 garnet_varying1;
out vec2 garnet_varying2;
out vec4 garnet_varying3;
out vec3 garnet_varying4;
out vec2 garnet_varying5;
out vec2 garnet_varying6;
out vec2 garnet_varying7;
out vec4 garnet_varying8;
out vec4 garnet_varying9;
out vec4 garnet_varying10;

mat4 spvWorkaroundRowMajor(mat4 wrap) { return wrap; }

void main()
{
    vec2 _2400 = input_uv;
    vec4 _2402 = input_jointIndices;
    vec4 _2403 = input_jointWeights;
    vec2 _2405 = input_uv1;
    vec2 _2406 = input_uv2;
    vec2 _2407 = input_uv3;
    vec4 _2408 = input_tangent;
    vec4 _2409 = input_instanceCol0;
    vec4 _2410 = input_instanceCol1;
    vec4 _2411 = input_instanceCol2;
    vec4 _2412 = input_instanceCol3;
    int _1566 = int(draw.morphParams.x + 0.5);
    vec3 _1541;
    if (_1566 > 0)
    {
        int _1574 = max(int(draw.morphParams.y + 0.5), 1);
        int _1579 = max(int(draw.morphParams.z + 0.5), 1);
        int _1584 = max(int(draw.morphParams.w + 0.5), 1);
        int _1586 = gl_VertexID - _1574 * (gl_VertexID / _1574);
        int _1587 = gl_VertexID / _1574;
        bool _1591 = draw.clusterParams.w > 0.5;
        int _1544 = 0;
        _1541 = input_position;
        int _1545;
        float _2031;
        for (;;)
        {
            bool _1594_ladder_break = false;
            do
            {
                if (!(_1544 < 8))
                {
                    _1594_ladder_break = true;
                    break;
                }
                if (_1544 >= _1566)
                {
                    _1594_ladder_break = true;
                    break;
                }
                do
                {
                    if (_1544 == 0)
                    {
                        _2031 = draw.morphWeights.data[0].x;
                        break;
                    }
                    if (_1544 == 1)
                    {
                        _2031 = draw.morphWeights.data[0].y;
                        break;
                    }
                    if (_1544 == 2)
                    {
                        _2031 = draw.morphWeights.data[0].z;
                        break;
                    }
                    if (_1544 == 3)
                    {
                        _2031 = draw.morphWeights.data[0].w;
                        break;
                    }
                    if (_1544 == 4)
                    {
                        _2031 = draw.morphWeights.data[1].x;
                        break;
                    }
                    if (_1544 == 5)
                    {
                        _2031 = draw.morphWeights.data[1].y;
                        break;
                    }
                    if (_1544 == 6)
                    {
                        _2031 = draw.morphWeights.data[1].z;
                        break;
                    }
                    _2031 = draw.morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2031) < 9.9999999747524270787835121154785e-07)
                {
                    break;
                }
                int _1614 = ((_1544 * 2) * _1579) + _1587;
                if (_1591)
                {
                    _1545 = (_1584 - 1) - _1614;
                }
                else
                {
                    _1545 = _1614;
                }
                _1541 += (texelFetch(garnet_sampler13, ivec2(_1586, _1545), 0).xyz * _2031);
                break;
            } while(false);
            if (_1594_ladder_break)
            {
                break;
            }
            _1544++;
            continue;
        }
    }
    else
    {
        _1541 = input_position;
    }
    mat4 _1549;
    if (draw.instanceParams.x > 0.5)
    {
        _1549 = transpose(mat4(_2409, _2410, _2411, _2412));
    }
    else
    {
        _1549 = spvWorkaroundRowMajor(draw.models.data[uint(gl_InstanceID)]);
    }
    if (draw.attributes.w > 0.0)
    {
        ivec4 _1717 = ivec4(_2402);
        int _1721 = _1717.x;
        int _1735 = _1717.y;
        int _1761 = _1717.z;
        int _1787 = _1717.w;
        _1549 = mat4((((spvWorkaroundRowMajor(draw.joints.data[_1721])[0] * _2403.x) + (spvWorkaroundRowMajor(draw.joints.data[_1735])[0] * _2403.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1761])[0] * _2403.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1787])[0] * _2403.w), (((spvWorkaroundRowMajor(draw.joints.data[_1721])[1] * _2403.x) + (spvWorkaroundRowMajor(draw.joints.data[_1735])[1] * _2403.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1761])[1] * _2403.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1787])[1] * _2403.w), (((spvWorkaroundRowMajor(draw.joints.data[_1721])[2] * _2403.x) + (spvWorkaroundRowMajor(draw.joints.data[_1735])[2] * _2403.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1761])[2] * _2403.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1787])[2] * _2403.w), (((spvWorkaroundRowMajor(draw.joints.data[_1721])[3] * _2403.x) + (spvWorkaroundRowMajor(draw.joints.data[_1735])[3] * _2403.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1761])[3] * _2403.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1787])[3] * _2403.w)) * _1549;
    }
    else
    {
    }
    vec3 _2301 = (vec4(_1541, 1.0) * _1549).xyz;
    vec4 _2309;
    if (draw.probeGrid.w > 0.5)
    {
        _2309 = vec4((vec4(_2408.xyz, 0.0) * _1549).xyz, _2408.w);
    }
    else
    {
        _2309 = vec4(0.0, 0.0, 0.0, 1.0);
    }
    vec2 _1551;
    if (draw.attributes.x > 0.0)
    {
        _1551 = _2400;
    }
    else
    {
        _1551 = vec2(0.0);
    }
    vec2 _2303 = _1551;
    if (draw.attributes.x > 1.5)
    {
        _1551 = _2405;
    }
    else
    {
        _1551 = _2303;
    }
    vec2 _2306 = _1551;
    if (draw.attributes.x > 2.5)
    {
        _1551 = _2406;
    }
    else
    {
        _1551 = _2303;
    }
    vec2 _2307 = _1551;
    if (draw.attributes.x > 3.5)
    {
        _1551 = _2407;
    }
    else
    {
        _1551 = _2303;
    }
    vec2 _2308 = _1551;
    vec3 _2305 = _1541;
    vec3 _2363 = _2301;
    vec2 _2365 = _2303;
    vec3 _2367 = _2305;
    vec2 _2368 = _2306;
    vec2 _2369 = _2307;
    vec2 _2370 = _2308;
    vec4 _2371 = _2309;
    float _2181 = max(parameters.shoreFocus.z, 1.0);
    float _2193 = clamp((length(_2301.xz - parameters.shoreFocus.xy) - _2181) / (max(parameters.shoreFocus.w, _2181 + 1.0) - _2181), 0.0, 1.0);
    float swellAmp = (max(parameters.swellParams.x, 0.0) * max(parameters.waveScale, 0.20000000298023223876953125)) * mix(0.2800000011920928955078125, 1.0, (_2193 * _2193) * (3.0 - (2.0 * _2193)));
    float _1032 = clamp(parameters.swellParams.w, 0.0, 1.5);
    vec3 _2199 = vec3(0.0);
    int _2200 = 0;
    vec3 _2201 = vec3(1.0, 0.0, 0.0);
    vec3 _2202 = vec3(0.0, 0.0, 1.0);
    float _2203 = 0.0;
    for (;;)
    {
        if (!(_2200 < 6))
        {
            break;
        }
        int _2216 = _2200;
        float _2221 = 6.283185482025146484375 / _1077[_2216].z;
        float _2230 = _1077[_2216].w * swellAmp;
        float _2232 = clamp(_1032 * 0.23999999463558197021484375, 0.0, 0.4199999868869781494140625);
        float _2241 = ((_2221 * dot(_1077[_2216].xy, _2301.xz)) - ((_2221 * (sqrt(1.5613100528717041015625 * _1077[_2216].z) * max(parameters.swellParams.y, 0.100000001490116119384765625))) * parameters.windAndTime.w)) + _1133[_2216];
        float _2242 = sin(_2241);
        float _2243 = cos(_2241);
        float _2247 = (_2232 * _2230) * _2243;
        vec3 _2446 = _2199;
        _2446.x = _2446.x + (_1077[_2216].x * _2247);
        _2446.y = _2446.y + (_2230 * _2242);
        _2446.z = _2446.z + (_1077[_2216].y * _2247);
        _2199 = _2446;
        float _2260 = _2221 * _2230;
        float _2261 = -_1077[_2216].x;
        float _2264 = (_2232 * _2260) * _2242;
        float _2266 = _2260 * _2243;
        float _2269 = (_2261 * _1077[_2216].y) * _2264;
        _2200++;
        _2201 += vec3((_2261 * _1077[_2216].x) * _2264, _1077[_2216].x * _2266, _2269);
        _2202 += vec3(_2269, _1077[_2216].y * _2266, ((-_1077[_2216].y) * _1077[_2216].y) * _2264);
        _2203 += (max(_2242, 0.0) * (_2230 * _2221));
        continue;
    }
    vec3 waveNormal = normalize(cross(_2202, _2201));
    vec4 _2299 = vec4(_2199, clamp(_2203 * 1.4500000476837158203125, 0.0, 1.0));
    _2363 += _2299.xyz;
    bool _19;
    if (parameters.sweRegion.w > 0.5)
    {
        _19 = parameters.sweRegion.z > 0.00999999977648258209228515625;
    }
    else
    {
        _19 = false;
    }
    if (_19)
    {
        vec2 sweUV = (_2363.xz - parameters.sweRegion.xy) / vec2(parameters.sweRegion.z);
        vec2 _1241 = min(sweUV, vec2(1.0) - sweUV);
        float _1245 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, min(_1241.x, _1241.y));
        if (_1245 > 0.001000000047497451305389404296875)
        {
            vec3 _2455 = _2363;
            _2455.y = _2455.y + ((((textureLod(garnet_sampler4, clamp(sweUV, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0).x * 2.0) - 1.0) * 0.36000001430511474609375) * _1245);
            _2363 = _2455;
        }
    }
    float sideSign;
    if (parameters.boatHull.w > 0.5)
    {
        vec3 _1276 = _2363;
        vec4 wp4 = vec4(_1276, 1.0);
        float _1280 = dot(parameters.boatInvRow0, wp4);
        float _1283 = dot(parameters.boatInvRow1, wp4);
        float _1286 = dot(parameters.boatInvRow2, wp4);
        float _1289 = max(parameters.boatHull.x, 0.5);
        float _1292 = max(parameters.boatHull.y, 0.100000001490116119384765625);
        float _1295 = abs(_1286);
        if (_1295 < (_1289 + 1.35000002384185791015625))
        {
            _19 = abs(_1280) < (_1292 + 1.64999997615814208984375);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 > (-0.449999988079071044921875);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 < (parameters.boatHull.z + 0.75);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            float _1328 = clamp(_1295 / _1289, 0.0, 1.0);
            float canoeW = _1292 * pow(max(1.0 - (_1328 * _1328), 0.0), 0.4199999868869781494140625);
            float _1337 = abs(_1280);
            float _1340 = _1289 * 0.85000002384185791015625;
            float insideMask = (1.0 - smoothstep(canoeW * 0.7200000286102294921875, canoeW + 0.1599999964237213134765625, _1337)) * (1.0 - smoothstep(_1340, _1289 + 0.1599999964237213134765625, _1295));
            if (insideMask > 0.001000000047497451305389404296875)
            {
                vec3 _2461 = _2363;
                _2461.y = _2461.y - (max(_1283 + 0.07999999821186065673828125, 0.0) * insideMask);
                _2363 = _2461;
                sideSign = 0.0;
            }
            else
            {
                float collar = exp(-pow(max(_1337 - canoeW, max(_1295 - _1289, 0.0)) * 1.53846156597137451171875, 2.0)) * (1.0 - smoothstep(_1340, _1289 + 1.25, _1295));
                vec3 _2458 = _2363;
                _2458.y = _2458.y + (((0.04500000178813934326171875 * collar) * mix(0.550000011920928955078125, 1.25, clamp((_1289 - _1286) / (2.0 * _1289), 0.0, 1.0))) * smoothstep(-0.3499999940395355224609375, 0.1500000059604644775390625, _1283));
                _2363 = _2458;
                if (_1280 >= 0.0)
                {
                    sideSign = 1.0;
                }
                else
                {
                    sideSign = -1.0;
                }
                vec2 outXZ = vec2(parameters.boatInvRow0.x, parameters.boatInvRow0.z) * sideSign;
                waveNormal = normalize(waveNormal + (vec3(outXZ.x, 0.0, outXZ.y) * (0.119999997317790985107421875 * collar)));
                sideSign = collar * 0.14000000059604644775390625;
            }
        }
        else
        {
            sideSign = 0.0;
        }
        float _1422 = abs(abs(_1280) - 2.2999999523162841796875);
        if (_1422 < 0.300000011920928955078125)
        {
            _19 = _1295 < 2.349999904632568359375;
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 > (-0.25);
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            _19 = _1283 < 0.550000011920928955078125;
        }
        else
        {
            _19 = false;
        }
        if (_19)
        {
            vec3 _2464 = _2363;
            _2464.y = _2464.y - ((max(_1283 + 0.0199999995529651641845703125, 0.0) * ((1.0 - smoothstep(0.100000001490116119384765625, 0.2599999904632568359375, _1422)) * (1.0 - smoothstep(1.9500000476837158203125, 2.2999999523162841796875, _1295)))) * 0.85000002384185791015625);
            _2363 = _2464;
        }
    }
    else
    {
        sideSign = 0.0;
    }
    vec4 _1485 = vec4(_2363, 1.0) * spvWorkaroundRowMajor(draw.viewProjection);
    gl_Position = _1485;
    garnet_varying0 = _2363;
    garnet_varying1 = waveNormal;
    garnet_varying2 = _2365;
    garnet_varying3 = vec4(clamp(_2299.w + (sideSign * 0.3499999940395355224609375), 0.0, 1.0), swellAmp, 0.0, 1.0);
    garnet_varying4 = _2367;
    garnet_varying5 = _2368;
    garnet_varying6 = _2369;
    garnet_varying7 = _2370;
    garnet_varying8 = _2371;
    garnet_varying9 = _1485;
    garnet_varying10 = _1485;
    gl_Position.z = 2.0 * gl_Position.z - gl_Position.w;
}

