void ratApplyNoneMask(in RatScratchPipelineVertexOutput vertexOutput,
					  in RatScratchPipelineDraw draw,
					  inout RatScratchPipelineMaterialProperties properties)
{
	// Nothing.
}

<% for _, ancestor in ipairs(material.ancestors.mask.apply) do -%>
#define ratApplyMaskMaterial ratApply<%- ancestor.name -%>MaskImpl
#define ratApplyParentMask <%- ancestor.parent and ("ratApply%sMask"):format(ancestor.parent) or "ratApplyNoneMask" -%>

<% if ancestor.source then -%>
#embed "<%- ancestor.source -%>"
<% else -%>
void ratApply<%- ancestor.name -%>MaskImpl(in RatScratchPipelineVertexOutput vertexOutput,
										   in RatScratchPipelineDraw draw,
										   inout RatScratchPipelineMaterialProperties properties)
{
	// Nothing.
}
<% end -%>

void ratApply<%- ancestor.name -%>Mask(in RatScratchPipelineVertexOutput vertexOutput,
									   in RatScratchPipelineDraw draw,
									   inout RatScratchPipelineMaterialProperties properties)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>MaskImpl(vertexOutput, draw, properties);
<% else -%>
	ratApplyParentMask(vertexOutput, draw, properties);
	ratApply<%- ancestor.name -%>MaskImpl(vertexOutput, draw, properties);
<% end -%>
}

#undef ratApplyMaskMaterial
#undef ratApplyParentMask
<% end -%>

void ratApplyMaterialMask(in RatScratchPipelineVertexOutput vertexOutput,
						  in RatScratchPipelineDraw draw,
						  inout RatScratchPipelineMaterialProperties properties)
{
	ratApply<%- material.name -%>Mask(vertexOutput, draw, properties);
}
