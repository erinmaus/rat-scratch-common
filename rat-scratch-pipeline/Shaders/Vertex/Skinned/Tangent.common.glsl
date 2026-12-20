#include "./Skin.common.glsl"
#include "@Pipeline/Vertex/Common/Tangent.common.glsl"

void ratBuildVertexOutput(in RatScratchPipelineVertex vertex, in RatScratchPipelineDraw draw,
						  in RatScratchPipelineCamera camera, inout RatScratchPipelineVertexOutput result)
{
	mat4 skinnedTransform = ratSkinVertexTransform(vertex, draw);
	mat4 localTransform = rat_Models[draw.modelIndex].localTransform;
	mat4 worldTransform = rat_ObjectInstances[draw.objectInstanceIndex].worldTransform;
	mat4 boneWorldLocalTransform = worldTransform * localTransform * skinnedTransform;
	mat3 normalTransform = transpose(inverse(mat3(boneWorldLocalTransform)));

	ratBuildVertexOutputTangent(normalTransform, vertex.normal, vertex.tangent, result);
}
