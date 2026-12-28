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
#include "@Pipeline/Base/Compute/Properties.template.glsl"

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

#include "@Pipeline/Base/Opaque/Light/Attachments.template.glsl"
#include "@Pipeline/Base/Compute/Light/Apply.common.glsl"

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

	RatScratchPipelineMaterialProperties properties;
	if (!ratLightImplLoadMaterialProperties(pixelIndex, properties))
	{
		return;
	}

	float depth = texelFetch(rat_DepthTexture, ivec3(pixel.xy, pixel.z), 0).x;
	RatScratchPipelineResolvedFragment resolved = ratLightImplApplyLights(pixel, depth, properties);
	imageStore(rat_LightOutput, pixel, resolved.color);
}
