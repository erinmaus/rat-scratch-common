#pragma language glsl4
#include "@Generated/Pipeline/Config.common.glsl"
#include "@Pipeline/Common/Blend.common.glsl"
#include "@Pipeline/Common/Screen.common.glsl"

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(r8ui) restrict readonly uniform uimage2DArray rat_TranslucentFragmentCount;
restrict readonly buffer rat_LayersBuffer
{
	uint rat_Layers[];
};
#include "./Resolve/Attachments.template.glsl"

void computemain()
{
	uvec3 activePixel = gl_GlobalInvocationID;
	if (activePixel.x >= rat_ScreenSize.x || activePixel.y >= rat_ScreenSize.y)
	{
		return;
	}

	uint layer = rat_Layers[activePixel.z];
	ivec3 coordinate = ivec3(ivec2(activePixel.xy), int(layer));
	uint count = imageLoad(rat_TranslucentFragmentCount, coordinate).x;
	count = min(count, RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT);
	if (count == 0u)
	{
		return;
	}

	vec4 result = imageLoad(rat_LightOutput, coordinate);
	for (int slot = int(count) - 1; slot >= 0; --slot)
	{
		int colorLayer = int(layer * RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT + uint(slot));
		vec4 color = imageLoad(rat_TranslucentColor, ivec3(activePixel.xy, colorLayer));
		result = alphaBlend(result, color);
	}
	imageStore(rat_LightOutput, coordinate, result);
}
