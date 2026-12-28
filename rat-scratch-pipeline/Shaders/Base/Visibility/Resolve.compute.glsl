#pragma language glsl4

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

layout(r32ui) restrict readonly uniform uimage2DArray rat_Visibility;

layout(rg32ui) restrict writeonly uniform uimage2DArray rat_GBufferBuiltin;

restrict buffer rat_MaterialPixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_MaterialPixelCounts[];
};

restrict buffer rat_LightModelInstancePixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_LightModelInstancePixelCounts[];
};

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;

shared uint rat_MaterialKeys[64];
shared uint rat_LightModelKeys[64];

void computemain()
{
	ivec3 pixel = ivec3(gl_GlobalInvocationID.xyz);
	uint laneIndex = gl_LocalInvocationIndex;

	bool valid = pixel.x < rat_ScreenSize.x && pixel.y < rat_ScreenSize.y && pixel.z < rat_CameraCount;

	uint visibility = RAT_SCRATCH_PIPELINE_SENTINEL;

	if (valid)
	{
		visibility = imageLoad(rat_Visibility, pixel).x;
	}

	bool covered = valid && visibility != RAT_SCRATCH_PIPELINE_SENTINEL;

	uint materialKey = RAT_SCRATCH_PIPELINE_SENTINEL;
	uint lightModelKey = RAT_SCRATCH_PIPELINE_SENTINEL;

	if (covered)
	{
		RatScratchPipelineDraw draw = rat_Draws[ratUnpackVisibilityDrawIndex(visibility)];
		RatScratchPipelineMeshInstance meshInstance = rat_MeshInstances[draw.meshInstanceIndex];

		uint materialInstanceIndex = meshInstance.materialInstanceIndex;

		imageStore(rat_GBufferBuiltin, pixel, uvec4(materialInstanceIndex, 0u, 0u, 0u));

		materialKey = rat_MaterialInstances[materialInstanceIndex].materialDefinitionIndex;

		uint lightModelInstanceIndex = rat_MaterialInstances[materialInstanceIndex].lightModelInstanceIndex;

		if (lightModelInstanceIndex != RAT_SCRATCH_PIPELINE_SENTINEL)
		{
			lightModelKey = lightModelInstanceIndex;
		}
	}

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
		atomicAdd(rat_MaterialPixelCounts[materialKey].currentCount, materialTotal);
	}

	if (lightModelRank == 0u && lightModelKey != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		atomicAdd(rat_LightModelInstancePixelCounts[lightModelKey].currentCount, lightModelTotal);
	}
}
