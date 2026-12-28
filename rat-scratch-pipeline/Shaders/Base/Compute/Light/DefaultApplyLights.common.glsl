#include "@Pipeline/Common/Lights.common.glsl"
#include "@Pipeline/LightModels/Common/Types.common.glsl"
#include "@Pipeline/Common/Textures/Shadow.common.glsl"

#include "./Types.common.glsl"
#include "./DefaultApplyLightsImpl.template.glsl"

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineAmbientLight light,
						  inout RatScratchPipelineLightResult result)
{
	float occlusion = ratApplyDefaultLightImplGetOcclusion(properties);
	result.color +=
		ratApplyDefaultLightImplGetAlbedo(properties).rgb * light.color.rgb * vec3(light.ambience) * vec3(occlusion);
	result.color +=
		ratApplyDefaultLightImplGetFluorescence(properties).rgb * vec3(light.ambience * light.ultraviolet * occlusion);
}

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties,
						  in RatScratchPipelineDirectionalLight light, inout RatScratchPipelineLightResult result)
{
	RatScratchPipelineLightModelInput lightModelInput;
	vec3 lightDirection = safeNormalize(light.direction);
	lightModelInput.surfaceWorldPosition = geometry.surfaceWorldPosition;
	lightModelInput.lightDirection = lightDirection;
	lightModelInput.lightPosition = vec3(0.0);
	lightModelInput.lightType = RAT_SCRATCH_LIGHT_TYPE_DIRECTIONAL;
	lightModelInput.viewDirection = geometry.viewDirection;
	lightModelInput.radiance = light.color.rgb;

	RatScratchPipelineLightModelOutput evaluated;
	ratEvaluateLight(lightModelInput, properties, evaluated);

	result.color += lightModelInput.radiance * evaluated.color;
	result.color +=
		ratApplyDefaultLightImplGetFluorescence(properties).rgb *
		vec3(max(dot(ratApplyDefaultLightImplGetNormal(properties), lightDirection), 0.0) * light.ultraviolet);
}

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in RatScratchPipelinePointLight light,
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
	lightModelInput.radiance = light.color.rgb * vec3(attenuation * shadow);

	RatScratchPipelineLightModelOutput evaluated;
	ratEvaluateLight(lightModelInput, properties, evaluated);

	result.color += lightModelInput.radiance * evaluated.color;
	result.color += ratApplyDefaultLightImplGetFluorescence(properties).rgb * vec3(attenuation * light.ultraviolet);
}

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineSpotLight light,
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
	lightModelInput.radiance = light.color.rgb * vec3(attenuation * intensity);

	RatScratchPipelineLightModelOutput evaluated;
	ratEvaluateLight(lightModelInput, properties, evaluated);

	result.color += lightModelInput.radiance * evaluated.color;
	result.color +=
		ratApplyDefaultLightImplGetFluorescence(properties).rgb * vec3(attenuation * intensity * light.ultraviolet);
}
