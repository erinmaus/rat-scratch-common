<% for _, buildFunction in ipairs(material.vertex.builders) do -%>
#define ratBuildVertexOutput ratDepthPrepassGetVertexOutput_<%- buildFunction.output -%>_<%- buildFunction.role -%>

#embed "<%- buildFunction.source -%>"

#undef ratBuildVertexOutput

<% end -%>
void ratDepthPrepassGetStaticVertexOutput(in RatScratchPipelineVertex vertex,
										  in RatScratchPipelineDraw draw,
										  in RatScratchPipelineCamera camera,
										  out RatScratchPipelineVertexOutput result)
{
<% for _, buildFunction in ipairs(material.vertex.builders) do -%>
<% if buildFunction.role == "static" then -%>
	ratDepthPrepassGetVertexOutput_<%- buildFunction.output -%>_static(vertex, draw, camera, result);
<% end -%>
<% end -%>
}

void ratDepthPrepassGetSkinnedVertexOutput(in RatScratchPipelineVertex vertex,
										   in RatScratchPipelineDraw draw,
										   in RatScratchPipelineCamera camera,
										   out RatScratchPipelineVertexOutput result)
{
<% for _, buildFunction in ipairs(material.vertex.builders) do -%>
<% if buildFunction.role == "skinned" then -%>
	ratDepthPrepassGetVertexOutput_<%- buildFunction.output -%>_skinned(vertex, draw, camera, result);
<% end -%>
<% end -%>
}

void ratBuildVertexOutput(in RatScratchPipelineVertex vertex,
						in RatScratchPipelineDraw draw,
						in RatScratchPipelineCamera camera,
						out RatScratchPipelineVertexOutput result)
{
	if (draw.boneOffsetCount.y > 0)
	{
		ratDepthPrepassGetSkinnedVertexOutput(vertex, draw, camera, result);
	}
	else
	{
		ratDepthPrepassGetStaticVertexOutput(vertex, draw, camera, result);
	}
}
