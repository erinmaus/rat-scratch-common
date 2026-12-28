#pragma language glsl4

#include "@Pipeline/Base/Depth/Technique/Fragment.frag.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"

layout(location = 0) out uint rat_Visibility;

void ratWritePassFragment(in RatScratchPipelineMaterialProperties _properties)
{
	rat_Visibility = ratPackVisibility(frag_DrawIndex, frag_TriangleIndex);
}
