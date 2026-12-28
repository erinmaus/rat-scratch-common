#include "./MultiSort.common.glsl"

shared uint[RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT] rat_MultiSortSharedHistogram;

void ratMultiSortHistogram()
{
	uint shift = uint(findMSB(RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)) * rat_RadixIteration;

	if (gl_LocalInvocationID.x < RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)
	{
		rat_MultiSortSharedHistogram[gl_LocalInvocationID.x] = 0;
	}

	barrier();

	for (uint block = 0; block < RAT_SCRATCH_PIPELINE_MULTI_SORT_BLOCKS_PER_WORKGROUP; block++)
	{
		uint elementIndex =
			gl_WorkGroupID.x * RAT_SCRATCH_PIPELINE_MULTI_SORT_BLOCKS_PER_WORKGROUP * gl_WorkGroupSize.x +
			block * gl_WorkGroupSize.x + gl_LocalInvocationID.x;
		if (elementIndex < ratRadixGetElementCount())
		{
			uint key = ratMultiSortGetKey(elementIndex, rat_RadixIteration);
			uint bin = uint(key >> shift) & uint(RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT - 1);
			atomicAdd(rat_MultiSortSharedHistogram[bin], 1);
		}
	}

	barrier();

	if (gl_LocalInvocationID.x < RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)
	{
		rat_MultiSortHistograms[gl_WorkGroupID.x * RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT +
								gl_LocalInvocationID.x] = rat_MultiSortSharedHistogram[gl_LocalInvocationID.x];
	}
}
