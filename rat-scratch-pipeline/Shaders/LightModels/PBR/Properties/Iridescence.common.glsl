#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/PBR.common.glsl"

#include "./IOR.common.glsl"

vec3 ratPBREvaluateImplF0ToIOR(vec3 outsideIOR, vec3 F0)
{
	F0 = sqrt(max(F0, vec3(RAT_SCRATCH_EPSILON)));

	return (outsideIOR + F0) / (outsideIOR - F0);
}

vec3 ratPBREvaluateImplIridescenceEvaluateSensitivity(float OPD, vec3 shift)
{
	const float PHASE_MULTIPLIER = 1.0e-9;
	float phase = 2.0 * RAT_SCRATCH_PI * OPD * PHASE_MULTIPLIER;
	float phaseSquared = phase * phase;

	const vec3 amplitude = vec3(5.4856e-13, 4.4201e-13, 5.2481e-13);
	const vec3 frequency = vec3(1.6810e+06, 1.7953e+06, 2.2084e+06);
	const vec3 variance = vec3(4.3278e+09, 9.3046e+09, 6.6121e+09);

	vec3 xyz = amplitude * sqrt(vec3(2.0 * RAT_SCRATCH_PI) * variance) * cos(frequency * phase + shift) * exp(vec3(-phaseSquared) * variance);

	const float TERM_1 = 9.7470e-14;
	const float TERM_2 = 4.5282e+09;
	const float TERM_3 = 2.2399e+06;
	const float TERM_4 = -4.5282e+09;
	xyz.x += TERM_1 * sqrt(2.0 * RAT_SCRATCH_PI * TERM_2) * cos(TERM_3 * phase + shift.x) * exp(TERM_4 * phaseSquared);

	const vec3 DIVISOR = vec3(1.0685e-7);
	xyz /= DIVISOR;

	const mat3 XYZ_TO_REC709 =
		mat3(3.2404542, -0.9692660, 0.0556434, -1.5371385, 1.8760108, -0.2040259, -0.4985314, 0.0415560, 1.0572252);

	return XYZ_TO_REC709 * xyz;
}

vec3 ratPBREvaluateImplIridescentFresnel(float outsideIOR, float iridescenceIOR, float iridescenceThickness,
										 float cosTheta1, vec3 F0)
{
	float outsideIOROverIridescenceIOR = outsideIOR / iridescenceIOR;
	float sinTheta2Squared =
		outsideIOROverIridescenceIOR * outsideIOROverIridescenceIOR * (1.0 - (cosTheta1 * cosTheta1));
	float cosTheta2Squared = 1.0 - sinTheta2Squared;
	if (cosTheta2Squared < 0.0)
	{
		return vec3(1.0);
	}

	float cosTheta2 = sqrt(cosTheta2Squared);

	float R0 = ratPBREvaluateImplIORToF0(iridescenceIOR, outsideIOR);
	float R12 = ratPBRFresnelSchlick(cosTheta1, R0);
	float T121 = 1.0 - R12;

	vec3 baseIOR =
		ratPBREvaluateImplF0ToIOR(vec3(1.0), clamp(F0, vec3(RAT_SCRATCH_EPSILON), vec3(1.0 - RAT_SCRATCH_EPSILON)));
	vec3 R1 = ratPBREvaluateImplIORToF0(baseIOR, vec3(iridescenceIOR));
	vec3 R23 = ratPBRFresnelSchlick(cosTheta2, R1);

	float OPD = 2.0 * iridescenceIOR * iridescenceThickness * cosTheta2;
	float phi12 = mix(RAT_SCRATCH_PI, 0.0, step(outsideIOR, iridescenceIOR));
	float phi21 = RAT_SCRATCH_PI - phi12;

	vec3 phi23 = mix(vec3(RAT_SCRATCH_PI), vec3(0.0), step(iridescenceIOR, baseIOR));
	vec3 phi = vec3(phi21) + phi23;

	vec3 R123 = clamp(R12 * R23, vec3(RAT_SCRATCH_EPSILON), vec3(1.0 - RAT_SCRATCH_EPSILON));
	vec3 r123 = sqrt(R123);
	vec3 Rs = vec3(T121 * T121) * R23 / (vec3(1.0) - R123);

	vec3 C0 = R12 + Rs;
	vec3 I = C0;

	vec3 Cm = Rs - vec3(T121);
	for (int i = 1; i <= 2; ++i)
	{
		float m = float(i);

		Cm *= r123;

		vec3 Sm = vec3(2.0) * ratPBREvaluateImplIridescenceEvaluateSensitivity(m * OPD, vec3(m) * phi);
		I += Cm * Sm;
	}

	return max(I, vec3(0.0));
}

vec3 ratPBREvaluateImplIridescentRGBMix(vec3 base, vec3 specularTerm, vec3 rgb)
{
	float rgbMax = max(rgb.r, max(rgb.g, rgb.b));

	return (vec3(1.0 - rgbMax) * base) + (rgb * specularTerm);
}
