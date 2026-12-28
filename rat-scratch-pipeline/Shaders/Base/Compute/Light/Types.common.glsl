struct RatScratchPipelineLightGeometry
{
	vec3 surfaceWorldPosition;
	vec3 viewDirection;
};

struct RatScratchPipelineLightResult
{
	vec3 color;
};

void ratClearLightResult(out RatScratchPipelineLightResult result)
{
	result.color = vec3(0.0);
}

struct RatScratchPipelineResolvedFragment
{
	vec4 color;
};
