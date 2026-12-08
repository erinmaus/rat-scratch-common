void ratApplyNoneFragmentMaterial(in RatScratchPipelineFragmentInput fragmentInput,
								  inout RatScratchPipelineFragmentOutput fragmentOutput)
{
	// Nothing.
}

<% for
		i, material in ipairs(materials) do
%>
#define ratApplyFragmentMaterial ratApply<%-material.name - %> FragmentMaterialImpl

#include "<%- material.source.fragment -%>"

void ratApply<%-material.name - %> FragmentMaterial(in RatScratchPipelineFragmentInput fragmentInput,
													inout RatScratchPipelineFragmentOutput fragmentOutput)
{
	ratApply<%-material.parent - %> FragmentMaterial(fragmentInput, fragmentOutput);
	ratApply<%-material.name - %> FragmentMaterialImpl(fragmentInput, fragmentOutput);
}

#undef ratApplyFragmentMaterial

<%
	end
%>
