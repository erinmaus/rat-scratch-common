#pragma language glsl4

#include "@Pipeline/Base/Depth/Prepass.frag.glsl"
#include "@Pipeline/Base/Shadow/ShadowDepth.frag.glsl"

layout(location = 0) out vec2 rat_ShadowBufferDepth;

void pixelmain()
{
	rat_ShadowBufferDepth = ratPackShadowDepth(frag_ViewPosition.z, frag_CameraIndex);
}
