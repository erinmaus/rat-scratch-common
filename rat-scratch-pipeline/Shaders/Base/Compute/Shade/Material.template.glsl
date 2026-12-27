#include "<%- path.properties -%>"

void ratShadeImplApplyMaterial(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
							   inout RatScratchPipelineMaterialProperties result)
{
	ratApply<%- material.name -%>Material(fragment, draw, result);
}
