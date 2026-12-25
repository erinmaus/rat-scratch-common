<%- include("../Vertex/BuildVertex.template.glsl", variables({
	build = {
		builders = material.vertex.builders,
		outputPrefix = "ratDepthPrepassGetVertexOutput",
		staticFunctionName = "ratDepthPrepassGetStaticVertexOutput",
		skinnedFunctionName = "ratDepthPrepassGetSkinnedVertexOutput",
		dispatchFunctionName = "ratBuildVertexOutput",
	},
})) -%>
