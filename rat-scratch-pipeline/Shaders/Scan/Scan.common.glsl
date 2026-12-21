#include "./Common.template.glsl"

shared uint[RAT_SCRATCH_PIPELINE_SCAN_WIDTH] rat_ScanSharedValues;

uint ratScanLoadValue(uint elementIndex);
void ratScanStoreValue(uint elementIndex, uint partialValue);
void ratScanStoreBlockSum(uint blockIndex, uint total);

void ratScanChunk()
{
	uint threadIndex = gl_LocalInvocationID.x;
	uint threadCount = gl_WorkGroupSize.x;
	uint chunkStart = gl_WorkGroupID.x * RAT_SCRATCH_PIPELINE_SCAN_WIDTH;

	for (uint slot = threadIndex; slot < RAT_SCRATCH_PIPELINE_SCAN_WIDTH; slot += threadCount)
	{
		rat_ScanSharedValues[slot] = ratScanLoadValue(chunkStart + slot);
	}

	for (uint stride = 1u; stride < RAT_SCRATCH_PIPELINE_SCAN_WIDTH; stride <<= 1)
	{
		barrier();

		for (uint slot = threadIndex * stride * 2u + 2u * stride - 1u; slot < RAT_SCRATCH_PIPELINE_SCAN_WIDTH;
			 slot += threadCount * stride * 2u)
		{
			rat_ScanSharedValues[slot] += rat_ScanSharedValues[slot - stride];
		}
	}

	barrier();

	if (threadIndex == 0u)
	{
		ratScanStoreBlockSum(gl_WorkGroupID.x, rat_ScanSharedValues[RAT_SCRATCH_PIPELINE_SCAN_WIDTH - 1u]);
		rat_ScanSharedValues[RAT_SCRATCH_PIPELINE_SCAN_WIDTH - 1u] = 0u;
	}

	for (uint stride = RAT_SCRATCH_PIPELINE_SCAN_WIDTH / 2u; stride >= 1u; stride >>= 1)
	{
		barrier();

		for (uint slot = threadIndex * stride * 2u + 2u * stride - 1u; slot < RAT_SCRATCH_PIPELINE_SCAN_WIDTH;
			 slot += threadCount * stride * 2u)
		{
			uint parentValue = rat_ScanSharedValues[slot];
			uint leftValue = rat_ScanSharedValues[slot - stride];
			rat_ScanSharedValues[slot - stride] = parentValue;
			rat_ScanSharedValues[slot] = parentValue + leftValue;
		}
	}

	barrier();

	for (uint slot = threadIndex; slot < RAT_SCRATCH_PIPELINE_SCAN_WIDTH; slot += threadCount)
	{
		ratScanStoreValue(chunkStart + slot, rat_ScanSharedValues[slot]);
	}
}
