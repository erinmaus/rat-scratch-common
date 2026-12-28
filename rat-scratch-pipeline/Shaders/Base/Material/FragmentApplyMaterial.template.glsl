void ratFragmentApplyMaterial(in RatScratchPipelineFragmentInput fragmentInput,
							  inout RatScratchPipelineFragmentOutput fragmentOutput)
{
	uint materialDefinitionIndex = rat_MaterialInstances[fragmentInput.materialInstance].materialDefinitionIndex;
	fragmentOutput.materialDefinitionIndex = materialDefinitionIndex;

	switch (materialDefinitionIndex)
	{
<% for i, material in ipairs(materials) do %>
	case RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) %>_MATERIAL_ID:
		ratApply<%-material.name -%>FragmentMaterial(fragmentInput, fragmentOutput);
		break;
<% end %>
	}
}
