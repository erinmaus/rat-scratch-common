#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/PBR.common.glsl"

vec3 ratPBREvaluateImplCalculateTransmissionHalfVector(vec3 V, vec3 N, vec3 L, float NdotL)
{
	vec3 halfVector = V + L - (2.0 * NdotL) * N;

	if (dot(halfVector, halfVector) < RAT_SCRATCH_EPSILON * RAT_SCRATCH_EPSILON)
	{
		return N;
	}

	return normalize(halfVector);
}

float ratPBREvaluateImplTransmissionSpecularBTDF(vec3 N, vec3 L, vec3 V, vec3 H, float NdotL, float NdotV, float alpha)
{
	float NdotH = abs(dot(N, H));
	float HdotL = dot(H, L);
	float HdotV = dot(H, V);

	float g = ratPBRSmithJointShadowMask(NdotL, NdotV, HdotL, HdotV, alpha);
	float v = g / max(4.0 * abs(NdotL) * abs(NdotV), RAT_SCRATCH_EPSILON);
	float d = ratPBRDistributionGGX(NdotH, alpha);

	return v * d;
}
