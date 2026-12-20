struct RatScratchPipelineVertexOutput
{
<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
	<%- field.shaderType -%> <%- field.name -%>;
<% if field.gradient then -%>
	<%- field.shaderType -%> <%- field.name -%>GradientX;
	<%- field.shaderType -%> <%- field.name -%>GradientY;
<% end -%>
<% end -%>
<% end -%>
};
