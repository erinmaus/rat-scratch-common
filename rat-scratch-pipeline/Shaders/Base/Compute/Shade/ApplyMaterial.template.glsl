#include "<%- path.properties -%>"
#include "@Pipeline/Common/Gradient.common.glsl"

void ratApplyNoneMaterial(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
						  inout RatScratchPipelineMaterialProperties result)
{
}

<% for _, ancestor in ipairs(material.ancestors.shade.apply) do %>
#define ratApplyMaterial ratApply<%- ancestor.name -%>MaterialImpl
#define ratApplyParentMaterial <%- ancestor.parent and ("ratApply%sMaterial"):format(ancestor.parent) or "ratApplyNoneMaterial" -%>

<% if ancestor.source then %>
#embed "<%- ancestor.source -%>"
<% else %>
void ratApply<%- ancestor.name -%>MaterialImpl(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
											   inout RatScratchPipelineMaterialProperties result)
{
}
<% end %>

void ratApply<%- ancestor.name -%>Material(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
											inout RatScratchPipelineMaterialProperties result)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>MaterialImpl(fragment, draw, result);
<% else -%>
	ratApplyParentMaterial(fragment, draw, result);
	ratApply<%- ancestor.name -%>MaterialImpl(fragment, draw, result);
<% end %>
}

#undef ratApplyMaterial
#undef ratApplyParentMaterial
<% end %>
