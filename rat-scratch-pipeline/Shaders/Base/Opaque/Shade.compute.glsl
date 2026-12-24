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
#include "./Properties.template.glsl"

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

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;
uniform uint rat_MaterialIndex;

#include "./Shade/Attachments.template.glsl"
#include "./Shade/VertexOutput.template.glsl"
#include "./Shade/Build.template.glsl"
#include "./Shade/Interpolate.template.glsl"
#include "./Shade/ApplyMaterial.template.glsl"
#include "./Shade/Material.template.glsl"

RatScratchPipelineVertex ratShadeImplGetRawVertex(RatScratchPipelineDraw draw, uint vertexIndex)
{
	RatScratchPipelineVertex vertex;
	uint staticIndex = rat_Indices[draw.indexOffset + vertexIndex] + draw.staticBaseVertexOffset;
	ratGetStaticVertex(vertex, staticIndex);

	if (draw.boneOffsetCount.y > 0)
	{
		uint skinnedIndex = rat_Indices[draw.indexOffset + vertexIndex] + draw.skinnedBaseVertexOffset;
		ratGetSkinnedVertex(vertex, skinnedIndex);
	}

	return vertex;
}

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

	RatScratchPipelineVertex rawVertex1 = ratShadeImplGetRawVertex(draw, triangleIndex * 3u + 0u);
	RatScratchPipelineVertex rawVertex2 = ratShadeImplGetRawVertex(draw, triangleIndex * 3u + 1u);
	RatScratchPipelineVertex rawVertex3 = ratShadeImplGetRawVertex(draw, triangleIndex * 3u + 2u);

	RatScratchPipelineVertexOutput vertex1;
	ratShadeImplGetVertexOutput(rawVertex1, draw, camera, vertex1);
	RatScratchPipelineVertexOutput vertex2;
	ratShadeImplGetVertexOutput(rawVertex2, draw, camera, vertex2);
	RatScratchPipelineVertexOutput vertex3;
	ratShadeImplGetVertexOutput(rawVertex3, draw, camera, vertex3);

	RatScratchPipelineVertexOutput fragment;
	if (!ratShadeImplInterpolateVertexOutputs(vertex1, vertex2, vertex3, pixel, fragment))
	{
		return;
	}

	RatScratchPipelineMaterialProperties fragmentOutput;
	ratClearMaterialProperties(fragmentOutput);

	ratShadeImplApplyMaterial(fragment, draw, fragmentOutput);

	ratShadeImplStoreMaterial(pixel, fragmentOutput);
}
