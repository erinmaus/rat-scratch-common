#include "<%- path.properties -%>"

void ratShadeImplStoreMaterial(ivec3 pixel,
							   in RatScratchPipelineMaterialProperties fragmentOutput)
{
	ratStore<%- material.name -%>Properties(pixel, fragmentOutput);
}
