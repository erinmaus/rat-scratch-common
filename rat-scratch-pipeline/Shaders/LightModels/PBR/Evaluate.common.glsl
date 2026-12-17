#include "@/Math/Common.common.glsl"

#include "@Pipeline/LightModels/Common/Types.common.glsl"
#include "./EvaluateImpl.template.glsl"

void ratEvaluateLight(in RatScratchPipelineLightModelInput geometry, in RatScratchPipelineMaterialProperties properties,
					  out RatScratchPipelineLightModelOutput result)
{
	vec3 N = ratPBREvaluateImplGetNormal(properties);
	vec3 L = geometry.lightDirection;
	vec3 V = geometry.viewDirection;

	float ior = ratPBREvaluateImplGetIOR(properties);
	vec3 F0 = ratPBREvaluateImplCalculateF0(ior);
	float alpha = ratPBREvaluateImplAlphaTransform(ratPBREvaluateImplGetRoughness(properties));

	float NdotL = dot(N, L);
	float NdotV = dot(N, V);

	vec3 diffuseTerm = ratPBREvaluateImplCalculateDiffuseTerm(geometry, properties, N, ior, NdotL, NdotV, alpha);
	vec3 color = ratPBREvaluateImplCalculateLightingTerm(geometry, properties, N, NdotL, NdotV, F0, alpha, diffuseTerm);

	color =
		ratPBREvaluateImplApplyRetroreflection(geometry, properties, N, NdotL, NdotV, F0, alpha, diffuseTerm, color);

	// TODO: sheen (KHR_materials_sheen)
	// TODO: then clearcoat (KHR_materials_clearcoat)

	result.color = color;
}
