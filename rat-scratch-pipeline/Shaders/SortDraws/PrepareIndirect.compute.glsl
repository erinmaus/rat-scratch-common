#pragma language glsl4

#include "@Pipeline/Common/Types/Indirect.common.glsl"
#include "@Pipeline/Common/Types/Draw.common.glsl"
#include "@Pipeline/Radix/Common.common.glsl"

layout(local_size_x = 1) in;

restrict readonly buffer rat_IndirectDrawsBuffer
{
	RatScratchPipelineIndirectDraw rat_IndirectDraws[];
};

restrict writeonly buffer rat_IndirectDispatchesBuffer
{
	RatScratchPipelineIndirectDispatch rat_IndirectDispatches[];
};

restrict writeonly buffer rat_MultiSortDispatchesBuffer
{
	RatScratchPipelineIndirectDispatch rat_MultiSortDispatches[];
};

uniform uint rat_LocalThreadgroupSizeX;

void computemain()
{
	rat_IndirectDispatches[0].dispatchX =
		(rat_IndirectDraws[0].instanceCount + rat_LocalThreadgroupSizeX - 1) / rat_LocalThreadgroupSizeX;
	rat_IndirectDispatches[0].dispatchY = 1;
	rat_IndirectDispatches[0].dispatchZ = 1;

	uint elementCount = rat_IndirectDraws[0].instanceCount;
	uint elementsPerWorkgroup =
		RAT_SCRATCH_PIPELINE_WORKGROUP_SIZE * RAT_SCRATCH_PIPELINE_MULTI_SORT_BLOCKS_PER_WORKGROUP;
	rat_MultiSortDispatches[0].dispatchX = max(1u, (elementCount + elementsPerWorkgroup - 1u) / elementsPerWorkgroup);
	rat_MultiSortDispatches[0].dispatchY = 1u;
	rat_MultiSortDispatches[0].dispatchZ = 1u;
}
