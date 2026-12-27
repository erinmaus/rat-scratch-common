#include "@Pipeline/Common/Screen.common.glsl"
#include "./VertexOutput.template.glsl"
#include "./Build.template.glsl"
#include "./Interpolate.template.glsl"
#include "./ApplyMaterial.template.glsl"
#include "./Material.template.glsl"

RatScratchPipelineVertex ratShadeImplGetRawVertex(in RatScratchPipelineDraw draw, in uint vertexIndex)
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

bool ratShadeImplSampleFragment(in ivec3 pixel, in RatScratchPipelineDraw draw, in RatScratchPipelineCamera camera,
								in uint triangleIndex, out RatScratchPipelineMaterialProperties properties)
{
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
		return false;
	}

	ratClearMaterialProperties(properties);
	ratShadeImplApplyMaterial(fragment, draw, properties);
	return true;
}
