#include "<%- typesPath -%>"

<% for _, material in ipairs(materials) do %>

#include "<%- material.path.properties -%>"
#include "<%- material.path.evaluate -%>"

<% end %>
void ratLightImplLoadMaterialProperties(uint materialDefinitionIndex,
										ivec3 pixel,
										out RatScratchPipelineMaterialProperties properties)
{
<% for _, material in ipairs(materials) do %>
	ratLoad<%- material.name -%>Properties(pixel, properties);
<% end %>
}

void ratLightImplEvaluateMaterial(uint materialDefinitionIndex,
								  in RatScratchPipelineLightModelInput lightModelInput,
								  in RatScratchPipelineMaterialProperties properties,
								  out RatScratchPipelineLightModelOutput result)
{
<% for _, material in ipairs(materials) do %>
	ratEvaluateMaterial(lightModelInput, properties, result);
<% end %>
}
