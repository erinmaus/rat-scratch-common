const uint RAT_SCRATCH_PIPELINE_VISIBILITY_TRIANGLE_BITS = 8u;
const uint RAT_SCRATCH_PIPELINE_VISIBILITY_TRIANGLE_MASK = 0xFFu;

uint ratPackVisibility(uint drawIndex, uint triangleIndex)
{
	return (drawIndex << RAT_SCRATCH_PIPELINE_VISIBILITY_TRIANGLE_BITS) |
		   (triangleIndex & RAT_SCRATCH_PIPELINE_VISIBILITY_TRIANGLE_MASK);
}

uint ratUnpackVisibilityDrawIndex(uint visibility)
{
	return visibility >> RAT_SCRATCH_PIPELINE_VISIBILITY_TRIANGLE_BITS;
}

uint ratUnpackVisibilityTriangleIndex(uint visibility)
{
	return visibility & RAT_SCRATCH_PIPELINE_VISIBILITY_TRIANGLE_MASK;
}
