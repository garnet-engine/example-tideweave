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

layout(binding = 3, std430) readonly buffer StructuredBuffer
{
    vec2 _member0[];
} bathymetry;

layout(binding = 1, std430) readonly buffer stateIn
{
    vec4 _member0[];
} stateIn_1;

layout(binding = 6, std430) buffer RWStructuredBuffer
{
    uint _member0[];
} causticBins;

void main()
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
        vec3 _176 = normalize(vec3(((stateIn_1._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx + 1, 0, n - 1))].x - stateIn_1._member0[(uint(clamp(gz, 0, n - 1)) * params.grid.x) + uint(clamp(gx - 1, 0, n - 1))].x) * inv2dx) * (-2.2000000476837158203125), 1.0, ((stateIn_1._member0[(uint(clamp(gz + 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x - stateIn_1._member0[(uint(clamp(gz - 1, 0, n - 1)) * params.grid.x) + uint(clamp(gx, 0, n - 1))].x) * inv2dx) * (-2.2000000476837158203125)));
        vec3 _181 = normalize(params.sunDir.xyz);
        vec3 inc = vec3(-_181.x, -abs(_181.y), -_181.z);
        float _192 = clamp(-dot(inc, _176), 0.0, 1.0);
        vec3 tr = (inc * 0.75) + (_176 * ((0.75 * _192) - sqrt(max(1.0 - (0.5625 * (1.0 - (_192 * _192))), 9.9999997473787516355514526367188e-05))));
        float _208 = tr.y;
        if (_208 >= (-0.0500000007450580596923828125))
        {
            break;
        }
        float tFloor = (-max(bathymetry._member0[idx].x + stateIn_1._member0[idx].x, 0.25)) / _208;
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
        uint _300 = atomicAdd(causticBins._member0[(uint(clamp(int(v * _273), 0, _276)) * params.grid.y) + uint(clamp(int(u * _273), 0, _276))], uint(max((ratio * ratio) * 4096.0, 1.0)));
        break;
    } while(false);
}

