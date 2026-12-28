<% for _, attribute in ipairs(vertex.attributes) do %>
void ratGet<%- attribute.name -%>(inout RatScratchPipelineVertex vertex, uint index)
{
	index *= <%- attribute.componentStride -%>;
	index += <%- attribute.offset - 1 -%>;

	<%- attribute.inputType -%> value = <%- attribute.inputType -%>(
	<% for i = 1, attribute.count do %>
		<%- attribute.inputScalar %>(rat_<%- attribute.buffer -%>[index + <%- i - 1 -%>])<%- comma(i, attribute.count) %>
	<% end %>
	);

	vertex.<%- attribute.field -%> = <%- attribute.unpack -%>(value);
}
<% end %>
