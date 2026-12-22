#include "<%- typesPath -%>"
#include "<%- path.properties -%>"

void ratShadeImplApplyMaterial(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
							   inout RatScratchPipelineMaterialProperties result)
{
	ratApply<%- material.name -%>Material(fragment, draw, result);
}

void ratShadeImplStoreMaterial(ivec3 pixel,
							   in RatScratchPipelineMaterialProperties fragmentOutput)
{
	ratStore<%- material.name -%>Properties(pixel, fragmentOutput);
}
