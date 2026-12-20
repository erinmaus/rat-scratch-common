#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Textures/Sample.common.glsl"

void ratApplyMaterial(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
					  inout RatScratchPipelineMaterialProperties result)
{
	ratApplyParentMaterial(fragment, draw, result);

	RatScratchFlowTriplanarMaterialProperties materialProperties;
	ratGetFlowTriplanarMaterialProperties(ratGetMaterialPropertyUniformsBase(draw), materialProperties);

	result.albedo = ratSampleTexture(materialProperties.albedoTexture, fragment.textureCoordinate,
									 rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate)) *
					materialProperties.albedoFactor;

	if (materialProperties.alphaMode == RAT_SCRATCH_PIPELINE_ALPHA_MODE_MASK &&
		result.albedo.a <= materialProperties.alphaCutoff)
	{
		ratDiscard(result);
		return;
	}
}
