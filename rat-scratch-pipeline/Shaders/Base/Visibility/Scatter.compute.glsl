#pragma language glsl4

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"

layout(rg32ui) restrict uniform uimage2DArray rat_GBufferBuiltin;

restrict buffer rat_MaterialOverflowCounterBuffer
{
	uint rat_MaterialOverflowCounter[];
};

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
uniform uint rat_MaterialOverflowCapacity;

shared uint rat_BlockReserved[64];
shared uint rat_BlockBase;

shared uint rat_MaterialKeys[64];
shared uint rat_LightModelKeys[64];
shared uint rat_MaterialSlots[64];
shared uint rat_LightModelSlots[64];

void computemain()
{
	ivec3 pixel = ivec3(gl_GlobalInvocationID.xyz);
	uint laneIndex = gl_LocalInvocationIndex;

	bool valid = pixel.x < rat_ScreenSize.x && pixel.y < rat_ScreenSize.y && pixel.z < rat_CameraCount;

	uvec2 builtin = uvec2(RAT_SCRATCH_PIPELINE_SENTINEL, 0u);

	if (valid)
	{
		builtin = imageLoad(rat_GBufferBuiltin, pixel).xy;
	}

	uint materialIndex = 0u;
	uint lightModelInstanceIndex = RAT_SCRATCH_PIPELINE_SENTINEL;
	uint reserved = 0u;

	if (valid && builtin.r != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		materialIndex = rat_MaterialInstances[builtin.r].materialDefinitionIndex;
		lightModelInstanceIndex = rat_MaterialInstances[builtin.r].lightModelInstanceIndex;
		reserved = rat_MaterialDefinitions[materialIndex].reservedComponents;
	}

	rat_BlockReserved[laneIndex] = reserved;

	barrier();

	for (uint offset = 32u; offset >= 1u; offset >>= 1)
	{
		uint addend = (laneIndex >= offset) ? rat_BlockReserved[laneIndex - offset] : 0u;

		barrier();

		rat_BlockReserved[laneIndex] += addend;

		barrier();
	}

	if (laneIndex == 63u)
	{
		rat_BlockBase = atomicAdd(rat_MaterialOverflowCounter[0], rat_BlockReserved[laneIndex]);
	}

	barrier();

	uint overflowBase = rat_BlockBase + rat_BlockReserved[laneIndex] - reserved;

	bool allocated =
		valid && builtin.r != RAT_SCRATCH_PIPELINE_SENTINEL && overflowBase + reserved <= rat_MaterialOverflowCapacity;

	uint materialKey = allocated ? materialIndex : RAT_SCRATCH_PIPELINE_SENTINEL;
	uint lightModelKey = allocated && lightModelInstanceIndex != RAT_SCRATCH_PIPELINE_SENTINEL
							 ? lightModelInstanceIndex
							 : RAT_SCRATCH_PIPELINE_SENTINEL;

	rat_MaterialKeys[laneIndex] = materialKey;
	rat_LightModelKeys[laneIndex] = lightModelKey;

	barrier();

	uint materialRank = 0u;
	uint materialTotal = 0u;
	uint lightModelRank = 0u;
	uint lightModelTotal = 0u;

	for (uint index = 0u; index < 64u; ++index)
	{
		uint key = rat_MaterialKeys[index];

		if (key == materialKey)
		{
			materialTotal = materialTotal + 1u;

			if (index < laneIndex)
			{
				materialRank = materialRank + 1u;
			}
		}

		key = rat_LightModelKeys[index];

		if (key == lightModelKey)
		{
			lightModelTotal = lightModelTotal + 1u;

			if (index < laneIndex)
			{
				lightModelRank = lightModelRank + 1u;
			}
		}
	}

	if (materialRank == 0u && materialKey != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		rat_MaterialSlots[laneIndex] = rat_MaterialPixelCounts[materialKey].offset +
									   atomicAdd(rat_MaterialPixelCounts[materialKey].currentCount, materialTotal);
	}

	if (lightModelRank == 0u && lightModelKey != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		rat_LightModelSlots[laneIndex] =
			rat_LightModelInstancePixelCounts[lightModelKey].offset +
			atomicAdd(rat_LightModelInstancePixelCounts[lightModelKey].currentCount, lightModelTotal);
	}

	barrier();

	if (!allocated)
	{
		if (valid && builtin.r != RAT_SCRATCH_PIPELINE_SENTINEL)
		{
			imageStore(rat_GBufferBuiltin, pixel, uvec4(builtin.r, RAT_SCRATCH_PIPELINE_SENTINEL, 0u, 0u));
		}

		return;
	}

	uint materialLeaderIndex = laneIndex;

	for (uint index = 0u; index < laneIndex; ++index)
	{
		if (rat_MaterialKeys[index] == materialKey)
		{
			materialLeaderIndex = index;

			break;
		}
	}

	uint lightModelLeaderIndex = laneIndex;

	for (uint index = 0u; index < laneIndex; ++index)
	{
		if (rat_LightModelKeys[index] == lightModelKey)
		{
			lightModelLeaderIndex = index;

			break;
		}
	}

	imageStore(rat_GBufferBuiltin, pixel, uvec4(builtin.r, overflowBase, 0u, 0u));

	rat_MaterialPixelIndices[rat_MaterialSlots[materialLeaderIndex] + materialRank] =
		coordinateToIndex(uvec3(pixel), uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount));

	if (lightModelKey != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		rat_LightModelPixelIndices[rat_LightModelSlots[lightModelLeaderIndex] + lightModelRank] =
			coordinateToIndex(uvec3(pixel), uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount));
	}
}
