void ratGetStaticVertex(inout RatScratchPipelineVertex vertex, uint index)
{
	<% for
			_, attribute in ipairs(vertex.attributes) do -
	%>
	<%
		if attribute
			.role == "static" then
	%>
	ratGet<%-attribute.name - %>(vertex, index);
	<%
		end
	%>
	<%
		end -
	%>
}

void ratGetSkinnedVertex(inout RatScratchPipelineVertex vertex, uint index)
{
	<% for
			_, attribute in ipairs(vertex.attributes) do -
	%>
	<%
		if attribute
			.role == "skinned" then
	%>
	ratGet<%-attribute.name - %>(vertex, index);
	<%
		end
	%>
	<%
		end -
	%>
}
