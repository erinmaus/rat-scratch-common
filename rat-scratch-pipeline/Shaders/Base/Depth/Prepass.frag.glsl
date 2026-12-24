#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Types/Draw.common.glsl"
#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Camera.common.glsl"
#include "@Pipeline/Common/Gradient.common.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

flat varying uint frag_DrawIndex;
flat varying uint frag_TriangleIndex;
flat varying uint frag_CameraIndex;
flat varying uint frag_MaterialInstance;

#include "@Pipeline/Base/Depth/VertexOutput.template.glsl"
