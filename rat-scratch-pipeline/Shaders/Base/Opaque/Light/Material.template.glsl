#include "<%- typesPath -%>"

<% for _, material in ipairs(materials) do %>

#include "<%- material.path.properties -%>"
#include "<%- material.path.evaluate -%>"

<% end %>
void ratLightImplLoadMaterialProperties(uint materialDefinitionIndex,
										ivec3 pixel,
										out RatScratchPipelineMaterialProperties properties)
{
	switch (materialDefinitionIndex)
	{
<% for _, material in ipairs(materials) do %>

	case RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) -%>_MATERIAL_ID:
		ratLoad<%- material.name -%>Properties(pixel, properties);
		break;

<% end %>
	default:
		properties.albedo = vec4(0.0);
		break;
	}
}

void ratLightImplEvaluateMaterial(uint materialDefinitionIndex,
								  in RatScratchPipelineLightModelInput lightModelInput,
								  in RatScratchPipelineMaterialProperties properties,
								  out RatScratchPipelineLightModelOutput result)
{
	switch (materialDefinitionIndex)
	{
<% for _, material in ipairs(materials) do %>

	case RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) -%>_MATERIAL_ID:
		ratEvaluate<%- material.name -%>Material(lightModelInput, properties, result);
		break;

<% end %>
	default:
		result.color = vec4(0.0);
		break;
	}
}
