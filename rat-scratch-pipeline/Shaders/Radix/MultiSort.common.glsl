#include "./Common.common.glsl"

uint ratRadixGetElementCount();
uint ratRadixGetResultKey(uint index);
uint ratRadixGetScratchKey(uint index);
void ratRadixSwapFromResultToScratch(uint sourceIndex, uint destinationIndex);
void ratRadixSwapFromScratchToResult(uint sourceIndex, uint destinationIndex);

uniform uint rat_RadixIteration;

uint ratMultiSortGetKey(uint index, uint iteration)
{
	if ((iteration & 0x1) == 0)
	{
		return ratRadixGetResultKey(index);
	}

	return ratRadixGetScratchKey(index);
}
