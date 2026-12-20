<% for _, buildFunction in ipairs(material.vertex.builders) do -%>
#define ratBuildVertexOutput ratShadeImplGetVertexOutput_<%- buildFunction.output -%>_<%- buildFunction.role -%>

#embed "<%- buildFunction.source -%>"

#undef ratBuildVertexOutput

<% end -%>
void ratShadeImplGetStaticVertexOutput(in RatScratchPipelineVertex vertex,
									   in RatScratchPipelineDraw draw,
									   in RatScratchPipelineCamera camera,
									   out RatScratchPipelineVertexOutput result)
{
<% for _, buildFunction in ipairs(material.vertex.builders) do -%>
<% if buildFunction.role == "static" then -%>
	ratShadeImplGetVertexOutput_<%- buildFunction.output -%>_static(vertex, draw, camera, result);
<% end -%>
<% end -%>
}

void ratShadeImplGetSkinnedVertexOutput(in RatScratchPipelineVertex vertex,
										in RatScratchPipelineDraw draw,
										in RatScratchPipelineCamera camera,
										out RatScratchPipelineVertexOutput result)
{
<% for _, buildFunction in ipairs(material.vertex.builders) do -%>
<% if buildFunction.role == "skinned" then -%>
	ratShadeImplGetVertexOutput_<%- buildFunction.output -%>_skinned(vertex, draw, camera, result);
<% end -%>
<% end -%>
}

void ratShadeImplGetVertexOutput(in RatScratchPipelineVertex vertex,
								 in RatScratchPipelineDraw draw,
								 in RatScratchPipelineCamera camera,
								 out RatScratchPipelineVertexOutput result)
{
	if (draw.boneOffsetCount.y > 0)
	{
		ratShadeImplGetSkinnedVertexOutput(vertex, draw, camera, result);
	}
	else
	{
		ratShadeImplGetStaticVertexOutput(vertex, draw, camera, result);
	}
}
