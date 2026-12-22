#include "@Pipeline/Common/GetComponent.template.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"

<% for _, lightModel in ipairs(lightModels) do -%>

struct RatScratchPipelineMaterialProperties
{
	<% for _, field in ipairs(lightModel.fields) do -%>

	<%- field.type -%> <%- field.name -%>;

	<% end -%>
};

void ratClearMaterialProperties(out RatScratchPipelineMaterialProperties properties)
{
	<% for _, field in ipairs(lightModel.fields) do -%>

	<% if field.scalar then -%>

	properties.<%- field.name -%> = <%- field.scalarType -%>(<%- field.values[1] -%>);

	<% else -%>

	properties.<%- field.name -%> = <%- field.type -%>(
	<% for valueIndex, value in ipairs(field.values) do -%>

	<%- field.scalarType -%>(<%- value -%>)<%- comma(valueIndex, #field.values) %>

	<% end -%>
	);

	<% end -%>
	<% end -%>
}

<% end -%>
<% for _, material in ipairs(materials) do -%>

const uint RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) -%>_OVERFLOW_COMPONENTS = <%- material.properties.reservedComponents -%>u;

void ratStore<%- material.name -%>Properties(ivec3 pixel, in RatScratchPipelineFragmentOutput fragmentOutput)
{
	<%- include("./Store/PackedProperties.template.glsl", variables({ material = material })) -%>
	<%- include("./Store/Image.template.glsl", variables({ material = material })) -%>
	<% if material.properties.reservedComponents > 0 then -%>

	<%- include("./Store/Overflow.template.glsl", variables({ material = material })) -%>

	<% end -%>
}

void ratLoad<%- material.name -%>Properties(ivec3 pixel, out RatScratchPipelineMaterialProperties properties)
{
	ratClearMaterialProperties(properties);

	<%- include("./Load/Image.template.glsl", variables({ material = material })) -%>
	<% if material.properties.reservedComponents > 0 then -%>

	<%- include("./Load/Overflow.template.glsl", variables({ material = material })) -%>

	<% end -%>
}

<% end -%>
