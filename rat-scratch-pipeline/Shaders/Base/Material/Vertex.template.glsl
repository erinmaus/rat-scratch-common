
void ratApplyNoneVertexMaterial(in RatScratchPipelineDraw draw, inout RatScratchPipelineFragmentInput fragmentInput)
{
	// Nothing
}

<% for
		i, material in ipairs(materials) do
%>
<%
	if material
		.source.vertex then
%>
#define ratApplyVertexMaterial ratApply<%- -%> VertexMaterialImpl

#include "<%- material.source.vertex -%>"

const uint RAT_SCRATCH_MATERIAL_TYPE_<%-material.name - %> = <%-i - 1 - %>;

void ratApply<%-material.name - %> VertexMaterial(in RatScratchPipelineDraw draw,
												  out RatScratchPipelineFragmentInput fragmentInput)
{
	ratApply<%-material.parent - %> VertexMaterial(draw, fragmentInput);
	ratApply<%-material.name - %> VertexMaterialImpl(draw, fragmentInput);
}

#undef ratApplyVertexMaterial

<%
	end
%>
<%
	end
%>

void ratVertexApplyMaterial(in RatScratchPipelineDraw draw, inout RatScratchPipelineFragmentInput fragmentInput)
{
	uint materialDefinitionIndex = rat_MaterialInstances[fragmentInput.materialInstance].materialDefinitionIndex;
	switch (materialDefinitionIndex)
	{
		<% for
				i, material in ipairs(materials) do
		%>
		<%
			if material
				.source.vertex then
		%>
	case RAT_SCRATCH_MATERIAL_TYPE_<%-material.name - %>:
		ratApply<%-material.name - %> VertexMaterial(draw, fragmentInput);
		break;
		<%
			end
		%>
		<%
			end
		%>
	default:
		ratApplyNoneVertexMaterial(draw, fragmentInput);
		break;
	}
}
