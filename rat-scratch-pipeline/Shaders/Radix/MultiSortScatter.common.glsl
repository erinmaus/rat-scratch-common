#extension GL_KHR_shader_subgroup_basic : enable
#extension GL_KHR_shader_subgroup_arithmetic : enable

#include "./MultiSort.common.glsl"

const uint RAT_SCRATCH_PIPELINE_MULTI_SORT_IMPL_FLAG_WORD_BIT_COUNT = 32;

shared uint[RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT / RAT_SCRATCH_PIPELINE_MIN_SUBGROUP_SIZE] rat_MultiSortSharedSum;
shared uint[RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT] rat_MultiSortSharedGlobalOffsets;

struct RatScratchPipelineMultiSortBinFlags
{
	uint flags[gl_WorkGroupSize.x / RAT_SCRATCH_PIPELINE_MULTI_SORT_IMPL_FLAG_WORD_BIT_COUNT];
};

shared RatScratchPipelineMultiSortBinFlags[RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT] rat_MultiSortSharedBinFlags;

void ratMultiSortScatter()
{
	uint shift = uint(findMSB(RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)) * rat_RadixIteration;

	uint localHistogram = 0;
	uint histogramCount = 0;
	if (gl_LocalInvocationID.x < RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)
	{
		for (uint group = 0; group < gl_NumWorkGroups.x; group++)
		{
			uint count =
				rat_MultiSortHistograms[group * RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT + gl_LocalInvocationID.x];
			if (group == gl_WorkGroupID.x)
			{
				localHistogram = histogramCount;
			}

			histogramCount += count;
		}
	}

	uint sum = subgroupAdd(histogramCount);
	uint prefix = subgroupExclusiveAdd(histogramCount);
	if (subgroupElect())
	{
		if (gl_SubgroupID < (RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT / gl_SubgroupSize))
		{
			rat_MultiSortSharedSum[gl_SubgroupID] = sum;
		}
	}

	barrier();

	if (gl_LocalInvocationID.x < RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)
	{
		uint sumPrefix = 0;
		for (uint subgroup = 0; subgroup < gl_SubgroupID; subgroup++)
		{
			sumPrefix += rat_MultiSortSharedSum[subgroup];
		}

		rat_MultiSortSharedGlobalOffsets[gl_LocalInvocationID.x] = sumPrefix + prefix + localHistogram;
	}

	barrier();

	uint flagsBinIndex = gl_LocalInvocationID.x / RAT_SCRATCH_PIPELINE_MULTI_SORT_IMPL_FLAG_WORD_BIT_COUNT;
	uint flagsBit = 1 << (gl_LocalInvocationID.x % RAT_SCRATCH_PIPELINE_MULTI_SORT_IMPL_FLAG_WORD_BIT_COUNT);

	for (uint block = 0; block < RAT_SCRATCH_PIPELINE_MULTI_SORT_BLOCKS_PER_WORKGROUP; block++)
	{
		if (gl_LocalInvocationID.x < RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT)
		{
			for (uint word = 0; word < gl_WorkGroupSize.x / RAT_SCRATCH_PIPELINE_MULTI_SORT_IMPL_FLAG_WORD_BIT_COUNT;
				 word++)
			{
				rat_MultiSortSharedBinFlags[gl_LocalInvocationID.x].flags[word] = 0;
			}
		}

		barrier();

		uint elementIndex =
			gl_WorkGroupID.x * RAT_SCRATCH_PIPELINE_MULTI_SORT_BLOCKS_PER_WORKGROUP * gl_WorkGroupSize.x +
			block * gl_WorkGroupSize.x + gl_LocalInvocationID.x;

		uint bin = 0;
		uint binOffset = 0;
		if (elementIndex < ratRadixGetElementCount())
		{
			uint key = ratMultiSortGetKey(elementIndex, rat_RadixIteration);
			bin = uint(key >> shift) & uint(RAT_SCRATCH_PIPELINE_RADIX_SORT_BINS_COUNT - 1);
			binOffset = rat_MultiSortSharedGlobalOffsets[bin];
			atomicAdd(rat_MultiSortSharedBinFlags[bin].flags[flagsBinIndex], flagsBit);
		}

		barrier();

		if (elementIndex < ratRadixGetElementCount())
		{
			uint prefix = 0;
			uint count = 0;
			for (uint word = 0; word < gl_WorkGroupSize.x / RAT_SCRATCH_PIPELINE_MULTI_SORT_IMPL_FLAG_WORD_BIT_COUNT;
				 word++)
			{
				uint bits = rat_MultiSortSharedBinFlags[bin].flags[word];
				uint fullBitCount = bitCount(bits);
				uint partialBitCount = bitCount(bits & (flagsBit - 1));

				prefix += (word < flagsBinIndex) ? fullBitCount : 0;
				prefix += (word == flagsBinIndex) ? partialBitCount : 0;
				count += fullBitCount;
			}

			if ((rat_RadixIteration & 1) == 0)
			{
				ratRadixSwapFromResultToScratch(elementIndex, binOffset + prefix);
			}
			else
			{
				ratRadixSwapFromScratchToResult(elementIndex, binOffset + prefix);
			}

			if (prefix == count - 1)
			{
				atomicAdd(rat_MultiSortSharedGlobalOffsets[bin], count);
			}
		}

		barrier();
	}
}
