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

ByteAddressBuffer stateIn : register(t1, space0);
ByteAddressBuffer bathymetry : register(t3, space0);
RWByteAddressBuffer stateOut : register(u2, space0);
RWTexture2D<float4> outImage : register(u5, space0);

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
        float4 _63 = asfloat(stateIn.Load4(idx * 16 + 0));
        float hNext;
        if (asfloat(bathymetry.Load2(idx * 8 + 0)).y <= 0.5f)
        {
            float _91 = clamp(params_stepParams.x * 0.749999940395355224609375f, 0.0f, 0.006000000052154064178466796875f);
            int _100 = gx - 1;
            int _101 = gz - 1;
            uint _322 = (uint(clamp(_101, 0, n - 1)) * params_grid.x) + uint(clamp(_100, 0, n - 1));
            uint _342 = (uint(clamp(_101, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1));
            int _127 = gx + 1;
            uint _361 = (uint(clamp(_101, 0, n - 1)) * params_grid.x) + uint(clamp(_127, 0, n - 1));
            uint _380 = (uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(_100, 0, n - 1));
            uint _399 = (uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(_127, 0, n - 1));
            int _131 = gz + 1;
            uint _418 = (uint(clamp(_131, 0, n - 1)) * params_grid.x) + uint(clamp(_100, 0, n - 1));
            uint _437 = (uint(clamp(_131, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1));
            uint _456 = (uint(clamp(_131, 0, n - 1)) * params_grid.x) + uint(clamp(_127, 0, n - 1));
            float hS = (_63.x * (1.0f - _91)) + ((((((asfloat(stateIn.Load4(_342 * 16 + 0)).x + asfloat(stateIn.Load4(_380 * 16 + 0)).x) + asfloat(stateIn.Load4(_399 * 16 + 0)).x) + asfloat(stateIn.Load4(_437 * 16 + 0)).x) * 0.20000000298023223876953125f) + ((((asfloat(stateIn.Load4(_322 * 16 + 0)).x + asfloat(stateIn.Load4(_361 * 16 + 0)).x) + asfloat(stateIn.Load4(_418 * 16 + 0)).x) + asfloat(stateIn.Load4(_456 * 16 + 0)).x) * 0.0500000007450580596923828125f)) * _91);
            float _470;
            do
            {
                int _475 = n - 1;
                int _479 = min(min(gx, gz), min((_475 - gx), (_475 - gz)));
                if (_479 >= 4)
                {
                    _470 = 1.0f;
                    break;
                }
                _470 = 0.7799999713897705078125f + (0.054999999701976776123046875f * float(_479));
                break;
            } while(false);
            hNext = clamp(((hS - ((clamp(2.349999904632568359375f + hS, 0.449999988079071044921875f, 3.2000000476837158203125f) * ((((((asfloat(stateIn.Load4(_361 * 16 + 0)).y + (2.0f * asfloat(stateIn.Load4(_399 * 16 + 0)).y)) + asfloat(stateIn.Load4(_456 * 16 + 0)).y) - ((asfloat(stateIn.Load4(_322 * 16 + 0)).y + (2.0f * asfloat(stateIn.Load4(_380 * 16 + 0)).y)) + asfloat(stateIn.Load4(_418 * 16 + 0)).y)) * 0.25f) + ((((asfloat(stateIn.Load4(_418 * 16 + 0)).z + (2.0f * asfloat(stateIn.Load4(_437 * 16 + 0)).z)) + asfloat(stateIn.Load4(_456 * 16 + 0)).z) - ((asfloat(stateIn.Load4(_322 * 16 + 0)).z + (2.0f * asfloat(stateIn.Load4(_342 * 16 + 0)).z)) + asfloat(stateIn.Load4(_361 * 16 + 0)).z)) * 0.25f)) * (0.5f / (params_window.z / float(n))))) * params_stepParams.x)) * exp((-0.07999999821186065673828125f) * params_stepParams.x)) * _470, -0.819999992847442626953125f, 0.819999992847442626953125f);
        }
        else
        {
            hNext = 0.0f;
        }
        stateOut.Store4(idx * 16 + 0, asuint(float4(hNext, _63.yzw)));
        if ((params_grid.w & 1u) != 0u)
        {
            float inv2dx = 0.5f / (params_window.z / float(n));
            float dhdx = (asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx + 1, 0, n - 1))) * 16 + 0)).x - asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx - 1, 0, n - 1))) * 16 + 0)).x) * inv2dx;
            float dhdz = (asfloat(stateIn.Load4(((uint(clamp(gz + 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).x - asfloat(stateIn.Load4(((uint(clamp(gz - 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).x) * inv2dx;
            float invLen = 1.0f / sqrt(((dhdx * dhdx) + 1.0f) + (dhdz * dhdz));
            outImage[uint2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)] = float4(clamp((hNext * 0.58823525905609130859375f) + 0.5f, 0.0f, 1.0f), clamp((((-dhdx) * invLen) * 0.5f) + 0.5f, 0.0f, 1.0f), clamp((((-dhdz) * invLen) * 0.5f) + 0.5f, 0.0f, 1.0f), clamp(_63.w, 0.0f, 1.0f));
        }
        break;
    } while(false);
}

[numthreads(8, 8, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
