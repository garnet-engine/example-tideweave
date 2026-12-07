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

RWByteAddressBuffer stateOut : register(u2, space0);
ByteAddressBuffer stateIn : register(t1, space0);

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
        int sx = gx + int(round(params_stepParams.y));
        int sz = gz + int(round(params_stepParams.z));
        uint dst = uint((gz * n) + gx);
        if (sx < 0)
        {
            _7 = true;
        }
        else
        {
            _7 = sx >= n;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = sz < 0;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = sz >= n;
        }
        if (_7)
        {
            stateOut.Store4(dst * 16 + 0, asuint(0.0f.xxxx));
        }
        else
        {
            stateOut.Store4(dst * 16 + 0, asuint(asfloat(stateIn.Load4(uint((sz * n) + sx) * 16 + 0))));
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
