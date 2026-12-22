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
		<% for integerIndex = 1, field.componentCount do %>

		uintBitsToFloat(rat_<%- category %>PropertyUniformsData[base + <%- field.componentOffset + integerIndex - 1 %>])<%- comma(integerIndex, field.componentCount) %>

		<% end %>
	);

	<% elseif field.isFloat and field.componentCount == 1 then %>

		properties.<%- field.name -%> = uintBitsToFloat(rat_<%- category -%>PropertyUniformsData[base + <%- field.componentOffset -%>]);

	<% elseif field.isFloat then %>

		properties.<%- field.name -%> = <%- field.type -%>(
			<% for integerIndex = 1, field.componentCount do %>

			uintBitsToFloat(rat_<%- category -%>PropertyUniformsData[base + <%- field.componentOffset + integerIndex - 1 -%>])<%- comma(integerIndex, field.componentCount) %>

			<% end %>
		);

	<% elseif field.componentCount == 1 then %>

	<% if field.isSigned then %>

	properties.<%- field.name %> = int(rat_<%- category %>PropertyUniformsData[base + <%- field.componentOffset %>]);

	<% else %>

	properties.<%- field.name %> = rat_<%- category %>PropertyUniformsData[base + <%- field.componentOffset %>];

	<% end %>

	<% else %>

	properties.<%- field.name -%> = <%- field.type -%>(
		<% for integerIndex = 1, field.componentCount do -%>
		<% if field.isSigned then %>

			int(rat_<%- category -%>PropertyUniformsData[base + <%- field.componentOffset + integerIndex - 1 -%>])

		<% else %>

			rat_<%- category -%>PropertyUniformsData[base + <%- field.componentOffset + integerIndex - 1 -%>]

		<% end %>
		<%- comma(integerIndex, field.componentCount) -%>
	);

	<% end %>
	<% end %>
<% end %>
}

<% end %>
<% end %>
