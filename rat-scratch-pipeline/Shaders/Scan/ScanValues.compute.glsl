#pragma language glsl4

#include "./Common.template.glsl"
layout(local_size_x = RAT_SCRATCH_PIPELINE_SCAN_LOCAL_SIZE_X, local_size_y = 1, local_size_z = 1) in;

restrict buffer rat_ScanValuesBuffer
{
	uint rat_ScanValues[];
};

restrict writeonly buffer rat_ScanBlockSumsBuffer
{
	uint rat_ScanBlockSums[];
};

#include "./Scan.common.glsl"

uint ratScanLoadValue(uint elementIndex)
{
	if (elementIndex >= rat_ScanCount)
	{
		return 0u;
	}

	return rat_ScanValues[elementIndex];
}

void ratScanStoreValue(uint elementIndex, uint partialValue)
{
	if (elementIndex >= rat_ScanCount)
	{
		return;
	}

	rat_ScanValues[elementIndex] = partialValue;
}

void ratScanStoreBlockSum(uint blockIndex, uint total)
{
	rat_ScanBlockSums[blockIndex] = total;
}

void computemain()
{
	ratScanChunk();
}
