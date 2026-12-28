#pragma language glsl4

#include "@Pipeline/Radix/Common.common.glsl"
layout(local_size_x = RAT_SCRATCH_PIPELINE_WORKGROUP_SIZE) in;

#include "./MultiSortDraws.common.glsl"
#include "@Pipeline/Radix/MultiSortHistogram.common.glsl"

void computemain()
{
	if (gl_LocalInvocationID.x == 0)
	{
		rat_SharedDrawCount = rat_IndirectDraws[0].instanceCount;
	}

	barrier();

	ratMultiSortHistogram();
}
