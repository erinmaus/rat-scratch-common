<% for _, scalarType in ipairs({ "float", "int", "uint" }) do %>

<%- scalarType -%> ratTemplateGetComponent(<%- scalarType -%> value, uint i, uint j)
{
	return value;
}

<% end %>
<% for _, vectorType in ipairs({ "vec", "ivec", "uvec" }) do %>

<% for dimension = 2, 4 do %>

<%- vectorType == "vec" and "float" or vectorType == "ivec" and "int" or "uint" -%> ratTemplateGetComponent(<%- vectorType -%><%- dimension -%> value, uint i, uint j)
{
	return value[i];
}

<% end %>
<% end %>
<% for _, matrixType in ipairs({
	"mat2", "mat2x3", "mat2x4",
	"mat3x2", "mat3", "mat3x4",
	"mat4x2", "mat4x3", "mat4",
}) do %>

float ratTemplateGetComponent(<%- matrixType -%> value, uint i, uint j)
{
	return value[i][j];
}

<% end %>
