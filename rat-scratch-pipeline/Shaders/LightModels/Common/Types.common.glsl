struct RatScratchPipelineLightModelInput
{
	vec3 surfaceWorldPosition;
	vec3 lightDirection;
	vec3 lightPosition;
	uint lightType;
	vec3 viewDirection;
};

struct RatScratchPipelineLightModelOutput
{
	vec4 color;
};