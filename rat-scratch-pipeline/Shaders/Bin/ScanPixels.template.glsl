#pragma language glsl4

layout(local_size_x = <%- scanBlockSize %>, local_size_y = 1, local_size_z = 1) in;

#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"
#include "./Buffers.common.glsl"

layout(rg32ui) restrict readonly uniform uimage2DArray rat_GBufferBuiltin;

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;

shared uint rat_BlockValues[<%- scanBlockSize %>];

void computemain()
{
	uint localIndex = gl_LocalInvocationID.x;
	uint pixelIndex = gl_GlobalInvocationID.x;

	uint own = 0u;
	if (pixelIndex < rat_ScreenSize.x * rat_ScreenSize.y * rat_CameraCount)
	{
		uvec3 coordinate = indexToCoordinate(
			pixelIndex,
			uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount));
		uvec2 builtin = imageLoad(
			rat_GBufferBuiltin,
			ivec3(coordinate)).xy;

		if (builtin.r != RAT_SCRATCH_PIPELINE_SENTINEL)
		{
			uint materialIndex = rat_MaterialInstances[builtin.r]
				.materialDefinitionIndex;
			own = rat_MaterialDefinitions[materialIndex].reservedComponents;
		}
	}

	rat_BlockValues[localIndex] = own;

	barrier();

	for (uint offset = 1u; offset < <%- scanBlockSize %>u; offset <<= 1)
	{
		uint addend = (localIndex >= offset)
			? rat_BlockValues[localIndex - offset]
			: 0u;

		barrier();

		rat_BlockValues[localIndex] += addend;

		barrier();
	}

	if (pixelIndex < rat_ScreenSize.x * rat_ScreenSize.y * rat_CameraCount)
	{
		rat_PrefixSumScratch[pixelIndex] = rat_BlockValues[localIndex] - own;
	}

	if (localIndex == <%- scanBlockSize - 1 %>u)
	{
		rat_PrefixSumBlockSums[gl_WorkGroupID.x] = rat_BlockValues[localIndex];
	}
}
