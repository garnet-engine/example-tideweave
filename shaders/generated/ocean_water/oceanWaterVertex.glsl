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

const vec4 _1171[7] = vec4[](vec4(0.847999989986419677734375, 0.5299999713897705078125, 34.0, 0.3400000035762786865234375), vec4(0.4230000078678131103515625, 0.90600001811981201171875, 22.5, 0.23999999463558197021484375), vec4(-0.545000016689300537109375, 0.8389999866485595703125, 15.0, 0.1599999964237213134765625), vec4(0.939999997615814208984375, -0.34200000762939453125, 10.5, 0.100000001490116119384765625), vec4(-0.865999996662139892578125, 0.5, 7.19999980926513671875, 0.0599999986588954925537109375), vec4(0.259000003337860107421875, -0.966000020503997802734375, 4.80000019073486328125, 0.0350000001490116119384765625), vec4(0.60000002384185791015625, -0.800000011920928955078125, 57.0, 0.3300000131130218505859375));
const float _1240[7] = float[](0.4000000059604644775390625, 1.89999997615814208984375, 3.2999999523162841796875, 0.800000011920928955078125, 2.5, 4.69999980926513671875, 2.099999904632568359375);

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
    vec4 squall;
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
    vec2 _2690 = input_uv;
    vec4 _2692 = input_jointIndices;
    vec4 _2693 = input_jointWeights;
    vec2 _2695 = input_uv1;
    vec2 _2696 = input_uv2;
    vec2 _2697 = input_uv3;
    vec4 _2698 = input_tangent;
    vec4 _2699 = input_instanceCol0;
    vec4 _2700 = input_instanceCol1;
    vec4 _2701 = input_instanceCol2;
    vec4 _2702 = input_instanceCol3;
    int _1802 = int(draw.morphParams.x + 0.5);
    vec3 _1777;
    if (_1802 > 0)
    {
        int _1810 = max(int(draw.morphParams.y + 0.5), 1);
        int _1815 = max(int(draw.morphParams.z + 0.5), 1);
        int _1820 = max(int(draw.morphParams.w + 0.5), 1);
        int _1822 = gl_VertexID - _1810 * (gl_VertexID / _1810);
        int _1823 = gl_VertexID / _1810;
        bool _1827 = draw.clusterParams.w > 0.5;
        int _1780 = 0;
        _1777 = input_position;
        int _1781;
        float _2267;
        for (;;)
        {
            bool _1830_ladder_break = false;
            do
            {
                if (!(_1780 < 8))
                {
                    _1830_ladder_break = true;
                    break;
                }
                if (_1780 >= _1802)
                {
                    _1830_ladder_break = true;
                    break;
                }
                do
                {
                    if (_1780 == 0)
                    {
                        _2267 = draw.morphWeights.data[0].x;
                        break;
                    }
                    if (_1780 == 1)
                    {
                        _2267 = draw.morphWeights.data[0].y;
                        break;
                    }
                    if (_1780 == 2)
                    {
                        _2267 = draw.morphWeights.data[0].z;
                        break;
                    }
                    if (_1780 == 3)
                    {
                        _2267 = draw.morphWeights.data[0].w;
                        break;
                    }
                    if (_1780 == 4)
                    {
                        _2267 = draw.morphWeights.data[1].x;
                        break;
                    }
                    if (_1780 == 5)
                    {
                        _2267 = draw.morphWeights.data[1].y;
                        break;
                    }
                    if (_1780 == 6)
                    {
                        _2267 = draw.morphWeights.data[1].z;
                        break;
                    }
                    _2267 = draw.morphWeights.data[1].w;
                    break;
                } while(false);
                if (abs(_2267) < 9.9999999747524270787835121154785e-07)
                {
                    break;
                }
                int _1850 = ((_1780 * 2) * _1815) + _1823;
                if (_1827)
                {
                    _1781 = (_1820 - 1) - _1850;
                }
                else
                {
                    _1781 = _1850;
                }
                _1777 += (texelFetch(garnet_sampler13, ivec2(_1822, _1781), 0).xyz * _2267);
                break;
            } while(false);
            if (_1830_ladder_break)
            {
                break;
            }
            _1780++;
            continue;
        }
    }
    else
    {
        _1777 = input_position;
    }
    mat4 _1785;
    if (draw.instanceParams.x > 0.5)
    {
        _1785 = transpose(mat4(_2699, _2700, _2701, _2702));
    }
    else
    {
        _1785 = spvWorkaroundRowMajor(draw.models.data[uint(gl_InstanceID)]);
    }
    if (draw.attributes.w > 0.0)
    {
        ivec4 _1953 = ivec4(_2692);
        int _1957 = _1953.x;
        int _1971 = _1953.y;
        int _1997 = _1953.z;
        int _2023 = _1953.w;
        _1785 = mat4((((spvWorkaroundRowMajor(draw.joints.data[_1957])[0] * _2693.x) + (spvWorkaroundRowMajor(draw.joints.data[_1971])[0] * _2693.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1997])[0] * _2693.z)) + (spvWorkaroundRowMajor(draw.joints.data[_2023])[0] * _2693.w), (((spvWorkaroundRowMajor(draw.joints.data[_1957])[1] * _2693.x) + (spvWorkaroundRowMajor(draw.joints.data[_1971])[1] * _2693.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1997])[1] * _2693.z)) + (spvWorkaroundRowMajor(draw.joints.data[_2023])[1] * _2693.w), (((spvWorkaroundRowMajor(draw.joints.data[_1957])[2] * _2693.x) + (spvWorkaroundRowMajor(draw.joints.data[_1971])[2] * _2693.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1997])[2] * _2693.z)) + (spvWorkaroundRowMajor(draw.joints.data[_2023])[2] * _2693.w), (((spvWorkaroundRowMajor(draw.joints.data[_1957])[3] * _2693.x) + (spvWorkaroundRowMajor(draw.joints.data[_1971])[3] * _2693.y)) + (spvWorkaroundRowMajor(draw.joints.data[_1997])[3] * _2693.z)) + (spvWorkaroundRowMajor(draw.joints.data[_2023])[3] * _2693.w)) * _1785;
    }
    else
    {
    }
    vec3 _2591 = (vec4(_1777, 1.0) * _1785).xyz;
    vec4 _2599;
    if (draw.probeGrid.w > 0.5)
    {
        _2599 = vec4((vec4(_2698.xyz, 0.0) * _1785).xyz, _2698.w);
    }
    else
    {
        _2599 = vec4(0.0, 0.0, 0.0, 1.0);
    }
    vec2 _1787;
    if (draw.attributes.x > 0.0)
    {
        _1787 = _2690;
    }
    else
    {
        _1787 = vec2(0.0);
    }
    vec2 _2593 = _1787;
    if (draw.attributes.x > 1.5)
    {
        _1787 = _2695;
    }
    else
    {
        _1787 = _2593;
    }
    vec2 _2596 = _1787;
    if (draw.attributes.x > 2.5)
    {
        _1787 = _2696;
    }
    else
    {
        _1787 = _2593;
    }
    vec2 _2597 = _1787;
    if (draw.attributes.x > 3.5)
    {
        _1787 = _2697;
    }
    else
    {
        _1787 = _2593;
    }
    vec2 _2598 = _1787;
    vec3 _2595 = _1777;
    vec3 _2653 = _2591;
    vec2 _2655 = _2593;
    vec3 _2657 = _2595;
    vec2 _2658 = _2596;
    vec2 _2659 = _2597;
    vec2 _2660 = _2598;
    vec4 _2661 = _2599;
    float _2412;
    if (parameters.shelf.w > 0.0)
    {
        _2412 = length((_2591.xz - parameters.shelf.xy) * vec2(parameters.shelf.w, 1.0)) - parameters.shelf.z;
    }
    else
    {
        _2412 = 0.0;
    }
    if (parameters.otherShelf.w > 0.0)
    {
        _2412 = min(_2412, length((_2591.xz - parameters.otherShelf.xy) * vec2(parameters.otherShelf.w, 1.0)) - parameters.otherShelf.z);
    }
    float _2435 = smoothstep(22.0, 322.0, _2412);
    float exposure = _2435;
    float _2439 = max(parameters.shoreFocus.z, 1.0);
    float _2451 = clamp((length(_2591.xz - parameters.shoreFocus.xy) - _2439) / (max(parameters.shoreFocus.w, _2439 + 1.0) - _2439), 0.0, 1.0);
    float _2460 = min(mix(0.2800000011920928955078125, 1.0, (_2451 * _2451) * (3.0 - (2.0 * _2451))), mix(0.2700000107288360595703125, 1.0, smoothstep(-40.0, 0.0, _2412)));
    vec3 _1080 = _2653;
    float storm = (smoothstep(0.60000002384185791015625, 0.984000027179718017578125, cos(parameters.squall.x - dot(_1080.xz, parameters.squall.yz))) * _2435) * parameters.squall.w;
    float swellAmp = ((max(parameters.swellParams.x, 0.0) * max(parameters.waveScale, 0.20000000298023223876953125)) * _2460) * ((1.0 + (0.920000016689300537109375 * _2435)) + (0.550000011920928955078125 * storm));
    float _1119 = clamp(parameters.swellParams.w + (storm * 0.699999988079071044921875), 0.0, 1.75);
    vec3 _2481 = vec3(0.0);
    int _2482 = 0;
    vec3 _2483 = vec3(1.0, 0.0, 0.0);
    vec3 _2484 = vec3(0.0, 0.0, 1.0);
    float _2485 = 0.0;
    float _2487;
    for (;;)
    {
        if (!(_2482 < 7))
        {
            break;
        }
        int _2499 = _2482;
        float _2504 = 6.283185482025146484375 / _1171[_2499].z;
        if (_2499 == 6)
        {
            _2487 = _2435;
        }
        else
        {
            _2487 = 1.0;
        }
        float _2520 = (_1171[_2499].w * swellAmp) * _2487;
        float _2522 = clamp(_1119 * 0.23999999463558197021484375, 0.0, 0.4199999868869781494140625);
        int _2528 = _2482;
        float _2531 = ((_2504 * dot(_1171[_2499].xy, _1080.xz)) - ((_2504 * (sqrt(1.5613100528717041015625 * _1171[_2499].z) * max(parameters.swellParams.y, 0.100000001490116119384765625))) * parameters.windAndTime.w)) + _1240[_2528];
        float _2532 = sin(_2531);
        float _2533 = cos(_2531);
        float _2537 = (_2522 * _2520) * _2533;
        vec3 _2737 = _2481;
        _2737.x = _2737.x + (_1171[_2499].x * _2537);
        _2737.y = _2737.y + (_2520 * _2532);
        _2737.z = _2737.z + (_1171[_2499].y * _2537);
        _2481 = _2737;
        float _2550 = _2504 * _2520;
        float _2551 = -_1171[_2499].x;
        float _2554 = (_2522 * _2550) * _2532;
        float _2556 = _2550 * _2533;
        float _2559 = (_2551 * _1171[_2499].y) * _2554;
        _2482++;
        _2483 += vec3((_2551 * _1171[_2499].x) * _2554, _1171[_2499].x * _2556, _2559);
        _2484 += vec3(_2559, _1171[_2499].y * _2556, ((-_1171[_2499].y) * _1171[_2499].y) * _2554);
        _2485 += (max(_2532, 0.0) * (_2520 * _2504));
        continue;
    }
    vec3 waveNormal = normalize(cross(_2484, _2483));
    vec4 _2589 = vec4(_2481, clamp(_2485 * 1.4500000476837158203125, 0.0, 1.0));
    vec4 gerstner = _2589;
    _2653 += _2589.xyz;
    if (storm > 0.0)
    {
        vec3 _1326 = _2653;
        float _1328 = dot(vec2(0.99277400970458984375, -0.119999997317790985107421875), _1326.xz);
        vec2 bend = (vec2(0.090999998152256011962890625, 0.1809999942779541015625) * _1328) + (vec2(-0.4199999868869781494140625, 0.63999998569488525390625) * parameters.windAndTime.w);
        float packet = (0.1270000040531158447265625 * _1328) + (0.564999997615814208984375 * parameters.windAndTime.w);
        float group = 0.839999973773956298828125 + (0.1599999964237213134765625 * cos(packet));
        float f = ((0.349065840244293212890625 * dot(vec2(0.119999997317790985107421875, 0.99277400970458984375), _1326.xz)) - (1.85000002384185791015625 * parameters.windAndTime.w)) + dot(sin(bend), vec2(0.7200000286102294921875, 0.310000002384185791015625));
        float a = (1.85000002384185791015625 * storm) * group;
        float _1368 = sin(f);
        float _1369 = cos(f);
        float _1374 = (2.0 * _1368) * _1368;
        float slope = (((0.349065840244293212890625 * a) * _1369) * (1.0 + (0.87999999523162841796875 * _1368))) / (1.0 + ((0.3281219005584716796875 * a) * ((0.4199999868869781494140625 * (1.0 - _1374)) - _1368)));
        float _1392 = 1.0 + (0.4199999868869781494140625 * _1368);
        vec2 _1395 = _1326.xz + (vec2(0.119999997317790985107421875, 0.99277400970458984375) * (((0.939999997615814208984375 * a) * _1369) * _1392));
        vec3 _2747 = _1326;
        _2747.x = _1395.x;
        _2747.z = _1395.y;
        float profile = _1368 + (0.2199999988079071044921875 * (_1374 - 1.0));
        float da = ((-0.037592001259326934814453125) * storm) * sin(packet);
        vec2 gradient = (vec2(0.119999997317790985107421875, 0.99277400970458984375) * slope) + (vec2(0.99277400970458984375, -0.119999997317790985107421875) * ((profile * da) + (slope * ((dot(cos(bend), vec2(0.06552000343799591064453125, 0.0561099983751773834228515625)) * 2.86478900909423828125) - (((0.939999997615814208984375 * _1369) * _1392) * da)))));
        _2747.y = _2747.y + (a * profile);
        _2653 = _2747;
        waveNormal = normalize(waveNormal - (vec3(gradient.x, 0.0, gradient.y) * waveNormal.y));
        vec4 _1441 = gerstner;
        _1441.w = max(_1441.w, (storm * group) * smoothstep(0.4900000095367431640625, 0.9700000286102294921875, _1368));
        gerstner = _1441;
    }
    bool _23;
    if (parameters.sweRegion.w > 0.5)
    {
        _23 = parameters.sweRegion.z > 0.00999999977648258209228515625;
    }
    else
    {
        _23 = false;
    }
    if (_23)
    {
        vec2 sweUV = (_2653.xz - parameters.sweRegion.xy) / vec2(parameters.sweRegion.z);
        vec2 _1477 = min(sweUV, vec2(1.0) - sweUV);
        float _1481 = smoothstep(0.00999999977648258209228515625, 0.14000000059604644775390625, min(_1477.x, _1477.y));
        if (_1481 > 0.001000000047497451305389404296875)
        {
            vec3 _2755 = _2653;
            _2755.y = _2755.y + ((((textureLod(garnet_sampler4, clamp(sweUV, vec2(0.00200000009499490261077880859375), vec2(0.99800002574920654296875)), 0.0).x * 2.0) - 1.0) * 0.36000001430511474609375) * _1481);
            _2653 = _2755;
        }
    }
    float sideSign;
    if (parameters.boatHull.w > 0.5)
    {
        vec3 _1513 = _2653;
        vec4 wp4 = vec4(_1513, 1.0);
        float _1517 = dot(parameters.boatInvRow0, wp4);
        float _1520 = dot(parameters.boatInvRow1, wp4);
        float _1523 = dot(parameters.boatInvRow2, wp4);
        float _1526 = max(parameters.boatHull.x, 0.5);
        float _1529 = max(parameters.boatHull.y, 0.100000001490116119384765625);
        float _1532 = abs(_1523);
        if (_1532 < (_1526 + 1.35000002384185791015625))
        {
            _23 = abs(_1517) < (_1529 + 1.64999997615814208984375);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 > (-0.449999988079071044921875);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 < (parameters.boatHull.z + 0.75);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            float _1565 = clamp(_1532 / _1526, 0.0, 1.0);
            float canoeW = _1529 * pow(max(1.0 - (_1565 * _1565), 0.0), 0.4199999868869781494140625);
            float _1573 = abs(_1517);
            float _1576 = _1526 * 0.85000002384185791015625;
            float insideMask = (1.0 - smoothstep(canoeW * 0.7200000286102294921875, canoeW + 0.1599999964237213134765625, _1573)) * (1.0 - smoothstep(_1576, _1526 + 0.1599999964237213134765625, _1532));
            if (insideMask > 0.001000000047497451305389404296875)
            {
                vec3 _2761 = _2653;
                _2761.y = _2761.y - (max(_1520 + 0.07999999821186065673828125, 0.0) * insideMask);
                _2653 = _2761;
                sideSign = 0.0;
            }
            else
            {
                float collar = exp(-pow(max(_1573 - canoeW, max(_1532 - _1526, 0.0)) * 1.53846156597137451171875, 2.0)) * (1.0 - smoothstep(_1576, _1526 + 1.25, _1532));
                vec3 _2758 = _2653;
                _2758.y = _2758.y + (((0.04500000178813934326171875 * collar) * mix(0.550000011920928955078125, 1.25, clamp((_1526 - _1523) / (2.0 * _1526), 0.0, 1.0))) * smoothstep(-0.3499999940395355224609375, 0.1500000059604644775390625, _1520));
                _2653 = _2758;
                if (_1517 >= 0.0)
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
        float _1656 = abs(abs(_1517) - 2.2999999523162841796875);
        if (_1656 < 0.300000011920928955078125)
        {
            _23 = _1532 < 2.349999904632568359375;
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 > (-0.25);
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            _23 = _1520 < 0.550000011920928955078125;
        }
        else
        {
            _23 = false;
        }
        if (_23)
        {
            vec3 _2764 = _2653;
            _2764.y = _2764.y - ((max(_1520 + 0.0199999995529651641845703125, 0.0) * ((1.0 - smoothstep(0.100000001490116119384765625, 0.2599999904632568359375, _1656)) * (1.0 - smoothstep(1.9500000476837158203125, 2.2999999523162841796875, _1532)))) * 0.85000002384185791015625);
            _2653 = _2764;
        }
    }
    else
    {
        sideSign = 0.0;
    }
    vec4 _1721 = vec4(_2653, 1.0) * spvWorkaroundRowMajor(draw.viewProjection);
    gl_Position = _1721;
    garnet_varying0 = _2653;
    garnet_varying1 = waveNormal;
    garnet_varying2 = _2655;
    garnet_varying3 = vec4(clamp(gerstner.w + (sideSign * 0.3499999940395355224609375), 0.0, 1.0), _2460, exposure, storm);
    garnet_varying4 = _2657;
    garnet_varying5 = _2658;
    garnet_varying6 = _2659;
    garnet_varying7 = _2660;
    garnet_varying8 = _2661;
    garnet_varying9 = _1721;
    garnet_varying10 = _1721;
    gl_Position.z = 2.0 * gl_Position.z - gl_Position.w;
}

