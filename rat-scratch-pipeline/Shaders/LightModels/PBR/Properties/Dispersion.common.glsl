vec3 ratPBREvaluateImplCalculateIORWithDispersion(float baseIOR, float dispersion)
{
	float halfSpread = (baseIOR - 1.0) * 0.025 * dispersion;

	return max(vec3(baseIOR - halfSpread, baseIOR, baseIOR + halfSpread), vec3(1.0));
}
