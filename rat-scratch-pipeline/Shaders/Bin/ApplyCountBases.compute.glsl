#pragma language glsl4

#include "@Pipeline/Scan/Common.template.glsl"
layout(local_size_x = RAT_SCRATCH_PIPELINE_SCAN_LOCAL_SIZE_X, local_size_y = 1, local_size_z = 1) in;

#include "./Types.common.glsl"

restrict buffer rat_PixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_PixelCounts[];
};

restrict readonly buffer rat_ScanBasesBuffer
{
	uint rat_ScanBases[];
};

uniform uint rat_ScanStride;

void computemain()
{
	uint elementIndex = gl_GlobalInvocationID.x;

	if (elementIndex >= rat_ScanCount)
	{
		return;
	}

	rat_PixelCounts[elementIndex].offset += rat_ScanBases[elementIndex / rat_ScanStride];
}
