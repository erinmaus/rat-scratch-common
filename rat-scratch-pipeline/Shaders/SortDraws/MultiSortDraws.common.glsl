#include "@Pipeline/Common/Types/Indirect.common.glsl"
#include "./Buffers.common.glsl"

restrict readonly buffer rat_IndirectDrawsBuffer
{
	RatScratchPipelineIndirectDraw rat_IndirectDraws[];
};

restrict buffer rat_MultiSortHistogramsBuffer
{
	uint rat_MultiSortHistograms[];
};

shared uint rat_SharedDrawCount;

uint ratRadixGetElementCount()
{
	return rat_SharedDrawCount;
}

uint ratRadixGetResultKey(uint index)
{
	return rat_SortedClusterElements[index].depthKey;
}

uint ratRadixGetScratchKey(uint index)
{
	return rat_SortedClusterElementsScratch[index].depthKey;
}

void ratRadixSwapFromResultToScratch(uint sourceIndex, uint destinationIndex)
{
	rat_SortedClusterElementsScratch[destinationIndex] = rat_SortedClusterElements[sourceIndex];
}

void ratRadixSwapFromScratchToResult(uint sourceIndex, uint destinationIndex)
{
	rat_SortedClusterElements[destinationIndex] = rat_SortedClusterElementsScratch[sourceIndex];
}
