const uint RAT_SCRATCH_SOBEL_LENGTH = 2;

const mat3 RAT_SCRATCH_SOBEL_CONVULATION[RAT_SCRATCH_SOBEL_LENGTH] =
	mat3[](mat3(-1, -2, -1, 0, 0, 0, 1, 2, 1), mat3(-1, 0, 1, -2, 0, 2, -1, 0, 1));

void ratSobel(mat3 value, out vec2 result)
{
	float convulation[RAT_SCRATCH_SOBEL_LENGTH];

	for (uint i = 0; i < RAT_SCRATCH_SOBEL_LENGTH; ++i)
	{
		result[i] = dot(RAT_SCRATCH_SOBEL_CONVULATION[i][0], value[0]) +
					dot(RAT_SCRATCH_SOBEL_CONVULATION[i][1], value[1]) +
					dot(RAT_SCRATCH_SOBEL_CONVULATION[i][2], value[2]);
	}
}

void ratSobel(mat3 value, out float result)
{
	vec2 gradient;
	ratSobel(value, gradient);

	result = length(gradient);
}
