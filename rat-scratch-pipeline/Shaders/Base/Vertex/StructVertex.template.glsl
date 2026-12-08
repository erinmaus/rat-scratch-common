struct RatScratchPipelineVertex
{
	<% for
			_, attribute in ipairs(vertex.attributes) do
	%>
	<%
		-attribute.type -
	%>
	<%-attribute.field - %>;
	<%
		end
	%>
};
