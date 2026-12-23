#pragma language glsl4

#include "@Pipeline/Bin/Types.common.glsl"
#include "@Pipeline/Common/Types/Indirect.common.glsl"

layout(local_size_x = 1) in;

restrict readonly buffer rat_LightModelInstancePixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_LightModelInstancePixelCounts[];
};

restrict writeonly buffer rat_IndirectDispatchesBuffer
{
	RatScratchPipelineIndirectDispatch rat_IndirectDispatches[];
};

uniform uint rat_LocalThreadgroupSizeX;

void computemain()
{
	uint index = gl_GlobalInvocationID.x;
	RatScratchPipelinePixelCounts counts = rat_LightModelInstancePixelCounts[index];

	rat_IndirectDispatches[index].dispatchX =
		max((counts.currentCount + rat_LocalThreadgroupSizeX - 1u) / rat_LocalThreadgroupSizeX, 1u);
	rat_IndirectDispatches[index].dispatchY = 1u;
	rat_IndirectDispatches[index].dispatchZ = 1u;
}
