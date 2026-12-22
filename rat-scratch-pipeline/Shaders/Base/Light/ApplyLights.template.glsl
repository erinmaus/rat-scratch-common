<% for _, lightType in ipairs({ "RatScratchPipelineAmbientLight", "RatScratchPipelinePointLight", "RatScratchPipelineDirectionalLight", "RatScratchPipelineSpotLight"}) do %>
void ratApplyLight(in RatScratchPipelineFragmentOutput fragmentOutput, in <%- lightType -%> light, inout RatScratchPipelineLightResult result)
{
	switch (fragmentOutput.materialDefinitionIndex)
	{
	<% for _, material in ipairs(materials) do %>
	<% if material.source.light then %>
		case RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) %>_MATERIAL_ID:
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
