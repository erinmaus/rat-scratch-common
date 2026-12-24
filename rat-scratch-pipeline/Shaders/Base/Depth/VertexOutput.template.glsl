struct RatScratchPipelineVertexOutput
{
<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
	<%- field.shaderType -%> <%- field.name -%>;
<% end -%>
<% end -%>
};

<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
<% local varyingName = ("frag_%s%s"):format(field.name:sub(1, 1):upper(), field.name:sub(2)) -%>
varying <%- field.shaderType -%> <%- varyingName -%>;
<% end -%>
<% end -%>

#ifdef PIXEL

void ratGetVertexOutput(out RatScratchPipelineVertexOutput result)
{
<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
<% local varyingName = ("frag_%s%s"):format(field.name:sub(1, 1):upper(), field.name:sub(2)) -%>
	result.<%- field.name -%> = <%- varyingName -%>;
<% end -%>
<% end -%>
}

#endif

#ifdef VERTEX

void ratSetVertexOutput(in RatScratchPipelineVertexOutput vertexOutput)
{
<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
<% local varyingName = ("frag_%s%s"):format(field.name:sub(1, 1):upper(), field.name:sub(2)) -%>
	<%- varyingName -%> = vertexOutput.<%- field.name -%>;
<% end -%>
<% end -%>
}

#endif
