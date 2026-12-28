#pragma language glsl4

#include "@Pipeline/Scan/Common.template.glsl"
layout(local_size_x = RAT_SCRATCH_PIPELINE_SCAN_LOCAL_SIZE_X, local_size_y = 1, local_size_z = 1) in;

#include "./Types.common.glsl"

restrict buffer rat_PixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_PixelCounts[];
};

restrict writeonly buffer rat_ScanBlockSumsBuffer
{
	uint rat_ScanBlockSums[];
};

#include "@Pipeline/Scan/Scan.common.glsl"

uint ratScanLoadValue(uint elementIndex)
{
	if (elementIndex >= rat_ScanCount)
	{
		return 0u;
	}

	return rat_PixelCounts[elementIndex].currentCount;
}

void ratScanStoreValue(uint elementIndex, uint partialValue)
{
	if (elementIndex >= rat_ScanCount)
	{
		return;
	}

	rat_PixelCounts[elementIndex].offset = partialValue;
	rat_PixelCounts[elementIndex].currentCount = 0u;
}

void ratScanStoreBlockSum(uint blockIndex, uint total)
{
	rat_ScanBlockSums[blockIndex] = total;
}

void computemain()
{
	ratScanChunk();
}
