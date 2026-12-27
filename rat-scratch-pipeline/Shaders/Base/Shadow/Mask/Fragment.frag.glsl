#pragma language glsl4

#include "@Pipeline/Base/Depth/Technique/Fragment.frag.glsl"
#include "@Pipeline/Base/Shadow/ShadowDepth.frag.glsl"

layout(location = 0) out vec2 rat_ShadowBufferDepth;

void ratWritePassFragment(in RatScratchPipelineMaterialProperties _properties)
{
	rat_ShadowBufferDepth = ratPackShadowDepth(frag_ViewPosition.z, frag_CameraIndex);
}
