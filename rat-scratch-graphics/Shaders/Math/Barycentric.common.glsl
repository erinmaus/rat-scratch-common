void cartesianToBarycentric(vec3 p, vec3 a, vec3 b, vec3 c, out vec3 barycentricCoordinates)
{
	vec3 pMinusC = p - c;
	vec3 bMinusC = b - c;
	vec3 aMinusC = a - c;
	vec3 normal = cross(aMinusC, bMinusC);
	float areaSquaredReciprocal = 1.0 / dot(normal, normal);

	barycentricCoordinates.s = dot(normal, cross(pMinusC, bMinusC)) * areaSquaredReciprocal;
	barycentricCoordinates.t = dot(normal, cross(aMinusC, pMinusC)) * areaSquaredReciprocal;
	barycentricCoordinates.p = 1.0 - barycentricCoordinates.s - barycentricCoordinates.t;
}

vec3 barycentricToCartesian(vec3 barycentricCoordinates, vec3 a, vec3 b, vec3 c)
{
	return vec3(barycentricCoordinates.s) * a + vec3(barycentricCoordinates.t) * b + vec3(barycentricCoordinates.p) * c;
}

vec2 barycentricToCartesian(vec3 barycentricCoordinates, vec2 a, vec2 b, vec2 c)
{
	return vec2(barycentricCoordinates.s) * a + vec2(barycentricCoordinates.t) * b + vec2(barycentricCoordinates.p) * c;
}

vec4 barycentricToCartesian(vec3 barycentricCoordinates, vec4 a, vec4 b, vec4 c)
{
	return vec4(barycentricCoordinates.s) * a + vec4(barycentricCoordinates.t) * b + vec4(barycentricCoordinates.p) * c;
}

void barycentricPerspectiveDerivatives(vec2 screenPosition1, vec2 screenPosition2, vec2 screenPosition3, float area,
									   vec3 weights, vec3 inverseW, out vec3 derivativeX, out vec3 derivativeY)
{
	vec3 weightsOverW = weights * inverseW;
	float weightsOverWSum = dot(weights, inverseW);
	float weightsOverWSumSquared = weightsOverWSum * weightsOverWSum;

	vec3 derivativeNumeratorX = vec3(screenPosition2.y - screenPosition3.y, screenPosition3.y - screenPosition1.y,
									 screenPosition1.y - screenPosition2.y);
	vec3 derivativeNumeratorY = vec3(screenPosition3.x - screenPosition2.x, screenPosition1.x - screenPosition3.x,
									 screenPosition2.x - screenPosition1.x);

	vec3 barycentricDerivativeX = derivativeNumeratorX / vec3(area);
	vec3 barycentricDerivativeY = derivativeNumeratorY / vec3(area);

	vec3 correctedNumeratorX = barycentricDerivativeX * inverseW * vec3(weightsOverWSum) -
							   weightsOverW * vec3(dot(barycentricDerivativeX, inverseW));
	vec3 correctedNumeratorY = barycentricDerivativeY * inverseW * vec3(weightsOverWSum) -
							   weightsOverW * vec3(dot(barycentricDerivativeY, inverseW));

	derivativeX = correctedNumeratorX / vec3(weightsOverWSumSquared);
	derivativeY = correctedNumeratorY / vec3(weightsOverWSumSquared);
}
