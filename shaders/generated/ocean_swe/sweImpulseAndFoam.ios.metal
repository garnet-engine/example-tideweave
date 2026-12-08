#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

struct SweParams_std140
{
    uint4 grid;
    float4 window;
    float4 stepParams;
    float4 sunDir;
    float4 boatInvRow0;
    float4 boatInvRow1;
    float4 boatInvRow2;
    float4 boatHull;
    float4 boatVel;
};

struct StructuredBuffer
{
    float2 _member0[1];
};

struct RWStructuredBuffer
{
    float4 _member0[1];
};

struct StructuredBuffer_1
{
    float4 _member0[1];
};

struct SweImpulse_std430
{
    float4 posRad;
    float4 velMode;
};

struct StructuredBuffer_2
{
    SweImpulse_std430 _member0[1];
};

kernel void sweImpulseAndFoam(constant SweParams_std140& params [[buffer(0)]], device StructuredBuffer_1& stateIn [[buffer(1)]], device RWStructuredBuffer& stateOut [[buffer(2)]], device StructuredBuffer& bathymetry [[buffer(3)]], device StructuredBuffer_2& impulses [[buffer(4)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
{
    do
    {
        int n = int(params.grid.x);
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
        if (bathymetry._member0[idx].y > 0.5)
        {
            stateOut._member0[idx] = float4(0.0);
            break;
        }
        float cs = params.window.z / float(n);
        float dtScale = params.window.w * 60.0;
        float wx = params.window.x + ((float(gx) + 0.5) * cs);
        float wz = params.window.y + ((float(gz) + 0.5) * cs);
        uint _181 = min(params.grid.z, 64u);
        uint i = 0u;
        float dhSum = 0.0;
        float foamAdd = 0.0;
        float fxSum = 0.0;
        float fzSum = 0.0;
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
                float4 _947 = impulses._member0[i].velMode;
                if (impulses._member0[i].posRad.w <= 9.9999997473787516355514526367188e-05)
                {
                    break;
                }
                float dx = wx - impulses._member0[i].posRad.x;
                float dz = wz - impulses._member0[i].posRad.y;
                float _222 = precise::max(impulses._member0[i].posRad.z, cs * 0.85000002384185791015625);
                float r2 = _222 * _222;
                float d2 = (dx * dx) + (dz * dz);
                if (d2 > (r2 * 6.5))
                {
                    break;
                }
                float q = d2 / r2;
                float _236 = exp(q * (-1.5499999523162841796875));
                if (_947.w > 0.5)
                {
                    float dhDrop = (_947.y * _236) * impulses._member0[i].posRad.w;
                    sideSign = dhSum + dhDrop;
                    foamAdd_1 = foamAdd + fast::clamp(abs(dhDrop) * 6.5, 0.0, 0.3499999940395355224609375);
                    fxSum_1 = fxSum;
                    fzSum_1 = fzSum;
                }
                else
                {
                    float invD = 1.0 / sqrt(d2 + (r2 * 0.25));
                    float radialPush = (((-_947.y) * _236) * 0.180000007152557373046875) * impulses._member0[i].posRad.w;
                    sideSign = dhSum + (((((_947.y * (1.0 - (0.699999988079071044921875 * q))) * 0.01400000043213367462158203125) + ((((dx * _947.x) + (dz * _947.z)) * invD) * 0.004999999888241291046142578125)) * _236) * impulses._member0[i].posRad.w);
                    foamAdd_1 = foamAdd + fast::clamp(((((sqrt((_947.x * _947.x) + (_947.z * _947.z)) + abs(_947.y)) - 1.10000002384185791015625) * _236) * 0.20000000298023223876953125) * impulses._member0[i].posRad.w, 0.0, 0.4199999868869781494140625);
                    fxSum_1 = fxSum + ((((_947.x * _236) * 0.20000000298023223876953125) + ((dx * invD) * radialPush)) * impulses._member0[i].posRad.w);
                    fzSum_1 = fzSum + ((((_947.z * _236) * 0.20000000298023223876953125) + ((dz * invD) * radialPush)) * impulses._member0[i].posRad.w);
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
        float _347 = fast::clamp(params.boatHull.w, 0.0, 1.0);
        if (_347 > 0.00999999977648258209228515625)
        {
            float4 wp4 = float4(wx, params.boatHull.z + 0.25, wz, 1.0);
            float _358 = dot(params.boatInvRow0, wp4);
            float _362 = dot(params.boatInvRow2, wp4);
            float _365 = precise::max(params.boatHull.x, 0.5);
            float _368 = precise::max(params.boatHull.y, 0.100000001490116119384765625);
            float _370 = abs(_362);
            float _383 = dot(params.boatInvRow2.xyz, params.boatVel.xyz);
            float _385 = precise::max(-_383, 0.0);
            float2 fwdXZ = -float2(params.boatInvRow2.x, params.boatInvRow2.z);
            if (_370 < (_365 + 1.39999997615814208984375))
            {
                _7 = abs(_358) < (_368 + 1.7999999523162841796875);
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float _416 = fast::clamp(_370 / _365, 0.0, 1.0);
                float canoeW = _368 * powr(precise::max(1.0 - (_416 * _416), 0.0), 0.4199999868869781494140625);
                if (_358 >= 0.0)
                {
                    sideSign = 1.0;
                }
                else
                {
                    sideSign = -1.0;
                }
                float _431 = abs(_358);
                float hullMask = ((1.0 - smoothstep(canoeW * 0.3499999940395355224609375, canoeW + 0.3499999940395355224609375, _431)) * (1.0 - smoothstep(_365 * 0.64999997615814208984375, _365 + 0.3499999940395355224609375, _370))) * _347;
                if (hullMask > 0.001000000047497451305389404296875)
                {
                    float targetOut = fast::clamp((_385 * 0.14000000059604644775390625) + (abs(dot(params.boatInvRow0.xyz, params.boatVel.xyz)) * 0.119999997317790985107421875), 0.0, 0.75) * hullMask;
                    dhSum += (((((-0.14000000059604644775390625) * hullMask) - stateIn._member0[idx].x) * 0.0900000035762786865234375) * hullMask);
                    fxSum += (((((params.boatInvRow0.x * sideSign) * targetOut) - stateIn._member0[idx].y) * 0.2199999988079071044921875) * hullMask);
                    fzSum += (((((params.boatInvRow0.z * sideSign) * targetOut) - stateIn._member0[idx].z) * 0.2199999988079071044921875) * hullMask);
                }
                float outsideX = _431 - canoeW;
                if (outsideX > (-0.100000001490116119384765625))
                {
                    _7 = outsideX < 1.5499999523162841796875;
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float collar = (exp(-powr(precise::max(outsideX - 0.25, 0.0) * 1.53846156597137451171875, 2.0)) * (1.0 - smoothstep(_365 * 0.699999988079071044921875, _365 + 0.949999988079071044921875, _370))) * _347;
                    float _517 = exp(-powr((_362 + (_365 * 0.800000011920928955078125)) * 0.689655125141143798828125, 2.0));
                    float targetJet = (fast::clamp(_385 * 0.119999997317790985107421875, 0.0, 0.60000002384185791015625) * _517) * collar;
                    dhSum += (((precise::max(((fast::clamp(_385 * 0.017999999225139617919921875, 0.0, 0.10999999940395355224609375) * _517) * collar) - stateIn._member0[idx].x, 0.0) * 0.1599999964237213134765625) * _517) * collar);
                    foamAdd += fast::clamp(((precise::max(_385 - 0.800000011920928955078125, 0.0) * 0.14000000059604644775390625) * collar) * _517, 0.0, 0.4799999892711639404296875);
                    fxSum += ((((((((params.boatInvRow0.x * sideSign) * 0.819999992847442626953125) + (fwdXZ.x * 0.519999980926513671875)) * targetJet) - stateIn._member0[idx].y) * 0.1599999964237213134765625) * _517) * collar);
                    fzSum += ((((((((params.boatInvRow0.z * sideSign) * 0.819999992847442626953125) + (fwdXZ.y * 0.519999980926513671875)) * targetJet) - stateIn._member0[idx].z) * 0.1599999964237213134765625) * _517) * collar);
                }
                if (_385 > 0.85000002384185791015625)
                {
                    _7 = _362 > (_365 * 0.550000011920928955078125);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _362 < (_365 + 1.35000002384185791015625);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _431 < (_368 + 0.4000000059604644775390625);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float sternMask = ((exp(-powr((_362 - (_365 * 0.980000019073486328125)) * 1.33333337306976318359375, 2.0)) * exp(-powr(_358 / (_368 * 0.75), 2.0))) * _347) * fast::clamp((_385 - 0.85000002384185791015625) * 0.1599999964237213134765625, 0.0, 0.64999997615814208984375);
                    dhSum += (((((-0.0599999986588954925537109375) * sternMask) - stateIn._member0[idx].x) * 0.100000001490116119384765625) * sternMask);
                    foamAdd += fast::clamp(0.23999999463558197021484375 * sternMask, 0.0, 0.36000001430511474609375);
                }
                else
                {
                    if (precise::max(_383, 0.0) > 0.85000002384185791015625)
                    {
                        _7 = _362 > (_365 * 0.550000011920928955078125);
                    }
                    else
                    {
                        _7 = false;
                    }
                    if (_7)
                    {
                        float revZone = exp(-powr((_362 - _365) * 1.1764705181121826171875, 2.0)) * exp(-powr(_358 / (_368 + 0.300000011920928955078125), 2.0));
                        dhSum += (((((0.0500000007450580596923828125 * revZone) - stateIn._member0[idx].x) * 0.100000001490116119384765625) * revZone) * _347);
                        foamAdd += ((0.180000007152557373046875 * revZone) * _347);
                    }
                }
            }
            float _686 = abs(_358);
            float _689 = abs(_686 - 2.2999999523162841796875);
            if (_689 < 0.85000002384185791015625)
            {
                _7 = _370 < 2.650000095367431640625;
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float katigMask = ((1.0 - smoothstep(0.07999999821186065673828125, 0.4199999868869781494140625, _689)) * (1.0 - smoothstep(1.85000002384185791015625, 2.4500000476837158203125, _370))) * _347;
                if (_686 >= 2.2999999523162841796875)
                {
                    sideSign = 1.0;
                }
                else
                {
                    sideSign = -1.0;
                }
                if (_358 >= 0.0)
                {
                    foamAdd_1 = 1.0;
                }
                else
                {
                    foamAdd_1 = -1.0;
                }
                float katigSign = sideSign * foamAdd_1;
                if (katigMask > 0.001000000047497451305389404296875)
                {
                    float kOut = fast::clamp(_385 * 0.0900000035762786865234375, 0.0, 0.449999988079071044921875) * katigMask;
                    dhSum += (((((-0.0599999986588954925537109375) * katigMask) - stateIn._member0[idx].x) * 0.07999999821186065673828125) * katigMask);
                    fxSum += (((((params.boatInvRow0.x * katigSign) * kOut) - stateIn._member0[idx].y) * 0.1599999964237213134765625) * katigMask);
                    fzSum += (((((params.boatInvRow0.z * katigSign) * kOut) - stateIn._member0[idx].z) * 0.1599999964237213134765625) * katigMask);
                    foamAdd += fast::clamp((precise::max(length(params.boatVel.xz) - 1.0, 0.0) * 0.100000001490116119384765625) * katigMask, 0.0, 0.2800000011920928955078125);
                }
            }
        }
        float _784 = fast::clamp(stateIn._member0[idx].y + (fast::clamp(fxSum, -1.2000000476837158203125, 1.2000000476837158203125) * dtScale), -2.599999904632568359375, 2.599999904632568359375);
        float _792 = fast::clamp(stateIn._member0[idx].z + (fast::clamp(fzSum, -1.2000000476837158203125, 1.2000000476837158203125) * dtScale), -2.599999904632568359375, 2.599999904632568359375);
        float _794 = fast::clamp(params.window.w * 3.2999999523162841796875, 0.0, 0.14000000059604644775390625);
        uint _876 = (uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx - 1, 0, n - 1));
        uint _895 = (uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx + 1, 0, n - 1));
        uint _914 = (uint(clamp(gz - 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1));
        uint _933 = (uint(clamp(gz + 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1));
        stateOut._member0[idx] = float4(fast::clamp(stateIn._member0[idx].x + (fast::clamp(dhSum, -0.054999999701976776123046875, 0.054999999701976776123046875) * dtScale), -0.449999988079071044921875, 0.449999988079071044921875), _784, _792, fast::clamp((fast::clamp(((stateIn._member0[idx].w * (1.0 - _794)) + (((((stateIn._member0[_876].w + stateIn._member0[_895].w) + stateIn._member0[_914].w) + stateIn._member0[_933].w) * 0.25) * _794)) - ((0.5 * ((_784 * (stateIn._member0[_895].w - stateIn._member0[_876].w)) + (_792 * (stateIn._member0[_933].w - stateIn._member0[_914].w)))) * fast::clamp((0.23999999463558197021484375 * params.window.w) / cs, 0.0, 0.449999988079071044921875)), 0.0, 1.0) * exp((-0.800000011920928955078125) * params.window.w)) + (9.59999942779541015625 * (fast::clamp(foamAdd, 0.0, 0.550000011920928955078125) * params.window.w)), 0.0, 0.7799999713897705078125));
        break;
    } while(false);
}

