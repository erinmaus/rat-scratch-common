const uint RAT_SCRATCH_PIPELINE_SORT_KEY_BIT_COUNT = 32u;

struct RatScratchPipelineSortedCluster
{
	uint depthKey;
	float depthValue;
	uint drawIndex;
};

uint depthToDepthKey(float depth)
{
	uint depthKey = floatBitsToUint(depth);
	if (depth < 0.0)
	{
		return ~depthKey;
	}
	return depthKey | 0x80000000;
}
