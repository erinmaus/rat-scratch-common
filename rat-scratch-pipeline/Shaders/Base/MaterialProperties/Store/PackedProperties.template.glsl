<% for _, property in ipairs(material.properties.packed) do -%>

	<%- property.type -%> <%- property.name -%>Packed = <%- property.transformTo -%>(fragmentOutput.<%- property.name -%>);

<% end -%>
