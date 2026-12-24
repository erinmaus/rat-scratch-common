#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Types/Draw.common.glsl"
#include "@Pipeline/Common/Camera.common.glsl"

#include "@Pipeline/Base/Depth/VertexVariant.template.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

restrict readonly buffer rat_ObjectInstanceBoneTransformsBuffer
{
	mat4 rat_ObjectInstanceBoneTransforms[];
};

flat varying uint frag_DrawIndex;
flat varying uint frag_TriangleIndex;
flat varying uint frag_CameraIndex;
flat varying uint frag_MaterialInstance;

#include "@Pipeline/Base/Depth/VertexOutput.template.glsl"
#include "@Pipeline/Base/Depth/VertexBuild.template.glsl"

RatScratchPipelineVertex ratGetRawVertex(RatScratchPipelineDraw draw, uint vertexIndex)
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
