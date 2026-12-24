#pragma language glsl4

#include "@Pipeline/Common/DrawBin.common.glsl"
#include "@Pipeline/Common/Types/Indirect.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"

layout(local_size_x = RAT_SCRATCH_PIPELINE_DRAW_BIN_LOCAL_SIZE_X) in;

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

restrict readonly buffer rat_IndirectDrawsBuffer
{
	RatScratchPipelineIndirectDraw rat_IndirectDraws[];
};

restrict buffer rat_OutputIndirectDrawsBuffer
{
	RatScratchPipelineIndirectDraw rat_OutputIndirectDraws[];
};

void computemain()
{
	uint count = rat_IndirectDraws[0].instanceCount;
	uint drawIndex = gl_GlobalInvocationID.x;

	if (drawIndex >= count)
	{
		return;
	}

	RatScratchPipelineDraw draw = rat_Draws[drawIndex];
	RatScratchPipelineMeshInstance meshInstance = rat_MeshInstances[draw.meshInstanceIndex];
	RatScratchPipelineMaterialInstance materialInstance = rat_MaterialInstances[meshInstance.materialInstanceIndex];
	uint maskMaterialDefinitionIndex =
		rat_MaterialDefinitions[materialInstance.materialDefinitionIndex].maskMaterialDefinitionIndex;

	if (maskMaterialDefinitionIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return;
	}

	atomicAdd(rat_OutputIndirectDraws[maskMaterialDefinitionIndex].instanceCount, 1u);
}
