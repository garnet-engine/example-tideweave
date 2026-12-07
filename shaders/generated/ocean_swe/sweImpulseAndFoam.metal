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
        uint _186 = min(params.grid.z, 64u);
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
                if (!(i < _186))
                {
                    _34_ladder_break = true;
                    break;
                }
                float4 _956 = impulses._member0[i].velMode;
                if (impulses._member0[i].posRad.w <= 9.9999997473787516355514526367188e-05)
                {
                    break;
                }
                float dx = wx - impulses._member0[i].posRad.x;
                float dz = wz - impulses._member0[i].posRad.y;
                float _227 = precise::max(impulses._member0[i].posRad.z, cs * 0.85000002384185791015625);
                float r2 = _227 * _227;
                float d2 = (dx * dx) + (dz * dz);
                if (d2 > (r2 * 6.5))
                {
                    break;
                }
                float q = d2 / r2;
                float _241 = exp(q * (-1.5499999523162841796875));
                if (_956.w > 0.5)
                {
                    float dhDrop = (_956.y * _241) * impulses._member0[i].posRad.w;
                    sideSign = dhSum + dhDrop;
                    foamAdd_1 = foamAdd + fast::clamp(abs(dhDrop) * 6.5, 0.0, 0.3499999940395355224609375);
                    fxSum_1 = fxSum;
                    fzSum_1 = fzSum;
                }
                else
                {
                    float invD = 1.0 / sqrt(d2 + (r2 * 0.25));
                    float radialPush = (((-_956.y) * _241) * 0.64999997615814208984375) * impulses._member0[i].posRad.w;
                    sideSign = dhSum + (((((_956.y * (1.0 - (0.699999988079071044921875 * q))) * 0.054999999701976776123046875) + ((((dx * _956.x) + (dz * _956.z)) * invD) * 0.0280000008642673492431640625)) * _241) * impulses._member0[i].posRad.w);
                    foamAdd_1 = foamAdd + fast::clamp(((((sqrt((_956.x * _956.x) + (_956.z * _956.z)) + abs(_956.y)) - 1.35000002384185791015625) * _241) * 0.2199999988079071044921875) * impulses._member0[i].posRad.w, 0.0, 0.449999988079071044921875);
                    fxSum_1 = fxSum + ((((_956.x * _241) * 0.7799999713897705078125) + ((dx * invD) * radialPush)) * impulses._member0[i].posRad.w);
                    fzSum_1 = fzSum + ((((_956.z * _241) * 0.7799999713897705078125) + ((dz * invD) * radialPush)) * impulses._member0[i].posRad.w);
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
        float _353 = fast::clamp(params.boatHull.w, 0.0, 1.0);
        if (_353 > 0.00999999977648258209228515625)
        {
            float4 wp4 = float4(wx, params.boatHull.z + 0.25, wz, 1.0);
            float _364 = dot(params.boatInvRow0, wp4);
            float _368 = dot(params.boatInvRow2, wp4);
            float _371 = precise::max(params.boatHull.x, 0.5);
            float _374 = precise::max(params.boatHull.y, 0.100000001490116119384765625);
            float _376 = abs(_368);
            float _389 = dot(params.boatInvRow2.xyz, params.boatVel.xyz);
            float _391 = precise::max(-_389, 0.0);
            float _392 = precise::max(_389, 0.0);
            float2 fwdXZ = -float2(params.boatInvRow2.x, params.boatInvRow2.z);
            if (_376 < (_371 + 1.39999997615814208984375))
            {
                _7 = abs(_364) < (_374 + 1.7999999523162841796875);
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float _422 = fast::clamp(_376 / _371, 0.0, 1.0);
                float canoeW = _374 * powr(precise::max(1.0 - (_422 * _422), 0.0), 0.4199999868869781494140625);
                if (_364 >= 0.0)
                {
                    sideSign = 1.0;
                }
                else
                {
                    sideSign = -1.0;
                }
                float _440 = abs(_364);
                float hullMask = ((1.0 - smoothstep(canoeW * 0.550000011920928955078125, canoeW + 0.23999999463558197021484375, _440)) * (1.0 - smoothstep(_371 * 0.7799999713897705078125, _371 + 0.2199999988079071044921875, _376))) * _353;
                if (hullMask > 0.001000000047497451305389404296875)
                {
                    float outPush = ((1.25 + (_391 * 0.7200000286102294921875)) + (abs(dot(params.boatInvRow0.xyz, params.boatVel.xyz)) * 0.449999988079071044921875)) * hullMask;
                    dhSum += (((((-0.540000021457672119140625) * hullMask) - stateIn._member0[idx].x) * 0.4600000083446502685546875) * hullMask);
                    fxSum += ((params.boatInvRow0.x * sideSign) * outPush);
                    fzSum += ((params.boatInvRow0.z * sideSign) * outPush);
                }
                float outsideX = _440 - canoeW;
                if (outsideX > (-0.100000001490116119384765625))
                {
                    _7 = outsideX < 1.35000002384185791015625;
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float collar = (exp(-powr(precise::max(outsideX - 0.180000007152557373046875, 0.0) * 1.8181817531585693359375, 2.0)) * (1.0 - smoothstep(_371 * 0.75, _371 + 0.85000002384185791015625, _376))) * _353;
                    float _515 = exp(-powr((_368 + (_371 * 0.819999992847442626953125)) * 0.740740716457366943359375, 2.0));
                    float bowJet = (fast::clamp(_391 * 0.550000011920928955078125, 0.0, 2.400000095367431640625) * _515) * collar;
                    dhSum += ((((0.04500000178813934326171875 + fast::clamp(_391 * 0.064999997615814208984375, 0.0, 0.2199999988079071044921875)) * _515) * collar) + (0.02199999988079071044921875 * collar));
                    foamAdd += fast::clamp(((precise::max(_391 - 1.25, 0.0) * 0.119999997317790985107421875) * collar) * _515, 0.0, 0.4799999892711639404296875);
                    fxSum += ((((params.boatInvRow0.x * sideSign) * 0.819999992847442626953125) + (fwdXZ.x * 0.519999980926513671875)) * bowJet);
                    fzSum += ((((params.boatInvRow0.z * sideSign) * 0.819999992847442626953125) + (fwdXZ.y * 0.519999980926513671875)) * bowJet);
                }
                if (_391 > 1.25)
                {
                    _7 = _368 > (_371 * 0.550000011920928955078125);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _368 < (_371 + 1.25);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _440 < (_374 + 0.449999988079071044921875);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float sternMask = ((exp(-powr((_368 - (_371 * 0.980000019073486328125)) * 1.4285714626312255859375, 2.0)) * exp(-powr(_364 / (_374 * 0.85000002384185791015625), 2.0))) * _353) * fast::clamp((_391 - 1.25) * 0.2199999988079071044921875, 0.0, 0.85000002384185791015625);
                    dhSum -= (0.085000000894069671630859375 * sternMask);
                    foamAdd += fast::clamp(0.2199999988079071044921875 * sternMask, 0.0, 0.36000001430511474609375);
                }
                else
                {
                    if (_392 > 0.85000002384185791015625)
                    {
                        _7 = _368 > (_371 * 0.550000011920928955078125);
                    }
                    else
                    {
                        _7 = false;
                    }
                    if (_7)
                    {
                        float revZone = exp(-powr((_368 - _371) * 1.25, 2.0)) * exp(-powr(_364 / (_374 + 0.300000011920928955078125), 2.0));
                        dhSum += (((0.0599999986588954925537109375 * revZone) * _353) * fast::clamp(_392 * 0.4000000059604644775390625, 0.0, 1.0));
                        foamAdd += ((0.1599999964237213134765625 * revZone) * _353);
                    }
                }
            }
            float _665 = abs(_364);
            float _668 = abs(_665 - 2.2999999523162841796875);
            if (_668 < 0.75)
            {
                _7 = _376 < 2.650000095367431640625;
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float katigMask = ((1.0 - smoothstep(0.100000001490116119384765625, 0.3400000035762786865234375, _668)) * (1.0 - smoothstep(1.89999997615814208984375, 2.4500000476837158203125, _376))) * _353;
                if (_665 >= 2.2999999523162841796875)
                {
                    sideSign = 1.0;
                }
                else
                {
                    sideSign = -1.0;
                }
                if (_364 >= 0.0)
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
                    float kPush = (0.449999988079071044921875 + (_391 * 0.550000011920928955078125)) * katigMask;
                    dhSum += (((((-0.2199999988079071044921875) * katigMask) - stateIn._member0[idx].x) * 0.319999992847442626953125) * katigMask);
                    foamAdd += fast::clamp((precise::max(length(params.boatVel.xz) - 1.60000002384185791015625, 0.0) * 0.070000000298023223876953125) * katigMask, 0.0, 0.25);
                    fxSum += ((params.boatInvRow0.x * katigSign) * kPush);
                    fzSum += ((params.boatInvRow0.z * katigSign) * kPush);
                }
                float kBow = (exp(-powr((_368 + 2.150000095367431640625) * 1.53846156597137451171875, 2.0)) * exp(-powr(_668 * 2.380952358245849609375, 2.0))) * _353;
                if (_391 > 1.39999997615814208984375)
                {
                    _7 = kBow > 0.00999999977648258209228515625;
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    dhSum += (fast::clamp(_391 * 0.0320000015199184417724609375, 0.0, 0.10999999940395355224609375) * kBow);
                    foamAdd += fast::clamp(((_391 - 1.39999997615814208984375) * 0.070000000298023223876953125) * kBow, 0.0, 0.23999999463558197021484375);
                }
            }
        }
        float _793 = fast::clamp(stateIn._member0[idx].y + (fast::clamp(fxSum, -4.599999904632568359375, 4.599999904632568359375) * dtScale), -5.599999904632568359375, 5.599999904632568359375);
        float _801 = fast::clamp(stateIn._member0[idx].z + (fast::clamp(fzSum, -4.599999904632568359375, 4.599999904632568359375) * dtScale), -5.599999904632568359375, 5.599999904632568359375);
        float _803 = fast::clamp(params.window.w * 2.7000000476837158203125, 0.0, 0.14000000059604644775390625);
        uint _885 = (uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx - 1, 0, n - 1));
        uint _904 = (uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx + 1, 0, n - 1));
        uint _923 = (uint(clamp(gz - 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1));
        uint _942 = (uint(clamp(gz + 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1));
        stateOut._member0[idx] = float4(fast::clamp(stateIn._member0[idx].x + (fast::clamp(dhSum, -0.23999999463558197021484375, 0.23999999463558197021484375) * dtScale), -0.7799999713897705078125, 0.7799999713897705078125), _793, _801, fast::clamp((fast::clamp(((stateIn._member0[idx].w * (1.0 - _803)) + (((((stateIn._member0[_885].w + stateIn._member0[_904].w) + stateIn._member0[_923].w) + stateIn._member0[_942].w) * 0.25) * _803)) - ((0.5 * ((_793 * (stateIn._member0[_904].w - stateIn._member0[_885].w)) + (_801 * (stateIn._member0[_942].w - stateIn._member0[_923].w)))) * fast::clamp((0.23999999463558197021484375 * params.window.w) / cs, 0.0, 0.449999988079071044921875)), 0.0, 1.0) * exp((-0.949999988079071044921875) * params.window.w)) + (8.3999996185302734375 * (fast::clamp(foamAdd, 0.0, 0.64999997615814208984375) * params.window.w)), 0.0, 0.819999992847442626953125));
        break;
    } while(false);
}

