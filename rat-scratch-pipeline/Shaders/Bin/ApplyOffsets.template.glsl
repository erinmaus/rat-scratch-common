#pragma language glsl4

layout(local_size_x = <%- scanBlockSize %>, local_size_y = 1, local_size_z = 1) in;

#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"
#include "./Buffers.common.glsl"

layout(rg32ui) restrict uniform uimage2DArray rat_GBufferBuiltin;

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;
uniform uint rat_PixelCount;
uniform uint rat_MaterialOverflowCapacity;

void computemain()
{
	uint pixelIndex = gl_GlobalInvocationID.x;

	if (pixelIndex >= rat_PixelCount)
	{
		return;
	}

	uvec3 coordinate = indexToCoordinate(
		pixelIndex,
		uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount));
	ivec3 pixel = ivec3(coordinate);

	uvec2 builtin = imageLoad(rat_GBufferBuiltin, pixel).xy;

	uint reserved = 0u;
	if (builtin.r != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		uint materialIndex = rat_MaterialInstances[builtin.r]
			.materialDefinitionIndex;
		reserved = rat_MaterialDefinitions[materialIndex].reservedComponents;
	}

	uint overflowBaseIndex =
		rat_PrefixSumBlockSums[gl_WorkGroupID.x] + rat_PrefixSumScratch[pixelIndex];

	if (overflowBaseIndex + reserved > rat_MaterialOverflowCapacity)
	{
		overflowBaseIndex = RAT_SCRATCH_PIPELINE_SENTINEL;
	}

	imageStore(rat_GBufferBuiltin, pixel, uvec4(builtin.r, overflowBaseIndex, 0u, 0u));
}
