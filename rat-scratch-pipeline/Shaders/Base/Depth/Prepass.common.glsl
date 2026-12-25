#include "@Pipeline/Common/Types/Draw.common.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

flat varying uint frag_DrawIndex;
flat varying uint frag_TriangleIndex;
flat varying uint frag_CameraIndex;
flat varying uint frag_MaterialInstance;
