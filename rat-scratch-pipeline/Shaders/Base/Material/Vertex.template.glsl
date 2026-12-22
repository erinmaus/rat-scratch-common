#include "@Generated/PropertySchemas/Material.common.glsl"

void ratApplyNoneVertexMaterial(in RatScratchPipelineDraw draw, inout RatScratchPipelineFragmentInput fragmentInput)
{
	// Nothing
}

<% for _, material in ipairs(materials) do %>
<% if material.source.vertex then %>
#define ratApplyVertexMaterial ratApply<%- material.name -%>VertexMaterialImpl

#include "<%- material.source.vertex -%>"

void ratApply<%- material.name -%>VertexMaterial(in RatScratchPipelineDraw draw,
												  out RatScratchPipelineFragmentInput fragmentInput)
{
	ratApply<%- material.parent -%>VertexMaterial(draw, fragmentInput);
	ratApply<%- material.name -%>VertexMaterialImpl(draw, fragmentInput);
}

#undef ratApplyVertexMaterial

<% end %>
<% end %>

void ratVertexApplyMaterial(in RatScratchPipelineDraw draw, inout RatScratchPipelineFragmentInput fragmentInput)
{
	uint materialDefinitionIndex = rat_MaterialInstances[fragmentInput.materialInstance].materialDefinitionIndex;
	switch (materialDefinitionIndex)
	{
<% for i, material in ipairs(materials) do %>
<% if material.source.vertex then %>
	case RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) %>_MATERIAL_ID:
		ratApply<%- material.name -%>VertexMaterial(draw, fragmentInput);
		break;
<% end %>
<% end %>
	default:
		ratApplyNoneVertexMaterial(draw, fragmentInput);
		break;
	}
}
