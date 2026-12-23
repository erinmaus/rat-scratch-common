#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/Types/Fragment.common.glsl"
#include "@Pipeline/Common/Types/Lights.common.glsl"

float ratPBRDistributionGGX(float NdotH, float alpha)
{
	float alphaSquared = alpha * alpha;
	float NdotHSquared = NdotH * NdotH;

	float numerator = alphaSquared;
	float denominator = NdotHSquared * (alphaSquared - 1.0) + 1.0;
	denominator = RAT_SCRATCH_PI * denominator * denominator;

	return numerator / max(denominator, RAT_SCRATCH_EPSILON);
}

float ratPBRSmithJointShadowMaskImplTerm(float Ndot, float Hdot, float alphaSquared)
{
	float numerator = 2 * abs(Ndot) * step(0.0, Hdot * Ndot);
	float denominator = abs(Ndot) + sqrt(alphaSquared + (1 - alphaSquared) * (Ndot * Ndot));
	float result = numerator / max(denominator, RAT_SCRATCH_EPSILON);

	return result;
}

float ratPBRSmithJointShadowMask(float NdotL, float NdotV, float HdotL, float HdotV, float alpha)
{
	float alphaSquared = alpha * alpha;
	float leftTerm = ratPBRSmithJointShadowMaskImplTerm(NdotL, HdotL, alphaSquared);
	float rightTerm = ratPBRSmithJointShadowMaskImplTerm(NdotV, HdotV, alphaSquared);
	return leftTerm * rightTerm;
}

float ratPBRDistributionGGX(vec3 N, vec3 H, float roughness)
{
	float a = roughness * roughness;
	float aSquared = a * a;
	float nDotH = max(dot(N, H), 0.0);
	float nDotHSquared = nDotH * nDotH;

	float numerator = aSquared;
	float denominator = (nDotHSquared * (aSquared - 1.0) + 1.0);
	denominator = RAT_SCRATCH_PI * denominator * denominator;

	return numerator / max(denominator, RAT_SCRATCH_EPSILON);
}

float ratPBRGeometrySchlickGGX(float nDotV, float roughness)
{
	float r = (roughness + 1.0);
	float k = (r * r) / 8.0;

	float numerator = nDotV;
	float denominator = nDotV * (1.0 - k) + k;

	return numerator / denominator;
}

float ratPBRGeometrySmith(vec3 N, vec3 V, vec3 L, float roughness)
{
	float nDotV = max(dot(N, V), 0.0);
	float nDotL = max(dot(N, L), 0.0);
	float ggx2 = ratPBRGeometrySchlickGGX(nDotV, roughness);
	float ggx1 = ratPBRGeometrySchlickGGX(nDotL, roughness);

	return ggx1 * ggx2;
}

float ratPBRFresnelSchlick(float cosTheta, float F0)
{
	return F0 + (1.0 - F0) * pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0);
}

vec3 ratPBRFresnelSchlick(float cosTheta, vec3 F0)
{
	return F0 + (vec3(1.0) - F0) * vec3(pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0));
}

vec3 ratPBRFresnelSchlick(float cosTheta, vec3 F0, float roughness)
{
	return F0 + (max(vec3(1.0 - roughness), F0) - F0) * pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0);
}

#ifndef COMPUTE

#include "@Pipeline/Base/Light/Types.common.glsl"

void ratApplyPBR(in RatScratchPipelineFragmentOutput fragmentOutput, vec3 L, vec3 radiance, vec3 cameraPosition,
				 inout RatScratchPipelineLightResult result)
{
	vec3 N = normalize(fragmentOutput.normal);
	vec3 V = normalize(cameraPosition - fragmentOutput.position);
	vec3 H = normalize(V + L);

	float roughness = fragmentOutput.roughness;
	float metallic = fragmentOutput.metal;
	vec3 albedo = fragmentOutput.albedo.rgb;

	vec3 F0 = mix(vec3(0.04), albedo, vec3(metallic));
	vec3 F = ratPBRFresnelSchlick(max(dot(H, V), 0.0), F0);
	float NDF = ratPBRDistributionGGX(N, H, roughness);
	float G = ratPBRGeometrySmith(N, V, L, roughness);

	float nDotV = max(dot(N, V), 0.0);

	vec3 specularTerm = vec3(0.0);
	if (nDotV > 0.0)
	{
		specularTerm = (NDF * G * F * radiance) / (4.0 * nDotV);
	}

	float nDotL = max(dot(N, L), 0.0);
	vec3 kS = F; // max(F, vec3(0.04) * vec3(1.0 - metallic));
	vec3 kD = (vec3(1.0) - kS) * vec3(1.0 - metallic);
	vec3 diffuseTerm = radiance * nDotL * kD / vec3(RAT_SCRATCH_PI);

	result.diffuse += diffuseTerm;
	result.specular += specularTerm * vec3(nDotL);
}

void ratApplyIBL(in RatScratchPipelineFragmentOutput fragmentOutput, vec3 radiance, vec3 irradiance,
				 vec3 cameraPosition, inout RatScratchPipelineLightResult result)
{
	vec3 N = normalize(fragmentOutput.normal);
	vec3 V = normalize(cameraPosition - fragmentOutput.position);

	vec3 F0 = mix(vec3(0.04), fragmentOutput.albedo.rgb, vec3(fragmentOutput.metal));
	vec3 F = ratPBRFresnelSchlick(max(dot(N, V), 0.0), F0, fragmentOutput.roughness);
	vec3 specularTerm = radiance * F;

	vec3 kS = F;
	vec3 kD = ((vec3(1.0) - kS)) * (1.0 - fragmentOutput.metal);
	vec3 diffuseTerm = irradiance * kD;

	result.diffuse += diffuseTerm;
	result.specular += specularTerm;
}

#endif
