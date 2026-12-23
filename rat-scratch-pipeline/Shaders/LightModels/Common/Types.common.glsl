struct RatScratchPipelineLightModelInput
{
	vec3 surfaceWorldPosition;
	vec3 lightDirection;
	vec3 lightPosition;
	uint lightType;
	vec3 viewDirection;
	vec3 radiance;
};

struct RatScratchPipelineLightModelOutput
{
	vec3 color;
};