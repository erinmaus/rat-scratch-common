#pragma language glsl4

layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;

#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/Pack.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"
#include "@Pipeline/Common/Types/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Camera.common.glsl"
#include "@/Math/Barycentric.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"

#include "@Generated/Pipeline/Vertex/Vertex.vert.glsl"
#include "@Pipeline/Base/Compute/Properties.template.glsl"

restrict buffer rat_MaterialPropertyOverflowDataBuffer
{
	uint rat_MaterialPropertyOverflowData[];
};

uniform uint rat_MaterialOverflowCapacity;

restrict readonly buffer rat_MaterialPixelIndicesBuffer
{
	uint rat_MaterialPixelIndices[];
};

restrict readonly buffer rat_MaterialPixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_MaterialPixelCounts[];
};

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

restrict readonly buffer rat_ObjectInstanceBoneTransformsBuffer
{
	mat4 rat_ObjectInstanceBoneTransforms[];
};

layout(r32ui) restrict readonly uniform uimage2DArray rat_Visibility;

uniform uint rat_CameraCount;
uniform uint rat_MaterialIndex;

#include "@Pipeline/Base/Opaque/Shade/Attachments.template.glsl"
#include "@Pipeline/Base/Compute/Shade/Sample.common.glsl"
#include "@Pipeline/Base/Opaque/Shade/Store.template.glsl"

void computemain()
{
	uint entryIndex = gl_GlobalInvocationID.x;

	RatScratchPipelinePixelCounts counts = rat_MaterialPixelCounts[rat_MaterialIndex];
	uint entryBase = counts.offset;
	uint entryCount = counts.currentCount;

	if (entryIndex >= entryCount)
	{
		return;
	}

	uint pixelIndex = rat_MaterialPixelIndices[entryBase + entryIndex];
	ivec3 pixel = ivec3(indexToCoordinate(pixelIndex, uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount)));

	uint visibility = imageLoad(rat_Visibility, pixel).x;

	if (visibility == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return;
	}

	RatScratchPipelineDraw draw = rat_Draws[ratUnpackVisibilityDrawIndex(visibility)];
	RatScratchPipelineCamera camera = rat_Cameras[pixel.z];
	uint triangleIndex = ratUnpackVisibilityTriangleIndex(visibility);

	RatScratchPipelineMaterialProperties fragmentOutput;
	if (!ratShadeImplSampleFragment(pixel, draw, camera, triangleIndex, fragmentOutput))
	{
		return;
	}

	ratShadeImplStoreMaterial(pixel, fragmentOutput);
}
