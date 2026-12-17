#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/PBR.common.glsl"

vec3 ratPBREvaluateImplCalculateVolumeHalfVector(vec3 V, vec3 L, float ni, float no)
{
	return -normalize((ni * V) + (no * L));
}

float ratPBREvaluateImplVolumeTransmissionFresnel(float F0, float ni, float no, float halfVectorDotView)
{
	if (no >= ni)
	{
		return ratPBRFresnelSchlick(abs(halfVectorDotView), F0);
	}

	float sinThetaOSquared = ((ni * ni) / (no * no)) * (1.0 - halfVectorDotView * halfVectorDotView);
	if (sinThetaOSquared < 1.0)
	{
		return ratPBRFresnelSchlick(sqrt(1.0 - sinThetaOSquared), F0);
	}

	return 1.0;
}

float ratPBREvaluateImplVolumeSpecularBTDF(vec3 N, vec3 L, vec3 V, vec3 H, float NdotL, float NdotV, float ni, float no,
										   float alpha)
{
	float NdotH = dot(N, H);
	float HdotL = dot(H, L);
	float HdotV = dot(H, V);

	float g = ratPBRSmithJointShadowMask(NdotL, NdotV, HdotL, HdotV, alpha);
	float d = ratPBRDistributionGGX(abs(NdotH), alpha);

	float directionProduct = (abs(HdotL) * abs(HdotV)) / (abs(NdotL) * abs(NdotV) + RAT_SCRATCH_EPSILON);

	float denominator = (ni * HdotV) + (no * HdotL);
	float microfacet = (no * no * g * d) / (denominator * denominator + RAT_SCRATCH_EPSILON);

	return directionProduct * microfacet;
}
