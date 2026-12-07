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

layout(binding = 6, std430) buffer RWStructuredBuffer
{
    uint _member0[];
} causticBins;

void main()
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

