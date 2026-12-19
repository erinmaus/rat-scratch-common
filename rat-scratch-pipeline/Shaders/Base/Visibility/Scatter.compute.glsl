#pragma language glsl4

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"

layout(rg32ui) restrict readonly uniform uimage2DArray rat_GBufferBuiltin;

restrict buffer rat_MaterialPixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_MaterialPixelCounts[];
};

restrict buffer rat_LightModelInstancePixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_LightModelInstancePixelCounts[];
};

restrict writeonly buffer rat_MaterialPixelIndicesBuffer
{
	uint rat_MaterialPixelIndices[];
};

restrict writeonly buffer rat_LightModelPixelIndicesBuffer
{
	uint rat_LightModelPixelIndices[];
};

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;

void computemain()
{
	ivec3 pixel = ivec3(gl_GlobalInvocationID.xyz);

	if (pixel.x >= rat_ScreenSize.x || pixel.y >= rat_ScreenSize.y)
	{
		return;
	}

	if (pixel.z >= rat_CameraCount)
	{
		return;
	}

	uvec2 builtin = imageLoad(rat_GBufferBuiltin, pixel).xy;

	if (builtin.r == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return;
	}

	uint materialIndex = rat_MaterialInstances[builtin.r].materialDefinitionIndex;
	uint lightModelInstanceIndex = rat_MaterialInstances[builtin.r].lightModelInstanceIndex;

	uint materialSlot = rat_MaterialPixelCounts[materialIndex].offset +
						atomicAdd(rat_MaterialPixelCounts[materialIndex].currentCount, 1u);
	rat_MaterialPixelIndices[materialSlot] =
		coordinateToIndex(uvec3(pixel), uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount));

	if (lightModelInstanceIndex != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		uint lightModelSlot = rat_LightModelInstancePixelCounts[lightModelInstanceIndex].offset +
							  atomicAdd(rat_LightModelInstancePixelCounts[lightModelInstanceIndex].currentCount, 1u);
		rat_LightModelPixelIndices[lightModelSlot] =
			coordinateToIndex(uvec3(pixel), uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount));
	}
}
