#pragma language glsl4
layout(early_fragment_tests) in;

#include "@Pipeline/Base/Depth/Technique/Fragment.frag.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"
#include "@Pipeline/Base/Translucent/Insert.frag.glsl"

void ratWritePassFragment(in RatScratchPipelineMaterialProperties properties)
{
	ratTranslucentInsert(ivec3(ivec2(gl_FragCoord.xy), int(frag_CameraIndex)),
						 ratPackVisibility(frag_DrawIndex, frag_TriangleIndex), gl_FragCoord.z);
}
