#pragma clang diagnostic ignored "-Wunused-variable"

#include <metal_stdlib>
#include <simd/simd.h>
#include <metal_atomic>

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

struct StructuredBuffer_1
{
    float4 _member0[1];
};

struct RWStructuredBuffer
{
    uint _member0[1];
};

kernel void sweCausticsScatter(constant SweParams_std140& params [[buffer(0)]], device StructuredBuffer_1& stateIn [[buffer(1)]], device StructuredBuffer& bathymetry [[buffer(3)]], device RWStructuredBuffer& causticBins [[buffer(6)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
{
    do
    {
        int n = int(params.grid.x);
        int cn = int(params.grid.y);
        int gx = int(gl_GlobalInvocationID.x);
        int gz = int(gl_GlobalInvocationID.y);
        bool _7;
        if (gx <= 0)
        {
            _7 = true;
        }
        else
        {
            _7 = gx >= (n - 1);
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = gz <= 0;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = gz >= (n - 1);
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = cn <= 0;
        }
        if (_7)
        {
            break;
        }
        uint idx = uint((gz * n) + gx);
        if (bathymetry._member0[idx].y > 0.5)
        {
            break;
        }
        float _118 = float(n);
        float cs = params.window.z / _118;
        float inv2dx = 0.5 / cs;
        float3 _176 = fast::normalize(float3(((stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx + 1, 0, n - 1))].x - stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx - 1, 0, n - 1))].x) * inv2dx) * (-2.2000000476837158203125), 1.0, ((stateIn._member0[(uint(clamp(gz + 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x - stateIn._member0[(uint(clamp(gz - 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x) * inv2dx) * (-2.2000000476837158203125)));
        float3 _181 = fast::normalize(params.sunDir.xyz);
        float3 inc = float3(-_181.x, -abs(_181.y), -_181.z);
        float _192 = fast::clamp(-dot(inc, _176), 0.0, 1.0);
        float3 tr = (inc * 0.75) + (_176 * ((0.75 * _192) - sqrt(precise::max(1.0 - (0.5625 * (1.0 - (_192 * _192))), 9.9999997473787516355514526367188e-05))));
        float _208 = tr.y;
        if (_208 >= (-0.0500000007450580596923828125))
        {
            break;
        }
        float tFloor = (-precise::max(bathymetry._member0[idx].x + stateIn._member0[idx].x, 0.25)) / _208;
        float u = (((params.window.x + ((float(gx) + 0.5) * cs)) + (tr.x * tFloor)) - params.window.x) / params.window.z;
        float v = (((params.window.y + ((float(gz) + 0.5) * cs)) + (tr.z * tFloor)) - params.window.y) / params.window.z;
        if (u < 0.0)
        {
            _7 = true;
        }
        else
        {
            _7 = u >= 1.0;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = v < 0.0;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = v >= 1.0;
        }
        if (_7)
        {
            break;
        }
        float _273 = float(cn);
        int _276 = cn - 1;
        float ratio = _273 / _118;
        uint _300 = atomic_fetch_add_explicit((device atomic_uint*)&causticBins._member0[(uint(clamp(int(v * _273), 0, _276)) * params.grid.y) + uint(clamp(int(u * _273), 0, _276))], uint(precise::max((ratio * ratio) * 4096.0, 1.0)), memory_order_relaxed);
        break;
    } while(false);
}

