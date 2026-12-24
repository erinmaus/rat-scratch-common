#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Textures/Sample.common.glsl"

void ratApplyMaskMaterial(in RatScratchPipelineVertexOutput vertexOutput, in RatScratchPipelineDraw draw,
						  inout RatScratchPipelineMaterialProperties properties)
{
	RatScratchBasicMaterialProperties materialProperties;
	ratGetBasicMaterialProperties(ratGetMaterialPropertyUniformsBase(draw), materialProperties);

	vec4 albedo = ratSampleTexture(materialProperties.albedoTexture, vertexOutput.textureCoordinate) *
				  materialProperties.albedoFactor;
	if (albedo.a <= materialProperties.alphaCutoff)
	{
		ratDiscard(properties);
	}
}
