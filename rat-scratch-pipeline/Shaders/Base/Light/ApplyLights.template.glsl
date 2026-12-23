#include "@Pipeline/Base/Light/Types.common.glsl"

void ratApplyLight(in RatScratchPipelineFragmentOutput fragmentOutput, in RatScratchPipelineAmbientLight light,
				   inout RatScratchPipelineLightResult result)
{
	ratApplyDefaultFragmentLight(fragmentOutput, light, result);
}

void ratApplyLight(in RatScratchPipelineFragmentOutput fragmentOutput, in RatScratchPipelineDirectionalLight light,
				   inout RatScratchPipelineLightResult result)
{
	ratApplyDefaultFragmentLight(fragmentOutput, light, result);
}

void ratApplyLight(in RatScratchPipelineFragmentOutput fragmentOutput, in RatScratchPipelinePointLight light,
				   inout RatScratchPipelineLightResult result)
{
	ratApplyDefaultFragmentLight(fragmentOutput, light, result);
}

void ratApplyLight(in RatScratchPipelineFragmentOutput fragmentOutput, in RatScratchPipelineSpotLight light,
				   inout RatScratchPipelineLightResult result)
{
	ratApplyDefaultFragmentLight(fragmentOutput, light, result);
}
