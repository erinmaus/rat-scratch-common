void ratApplyMaterialTechnique(in RatScratchPipelineVertexOutput vertexOutput,
							   in RatScratchPipelineDraw draw,
							   inout RatScratchPipelineMaterialProperties properties)
{
	ratApplyMaterial<%- technique.suffix -%>(vertexOutput, draw, properties);
}
