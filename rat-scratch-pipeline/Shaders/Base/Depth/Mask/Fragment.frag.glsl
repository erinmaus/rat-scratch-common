#include "@Pipeline/Base/Depth/Prepass.frag.glsl"
#include "@Pipeline/Base/Depth/Mask/Material.template.glsl"

void ratWritePassFragment(in RatScratchPipelineMaterialProperties properties);

void pixelmain()
{
	RatScratchPipelineMaterialProperties properties;
	ratClearMaterialProperties(properties);

	RatScratchPipelineDraw draw = rat_Draws[frag_DrawIndex];

	RatScratchPipelineVertexOutput vertexOutput;
	ratGetVertexOutput(vertexOutput);

	ratApplyMaterialMask(vertexOutput, draw, properties);

	if (properties.discardFragment != 0)
	{
		discard;
	}

	ratWritePassFragment(properties);
}
