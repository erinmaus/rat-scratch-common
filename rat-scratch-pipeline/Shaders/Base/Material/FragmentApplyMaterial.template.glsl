void ratFragmentApplyMaterial(in RatScratchPipelineFragmentInput fragmentInput,
							  inout RatScratchPipelineFragmentOutput fragmentOutput)
{
	uint materialDefinitionIndex = rat_MaterialInstances[fragmentInput.materialInstance].materialDefinitionIndex;
	fragmentOutput.materialDefinitionIndex = materialDefinitionIndex;

	switch (materialDefinitionIndex)
	{
		<% for
				i, material in ipairs(materials) do
		%>
	case RAT_SCRATCH_MATERIAL_TYPE_<%-material.name - %>:
		ratApply<%-material.name - %> FragmentMaterial(fragmentInput, fragmentOutput);
		break;
	}
	<%
		end
	%>
}
