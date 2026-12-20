void ratBuildVertexOutputNormal(in mat3 normalTransform, in mat4 localTransform, in vec3 normal,
								inout RatScratchPipelineVertexOutput result)
{
	result.localNormal = normalize(mat3(localTransform) * normal);
	result.normal = normalize(normalTransform * normal);
}
