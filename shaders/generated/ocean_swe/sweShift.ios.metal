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

struct RWStructuredBuffer
{
    float4 _member0[1];
};

struct StructuredBuffer
{
    float4 _member0[1];
};

kernel void sweShift(constant SweParams_std140& params [[buffer(0)]], device StructuredBuffer& stateIn [[buffer(1)]], device RWStructuredBuffer& stateOut [[buffer(2)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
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
        int sx = gx + int(round(params.stepParams.y));
        int sz = gz + int(round(params.stepParams.z));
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
            stateOut._member0[dst] = float4(0.0);
        }
        else
        {
            stateOut._member0[dst] = stateIn._member0[uint((sz * n) + sx)];
        }
        break;
    } while(false);
}

