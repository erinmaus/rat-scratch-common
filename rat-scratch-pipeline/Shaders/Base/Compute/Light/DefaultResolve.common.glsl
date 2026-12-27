#include "./Types.common.glsl"
#include "./DefaultResolveImpl.template.glsl"

void ratDefaultResolve(in RatScratchPipelineLightResult light, in RatScratchPipelineMaterialProperties properties,
					   inout RatScratchPipelineResolvedFragment result)
{
	result.color =
		vec4(light.color + ratDefaultResolveImplGetEmissive(properties), ratDefaultResolveImplGetAlpha(properties));
}
