#include "@/Math/Vector.common.glsl"
#include "@Pipeline/Common/Lights.common.glsl"
#include "@Pipeline/LightModels/Common/Types.common.glsl"
#include "@Pipeline/Common/Textures/Shadow.common.glsl"

#include "./Types.common.glsl"

void ratApplyLight(in RatScratchPipelineLightGeometry geometry, in RatScratchPipelineAmbientLight light,
				   inout RatScratchPipelineLightResult result)
{
	result.diffuse += light.color.rgb * vec3(light.ambience);
	result.fluorescence += geometry.properties.fluorescence.rgb * vec3(light.ambience * light.ultraviolet);
}

void ratApplyLight(in RatScratchPipelineLightGeometry geometry, in RatScratchPipelineDirectionalLight light,
				   inout RatScratchPipelineLightResult result)
{
	RatScratchPipelineLightModelInput lightModelInput;
	lightModelInput.surfaceWorldPosition = geometry.surfaceWorldPosition;
	lightModelInput.lightDirection = safeNormalize(light.direction);
	lightModelInput.lightPosition = vec3(0.0);
	lightModelInput.lightType = RAT_SCRATCH_LIGHT_TYPE_DIRECTIONAL;
	lightModelInput.viewDirection = geometry.viewDirection;

	RatScratchPipelineLightModelOutput evaluated;
	ratLightImplEvaluateMaterial(geometry.materialDefinitionIndex, lightModelInput, geometry.properties, evaluated);

	result.specular += evaluated.color.rgb * light.color.rgb * vec3(evaluated.color.a);
	result.fluorescence += geometry.properties.fluorescence.rgb *
						   vec3(max(dot(geometry.properties.normal, light.direction), 0.0) * light.ultraviolet);
}

void ratApplyLight(in RatScratchPipelineLightGeometry geometry, in RatScratchPipelinePointLight light,
				   inout RatScratchPipelineLightResult result)
{
	vec3 lightToSurface = geometry.surfaceWorldPosition - light.position;
	float lightToSurfaceDistance = length(lightToSurface);
	vec3 lightDirection = -safeNormalize(lightToSurface, lightToSurfaceDistance);
	float attenuation = clamp(1.0 - lightToSurfaceDistance / light.attenuation, 0.0, 1.0);
	float shadow =
		ratSampleCubeShadowTexture(light.shadowTextureIndexCount, geometry.surfaceWorldPosition, light.position);

	RatScratchPipelineLightModelInput lightModelInput;
	lightModelInput.surfaceWorldPosition = geometry.surfaceWorldPosition;
	lightModelInput.lightDirection = lightDirection;
	lightModelInput.lightPosition = light.position;
	lightModelInput.lightType = RAT_SCRATCH_LIGHT_TYPE_POINT;
	lightModelInput.viewDirection = geometry.viewDirection;

	RatScratchPipelineLightModelOutput evaluated;
	ratLightImplEvaluateMaterial(geometry.materialDefinitionIndex, lightModelInput, geometry.properties, evaluated);

	result.specular += evaluated.color.rgb * (light.color.rgb * vec3(attenuation * shadow)) * vec3(evaluated.color.a);
	result.fluorescence += geometry.properties.fluorescence.rgb * vec3(attenuation * light.ultraviolet);
}

void ratApplyLight(in RatScratchPipelineLightGeometry geometry, in RatScratchPipelineSpotLight light,
				   inout RatScratchPipelineLightResult result)
{
	vec3 lightToSurface = geometry.surfaceWorldPosition - light.position;
	float lightToSurfaceDistance = length(lightToSurface);
	vec3 lightDirection = -safeNormalize(lightToSurface, lightToSurfaceDistance);
	float attenuation = clamp(1.0 - lightToSurfaceDistance / light.attenuation, 0.0, 1.0);
	float theta = dot(lightDirection, normalize(-light.direction));
	float intensity = clamp((theta - light.cutoff) / (1.0 - light.cutoff), 0.0, 1.0);

	RatScratchPipelineLightModelInput lightModelInput;
	lightModelInput.surfaceWorldPosition = geometry.surfaceWorldPosition;
	lightModelInput.lightDirection = lightDirection;
	lightModelInput.lightPosition = light.position;
	lightModelInput.lightType = RAT_SCRATCH_LIGHT_TYPE_SPOT;
	lightModelInput.viewDirection = geometry.viewDirection;

	RatScratchPipelineLightModelOutput evaluated;
	ratLightImplEvaluateMaterial(geometry.materialDefinitionIndex, lightModelInput, geometry.properties, evaluated);

	result.specular +=
		evaluated.color.rgb * (light.color.rgb * vec3(attenuation * intensity)) * vec3(evaluated.color.a);
	result.fluorescence += geometry.properties.fluorescence.rgb * vec3(attenuation * intensity * light.ultraviolet);
}
