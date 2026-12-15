restrict readonly buffer rat_<%- category %>PropertyUniforms
{
	uint rat_<%- category %>PropertyUniformsData[];
};

<% for _, schema in ipairs(schemas) do %>
<% if #schema.fields > 0 then %>
const uint RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(schema.name) -%>_<%- Text.camelCaseToUpperSnakeCase(category) %>_ID = <%- schema.id -%>u;
const uint RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(schema.name) -%>_<%- Text.camelCaseToUpperSnakeCase(category) %>_OFFSET = <%- schema.offset -%>u;

struct RatScratch<%- schema.name -%><%- category -%>Properties
{
<% for _, field in ipairs(schema.fields) do %>
	<%- field.type -%> <%- field.name -%>;
<% end %>
};

void ratGet<%- schema.name -%><%- category -%>Properties(uint base, out RatScratch<%- schema.name -%><%- category -%>Properties properties)
{
<% for _, field in ipairs(schema.fields) do %>
<% if field.isMatrix then %>
	properties.<%- field.name %> = <%- field.type %>(
		<% for integerIndex = 1, field.integerCount do %>
		uintBitsToFloat(rat_<%- category %>PropertyUniformsData[base + <%- field.integerOffset + integerIndex - 1 %>])<%- comma(integerIndex, field.integerCount) %>
		<% end %>
	);
	<% elseif field.isFloat and field.integerCount == 1 then %>
		properties.<%- field.name -%> = uintBitsToFloat(rat_<%- category -%>PropertyUniformsData[base + <%- field.integerOffset -%>]);
	<% elseif field.isFloat then %>
		properties.<%- field.name -%> = <%- field.type -%>(
			<% for integerIndex = 1, field.integerCount do %>
			uintBitsToFloat(rat_<%- category -%>PropertyUniformsData[base + <%- field.integerOffset + integerIndex - 1 -%>])<%- comma(integerIndex, field.integerCount) %>
			<% end %>
		);
	<% elseif field.integerCount == 1 then %>
	<% if field.isSigned then %>
	properties.<%- field.name %> = int(rat_<%- category %>PropertyUniformsData[base + <%- field.integerOffset %>]);
	<% else %>
	properties.<%- field.name %> = rat_<%- category %>PropertyUniformsData[base + <%- field.integerOffset %>];
	<% end %>
	<% else %>
	properties.<%- field.name -%> = <%- field.type -%>(
		<% for integerIndex = 1, field.integerCount do -%>
		<% if field.isSigned then %>
			int(rat_<%- category -%>PropertyUniformsData[base + <%- field.integerOffset + integerIndex - 1 -%>])
		<% else %>
			rat_<%- category -%>PropertyUniformsData[base + <%- field.integerOffset + integerIndex - 1 -%>]
		<% end %>
		<%- comma(integerIndex, field.integerCount) -%>
	);
	<% end %>
	<% end %>
<% end %>
}
<% end %>
<% end %>
