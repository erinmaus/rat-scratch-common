const float RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR = 1.0;
const vec3 RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR_XYZ = vec3(1.0);

vec3 ratPBREvaluateImplIORToF0(vec3 insideIOR, vec3 outsideIOR)
{
	vec3 term = (insideIOR - outsideIOR) / (insideIOR + outsideIOR);
	return term * term;
}

float ratPBREvaluateImplIORToF0(float insideIOR, float outsideIOR)
{
	float term = (insideIOR - outsideIOR) / (insideIOR + outsideIOR);
	return term * term;
}
