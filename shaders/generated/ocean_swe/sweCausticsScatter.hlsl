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

ByteAddressBuffer bathymetry : register(t3, space0);
ByteAddressBuffer stateIn : register(t1, space0);
RWByteAddressBuffer causticBins : register(u6, space0);

static uint3 gl_GlobalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_GlobalInvocationID : SV_DispatchThreadID;
};

void comp_main()
{
    do
    {
        int n = int(params_grid.x);
        int cn = int(params_grid.y);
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
        if (asfloat(bathymetry.Load2(idx * 8 + 0)).y > 0.5f)
        {
            break;
        }
        float _118 = float(n);
        float cs = params_window.z / _118;
        float inv2dx = 0.5f / cs;
        float3 _173 = normalize(float3(-((asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx + 1, 0, n - 1))) * 16 + 0)).x - asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(gx - 1, 0, n - 1))) * 16 + 0)).x) * inv2dx), 1.0f, -((asfloat(stateIn.Load4(((uint(clamp(gz + 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).x - asfloat(stateIn.Load4(((uint(clamp(gz - 1, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).x) * inv2dx)));
        float3 _178 = normalize(params_sunDir.xyz);
        float3 inc = float3(-_178.x, -abs(_178.y), -_178.z);
        float _189 = clamp(-dot(inc, _173), 0.0f, 1.0f);
        float3 tr = (inc * 0.75f) + (_173 * ((0.75f * _189) - sqrt(max(1.0f - (0.5625f * (1.0f - (_189 * _189))), 9.9999997473787516355514526367188e-05f))));
        float _205 = tr.y;
        if (_205 >= (-0.0500000007450580596923828125f))
        {
            break;
        }
        float tFloor = (-max(asfloat(bathymetry.Load2(idx * 8 + 0)).x + asfloat(stateIn.Load4(idx * 16 + 0)).x, 0.25f)) / _205;
        float u = (((params_window.x + ((float(gx) + 0.5f) * cs)) + (tr.x * tFloor)) - params_window.x) / params_window.z;
        float v = (((params_window.y + ((float(gz) + 0.5f) * cs)) + (tr.z * tFloor)) - params_window.y) / params_window.z;
        if (u < 0.0f)
        {
            _7 = true;
        }
        else
        {
            _7 = u >= 1.0f;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = v < 0.0f;
        }
        if (_7)
        {
            _7 = true;
        }
        else
        {
            _7 = v >= 1.0f;
        }
        if (_7)
        {
            break;
        }
        float _270 = float(cn);
        int _273 = cn - 1;
        float ratio = _270 / _118;
        uint _297;
        causticBins.InterlockedAdd(((uint(clamp(int(v * _270), 0, _273)) * params_grid.y) + uint(clamp(int(u * _270), 0, _273))) * 4 + 0, uint(max((ratio * ratio) * 4096.0f, 1.0f)), _297);
        break;
    } while(false);
}

[numthreads(8, 8, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
