#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Types/Draw.common.glsl"
#include "@Pipeline/Common/Camera.common.glsl"

#include "@Pipeline/Base/Depth/VertexVariant.template.glsl"

#include "@Pipeline/Base/Depth/Prepass.common.glsl"

restrict readonly buffer rat_ObjectInstanceBoneTransformsBuffer
{
	mat4 rat_ObjectInstanceBoneTransforms[];
};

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
