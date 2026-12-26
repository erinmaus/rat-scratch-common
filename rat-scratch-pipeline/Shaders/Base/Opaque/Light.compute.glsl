#pragma language glsl4

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#define RAT_SCRATCH_FRAGMENT_SKIP_VARYINGS

#include "@Pipeline/Common/Pack.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Common/Buffers/Fragment.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Camera.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Buffers/Lights.common.glsl"
#include "@Pipeline/Common/Lights.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"

#include "@Generated/Pipeline/Config.common.glsl"
#include "@Generated/PropertySchemas/Material.common.glsl"
#include "@Pipeline/Base/Light/ApplyLightsImpl.common.glsl"

restrict buffer rat_MaterialPropertyOverflowDataBuffer
{
	uint rat_MaterialPropertyOverflowData[];
};

uniform uint rat_MaterialOverflowCapacity;

restrict readonly buffer rat_LightModelPixelIndicesBuffer
{
	uint rat_LightModelPixelIndices[];
};

restrict readonly buffer rat_LightModelInstancePixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_LightModelInstancePixelCounts[];
};

uniform uint rat_CameraCount;
uniform uint rat_LightModelInstanceIndex;

uniform sampler2DArray rat_DepthTexture;

#include "./Light/Attachments.template.glsl"
#include "./Light/Material.template.glsl"
#include "./Light/Types.common.glsl"
#include "./Light/ApplyLights.common.glsl"

void computemain()
{
	uint entryIndex = gl_GlobalInvocationID.x + gl_GlobalInvocationID.y * gl_NumWorkGroups.x * gl_WorkGroupSize.x;

	RatScratchPipelinePixelCounts counts = rat_LightModelInstancePixelCounts[rat_LightModelInstanceIndex];
	uint entryBase = counts.offset;
	uint entryCount = counts.currentCount;

	if (entryIndex >= entryCount)
	{
		return;
	}

	uint pixelIndex = rat_LightModelPixelIndices[entryBase + entryIndex];
	ivec3 pixel = ivec3(indexToCoordinate(pixelIndex, uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount)));

	uvec2 builtin = imageLoad(rat_GBufferBuiltin, pixel).xy;
	uint materialInstanceIndex = builtin.r;
	uint materialDefinitionIndex = rat_MaterialInstances[materialInstanceIndex].materialDefinitionIndex;

	RatScratchPipelineLightGeometry geometry;
	geometry.materialDefinitionIndex = materialDefinitionIndex;
	ratLightImplLoadMaterialProperties(materialDefinitionIndex, pixel, geometry.properties);

	if (geometry.properties.albedo.a == 0.0)
	{
		return;
	}

	RatScratchPipelineCamera camera = rat_Cameras[pixel.z];

	vec2 screenPosition = ratWindowSpaceToScreenSpace(vec2(pixel.xy) + vec2(0.5), rat_ScreenSize);
	float depth = texelFetch(rat_DepthTexture, ivec3(pixel.xy, pixel.z), 0).x;

	geometry.surfaceWorldPosition = ratScreenPositionToWorldPosition(camera, vec3(screenPosition, depth));
	geometry.viewDirection = normalize(ratGetCameraPosition(camera) - geometry.surfaceWorldPosition);

	RatScratchPipelineLightResult result;
	ratClearLightResult(result);
	result.occlusion = geometry.properties.occlusion;

	uvec3 lightCoordinate, lightDimensions;
	ratApplyLightsImplGetLightDimensionsCoordinate(vec3(screenPosition, depth), lightCoordinate, lightDimensions);

	uint lightCount =
		rat_LightCountIndices[ratApplyLightsImplGetIndex(uvec3(0, lightCoordinate.yz), lightDimensions, pixel.z)];
	lightCount = min(lightCount, RAT_SCRATCH_PIPELINE_CONFIG_MAX_LIGHTS_PER_CELL);

	RatScratchPipelineLight light;
	RatScratchPipelineAmbientLight ambientLight;
	RatScratchPipelineDirectionalLight directionalLight;
	RatScratchPipelinePointLight pointLight;
	RatScratchPipelineSpotLight spotLight;

	for (uint lightIndex = 0u; lightIndex < lightCount; ++lightIndex)
	{
		uint lightEntry = rat_LightCountIndices[ratApplyLightsImplGetIndex(uvec3(lightIndex + 1u, lightCoordinate.yz),
																		   lightDimensions, pixel.z)];
		light = rat_Lights[lightEntry];

		switch (ratGetLightType(light))
		{
		case RAT_SCRATCH_LIGHT_TYPE_AMBIENT:
			ratGetLight(light, ambientLight);
			ratApplyLight(geometry, ambientLight, result);
			break;
		case RAT_SCRATCH_LIGHT_TYPE_DIRECTIONAL:
			ratGetLight(light, directionalLight);
			ratApplyLight(geometry, directionalLight, result);
			break;
		case RAT_SCRATCH_LIGHT_TYPE_POINT:
			ratGetLight(light, pointLight);
			ratApplyLight(geometry, pointLight, result);
			break;
		case RAT_SCRATCH_LIGHT_TYPE_SPOT:
			ratGetLight(light, spotLight);
			ratApplyLight(geometry, spotLight, result);
			break;
		}
	}

	vec3 color = geometry.properties.albedo.rgb * result.diffuse + result.specular + result.fluorescence +
				 geometry.properties.emissive.rgb;
	imageStore(rat_LightOutput, pixel, vec4(color, 1.0));
}
