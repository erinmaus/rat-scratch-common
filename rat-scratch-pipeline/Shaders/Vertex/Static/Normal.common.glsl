#include "@Pipeline/Vertex/Common/Normal.common.glsl"

void ratBuildVertexOutput(in RatScratchPipelineVertex vertex, in RatScratchPipelineDraw draw,
						  in RatScratchPipelineCamera camera, inout RatScratchPipelineVertexOutput result)
{
	mat4 worldTransform = rat_ObjectInstances[draw.objectInstanceIndex].worldTransform;
	mat4 localTransform = rat_Models[draw.modelIndex].localTransform;
	mat4 worldLocalTransform = worldTransform * localTransform;
	mat3 normalTransform = transpose(inverse(mat3(worldLocalTransform)));

	ratBuildVertexOutputNormal(normalTransform, localTransform, vertex.normal, result);
}
