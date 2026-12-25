<% for _, buildFunction in ipairs(build.builders) do -%>
#define ratBuildVertexOutput <%- build.outputPrefix -%>_<%- buildFunction.output -%>_<%- buildFunction.role -%>

#embed "<%- buildFunction.source -%>"

#undef ratBuildVertexOutput

<% end -%>
void <%- build.staticFunctionName -%>(in RatScratchPipelineVertex vertex,
										  in RatScratchPipelineDraw draw,
										  in RatScratchPipelineCamera camera,
										  out RatScratchPipelineVertexOutput result)
{
<% for _, buildFunction in ipairs(build.builders) do -%>
<% if buildFunction.role == "static" then -%>
	<%- build.outputPrefix -%>_<%- buildFunction.output -%>_static(vertex, draw, camera, result);
<% end -%>
<% end -%>
}

void <%- build.skinnedFunctionName -%>(in RatScratchPipelineVertex vertex,
										   in RatScratchPipelineDraw draw,
										   in RatScratchPipelineCamera camera,
										   out RatScratchPipelineVertexOutput result)
{
<% for _, buildFunction in ipairs(build.builders) do -%>
<% if buildFunction.role == "skinned" then -%>
	<%- build.outputPrefix -%>_<%- buildFunction.output -%>_skinned(vertex, draw, camera, result);
<% end -%>
<% end -%>
}

void <%- build.dispatchFunctionName -%>(in RatScratchPipelineVertex vertex,
						in RatScratchPipelineDraw draw,
						in RatScratchPipelineCamera camera,
						out RatScratchPipelineVertexOutput result)
{
	if (draw.boneOffsetCount.y > 0)
	{
		<%- build.skinnedFunctionName -%>(vertex, draw, camera, result);
	}
	else
	{
		<%- build.staticFunctionName -%>(vertex, draw, camera, result);
	}
}
