<% for _, property in ipairs(config.properties) do %>
const <%- property.type -%> <%- property.identifier -%> = <%- property.type -%>(
	<% for i, value in ipairs(property.values) do %>
	<%- property.scalar -%>(<%- value -%>)<%- comma(i, #property.values) -%>
	<% end %>
);
<% end %>

<% for _, flag in ipairs(config.flags) do %>
const bool <%- flag.identifier -%> = <%- flag.value and "true" or "false" -%>;
<% end %>
