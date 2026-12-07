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
    uint _member0[1];
};

kernel void sweCausticsClear(constant SweParams_std140& params [[buffer(0)]], device RWStructuredBuffer& causticBins [[buffer(6)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
{
    do
    {
        bool _7;
        if (gl_GlobalInvocationID.x >= params.grid.y)
        {
            _7 = true;
        }
        else
        {
            _7 = gl_GlobalInvocationID.y >= params.grid.y;
        }
        if (_7)
        {
            break;
        }
        causticBins._member0[(gl_GlobalInvocationID.y * params.grid.y) + gl_GlobalInvocationID.x] = 0u;
        break;
    } while(false);
}

