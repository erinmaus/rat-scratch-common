#pragma language glsl4

#include "@Pipeline/Base/Depth/Prepass.frag.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"

layout(location = 0) out uint rat_Visibility;

void pixelmain()
{
	rat_Visibility = ratPackVisibility(frag_DrawIndex, frag_TriangleIndex);
}
