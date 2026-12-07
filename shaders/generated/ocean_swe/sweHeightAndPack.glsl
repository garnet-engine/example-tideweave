#version 430
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(binding = 0, std140) uniform garnet_block0
{
    uvec4 grid;
    vec4 window;
    vec4 stepParams;
    vec4 sunDir;
    vec4 boatInvRow0;
    vec4 boatInvRow1;
    vec4 boatInvRow2;
    vec4 boatHull;
    vec4 boatVel;
} params;

layout(binding = 1, std430) readonly buffer StructuredBuffer
{
    vec4 _member0[];
} stateIn;

layout(binding = 3, std430) readonly buffer bathymetry
{
    vec2 _member0[];
} bathymetry_1;

layout(binding = 2, std430) buffer RWStructuredBuffer
{
    vec4 _member0[];
} stateOut;

layout(binding = 5) uniform writeonly image2D outImage;

void main()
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
        vec4 _63 = stateIn._member0[idx];
        float hNext;
        if (bathymetry_1._member0[idx].y <= 0.5)
        {
            float _91 = clamp(params.stepParams.x * 0.749999940395355224609375, 0.0, 0.006000000052154064178466796875);
            int _100 = gx - 1;
            int _101 = gz - 1;
            uint _322 = (uint(clamp(_101, 0, n - 1)) * params.grid.x) + uint(clamp(_100, 0, n - 1));
            uint _342 = (uint(clamp(_101, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1));
            int _127 = gx + 1;
            uint _361 = (uint(clamp(_101, 0, n - 1)) * params.grid.x) + uint(clamp(_127, 0, n - 1));
            uint _380 = (uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_100, 0, n - 1));
            uint _399 = (uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_127, 0, n - 1));
            int _131 = gz + 1;
            uint _418 = (uint(clamp(_131, 0, n - 1)) * params.grid.x) + uint(clamp(_100, 0, n - 1));
            uint _437 = (uint(clamp(_131, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1));
            uint _456 = (uint(clamp(_131, 0, n - 1)) * params.grid.x) + uint(clamp(_127, 0, n - 1));
            float hS = (_63.x * (1.0 - _91)) + ((((((stateIn._member0[_342].x + stateIn._member0[_380].x) + stateIn._member0[_399].x) + stateIn._member0[_437].x) * 0.20000000298023223876953125) + ((((stateIn._member0[_322].x + stateIn._member0[_361].x) + stateIn._member0[_418].x) + stateIn._member0[_456].x) * 0.0500000007450580596923828125)) * _91);
            float _470;
            do
            {
                int _475 = n - 1;
                int _479 = min(min(gx, gz), min((_475 - gx), (_475 - gz)));
                if (_479 >= 4)
                {
                    _470 = 1.0;
                    break;
                }
                _470 = 0.7799999713897705078125 + (0.054999999701976776123046875 * float(_479));
                break;
            } while(false);
            float _221 = (clamp(2.349999904632568359375 + hS, 0.449999988079071044921875, 3.2000000476837158203125) * ((((((stateIn._member0[_361].y + (2.0 * stateIn._member0[_399].y)) + stateIn._member0[_456].y) - ((stateIn._member0[_322].y + (2.0 * stateIn._member0[_380].y)) + stateIn._member0[_418].y)) * 0.25) + ((((stateIn._member0[_418].z + (2.0 * stateIn._member0[_437].z)) + stateIn._member0[_456].z) - ((stateIn._member0[_322].z + (2.0 * stateIn._member0[_342].z)) + stateIn._member0[_361].z)) * 0.25)) * (0.5 / (params.window.z / float(n))))) * params.stepParams.x;
            hNext = clamp(((hS - _221) * exp((-0.07999999821186065673828125) * params.stepParams.x)) * _470, -0.819999992847442626953125, 0.819999992847442626953125);
        }
        else
        {
            hNext = 0.0;
        }
        stateOut._member0[idx] = vec4(hNext, _63.yzw);
        if ((params.grid.w & 1u) != 0u)
        {
            float inv2dx = 0.5 / (params.window.z / float(n));
            float dhdx = (stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx + 1, 0, n - 1))].x - stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx - 1, 0, n - 1))].x) * inv2dx;
            float dhdz = (stateIn._member0[(uint(clamp(gz + 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x - stateIn._member0[(uint(clamp(gz - 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x) * inv2dx;
            float invLen = 1.0 / sqrt(((dhdx * dhdx) + 1.0) + (dhdz * dhdz));
            imageStore(outImage, ivec2(uvec2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)), vec4(clamp((hNext * 0.58823525905609130859375) + 0.5, 0.0, 1.0), clamp((((-dhdx) * invLen) * 0.5) + 0.5, 0.0, 1.0), clamp((((-dhdz) * invLen) * 0.5) + 0.5, 0.0, 1.0), clamp(_63.w, 0.0, 1.0)));
        }
        break;
    } while(false);
}

