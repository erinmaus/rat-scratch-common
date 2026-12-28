#include "@Pipeline/Base/Light/ApplyLightsImpl.common.glsl"
#include "./Types.common.glsl"
#include "./Material.template.glsl"
#include "./DefaultApplyLights.common.glsl"
#include "./DefaultResolve.common.glsl"
#include "@Pipeline/Common/Buffers/Lights.common.glsl"

RatScratchPipelineResolvedFragment ratLightImplApplyLights(in ivec3 pixel, in float depth,
														   in RatScratchPipelineMaterialProperties properties)
{
	RatScratchPipelineCamera camera = rat_Cameras[pixel.z];
	vec2 screenPosition = ratWindowSpaceToScreenSpace(vec2(pixel.xy) + vec2(0.5), rat_ScreenSize);

	RatScratchPipelineLightGeometry geometry;
	geometry.surfaceWorldPosition = ratScreenPositionToWorldPosition(camera, vec3(screenPosition, depth));
	geometry.viewDirection = normalize(ratGetCameraPosition(camera) - geometry.surfaceWorldPosition);

	RatScratchPipelineLightResult result;
	ratClearLightResult(result);

	uvec3 lightCoordinate, lightDimensions;
	ratApplyLightsImplGetLightDimensionsCoordinate(vec3(screenPosition, depth), lightCoordinate, lightDimensions);

	uint lightCount =
		rat_LightCountIndices[ratApplyLightsImplGetIndex(uvec3(0, lightCoordinate.yz), lightDimensions, pixel.z)];
	lightCount = min(lightCount, RAT_SCRATCH_PIPELINE_CONFIG_MAX_LIGHTS_PER_CELL);

	for (uint lightIndex = 0u; lightIndex < lightCount; ++lightIndex)
	{
		uint lightEntry = rat_LightCountIndices[ratApplyLightsImplGetIndex(uvec3(lightIndex + 1u, lightCoordinate.yz),
																		   lightDimensions, pixel.z)];
		ratLightImplApplyLight(geometry, properties, rat_Lights[lightEntry], result);
	}

	RatScratchPipelineResolvedFragment resolved;
	ratLightImplResolve(result, properties, resolved);
	return resolved;
}
