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

kernel void sweCausticsBlur(constant SweParams_std140& params [[buffer(0)]], const device RWStructuredBuffer& causticBins [[buffer(6)]], texture2d<float, access::write> outImage [[texture(5)]], uint3 gl_GlobalInvocationID [[thread_position_in_grid]])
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
        float _134 = fast::clamp(fast::clamp(((float(causticBins._member0[uint(_58 + cx)]) * 7.8124998253770172595977783203125e-05) + ((((float(causticBins._member0[uint(_71 + cx)]) + float(causticBins._member0[uint(_58 + _49)])) + float(causticBins._member0[uint(_58 + _53)])) + float(causticBins._member0[uint(_89 + cx)])) * 2.9296874345163814723491668701172e-05)) + ((((float(causticBins._member0[uint(_71 + _49)]) + float(causticBins._member0[uint(_71 + _53)])) + float(causticBins._member0[uint(_89 + _49)])) + float(causticBins._member0[uint(_89 + _53)])) * 1.2207031431898940354585647583008e-05), 0.2199999988079071044921875, 3.599999904632568359375) * 0.3125, 0.0, 1.0);
        outImage.write(float4(_134, _134, _134, 1.0), uint2(uint2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)));
        break;
    } while(false);
}

