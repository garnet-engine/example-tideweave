struct SweImpulse_std430
{
    float4 posRad;
    float4 velMode;
};

cbuffer SweParams_std140 : register(b0, space0)
{
    uint4 params_grid : packoffset(c0);
    float4 params_window : packoffset(c1);
    float4 params_stepParams : packoffset(c2);
    float4 params_sunDir : packoffset(c3);
    float4 params_boatInvRow0 : packoffset(c4);
    float4 params_boatInvRow1 : packoffset(c5);
    float4 params_boatInvRow2 : packoffset(c6);
    float4 params_boatHull : packoffset(c7);
    float4 params_boatVel : packoffset(c8);
};

ByteAddressBuffer bathymetry : register(t3, space0);
RWByteAddressBuffer stateOut : register(u2, space0);
ByteAddressBuffer stateIn : register(t1, space0);
ByteAddressBuffer impulses : register(t4, space0);

static uint3 gl_GlobalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_GlobalInvocationID : SV_DispatchThreadID;
};

void comp_main()
{
    do
    {
        int n = int(params_grid.x);
        int gx = int(gl_GlobalInvocationID.x);
        int gz = int(gl_GlobalInvocationID.y);
        bool _7;
        if (gx >= n)
        {
            _7 = true;
        }
        else
        {
            _7 = gz >= n;
        }
        if (_7)
        {
            break;
        }
        uint idx = uint((gz * n) + gx);
        if (asfloat(bathymetry.Load2(idx * 8 + 0)).y > 0.5f)
        {
            stateOut.Store4(idx * 16 + 0, asuint(0.0f.xxxx));
            break;
        }
        float cs = params_window.z / float(n);
        float dtScale = params_window.w * 60.0f;
        float wx = params_window.x + ((float(gx) + 0.5f) * cs);
        float wz = params_window.y + ((float(gz) + 0.5f) * cs);
        uint _181 = min(params_grid.z, 64u);
        uint i = 0u;
        float dhSum = 0.0f;
        float foamAdd = 0.0f;
        float fxSum = 0.0f;
        float fzSum = 0.0f;
        float sideSign;
        float foamAdd_1;
        float fxSum_1;
        float fzSum_1;
        for (;;)
        {
            bool _34_ladder_break = false;
            do
            {
                if (!(i < _181))
                {
                    _34_ladder_break = true;
                    break;
                }
                float4 _947 = asfloat(impulses.Load4(i * 32 + 16));
                if (asfloat(impulses.Load4(i * 32 + 0)).w <= 9.9999997473787516355514526367188e-05f)
                {
                    break;
                }
                float dx = wx - asfloat(impulses.Load4(i * 32 + 0)).x;
                float dz = wz - asfloat(impulses.Load4(i * 32 + 0)).y;
                float _222 = max(asfloat(impulses.Load4(i * 32 + 0)).z, cs * 0.85000002384185791015625f);
                float r2 = _222 * _222;
                float d2 = (dx * dx) + (dz * dz);
                if (d2 > (r2 * 6.5f))
                {
                    break;
                }
                float q = d2 / r2;
                float _236 = exp(q * (-1.5499999523162841796875f));
                if (_947.w > 0.5f)
                {
                    float dhDrop = (_947.y * _236) * asfloat(impulses.Load4(i * 32 + 0)).w;
                    sideSign = dhSum + dhDrop;
                    foamAdd_1 = foamAdd + clamp(abs(dhDrop) * 6.5f, 0.0f, 0.3499999940395355224609375f);
                    fxSum_1 = fxSum;
                    fzSum_1 = fzSum;
                }
                else
                {
                    float invD = 1.0f / sqrt(d2 + (r2 * 0.25f));
                    float radialPush = (((-_947.y) * _236) * 0.180000007152557373046875f) * asfloat(impulses.Load4(i * 32 + 0)).w;
                    sideSign = dhSum + (((((_947.y * (1.0f - (0.699999988079071044921875f * q))) * 0.01400000043213367462158203125f) + ((((dx * _947.x) + (dz * _947.z)) * invD) * 0.004999999888241291046142578125f)) * _236) * asfloat(impulses.Load4(i * 32 + 0)).w);
                    foamAdd_1 = foamAdd + clamp(((((sqrt((_947.x * _947.x) + (_947.z * _947.z)) + abs(_947.y)) - 1.10000002384185791015625f) * _236) * 0.20000000298023223876953125f) * asfloat(impulses.Load4(i * 32 + 0)).w, 0.0f, 0.4199999868869781494140625f);
                    fxSum_1 = fxSum + ((((_947.x * _236) * 0.20000000298023223876953125f) + ((dx * invD) * radialPush)) * asfloat(impulses.Load4(i * 32 + 0)).w);
                    fzSum_1 = fzSum + ((((_947.z * _236) * 0.20000000298023223876953125f) + ((dz * invD) * radialPush)) * asfloat(impulses.Load4(i * 32 + 0)).w);
                }
                dhSum = sideSign;
                foamAdd = foamAdd_1;
                fxSum = fxSum_1;
                fzSum = fzSum_1;
                break;
            } while(false);
            if (_34_ladder_break)
            {
                break;
            }
            i++;
            continue;
        }
        float _347 = clamp(params_boatHull.w, 0.0f, 1.0f);
        if (_347 > 0.00999999977648258209228515625f)
        {
            float4 wp4 = float4(wx, params_boatHull.z + 0.25f, wz, 1.0f);
            float _358 = dot(params_boatInvRow0, wp4);
            float _362 = dot(params_boatInvRow2, wp4);
            float _365 = max(params_boatHull.x, 0.5f);
            float _368 = max(params_boatHull.y, 0.100000001490116119384765625f);
            float _370 = abs(_362);
            float _383 = dot(params_boatInvRow2.xyz, params_boatVel.xyz);
            float _385 = max(-_383, 0.0f);
            float2 fwdXZ = -float2(params_boatInvRow2.x, params_boatInvRow2.z);
            if (_370 < (_365 + 1.39999997615814208984375f))
            {
                _7 = abs(_358) < (_368 + 1.7999999523162841796875f);
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float _416 = clamp(_370 / _365, 0.0f, 1.0f);
                float canoeW = _368 * pow(max(1.0f - (_416 * _416), 0.0f), 0.4199999868869781494140625f);
                if (_358 >= 0.0f)
                {
                    sideSign = 1.0f;
                }
                else
                {
                    sideSign = -1.0f;
                }
                float _431 = abs(_358);
                float hullMask = ((1.0f - smoothstep(canoeW * 0.3499999940395355224609375f, canoeW + 0.3499999940395355224609375f, _431)) * (1.0f - smoothstep(_365 * 0.64999997615814208984375f, _365 + 0.3499999940395355224609375f, _370))) * _347;
                if (hullMask > 0.001000000047497451305389404296875f)
                {
                    float targetOut = clamp((_385 * 0.14000000059604644775390625f) + (abs(dot(params_boatInvRow0.xyz, params_boatVel.xyz)) * 0.119999997317790985107421875f), 0.0f, 0.75f) * hullMask;
                    dhSum += (((((-0.14000000059604644775390625f) * hullMask) - asfloat(stateIn.Load4(idx * 16 + 0)).x) * 0.0900000035762786865234375f) * hullMask);
                    fxSum += (((((params_boatInvRow0.x * sideSign) * targetOut) - asfloat(stateIn.Load4(idx * 16 + 0)).y) * 0.2199999988079071044921875f) * hullMask);
                    fzSum += (((((params_boatInvRow0.z * sideSign) * targetOut) - asfloat(stateIn.Load4(idx * 16 + 0)).z) * 0.2199999988079071044921875f) * hullMask);
                }
                float outsideX = _431 - canoeW;
                if (outsideX > (-0.100000001490116119384765625f))
                {
                    _7 = outsideX < 1.5499999523162841796875f;
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float collar = (exp(-pow(max(outsideX - 0.25f, 0.0f) * 1.53846156597137451171875f, 2.0f)) * (1.0f - smoothstep(_365 * 0.699999988079071044921875f, _365 + 0.949999988079071044921875f, _370))) * _347;
                    float _517 = exp(-pow((_362 + (_365 * 0.800000011920928955078125f)) * 0.689655125141143798828125f, 2.0f));
                    float targetJet = (clamp(_385 * 0.119999997317790985107421875f, 0.0f, 0.60000002384185791015625f) * _517) * collar;
                    dhSum += (((max(((clamp(_385 * 0.017999999225139617919921875f, 0.0f, 0.10999999940395355224609375f) * _517) * collar) - asfloat(stateIn.Load4(idx * 16 + 0)).x, 0.0f) * 0.1599999964237213134765625f) * _517) * collar);
                    foamAdd += clamp(((max(_385 - 0.800000011920928955078125f, 0.0f) * 0.14000000059604644775390625f) * collar) * _517, 0.0f, 0.4799999892711639404296875f);
                    fxSum += ((((((((params_boatInvRow0.x * sideSign) * 0.819999992847442626953125f) + (fwdXZ.x * 0.519999980926513671875f)) * targetJet) - asfloat(stateIn.Load4(idx * 16 + 0)).y) * 0.1599999964237213134765625f) * _517) * collar);
                    fzSum += ((((((((params_boatInvRow0.z * sideSign) * 0.819999992847442626953125f) + (fwdXZ.y * 0.519999980926513671875f)) * targetJet) - asfloat(stateIn.Load4(idx * 16 + 0)).z) * 0.1599999964237213134765625f) * _517) * collar);
                }
                if (_385 > 0.85000002384185791015625f)
                {
                    _7 = _362 > (_365 * 0.550000011920928955078125f);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _362 < (_365 + 1.35000002384185791015625f);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _431 < (_368 + 0.4000000059604644775390625f);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float sternMask = ((exp(-pow((_362 - (_365 * 0.980000019073486328125f)) * 1.33333337306976318359375f, 2.0f)) * exp(-pow(_358 / (_368 * 0.75f), 2.0f))) * _347) * clamp((_385 - 0.85000002384185791015625f) * 0.1599999964237213134765625f, 0.0f, 0.64999997615814208984375f);
                    dhSum += (((((-0.0599999986588954925537109375f) * sternMask) - asfloat(stateIn.Load4(idx * 16 + 0)).x) * 0.100000001490116119384765625f) * sternMask);
                    foamAdd += clamp(0.23999999463558197021484375f * sternMask, 0.0f, 0.36000001430511474609375f);
                }
                else
                {
                    if (max(_383, 0.0f) > 0.85000002384185791015625f)
                    {
                        _7 = _362 > (_365 * 0.550000011920928955078125f);
                    }
                    else
                    {
                        _7 = false;
                    }
                    if (_7)
                    {
                        float revZone = exp(-pow((_362 - _365) * 1.1764705181121826171875f, 2.0f)) * exp(-pow(_358 / (_368 + 0.300000011920928955078125f), 2.0f));
                        dhSum += (((((0.0500000007450580596923828125f * revZone) - asfloat(stateIn.Load4(idx * 16 + 0)).x) * 0.100000001490116119384765625f) * revZone) * _347);
                        foamAdd += ((0.180000007152557373046875f * revZone) * _347);
                    }
                }
            }
            float _686 = abs(_358);
            float _689 = abs(_686 - 2.2999999523162841796875f);
            if (_689 < 0.85000002384185791015625f)
            {
                _7 = _370 < 2.650000095367431640625f;
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float katigMask = ((1.0f - smoothstep(0.07999999821186065673828125f, 0.4199999868869781494140625f, _689)) * (1.0f - smoothstep(1.85000002384185791015625f, 2.4500000476837158203125f, _370))) * _347;
                if (_686 >= 2.2999999523162841796875f)
                {
                    sideSign = 1.0f;
                }
                else
                {
                    sideSign = -1.0f;
                }
                if (_358 >= 0.0f)
                {
                    foamAdd_1 = 1.0f;
                }
                else
                {
                    foamAdd_1 = -1.0f;
                }
                float katigSign = sideSign * foamAdd_1;
                if (katigMask > 0.001000000047497451305389404296875f)
                {
                    float kOut = clamp(_385 * 0.0900000035762786865234375f, 0.0f, 0.449999988079071044921875f) * katigMask;
                    dhSum += (((((-0.0599999986588954925537109375f) * katigMask) - asfloat(stateIn.Load4(idx * 16 + 0)).x) * 0.07999999821186065673828125f) * katigMask);
                    fxSum += (((((params_boatInvRow0.x * katigSign) * kOut) - asfloat(stateIn.Load4(idx * 16 + 0)).y) * 0.1599999964237213134765625f) * katigMask);
                    fzSum += (((((params_boatInvRow0.z * katigSign) * kOut) - asfloat(stateIn.Load4(idx * 16 + 0)).z) * 0.1599999964237213134765625f) * katigMask);
                    foamAdd += clamp((max(length(params_boatVel.xz) - 1.0f, 0.0f) * 0.100000001490116119384765625f) * katigMask, 0.0f, 0.2800000011920928955078125f);
                }
            }
        }
        float _784 = clamp(asfloat(stateIn.Load4(idx * 16 + 0)).y + (clamp(fxSum, -1.2000000476837158203125f, 1.2000000476837158203125f) * dtScale), -2.599999904632568359375f, 2.599999904632568359375f);
        float _792 = clamp(asfloat(stateIn.Load4(idx * 16 + 0)).z + (clamp(fzSum, -1.2000000476837158203125f, 1.2000000476837158203125f) * dtScale), -2.599999904632568359375f, 2.599999904632568359375f);
        float _794 = clamp(params_window.w * 3.2999999523162841796875f, 0.0f, 0.14000000059604644775390625f);
        uint _876 = (uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx - 1, 0, n - 1));
        uint _895 = (uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx + 1, 0, n - 1));
        uint _914 = (uint(clamp(gz - 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1));
        uint _933 = (uint(clamp(gz + 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1));
        stateOut.Store4(idx * 16 + 0, asuint(float4(clamp(asfloat(stateIn.Load4(idx * 16 + 0)).x + (clamp(dhSum, -0.054999999701976776123046875f, 0.054999999701976776123046875f) * dtScale), -0.449999988079071044921875f, 0.449999988079071044921875f), _784, _792, clamp((clamp(((asfloat(stateIn.Load4(idx * 16 + 0)).w * (1.0f - _794)) + (((((asfloat(stateIn.Load4(_876 * 16 + 0)).w + asfloat(stateIn.Load4(_895 * 16 + 0)).w) + asfloat(stateIn.Load4(_914 * 16 + 0)).w) + asfloat(stateIn.Load4(_933 * 16 + 0)).w) * 0.25f) * _794)) - ((0.5f * ((_784 * (asfloat(stateIn.Load4(_895 * 16 + 0)).w - asfloat(stateIn.Load4(_876 * 16 + 0)).w)) + (_792 * (asfloat(stateIn.Load4(_933 * 16 + 0)).w - asfloat(stateIn.Load4(_914 * 16 + 0)).w)))) * clamp((0.23999999463558197021484375f * params_window.w) / cs, 0.0f, 0.449999988079071044921875f)), 0.0f, 1.0f) * exp((-0.800000011920928955078125f) * params_window.w)) + (9.59999942779541015625f * (clamp(foamAdd, 0.0f, 0.550000011920928955078125f) * params_window.w)), 0.0f, 0.7799999713897705078125f))));
        break;
    } while(false);
}

[numthreads(8, 8, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
