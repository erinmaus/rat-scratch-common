#pragma language glsl4
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "@Generated/Pipeline/Config.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"
#include "./Types.common.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

restrict readonly buffer rat_TranslucentFragmentsBuffer
{
	RatScratchPipelineTranslucentFragment rat_TranslucentFragments[];
};

layout(r8ui) restrict readonly uniform uimage2DArray rat_TranslucentFragmentCount;

restrict buffer rat_MaterialLightModelFragmentCountsBuffer
{
	RatScratchPipelinePixelCounts rat_MaterialLightModelFragmentCounts[];
};

restrict writeonly buffer rat_MaterialLightModelFragmentIndicesBuffer
{
	uint rat_MaterialLightModelFragmentIndices[];
};

restrict readonly buffer rat_LayersBuffer
{
	uint rat_Layers[];
};

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;

void computemain()
{
	uvec3 activePixel = gl_GlobalInvocationID;
	if (activePixel.x >= rat_ScreenSize.x || activePixel.y >= rat_ScreenSize.y)
	{
		return;
	}

	uint layer = rat_Layers[activePixel.z];
	uint sampleCount = RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT;
	uint count = min(imageLoad(rat_TranslucentFragmentCount, ivec3(ivec2(activePixel.xy), int(layer))).x, sampleCount);
	uvec4 dimensions = uvec4(sampleCount, rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount);

	for (uint slot = 0u; slot < count; ++slot)
	{
		uint fragmentIndex = coordinateToIndex(uvec4(slot, activePixel.xy, layer), dimensions);
		RatScratchPipelineTranslucentFragment fragment = rat_TranslucentFragments[fragmentIndex];
		RatScratchPipelineDraw draw = rat_Draws[ratUnpackVisibilityDrawIndex(fragment.drawTriangleIndex)];
		uint materialInstanceIndex = rat_MeshInstances[draw.meshInstanceIndex].materialInstanceIndex;
		uint materialLightModelIndex = rat_MaterialInstances[materialInstanceIndex].materialLightModelIndex;
		uint slotIndex = rat_MaterialLightModelFragmentCounts[materialLightModelIndex].offset +
						 atomicAdd(rat_MaterialLightModelFragmentCounts[materialLightModelIndex].currentCount, 1u);
		rat_MaterialLightModelFragmentIndices[slotIndex] = fragmentIndex;
	}
}
