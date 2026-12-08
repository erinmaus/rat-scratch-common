// This is embedded into the sibling 'Fragment.template.glsl',
// while also being a '@Generated' template, so we need to manually
// wrap in an #ifdef ... #endif since the filenames are *technically* different
// - needs a better solution...
#ifndef RAT_SCRATCH_PIPELINE_BASE_MATERIAL_PROPERTIES_TEMPLATE_GLSL
#define RAT_SCRATCH_PIPELINE_BASE_MATERIAL_PROPERTIES_TEMPLATE_GLSL 1

restrict readonly buffer rat_FloatMaterialPropertiesBuffer
{
	float rat_FloatMaterialProperties[];
};

restrict readonly buffer rat_IntMaterialPropertiesBuffer
{
	int rat_IntMaterialProperties[];
};

<% for
		i, material in ipairs(materials) do
%>
const uint RAT_SCRATCH_MATERIAL_TYPE_<%-material.name - %> = <%-i - 1 - %>;

struct RatScratch
<%
	- material.name -
%> MaterialProperties
{
	<% for
			_, field in ipairs(material.fields) do
	%>
	<%
		-field.type -
	%>
	<%-field.name - %>;
	<%
		end
	%>
};

void ratGet<%
	-material.name - %> MaterialProperties(uint materialInstance,
										   out RatScratch<%-material.name - %> MaterialProperties materialProperties)
{
	uint baseIntIndex = materialInstance * <%-materials.stride - %> + <%-material.offset - 1 - %>;
	uint baseFloatIndex = materialInstance * <%-materials.stride - %> + <%-material.offset - 1 - %>;

	<% for
			j, field in ipairs(material.fields) do
	%>
	materialProperties.<%-field.name - %> = <%-field.type - %>(
		<% for
				k = 1, field.count do
		%> <%-field.isFloat and "rat_FloatMaterialProperties" or
			 "rat_IntMaterialProperties" - %>[<%-field.isFloat and "baseFloatIndex" or "baseIntIndex" - %> +
											  <%-field.offset - 1 - %> + <%-k - 1 - %>] <%
			-comma(k, field.count) -
		%> <%end%>);
	<%
		end
	%>
}
<%
	end
%>

#endif
