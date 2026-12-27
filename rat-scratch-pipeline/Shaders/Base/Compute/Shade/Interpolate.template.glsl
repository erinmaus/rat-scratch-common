bool ratShadeImplInterpolateVertexOutputs(in RatScratchPipelineVertexOutput vertex1,
										  in RatScratchPipelineVertexOutput vertex2,
										  in RatScratchPipelineVertexOutput vertex3,
										  in ivec3 pixel,
										  out RatScratchPipelineVertexOutput result)
{
	vec2 screenPosition1 = ratScreenSpaceToWindowSpace(
		vec2(vertex1.position.x / vertex1.position.w, vertex1.position.y / vertex1.position.w) * vec2(0.5) + vec2(0.5),
		rat_ScreenSize);
	vec2 screenPosition2 = ratScreenSpaceToWindowSpace(
		vec2(vertex2.position.x / vertex2.position.w, vertex2.position.y / vertex2.position.w) * vec2(0.5) + vec2(0.5),
		rat_ScreenSize);
	vec2 screenPosition3 = ratScreenSpaceToWindowSpace(
		vec2(vertex3.position.x / vertex3.position.w, vertex3.position.y / vertex3.position.w) * vec2(0.5) + vec2(0.5),
		rat_ScreenSize);

	if (vertex1.position.w <= 0.0 || vertex2.position.w <= 0.0 || vertex3.position.w <= 0.0)
	{
		return false;
	}

	float area = (screenPosition2.x - screenPosition1.x) * (screenPosition3.y - screenPosition1.y) -
				 (screenPosition2.y - screenPosition1.y) * (screenPosition3.x - screenPosition1.x);

	if (area == 0.0)
	{
		return false;
	}

	vec2 pixelCenter = vec2(pixel.xy) + vec2(0.5);

	float barycentric1 = ((screenPosition3.x - screenPosition2.x) * (pixelCenter.y - screenPosition2.y)
		- (screenPosition3.y - screenPosition2.y) * (pixelCenter.x - screenPosition2.x)) / area;
	float barycentric2 = ((screenPosition1.x - screenPosition3.x) * (pixelCenter.y - screenPosition3.y)
		- (screenPosition1.y - screenPosition3.y) * (pixelCenter.x - screenPosition3.x)) / area;
	vec3 weights = vec3(barycentric1, barycentric2, 1.0 - barycentric1 - barycentric2);

	vec3 inverseW = vec3(
		1.0 / vertex1.position.w,
		1.0 / vertex2.position.w,
		1.0 / vertex3.position.w
	);
	vec3 correctedWeights = (weights * inverseW) / vec3(dot(weights, inverseW));

<% local hasGradients = false -%>

<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
<% if field.gradient then hasGradients = true end -%>
<% end -%>
<% end -%>

<% if hasGradients then -%>
	vec3 correctedBarycentricDerivativeX;
	vec3 correctedBarycentricDerivativeY;
	barycentricPerspectiveDerivatives(screenPosition1,
									  screenPosition2,
									  screenPosition3,
									  area,
									  weights,
									  inverseW,
									  correctedBarycentricDerivativeX,
									  correctedBarycentricDerivativeY);

<% end -%>

<% for _, vertexOutput in ipairs(material.vertex.outputs) do -%>
<% for _, field in ipairs(vertexOutput.fields) do -%>
	result.<%- field.name -%> = barycentricToCartesian(correctedWeights,
		vertex1.<%- field.name -%>, vertex2.<%- field.name -%>, vertex3.<%- field.name -%>);

<% if field.gradient then -%>
	result.<%- field.name -%>GradientX = barycentricToCartesian(correctedBarycentricDerivativeX,
		vertex1.<%- field.name -%>, vertex2.<%- field.name -%>, vertex3.<%- field.name -%>);
	result.<%- field.name -%>GradientY = barycentricToCartesian(correctedBarycentricDerivativeY,
		vertex1.<%- field.name -%>, vertex2.<%- field.name -%>, vertex3.<%- field.name -%>);
<% end -%>

<% end -%>
<% end -%>

	return true;
}
