#include "./Skin.common.glsl"
#include "@Pipeline/Vertex/Common/Position.common.glsl"

void ratBuildVertexOutput(in RatScratchPipelineVertex vertex, in RatScratchPipelineDraw draw,
						  in RatScratchPipelineCamera camera, inout RatScratchPipelineVertexOutput result)
{
	mat4 skinnedTransform = ratSkinVertexTransform(vertex, draw);
	mat4 localTransform = rat_Models[draw.modelIndex].localTransform;
	mat4 worldTransform = rat_ObjectInstances[draw.objectInstanceIndex].worldTransform;
	mat4 boneWorldLocalTransform = worldTransform * localTransform * skinnedTransform;

	vec4 localPosition = localTransform * vec4(vertex.position, 1.0);
	vec4 worldPosition = boneWorldLocalTransform * vec4(vertex.position, 1.0);

	ratBuildVertexOutputPosition(localPosition, worldPosition, camera, result);
}
