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
        uint _186 = min(params_grid.z, 64u);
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
                if (!(i < _186))
                {
                    _34_ladder_break = true;
                    break;
                }
                float4 _956 = asfloat(impulses.Load4(i * 32 + 16));
                if (asfloat(impulses.Load4(i * 32 + 0)).w <= 9.9999997473787516355514526367188e-05f)
                {
                    break;
                }
                float dx = wx - asfloat(impulses.Load4(i * 32 + 0)).x;
                float dz = wz - asfloat(impulses.Load4(i * 32 + 0)).y;
                float _227 = max(asfloat(impulses.Load4(i * 32 + 0)).z, cs * 0.85000002384185791015625f);
                float r2 = _227 * _227;
                float d2 = (dx * dx) + (dz * dz);
                if (d2 > (r2 * 6.5f))
                {
                    break;
                }
                float q = d2 / r2;
                float _241 = exp(q * (-1.5499999523162841796875f));
                if (_956.w > 0.5f)
                {
                    float dhDrop = (_956.y * _241) * asfloat(impulses.Load4(i * 32 + 0)).w;
                    sideSign = dhSum + dhDrop;
                    foamAdd_1 = foamAdd + clamp(abs(dhDrop) * 6.5f, 0.0f, 0.3499999940395355224609375f);
                    fxSum_1 = fxSum;
                    fzSum_1 = fzSum;
                }
                else
                {
                    float invD = 1.0f / sqrt(d2 + (r2 * 0.25f));
                    float radialPush = (((-_956.y) * _241) * 0.64999997615814208984375f) * asfloat(impulses.Load4(i * 32 + 0)).w;
                    sideSign = dhSum + (((((_956.y * (1.0f - (0.699999988079071044921875f * q))) * 0.054999999701976776123046875f) + ((((dx * _956.x) + (dz * _956.z)) * invD) * 0.0280000008642673492431640625f)) * _241) * asfloat(impulses.Load4(i * 32 + 0)).w);
                    foamAdd_1 = foamAdd + clamp(((((sqrt((_956.x * _956.x) + (_956.z * _956.z)) + abs(_956.y)) - 1.35000002384185791015625f) * _241) * 0.2199999988079071044921875f) * asfloat(impulses.Load4(i * 32 + 0)).w, 0.0f, 0.449999988079071044921875f);
                    fxSum_1 = fxSum + ((((_956.x * _241) * 0.7799999713897705078125f) + ((dx * invD) * radialPush)) * asfloat(impulses.Load4(i * 32 + 0)).w);
                    fzSum_1 = fzSum + ((((_956.z * _241) * 0.7799999713897705078125f) + ((dz * invD) * radialPush)) * asfloat(impulses.Load4(i * 32 + 0)).w);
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
        float _353 = clamp(params_boatHull.w, 0.0f, 1.0f);
        if (_353 > 0.00999999977648258209228515625f)
        {
            float4 wp4 = float4(wx, params_boatHull.z + 0.25f, wz, 1.0f);
            float _364 = dot(params_boatInvRow0, wp4);
            float _368 = dot(params_boatInvRow2, wp4);
            float _371 = max(params_boatHull.x, 0.5f);
            float _374 = max(params_boatHull.y, 0.100000001490116119384765625f);
            float _376 = abs(_368);
            float _389 = dot(params_boatInvRow2.xyz, params_boatVel.xyz);
            float _391 = max(-_389, 0.0f);
            float _392 = max(_389, 0.0f);
            float2 fwdXZ = -float2(params_boatInvRow2.x, params_boatInvRow2.z);
            if (_376 < (_371 + 1.39999997615814208984375f))
            {
                _7 = abs(_364) < (_374 + 1.7999999523162841796875f);
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float _422 = clamp(_376 / _371, 0.0f, 1.0f);
                float canoeW = _374 * pow(max(1.0f - (_422 * _422), 0.0f), 0.4199999868869781494140625f);
                if (_364 >= 0.0f)
                {
                    sideSign = 1.0f;
                }
                else
                {
                    sideSign = -1.0f;
                }
                float _440 = abs(_364);
                float hullMask = ((1.0f - smoothstep(canoeW * 0.550000011920928955078125f, canoeW + 0.23999999463558197021484375f, _440)) * (1.0f - smoothstep(_371 * 0.7799999713897705078125f, _371 + 0.2199999988079071044921875f, _376))) * _353;
                if (hullMask > 0.001000000047497451305389404296875f)
                {
                    float outPush = ((1.25f + (_391 * 0.7200000286102294921875f)) + (abs(dot(params_boatInvRow0.xyz, params_boatVel.xyz)) * 0.449999988079071044921875f)) * hullMask;
                    dhSum += (((((-0.540000021457672119140625f) * hullMask) - asfloat(stateIn.Load4(idx * 16 + 0)).x) * 0.4600000083446502685546875f) * hullMask);
                    fxSum += ((params_boatInvRow0.x * sideSign) * outPush);
                    fzSum += ((params_boatInvRow0.z * sideSign) * outPush);
                }
                float outsideX = _440 - canoeW;
                if (outsideX > (-0.100000001490116119384765625f))
                {
                    _7 = outsideX < 1.35000002384185791015625f;
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float collar = (exp(-pow(max(outsideX - 0.180000007152557373046875f, 0.0f) * 1.8181817531585693359375f, 2.0f)) * (1.0f - smoothstep(_371 * 0.75f, _371 + 0.85000002384185791015625f, _376))) * _353;
                    float _515 = exp(-pow((_368 + (_371 * 0.819999992847442626953125f)) * 0.740740716457366943359375f, 2.0f));
                    float bowJet = (clamp(_391 * 0.550000011920928955078125f, 0.0f, 2.400000095367431640625f) * _515) * collar;
                    dhSum += ((((0.04500000178813934326171875f + clamp(_391 * 0.064999997615814208984375f, 0.0f, 0.2199999988079071044921875f)) * _515) * collar) + (0.02199999988079071044921875f * collar));
                    foamAdd += clamp(((max(_391 - 1.25f, 0.0f) * 0.119999997317790985107421875f) * collar) * _515, 0.0f, 0.4799999892711639404296875f);
                    fxSum += ((((params_boatInvRow0.x * sideSign) * 0.819999992847442626953125f) + (fwdXZ.x * 0.519999980926513671875f)) * bowJet);
                    fzSum += ((((params_boatInvRow0.z * sideSign) * 0.819999992847442626953125f) + (fwdXZ.y * 0.519999980926513671875f)) * bowJet);
                }
                if (_391 > 1.25f)
                {
                    _7 = _368 > (_371 * 0.550000011920928955078125f);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _368 < (_371 + 1.25f);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    _7 = _440 < (_374 + 0.449999988079071044921875f);
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    float sternMask = ((exp(-pow((_368 - (_371 * 0.980000019073486328125f)) * 1.4285714626312255859375f, 2.0f)) * exp(-pow(_364 / (_374 * 0.85000002384185791015625f), 2.0f))) * _353) * clamp((_391 - 1.25f) * 0.2199999988079071044921875f, 0.0f, 0.85000002384185791015625f);
                    dhSum -= (0.085000000894069671630859375f * sternMask);
                    foamAdd += clamp(0.2199999988079071044921875f * sternMask, 0.0f, 0.36000001430511474609375f);
                }
                else
                {
                    if (_392 > 0.85000002384185791015625f)
                    {
                        _7 = _368 > (_371 * 0.550000011920928955078125f);
                    }
                    else
                    {
                        _7 = false;
                    }
                    if (_7)
                    {
                        float revZone = exp(-pow((_368 - _371) * 1.25f, 2.0f)) * exp(-pow(_364 / (_374 + 0.300000011920928955078125f), 2.0f));
                        dhSum += (((0.0599999986588954925537109375f * revZone) * _353) * clamp(_392 * 0.4000000059604644775390625f, 0.0f, 1.0f));
                        foamAdd += ((0.1599999964237213134765625f * revZone) * _353);
                    }
                }
            }
            float _665 = abs(_364);
            float _668 = abs(_665 - 2.2999999523162841796875f);
            if (_668 < 0.75f)
            {
                _7 = _376 < 2.650000095367431640625f;
            }
            else
            {
                _7 = false;
            }
            if (_7)
            {
                float katigMask = ((1.0f - smoothstep(0.100000001490116119384765625f, 0.3400000035762786865234375f, _668)) * (1.0f - smoothstep(1.89999997615814208984375f, 2.4500000476837158203125f, _376))) * _353;
                if (_665 >= 2.2999999523162841796875f)
                {
                    sideSign = 1.0f;
                }
                else
                {
                    sideSign = -1.0f;
                }
                if (_364 >= 0.0f)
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
                    float kPush = (0.449999988079071044921875f + (_391 * 0.550000011920928955078125f)) * katigMask;
                    dhSum += (((((-0.2199999988079071044921875f) * katigMask) - asfloat(stateIn.Load4(idx * 16 + 0)).x) * 0.319999992847442626953125f) * katigMask);
                    foamAdd += clamp((max(length(params_boatVel.xz) - 1.60000002384185791015625f, 0.0f) * 0.070000000298023223876953125f) * katigMask, 0.0f, 0.25f);
                    fxSum += ((params_boatInvRow0.x * katigSign) * kPush);
                    fzSum += ((params_boatInvRow0.z * katigSign) * kPush);
                }
                float kBow = (exp(-pow((_368 + 2.150000095367431640625f) * 1.53846156597137451171875f, 2.0f)) * exp(-pow(_668 * 2.380952358245849609375f, 2.0f))) * _353;
                if (_391 > 1.39999997615814208984375f)
                {
                    _7 = kBow > 0.00999999977648258209228515625f;
                }
                else
                {
                    _7 = false;
                }
                if (_7)
                {
                    dhSum += (clamp(_391 * 0.0320000015199184417724609375f, 0.0f, 0.10999999940395355224609375f) * kBow);
                    foamAdd += clamp(((_391 - 1.39999997615814208984375f) * 0.070000000298023223876953125f) * kBow, 0.0f, 0.23999999463558197021484375f);
                }
            }
        }
        float _793 = clamp(asfloat(stateIn.Load4(idx * 16 + 0)).y + (clamp(fxSum, -4.599999904632568359375f, 4.599999904632568359375f) * dtScale), -5.599999904632568359375f, 5.599999904632568359375f);
        float _801 = clamp(asfloat(stateIn.Load4(idx * 16 + 0)).z + (clamp(fzSum, -4.599999904632568359375f, 4.599999904632568359375f) * dtScale), -5.599999904632568359375f, 5.599999904632568359375f);
        float _803 = clamp(params_window.w * 2.7000000476837158203125f, 0.0f, 0.14000000059604644775390625f);
        uint _885 = (uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx - 1, 0, n - 1));
        uint _904 = (uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx + 1, 0, n - 1));
        uint _923 = (uint(clamp(gz - 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1));
        uint _942 = (uint(clamp(gz + 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1));
        stateOut.Store4(idx * 16 + 0, asuint(float4(clamp(asfloat(stateIn.Load4(idx * 16 + 0)).x + (clamp(dhSum, -0.23999999463558197021484375f, 0.23999999463558197021484375f) * dtScale), -0.7799999713897705078125f, 0.7799999713897705078125f), _793, _801, clamp((clamp(((asfloat(stateIn.Load4(idx * 16 + 0)).w * (1.0f - _803)) + (((((asfloat(stateIn.Load4(_885 * 16 + 0)).w + asfloat(stateIn.Load4(_904 * 16 + 0)).w) + asfloat(stateIn.Load4(_923 * 16 + 0)).w) + asfloat(stateIn.Load4(_942 * 16 + 0)).w) * 0.25f) * _803)) - ((0.5f * ((_793 * (asfloat(stateIn.Load4(_904 * 16 + 0)).w - asfloat(stateIn.Load4(_885 * 16 + 0)).w)) + (_801 * (asfloat(stateIn.Load4(_942 * 16 + 0)).w - asfloat(stateIn.Load4(_923 * 16 + 0)).w)))) * clamp((0.23999999463558197021484375f * params_window.w) / cs, 0.0f, 0.449999988079071044921875f)), 0.0f, 1.0f) * exp((-0.949999988079071044921875f) * params_window.w)) + (8.3999996185302734375f * (clamp(foamAdd, 0.0f, 0.64999997615814208984375f) * params_window.w)), 0.0f, 0.819999992847442626953125f))));
        break;
    } while(false);
}

[numthreads(8, 8, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
