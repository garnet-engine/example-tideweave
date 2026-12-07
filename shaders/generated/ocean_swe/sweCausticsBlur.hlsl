cbuffer SweParams_std140 : register(b0, space0)
{
    uint4 params_grid : packoffset(c0);
    float4 params_window : packoffset(c1);
    float4 params_stepParams : packoffset(c2);
    float4 params_sunDir : packoffset(c3);
    float4 params_boatInvRow0 : packoffset(c4);
    float4 params_boatInvRow1 : packoffset(c5);
    float4 params_boatInvRow2 : packoffset(c6);
    float4 params_boatHull : packoffset(c7);
    float4 params_boatVel : packoffset(c8);
};

RWByteAddressBuffer causticBins : register(u6, space0);
RWTexture2D<float4> outImage : register(u5, space0);

static uint3 gl_GlobalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_GlobalInvocationID : SV_DispatchThreadID;
};

void comp_main()
{
    do
    {
        int cn = int(params_grid.y);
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
        float _134 = clamp(clamp(((float(causticBins.Load(uint(_58 + cx) * 4 + 0)) * 7.8124998253770172595977783203125e-05f) + ((((float(causticBins.Load(uint(_71 + cx) * 4 + 0)) + float(causticBins.Load(uint(_58 + _49) * 4 + 0))) + float(causticBins.Load(uint(_58 + _53) * 4 + 0))) + float(causticBins.Load(uint(_89 + cx) * 4 + 0))) * 2.9296874345163814723491668701172e-05f)) + ((((float(causticBins.Load(uint(_71 + _49) * 4 + 0)) + float(causticBins.Load(uint(_71 + _53) * 4 + 0))) + float(causticBins.Load(uint(_89 + _49) * 4 + 0))) + float(causticBins.Load(uint(_89 + _53) * 4 + 0))) * 1.2207031431898940354585647583008e-05f), 0.2199999988079071044921875f, 3.599999904632568359375f) * 0.3125f, 0.0f, 1.0f);
        outImage[uint2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)] = float4(_134, _134, _134, 1.0f);
        break;
    } while(false);
}

[numthreads(8, 8, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
