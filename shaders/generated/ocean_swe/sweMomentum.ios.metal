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
    float4 _member0[1];
};

struct StructuredBuffer_1
{
    float2 _member0[1];
};

struct RWStructuredBuffer
{
    float4 _member0[1];
};

kernel void sweMomentum(constant SweParams_std140& params [[buffer(0)]], device StructuredBuffer& stateIn [[buffer(1)]], device RWStructuredBuffer& stateOut [[buffer(2)]], device StructuredBuffer_1& bathymetry [[buffer(3)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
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
        float4 _70 = stateIn._member0[idx];
        if (gx == 0)
        {
            _7 = true;
        }
        else
        {
            _7 = gx == (n - 1);
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = gz == 0;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = gz == (n - 1);
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = bathymetry._member0[idx].y > 0.5;
        }
        if (_7)
        {
            stateOut._member0[idx] = float4(_70.x, 0.0, 0.0, _70.w);
            break;
        }
        float _138 = fast::clamp(params.stepParams.x * 2.9999997615814208984375, 0.0, 0.02500000037252902984619140625);
        int _146 = gx - 1;
        int _147 = gz - 1;
        uint _287 = (uint(clamp(_147, 0, n - 1)) * params.grid.x) + uint(clamp(_146, 0, n - 1));
        int _175 = gx + 1;
        uint _326 = (uint(clamp(_147, 0, n - 1)) * params.grid.x) + uint(clamp(_175, 0, n - 1));
        int _182 = gz + 1;
        uint _383 = (uint(clamp(_182, 0, n - 1)) * params.grid.x) + uint(clamp(_146, 0, n - 1));
        uint _421 = (uint(clamp(_182, 0, n - 1)) * params.grid.x) + uint(clamp(_175, 0, n - 1));
        float _511;
        do
        {
            int _516 = n - 1;
            int _520 = min(min(gx, gz), min((_516 - gx), (_516 - gz)));
            if (_520 >= 4)
            {
                _511 = 1.0;
                break;
            }
            _511 = 0.7799999713897705078125 + (0.054999999701976776123046875 * float(_520));
            break;
        } while(false);
        float2 _249 = float2((((stateIn._member0[_326].x + (2.0 * stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_175, 0, n - 1))].x)) + stateIn._member0[_421].x) - ((stateIn._member0[_287].x + (2.0 * stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_146, 0, n - 1))].x)) + stateIn._member0[_383].x)) * 0.25, (((stateIn._member0[_383].x + (2.0 * stateIn._member0[(uint(clamp(_182, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x)) + stateIn._member0[_421].x) - ((stateIn._member0[_287].x + (2.0 * stateIn._member0[(uint(clamp(_147, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x)) + stateIn._member0[_326].x)) * 0.25) * 11.5;
        float2 _253 = ((_70.yz * (1.0 - _138)) + (((((stateIn._member0[(uint(clamp(_147, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].yz + stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_146, 0, n - 1))].yz) + stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_175, 0, n - 1))].yz) + stateIn._member0[(uint(clamp(_182, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].yz) * 0.25) * _138)) - ((_249 * (0.5 / (params.window.z / float(n)))) * params.stepParams.x);
        stateOut._member0[idx] = float4(_70.x, fast::clamp((_253 * exp((-0.20000000298023223876953125) * params.stepParams.x)) * _511, float2(-4.80000019073486328125), float2(4.80000019073486328125)), _70.w);
        break;
    } while(false);
}

