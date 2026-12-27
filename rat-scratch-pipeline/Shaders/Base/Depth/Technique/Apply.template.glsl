void ratApplyNone<%- technique.suffix -%>(in RatScratchPipelineVertexOutput vertexOutput,
										 in RatScratchPipelineDraw draw,
										 inout RatScratchPipelineMaterialProperties properties)
{
	// Nothing.
}

<% for _, ancestor in ipairs(material.ancestors[technique.name].apply) do -%>
#define ratApply<%- technique.suffix -%>Material ratApply<%- ancestor.name -%><%- technique.suffix -%>Impl
#define ratApplyParent<%- technique.suffix -%> <%- ancestor.parent and ("ratApply%s%s"):format(ancestor.parent, technique.suffix) or ("ratApplyNone%s"):format(technique.suffix) -%>

<% if ancestor.source then -%>
#embed "<%- ancestor.source -%>"
<% else -%>
void ratApply<%- ancestor.name -%><%- technique.suffix -%>Impl(in RatScratchPipelineVertexOutput vertexOutput,
															in RatScratchPipelineDraw draw,
															inout RatScratchPipelineMaterialProperties properties)
{
	// Nothing.
}
<% end -%>

void ratApply<%- ancestor.name -%><%- technique.suffix -%>(in RatScratchPipelineVertexOutput vertexOutput,
														   in RatScratchPipelineDraw draw,
														   inout RatScratchPipelineMaterialProperties properties)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%><%- technique.suffix -%>Impl(vertexOutput, draw, properties);
<% else -%>
	ratApplyParent<%- technique.suffix -%>(vertexOutput, draw, properties);
	ratApply<%- ancestor.name -%><%- technique.suffix -%>Impl(vertexOutput, draw, properties);
<% end -%>
}

#undef ratApply<%- technique.suffix -%>Material
#undef ratApplyParent<%- technique.suffix -%>
<% end -%>

void ratApplyMaterial<%- technique.suffix -%>(in RatScratchPipelineVertexOutput vertexOutput,
											  in RatScratchPipelineDraw draw,
											  inout RatScratchPipelineMaterialProperties properties)
{
	ratApply<%- material.name -%><%- technique.suffix -%>(vertexOutput, draw, properties);
}
