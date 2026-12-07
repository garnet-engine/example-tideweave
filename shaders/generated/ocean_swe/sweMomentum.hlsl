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

ByteAddressBuffer stateIn : register(t1, space0);
ByteAddressBuffer bathymetry : register(t3, space0);
RWByteAddressBuffer stateOut : register(u2, space0);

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
        float4 _70 = asfloat(stateIn.Load4(idx * 16 + 0));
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
            _7 = asfloat(bathymetry.Load2(idx * 8 + 0)).y > 0.5f;
        }
        if (_7)
        {
            stateOut.Store4(idx * 16 + 0, asuint(float4(_70.x, 0.0f, 0.0f, _70.w)));
            break;
        }
        float _138 = clamp(params_stepParams.x * 2.9999997615814208984375f, 0.0f, 0.02500000037252902984619140625f);
        int _146 = gx - 1;
        int _147 = gz - 1;
        uint _287 = (uint(clamp(_147, 0, n - 1)) * params_grid.x) + uint(clamp(_146, 0, n - 1));
        int _175 = gx + 1;
        uint _326 = (uint(clamp(_147, 0, n - 1)) * params_grid.x) + uint(clamp(_175, 0, n - 1));
        int _182 = gz + 1;
        uint _383 = (uint(clamp(_182, 0, n - 1)) * params_grid.x) + uint(clamp(_146, 0, n - 1));
        uint _421 = (uint(clamp(_182, 0, n - 1)) * params_grid.x) + uint(clamp(_175, 0, n - 1));
        float _511;
        do
        {
            int _516 = n - 1;
            int _520 = min(min(gx, gz), min((_516 - gx), (_516 - gz)));
            if (_520 >= 4)
            {
                _511 = 1.0f;
                break;
            }
            _511 = 0.7799999713897705078125f + (0.054999999701976776123046875f * float(_520));
            break;
        } while(false);
        float2 _254 = (((_70.yz * (1.0f - _138)) + (((((asfloat(stateIn.Load4(((uint(clamp(_147, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).yz + asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(_146, 0, n - 1))) * 16 + 0)).yz) + asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(_175, 0, n - 1))) * 16 + 0)).yz) + asfloat(stateIn.Load4(((uint(clamp(_182, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).yz) * 0.25f) * _138)) - (((float2((((asfloat(stateIn.Load4(_326 * 16 + 0)).x + (2.0f * asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(_175, 0, n - 1))) * 16 + 0)).x)) + asfloat(stateIn.Load4(_421 * 16 + 0)).x) - ((asfloat(stateIn.Load4(_287 * 16 + 0)).x + (2.0f * asfloat(stateIn.Load4(((uint(clamp(gz, 0, n - 1)) * params_grid.x) + uint(clamp(_146, 0, n - 1))) * 16 + 0)).x)) + asfloat(stateIn.Load4(_383 * 16 + 0)).x)) * 0.25f, (((asfloat(stateIn.Load4(_383 * 16 + 0)).x + (2.0f * asfloat(stateIn.Load4(((uint(clamp(_182, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).x)) + asfloat(stateIn.Load4(_421 * 16 + 0)).x) - ((asfloat(stateIn.Load4(_287 * 16 + 0)).x + (2.0f * asfloat(stateIn.Load4(((uint(clamp(_147, 0, n - 1)) * params_grid.x) + uint(clamp(gx, 0, n - 1))) * 16 + 0)).x)) + asfloat(stateIn.Load4(_326 * 16 + 0)).x)) * 0.25f) * 11.5f) * (0.5f / (params_window.z / float(n)))) * params_stepParams.x)) * exp((-0.20000000298023223876953125f) * params_stepParams.x);
        stateOut.Store4(idx * 16 + 0, asuint(float4(_70.x, clamp(_254 * _511, (-4.80000019073486328125f).xx, 4.80000019073486328125f.xx), _70.w)));
        break;
    } while(false);
}

[numthreads(8, 8, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
