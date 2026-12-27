#include "./Types.common.glsl"
#include "@Generated/Pipeline/Config.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"

layout(r8ui) restrict coherent uniform uimage2DArray rat_TranslucentFragmentCount;
layout(r32ui) restrict coherent uniform uimage2DArray rat_TranslucentFragmentLock;

restrict coherent buffer rat_TranslucentFragmentsBuffer
{
	RatScratchPipelineTranslucentFragment rat_TranslucentFragments[];
};

void ratTranslucentInsert(ivec3 coordinate, uint drawTriangleIndex, float depth)
{
	uint mask = gl_SampleMaskIn[0];
	bool done = mask == 0;

	while (!done)
	{
		uint lockValue = imageAtomicExchange(rat_TranslucentFragmentLock, coordinate, 1);
		if (lockValue == 0)
		{
			uvec4 dimensions =
				uvec4(RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT, imageSize(rat_TranslucentFragmentCount));
			uint currentSampleCount = imageLoad(rat_TranslucentFragmentCount, coordinate).x;

			uint target = currentSampleCount;
			for (uint i = 0; i < currentSampleCount; ++i)
			{
				uint index = coordinateToIndex(uvec4(i, coordinate), dimensions);

				RatScratchPipelineTranslucentFragment currentFragment = rat_TranslucentFragments[index];
				if (depth <= currentFragment.depth)
				{
					target = i;
					break;
				}
			}

			for (int i = int(min(currentSampleCount, RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT)) - 1;
				 i >= int(target); --i)
			{
				uint j = min(uint(i + 1), RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT - 1);
				uint iIndex = coordinateToIndex(uvec4(i, coordinate), dimensions);
				uint jIndex = coordinateToIndex(uvec4(j, coordinate), dimensions);

				RatScratchPipelineTranslucentFragment fragment = rat_TranslucentFragments[iIndex];
				rat_TranslucentFragments[jIndex].depth = fragment.depth;
				rat_TranslucentFragments[jIndex].drawTriangleIndex = fragment.drawTriangleIndex;
			}

			if (target < RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT)
			{
				uint index = coordinateToIndex(uvec4(target, coordinate), dimensions);

				rat_TranslucentFragments[index].drawTriangleIndex = drawTriangleIndex;
				rat_TranslucentFragments[index].depth = depth;
			}

			imageStore(
				rat_TranslucentFragmentCount, coordinate,
				uvec4(min(currentSampleCount + 1, RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT), 0, 0, 0));

			imageAtomicExchange(rat_TranslucentFragmentLock, coordinate, 0);
			done = true;
		}
	}
}
