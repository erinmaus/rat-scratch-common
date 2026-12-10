<% for _, lightType in ipairs({ "RatScratchPipelineAmbientLight", "RatScratchPipelinePointLight", "RatScratchPipelineDirectionalLight", "RatScratchPipelineSpotLight"}) do %>
void ratApplyLight(in RatScratchPipelineFragmentOutput fragmentOutput, in <%- lightType -%> light, inout RatScratchPipelineLightResult result)
{
	switch (fragmentOutput.materialDefinitionIndex)
	{
	<% for _, material in ipairs(materials) do %>
	<% if material.source.light then %>
		case RAT_SCRATCH_MATERIAL_TYPE_<%- material.name -%>:
			ratApply<%- material.name -%>FragmentLight(fragmentOutput, light, result);
			break;
	<% end %>
	<% end %>
		default:
			ratApplyDefaultFragmentLight(fragmentOutput, light, result);
			break;
	}
}
<% end %>
