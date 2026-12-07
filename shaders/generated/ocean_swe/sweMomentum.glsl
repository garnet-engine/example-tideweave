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
        vec4 _70 = stateIn._member0[idx];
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
            _7 = bathymetry_1._member0[idx].y > 0.5;
        }
        if (_7)
        {
            stateOut._member0[idx] = vec4(_70.x, 0.0, 0.0, _70.w);
            break;
        }
        float _138 = clamp(params.stepParams.x * 2.9999997615814208984375, 0.0, 0.02500000037252902984619140625);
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
        vec2 _249 = vec2((((stateIn._member0[_326].x + (2.0 * stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_175, 0, n - 1))].x)) + stateIn._member0[_421].x) - ((stateIn._member0[_287].x + (2.0 * stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_146, 0, n - 1))].x)) + stateIn._member0[_383].x)) * 0.25, (((stateIn._member0[_383].x + (2.0 * stateIn._member0[(uint(clamp(_182, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x)) + stateIn._member0[_421].x) - ((stateIn._member0[_287].x + (2.0 * stateIn._member0[(uint(clamp(_147, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x)) + stateIn._member0[_326].x)) * 0.25) * 11.5;
        vec2 _253 = ((_70.yz * (1.0 - _138)) + (((((stateIn._member0[(uint(clamp(_147, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].yz + stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_146, 0, n - 1))].yz) + stateIn._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(_175, 0, n - 1))].yz) + stateIn._member0[(uint(clamp(_182, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].yz) * 0.25) * _138)) - ((_249 * (0.5 / (params.window.z / float(n)))) * params.stepParams.x);
        stateOut._member0[idx] = vec4(_70.x, clamp((_253 * exp((-0.20000000298023223876953125) * params.stepParams.x)) * _511, vec2(-4.80000019073486328125), vec2(4.80000019073486328125)), _70.w);
        break;
    } while(false);
}

