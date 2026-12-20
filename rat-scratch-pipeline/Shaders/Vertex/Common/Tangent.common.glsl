void ratBuildVertexOutputTangent(in mat3 normalTransform, in vec3 normal, in vec4 tangent,
								 inout RatScratchPipelineVertexOutput result)
{
	vec3 transformedNormal = normalize(normalTransform * normal);
	vec3 transformedTangent = normalize(normalTransform * tangent.xyz);

	result.tangent = vec4(transformedTangent, tangent.w);
	result.bitangent = normalize(vec3(tangent.w) * cross(transformedNormal, transformedTangent));
}
