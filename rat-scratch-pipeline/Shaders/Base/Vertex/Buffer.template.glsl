<% for _, buffer in ipairs(buffers) do %>
restrict readonly buffer rat_<%- buffer.name -%>Buffer
{
	<%- buffer.scalar -%> rat_<%- buffer.name -%>[];
};
<% end %>
