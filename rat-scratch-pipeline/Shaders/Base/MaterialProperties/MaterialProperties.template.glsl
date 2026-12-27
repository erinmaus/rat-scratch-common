#include "@Pipeline/Common/GetComponent.template.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"

<% if material then -%>

struct RatScratchPipelineMaterialProperties
{
	<% for _, field in ipairs(material.fields) do -%>

	<%- field.type -%> <%- field.name -%>;

	<% end -%>
	uint discardFragment;
};

void ratClearMaterialProperties(out RatScratchPipelineMaterialProperties properties)
{
	<% for _, field in ipairs(material.fields) do -%>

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
	properties.discardFragment = 0u;
}

void ratDiscard(inout RatScratchPipelineMaterialProperties properties)
{
	properties.discardFragment = 1;
}

const uint RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) -%>_OVERFLOW_COMPONENTS = <%- material.properties.reservedComponents -%>u;

#ifndef RAT_SCRATCH_PIPELINE_SKIP_MATERIAL_PROPERTIES_IO

void ratStore<%- material.name -%>Properties(ivec3 pixel, in RatScratchPipelineMaterialProperties fragmentOutput)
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

#endif

<% end -%>
