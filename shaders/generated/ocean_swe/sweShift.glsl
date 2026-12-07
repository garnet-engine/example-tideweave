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

layout(binding = 2, std430) buffer RWStructuredBuffer
{
    vec4 _member0[];
} stateOut;

layout(binding = 1, std430) readonly buffer StructuredBuffer
{
    vec4 _member0[];
} stateIn;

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
            stateOut._member0[dst] = vec4(0.0);
        }
        else
        {
            stateOut._member0[dst] = stateIn._member0[uint((sz * n) + sx)];
        }
        break;
    } while(false);
}

