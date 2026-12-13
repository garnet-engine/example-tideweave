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

const vec4 _1143[7] = vec4[](vec4(0.847999989986419677734375, 0.5299999713897705078125, 34.0, 0.3400000035762786865234375), vec4(0.4230000078678131103515625, 0.90600001811981201171875, 22.5, 0.23999999463558197021484375), vec4(-0.545000016689300537109375, 0.8389999866485595703125, 15.0, 0.1599999964237213134765625), vec4(0.939999997615814208984375, -0.34200000762939453125, 10.5, 0.100000001490116119384765625), vec4(-0.865999996662139892578125, 0.5, 7.19999980926513671875, 0.0599999986588954925537109375), vec4(0.259000003337860107421875, -0.966000020503997802734375, 4.80000019073486328125, 0.0350000001490116119384765625), vec4(0.60000002384185791015625, -0.800000011920928955078125, 57.0, 0.3300000131130218505859375));
const float _1213[7] = float[](0.4000000059604644775390625, 1.89999997615814208984375, 3.2999999523162841796875, 0.800000011920928955078125, 2.5, 4.69999980926513671875, 2.099999904632568359375);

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
    vec2 _2536 = input_uv;
    vec4 _2538 = input_jointIndices;
    vec4 _2539 = input_jointWeights;
    vec2 _2541 = input_uv1;
    vec2 _2542 = input_uv2;
    vec2 _2543 = input_uv3;
    vec4 _2544 = input_tangent;
    vec4 _2545 = input_instanceCol0;
    vec4 _2546 = input_instanceCol1;
    vec4 _2547 = input_instanceCol2;
    vec4 _2548 = input_instanceCol3;
    int _1648 = int(draw.morphParams.x + 0.5);
    vec3 _1623;
    if (_1648 > 0)
    {
        int _1656 = max(int(draw.morphParams.y + 0.5), 1);
        int _1661 = max(int(draw.morphParams.z + 0.5), 1);
        int _1666 = max(int(draw.morphParams.w + 0.5), 1);
        int _1668 = gl_VertexID - _1656 * (gl_VertexID / _1656);
        int _1669 = gl_VertexID / _1656;
        bool _1673 = draw.clusterParams.w > 0.5;
        int _1626 = 0;
        _1623 = input_position;
        int _1627;
        float _2113;
        for (;;)
        {
            bool _1676_ladder_break = false;
            do
            {
                if (!(_1626 < 8))
                {
                    _1676_ladder_break = true;
                    break;
                }
                if (_1626 >= _1648)
                {
                    _1676_ladder_break = true;
                    break;
                }
                do
                {
                    if (_1626 == 0)
                    {
                        _2113 = draw.morphWeights.data[0].x;
                        break;
                    }
                    if (_1626 == 1)
                    {
                        _2113 = draw.morphWeights.data[0].y;
                        break;
                    }
                    if (_1626 == 2)
                    {
                        _2113 = draw.morphWeights.data[0].z;
                        break;
                    }
                    if (_1626 == 3)
                    {
                        _2113 = draw.morphWeights.data[0].w;
                        break;
                    }
                    if (_1626 == 4)
                    {
                        _2113 = draw.morphWeights.data[1].x;
                        break;
                    }
                    if (_1626 == 5)
                    {
                        _2113 = draw.morphWeights.data[1].y;
                        break;
                    }
                    if (_1626 == 6)
                    {
                        _2113 = draw.morphWeights.data[1].z;
                        break;
                    }
                    _2113 = draw.morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2113) < 9.9999999747524270787835121154785e-07)
                {
                    break;
                }
                int _1696 = ((_1626 * 2) * _1661) + _1669;
                if (_1673)
                {
                    _1627 = (_1666 - 1) - _1696;
                }
                else
                {
                    _1627 = _1696;
                }
                _1623 += (texelFetch(garnet_sampler13, ivec2(_1668, _1627), 0).xyz * _2113);
                break;
            } while(false);
            if (_1676_ladder_break)
            {
                break;
            }
            _1626++;
            continue;
        }
    }
    else
    {
        _1623 = input_position;
    }
    mat4 _1631;
    if (draw.instanceParams.x > 0.5)
    {
        _1631 = transpose(mat4(_2545, _2546, _2547, _2548));
    }
    else
    {
        _1631 = spvWorkaroundRowMajor(draw.models.data[uint(gl_InstanceID)]);
    }
    if (draw.attributes.w > 0.0)
    {
        ivec4 _1799 = ivec4(_2538);
        int _1803 = _1799.x;
        int _1817 = _1799.y;
        int _1843 = _1799.z;
        int _1869 = _1799.w;
        _1631 = mat4((((spvWorkaroundRowMajor(draw.joints.data[_1803])[0] * _2539.x) + (spvWorkaroundRowMajor(draw.joints.data[_1817])[0] * _2539.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1843])[0] * _2539.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1869])[0] * _2539.w), (((spvWorkaroundRowMajor(draw.joints.data[_1803])[1] * _2539.x) + (spvWorkaroundRowMajor(draw.joints.data[_1817])[1] * _2539.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1843])[1] * _2539.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1869])[1] * _2539.w), (((spvWorkaroundRowMajor(draw.joints.data[_1803])[2] * _2539.x) + (spvWorkaroundRowMajor(draw.joints.data[_1817])[2] * _2539.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1843])[2] * _2539.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1869])[2] * _2539.w), (((spvWorkaroundRowMajor(draw.joints.data[_1803])[3] * _2539.x) + (spvWorkaroundRowMajor(draw.joints.data[_1817])[3] * _2539.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1843])[3] * _2539.z)) + (spvWorkaroundRowMajor(draw.joints.data[_1869])[3] * _2539.w)) * _1631;
    }
    else
    {
    }
    vec3 _2437 = (vec4(_1623, 1.0) * _1631).xyz;
    vec4 _2445;
    if (draw.probeGrid.w > 0.5)
    {
        _2445 = vec4((vec4(_2544.xyz, 0.0) * _1631).xyz, _2544.w);
    }
    else
    {
        _2445 = vec4(0.0, 0.0, 0.0, 1.0);
    }
    vec2 _1633;
    if (draw.attributes.x > 0.0)
    {
        _1633 = _2536;
    }
    else
    {
        _1633 = vec2(0.0);
    }
    vec2 _2439 = _1633;
    if (draw.attributes.x > 1.5)
    {
        _1633 = _2541;
    }
    else
    {
        _1633 = _2439;
    }
    vec2 _2442 = _1633;
    if (draw.attributes.x > 2.5)
    {
        _1633 = _2542;
    }
    else
    {
        _1633 = _2439;
    }
    vec2 _2443 = _1633;
    if (draw.attributes.x > 3.5)
    {
        _1633 = _2543;
    }
    else
    {
        _1633 = _2439;
    }
    vec2 _2444 = _1633;
    vec3 _2441 = _1623;
    vec3 _2499 = _2437;
    vec2 _2501 = _2439;
    vec3 _2503 = _2441;
    vec2 _2504 = _2442;
    vec2 _2505 = _2443;
    vec2 _2506 = _2444;
    vec4 _2507 = _2445;
    float _2258;
    if (parameters.shelf.w > 0.0)
    {
        _2258 = length((_2437.xz - parameters.shelf.xy) * vec2(parameters.shelf.w, 1.0)) - parameters.shelf.z;
    }
    else
    {
        _2258 = 0.0;
    }
    if (parameters.otherShelf.w > 0.0)
    {
        _2258 = min(_2258, length((_2437.xz - parameters.otherShelf.xy) * vec2(parameters.otherShelf.w, 1.0)) - parameters.otherShelf.z);
    }
    float _2281 = smoothstep(22.0, 322.0, _2258);
    float exposure = _2281;
    float _2285 = max(parameters.shoreFocus.z, 1.0);
    float _2297 = clamp((length(_2437.xz - parameters.shoreFocus.xy) - _2285) / (max(parameters.shoreFocus.w, _2285 + 1.0) - _2285), 0.0, 1.0);
    float _2306 = min(mix(0.2800000011920928955078125, 1.0, (_2297 * _2297) * (3.0 - (2.0 * _2297))), mix(0.2700000107288360595703125, 1.0, smoothstep(-40.0, 0.0, _2258)));
    float swellAmp = ((max(parameters.swellParams.x, 0.0) * max(parameters.waveScale, 0.20000000298023223876953125)) * _2306) * (1.0 + (0.920000016689300537109375 * _2281));
    float _1092 = clamp(parameters.swellParams.w, 0.0, 1.5);
    vec3 _2327 = vec3(0.0);
    int _2328 = 0;
    vec3 _2329 = vec3(1.0, 0.0, 0.0);
    vec3 _2330 = vec3(0.0, 0.0, 1.0);
    float _2331 = 0.0;
    float _2333;
    for (;;)
    {
        if (!(_2328 < 7))
        {
            break;
        }
        int _2345 = _2328;
        float _2350 = 6.283185482025146484375 / _1143[_2345].z;
        if (_2345 == 6)
        {
            _2333 = _2281;
        }
        else
        {
            _2333 = 1.0;
        }
        float _2366 = (_1143[_2345].w * swellAmp) * _2333;
        float _2368 = clamp(_1092 * 0.23999999463558197021484375, 0.0, 0.4199999868869781494140625);
        float _2377 = ((_2350 * dot(_1143[_2345].xy, _2499.xz)) - ((_2350 * (sqrt(1.5613100528717041015625 * _1143[_2345].z) * max(parameters.swellParams.y, 0.100000001490116119384765625))) * parameters.windAndTime.w)) + _1213[_2328];
        float _2378 = sin(_2377);
        float _2379 = cos(_2377);
        float _2383 = (_2368 * _2366) * _2379;
        vec3 _2582 = _2327;
        _2582.x = _2582.x + (_1143[_2345].x * _2383);
        _2582.y = _2582.y + (_2366 * _2378);
        _2582.z = _2582.z + (_1143[_2345].y * _2383);
        _2327 = _2582;
        float _2396 = _2350 * _2366;
        float _2397 = -_1143[_2345].x;
        float _2400 = (_2368 * _2396) * _2378;
        float _2402 = _2396 * _2379;
        float _2405 = (_2397 * _1143[_2345].y) * _2400;
        _2328++;
        _2329 += vec3((_2397 * _1143[_2345].x) * _2400, _1143[_2345].x * _2402, _2405);
        _2330 += vec3(_2405, _1143[_2345].y * _2402, ((-_1143[_2345].y) * _1143[_2345].y) * _2400);
        _2331 += (max(_2378, 0.0) * (_2366 * _2350));
        continue;
    }
    vec3 waveNormal = normalize(cross(_2330, _2329));
    vec4 _2435 = vec4(_2327, clamp(_2331 * 1.4500000476837158203125, 0.0, 1.0));
    _2499 += _2435.xyz;
    bool _21;
    if (parameters.sweRegion.w > 0.5)
    {
        _21 = parameters.sweRegion.z > 0.00999999977648258209228515625;
    }
    else
    {
        _21 = false;
    }
    if (_21)
    {
        vec2 sweUV = (_2499.xz - parameters.sweRegion.xy) / vec2(parameters.sweRegion.z);
        vec2 _1322 = min(sweUV, vec2(1.0) - sweUV);
        float _1326 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, min(_1322.x, _1322.y));
        if (_1326 > 0.001000000047497451305389404296875)
        {
            vec3 _2591 = _2499;
            _2591.y = _2591.y + ((((textureLod(garnet_sampler4, clamp(sweUV, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0).x * 2.0) - 1.0) * 0.36000001430511474609375) * _1326);
            _2499 = _2591;
        }
    }
    float sideSign;
    if (parameters.boatHull.w > 0.5)
    {
        vec3 _1357 = _2499;
        vec4 wp4 = vec4(_1357, 1.0);
        float _1361 = dot(parameters.boatInvRow0, wp4);
        float _1364 = dot(parameters.boatInvRow1, wp4);
        float _1367 = dot(parameters.boatInvRow2, wp4);
        float _1370 = max(parameters.boatHull.x, 0.5);
        float _1373 = max(parameters.boatHull.y, 0.100000001490116119384765625);
        float _1376 = abs(_1367);
        if (_1376 < (_1370 + 1.35000002384185791015625))
        {
            _21 = abs(_1361) < (_1373 + 1.64999997615814208984375);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 > (-0.449999988079071044921875);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 < (parameters.boatHull.z + 0.75);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            float _1409 = clamp(_1376 / _1370, 0.0, 1.0);
            float canoeW = _1373 * pow(max(1.0 - (_1409 * _1409), 0.0), 0.4199999868869781494140625);
            float _1418 = abs(_1361);
            float _1421 = _1370 * 0.85000002384185791015625;
            float insideMask = (1.0 - smoothstep(canoeW * 0.7200000286102294921875, canoeW + 0.1599999964237213134765625, _1418)) * (1.0 - smoothstep(_1421, _1370 + 0.1599999964237213134765625, _1376));
            if (insideMask > 0.001000000047497451305389404296875)
            {
                vec3 _2597 = _2499;
                _2597.y = _2597.y - (max(_1364 + 0.07999999821186065673828125, 0.0) * insideMask);
                _2499 = _2597;
                sideSign = 0.0;
            }
            else
            {
                float collar = exp(-pow(max(_1418 - canoeW, max(_1376 - _1370, 0.0)) * 1.53846156597137451171875, 2.0)) * (1.0 - smoothstep(_1421, _1370 + 1.25, _1376));
                vec3 _2594 = _2499;
                _2594.y = _2594.y + (((0.04500000178813934326171875 * collar) * mix(0.550000011920928955078125, 1.25, clamp((_1370 - _1367) / (2.0 * _1370), 0.0, 1.0))) * smoothstep(-0.3499999940395355224609375, 0.1500000059604644775390625, _1364));
                _2499 = _2594;
                if (_1361 >= 0.0)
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
        float _1503 = abs(abs(_1361) - 2.2999999523162841796875);
        if (_1503 < 0.300000011920928955078125)
        {
            _21 = _1376 < 2.349999904632568359375;
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 > (-0.25);
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            _21 = _1364 < 0.550000011920928955078125;
        }
        else
        {
            _21 = false;
        }
        if (_21)
        {
            vec3 _2600 = _2499;
            _2600.y = _2600.y - ((max(_1364 + 0.0199999995529651641845703125, 0.0) * ((1.0 - smoothstep(0.100000001490116119384765625, 0.2599999904632568359375, _1503)) * (1.0 - smoothstep(1.9500000476837158203125, 2.2999999523162841796875, _1376)))) * 0.85000002384185791015625);
            _2499 = _2600;
        }
    }
    else
    {
        sideSign = 0.0;
    }
    vec4 _1567 = vec4(_2499, 1.0) * spvWorkaroundRowMajor(draw.viewProjection);
    gl_Position = _1567;
    garnet_varying0 = _2499;
    garnet_varying1 = waveNormal;
    garnet_varying2 = _2501;
    garnet_varying3 = vec4(clamp(_2435.w + (sideSign * 0.3499999940395355224609375), 0.0, 1.0), _2306, exposure, 1.0);
    garnet_varying4 = _2503;
    garnet_varying5 = _2504;
    garnet_varying6 = _2505;
    garnet_varying7 = _2506;
    garnet_varying8 = _2507;
    garnet_varying9 = _1567;
    garnet_varying10 = _1567;
    gl_Position.z = 2.0 * gl_Position.z - gl_Position.w;
}

