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

layout(binding = 5) uniform writeonly image2D outImage;

void main()
{
    do
    {
        int cn = int(params.grid.y);
        int cx = int(gl_GlobalInvocationID.x);
        int cz = int(gl_GlobalInvocationID.y);
        bool _7;
        if (cx >= cn)
        {
            _7 = true;
        }
        else
        {
            _7 = cz >= cn;
        }
        if (_7)
        {
            break;
        }
        int _49 = max((cx - 1), 0);
        int _52 = cn - 1;
        int _53 = min((cx + 1), _52);
        int _58 = cz * cn;
        int _71 = max((cz - 1), 0) * cn;
        int _89 = min((cz + 1), _52) * cn;
        float _134 = clamp(clamp(((float(causticBins._member0[uint(_58 + cx)]) * 7.8124998253770172595977783203125e-05) + ((((float(causticBins._member0[uint(_71 + cx)]) + float(causticBins._member0[uint(_58 + _49)])) + float(causticBins._member0[uint(_58 + _53)])) + float(causticBins._member0[uint(_89 + cx)])) * 2.9296874345163814723491668701172e-05)) + ((((float(causticBins._member0[uint(_71 + _49)]) + float(causticBins._member0[uint(_71 + _53)])) + float(causticBins._member0[uint(_89 + _49)])) + float(causticBins._member0[uint(_89 + _53)])) * 1.2207031431898940354585647583008e-05), 0.2199999988079071044921875, 3.599999904632568359375) * 0.3125, 0.0, 1.0);
        imageStore(outImage, ivec2(uvec2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)), vec4(_134, _134, _134, 1.0));
        break;
    } while(false);
}

