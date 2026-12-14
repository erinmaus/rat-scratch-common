#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/PBR.common.glsl"

float ratPBREvaluateImplAnisotropyCalculateGGXForV(float NdotL, float NdotV, float BdotV, float TdotV, float TdotL,
												   float BdotL, float alphaT, float alphaB)
{
	float GGXV = NdotL * length(vec3(alphaT * TdotV, alphaB * BdotV, NdotV));
	float GGXL = NdotV * length(vec3(alphaT * TdotL, alphaB * BdotL, NdotL));
	float v = 0.5 / (GGXV + GGXL);
	return clamp(v, 0.0, 1.0);
}

float ratPBREvaluateImplAnisotropyCalculateGGXForD(float NdotH, float TdotH, float BdotH, float alphaT, float alphaB)
{
	float alphaTB = alphaT * alphaB;
	vec3 f = vec3(alphaB * TdotH, alphaT * BdotH, alphaTB * NdotH);

	float w = alphaTB / dot(f, f);
	return alphaTB * w * w / RAT_SCRATCH_PI;
}

vec3 ratPBREvaluateImplAnisotropySpecularBRDF(float alphaT, float alphaB, float NdotL, float NdotV, float NdotH,
											  float TdotL, float TdotV, float TdotH, float BdotL, float BdotV,
											  float BdotH)
{
	float v = ratPBREvaluateImplAnisotropyCalculateGGXForV(NdotL, NdotV, BdotV, TdotV, TdotL, BdotL, alphaT, alphaB);
	float d = ratPBREvaluateImplAnisotropyCalculateGGXForD(NdotH, TdotH, BdotH, alphaT, alphaB);

	return vec3(v * d);
}
