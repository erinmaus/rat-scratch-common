#include "@/Math/Common.common.glsl"

float ratPBREvaluateImplAlphaTransform(float roughness)
{
	return max(roughness * roughness, RAT_SCRATCH_EPSILON);
}

float ratPBREvaluateImplApplyIORToRoughness(float alpha, float ior)
{
	return alpha * clamp(ior * 2.0 - 2.0, 0.0, 1.0);
}
