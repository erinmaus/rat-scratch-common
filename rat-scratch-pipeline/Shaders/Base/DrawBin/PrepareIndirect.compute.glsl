#pragma language glsl4

#include "@Pipeline/Common/DrawBin.common.glsl"
#include "@Pipeline/Common/Types/Indirect.common.glsl"

layout(local_size_x = RAT_SCRATCH_PIPELINE_DRAW_BIN_PREPARE_LOCAL_SIZE_X) in;

restrict buffer rat_OutputIndirectDrawsBuffer
{
	RatScratchPipelineIndirectDraw rat_OutputIndirectDraws[];
};

uniform uint rat_DrawBinMaterialCount;

shared uint rat_SharedCounts[RAT_SCRATCH_PIPELINE_DRAW_BIN_PREPARE_LOCAL_SIZE_X];
shared uint rat_SharedChunkTotal;

void computemain()
{
	uint localIndex = gl_LocalInvocationID.x;
	uint localSizeX = uint(RAT_SCRATCH_PIPELINE_DRAW_BIN_PREPARE_LOCAL_SIZE_X);
	uint materialCount = rat_DrawBinMaterialCount;
	uint carry = 0u;

	for (uint base = 0u; base < materialCount; base += localSizeX)
	{
		uint index = base + localIndex;
		uint count = index < materialCount ? rat_OutputIndirectDraws[index].instanceCount : 0u;
		rat_SharedCounts[localIndex] = count;

		barrier();

		uint exclusive = 0u;

		for (uint slot = 0u; slot < localIndex; ++slot)
		{
			exclusive += rat_SharedCounts[slot];
		}

		if (index < materialCount)
		{
			rat_OutputIndirectDraws[index].firstInstance = carry + exclusive;
		}

		if (localIndex == 0u)
		{
			uint chunkTotal = 0u;

			for (uint slot = 0u; slot < localSizeX; ++slot)
			{
				chunkTotal += rat_SharedCounts[slot];
			}

			rat_SharedChunkTotal = chunkTotal;
		}

		barrier();
		carry += rat_SharedChunkTotal;
		barrier();
	}
}
