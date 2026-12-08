#include "@/Math/Common.common.glsl"

struct RatScratchPipelineRaycast
{
	bool hit;
	float t;
	uint objectIndex;
	uint childObjectIndex;
	vec3 barycentricCoordinates;
};

void ratResetRaycastResult(out RatScratchPipelineRaycast result)
{
	result.hit = false;
	result.t = RAT_SCRATCH_INFINITY;
	result.objectIndex = 0;
	result.childObjectIndex = 0;
	result.barycentricCoordinates = vec3(0.0);
}
