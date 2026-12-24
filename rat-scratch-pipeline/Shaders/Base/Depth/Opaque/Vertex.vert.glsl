#pragma language glsl4

#include "@Pipeline/Base/Depth/Prepass.vert.glsl"

void vertexmain()
{
	RatScratchPipelineDraw draw = rat_Draws[gl_InstanceID];
	RatScratchPipelineVertex rawVertex = ratGetRawVertex(draw, gl_VertexID);
	RatScratchPipelineCamera camera = rat_Cameras[draw.cameraIndex];

	RatScratchPipelineVertexOutput vertexOutput;
	ratBuildVertexOutput(rawVertex, draw, camera, vertexOutput);

	gl_Position = vertexOutput.position;
	gl_Layer = int(draw.cameraIndex);

	frag_DrawIndex = draw.drawIndex;
	frag_TriangleIndex = uint(gl_VertexID) / 3u;
	frag_CameraIndex = draw.cameraIndex;
	frag_MaterialInstance = rat_MeshInstances[draw.meshInstanceIndex].materialInstanceIndex;

	ratSetVertexOutput(vertexOutput);
}
