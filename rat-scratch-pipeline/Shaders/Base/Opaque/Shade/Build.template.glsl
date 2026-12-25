<%- include("../../Vertex/BuildVertex.template.glsl", variables({
	build = {
		builders = material.vertex.builders,
		outputPrefix = "ratShadeImplGetVertexOutput",
		staticFunctionName = "ratShadeImplGetStaticVertexOutput",
		skinnedFunctionName = "ratShadeImplGetSkinnedVertexOutput",
		dispatchFunctionName = "ratShadeImplGetVertexOutput",
	},
})) -%>
