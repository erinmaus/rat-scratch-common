#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Textures/Sample.common.glsl"

vec3 ratBlendNormal(vec3 base, vec3 detail)
{
	base.z += 1.0;
	detail.xy *= vec2(-1.0);

	vec3 result = base * dot(base, detail) / vec3(base.z) - detail;
	return normalize(result);

	// vec3 t = vec3(-base.xy, base.z);
	// vec3 u = vec3(detail.xy, -detail.z);

	// vec3 result = t * dot(t, u) - vec3(t.z) - u;
	// return normalize(result);
}

void ratApplyTriplanarFragmentMaterialImplTriplanarMap(vec3 position, vec3 normal, float scale, float blendStrength,
													   out vec2 textureCoordinates[3], out vec3 blend)
{
	vec3 axisSign = vec3(1.0); //.sign(normal);
	textureCoordinates[0] = position.zy * vec2(scale) * vec2(axisSign.x);
	textureCoordinates[1] = position.xz * vec2(scale) * vec2(axisSign.y);
	textureCoordinates[2] = position.xy * vec2(scale) * vec2(axisSign.z);

	blend = pow(abs(normal), vec3(blendStrength));
	blend /= dot(blend, vec3(1.0));
	blend = normalize(blend);
}

vec4 ratApplyTriplanarFragmentMaterialImplSample(uint textureIndex, vec2 textureCoordinates[3], vec3 blend)
{
	vec4 resultXAxis = ratSampleTexture(textureIndex, textureCoordinates[0]);
	vec4 resultYAxis = ratSampleTexture(textureIndex, textureCoordinates[1]);
	vec4 resultZAxis = ratSampleTexture(textureIndex, textureCoordinates[2]);

	return resultXAxis * vec4(blend.x) + resultYAxis * vec4(blend.y) * resultZAxis * vec4(blend.z);
}

vec4 ratApplyTriplanarFragmentMaterialImplSampleLinear(uint textureIndex, vec2 textureCoordinates[3], vec3 blend)
{
	vec4 resultXAxis = ratSampleLinearTexture(textureIndex, textureCoordinates[0]);
	vec4 resultYAxis = ratSampleLinearTexture(textureIndex, textureCoordinates[1]);
	vec4 resultZAxis = ratSampleLinearTexture(textureIndex, textureCoordinates[2]);

	return resultXAxis * vec4(blend.x) + resultYAxis * vec4(blend.y) * resultZAxis * vec4(blend.z);
}

vec3 ratApplyTriplanarFragmentMaterialImplSampleNormal(uint textureIndex, vec3 normal, vec2 textureCoordinates[3],
													   vec3 blend)
{
	vec3 axisSign = sign(normal);
	vec3 resultXAxis = ratSampleNormalTexture(textureIndex, textureCoordinates[0]) * vec3(axisSign.x);
	vec3 resultYAxis = ratSampleNormalTexture(textureIndex, textureCoordinates[1]) * vec3(axisSign.y);
	vec3 resultZAxis = ratSampleNormalTexture(textureIndex, textureCoordinates[2]) * vec3(axisSign.z);

	vec3 absoluteNormal = abs(normal);
	vec3 normalX = ratBlendNormal(vec3(normal.zy, absoluteNormal.x), resultXAxis);
	vec3 normalY = ratBlendNormal(vec3(normal.xz, absoluteNormal.y), resultYAxis);
	vec3 normalZ = ratBlendNormal(vec3(normal.xy, absoluteNormal.z), resultZAxis);

	return resultXAxis * vec3(blend.x) + resultYAxis * vec3(blend.y) + resultZAxis * vec3(blend.z);
}

// remove
#include "@Pipeline/Common/Normal.common.glsl"

void ratApplyFragmentMaterial(in RatScratchPipelineFragmentInput fragmentInput,
							  inout RatScratchPipelineFragmentOutput fragmentOutput)
{
	RatScratchFlowTriplanarMaterialProperties materialProperties;
	ratGetFlowTriplanarMaterialProperties(rat_MaterialInstances[fragmentInput.materialInstance].propertyIndexCount.x,
										  materialProperties);

	vec4 normalTextureSample =
		ratTextureToNormal(ratSampleLinearTexture(materialProperties.flowTexture, fragmentInput.textureCoordinate));

	vec2 textureCoordinates[3];
	vec3 blend;
	ratApplyTriplanarFragmentMaterialImplTriplanarMap(fragmentInput.localPosition, fragmentInput.localNormal,
													  materialProperties.worldScale, materialProperties.blendStrength,
													  textureCoordinates, blend);
	// ratApplyTriplanarFragmentMaterialImplFlow(flow.xy, materialProperties.flowStrength,
	// materialProperties.flowOffset, textureCoordinates, blend);

	vec4 albedo =
		ratApplyTriplanarFragmentMaterialImplSample(materialProperties.albedoTexture, textureCoordinates, blend);
	if (materialProperties.alphaMode == RAT_SCRATCH_PIPELINE_ALPHA_MODE_MASK &&
		fragmentOutput.albedo.a <= materialProperties.alphaCutoff)
	{
		ratDiscard(fragmentOutput);
		return;
	}

	vec4 f = ratSampleTexture(materialProperties.albedoTexture, textureCoordinates[2]);
	fragmentOutput.albedo = vec4(f.rgb, normalTextureSample.a) * materialProperties.albedoFactor;

	float occlusion = ratApplyTriplanarFragmentMaterialImplSampleLinear(materialProperties.occlusionTexture,
																		textureCoordinates, blend)
						  .x;
	// fragmentOutput.occlusion = 1.0 + materialProperties.occlusionStrength * (occlusion - 1.0);

	normalTextureSample.xyz =
		normalize(normalTextureSample.zyz * vec3(materialProperties.normalScale, materialProperties.normalScale, 1.0));

	vec3 t = vec3(normalTextureSample.x) * fragmentInput.tangent;
	vec3 b = vec3(normalTextureSample.y) * fragmentInput.bitangent;
	vec3 n = vec3(normalTextureSample.z) * fragmentInput.normal;
	vec3 baseNormal = normalize(t + b + n);

	vec3 normal = ratApplyTriplanarFragmentMaterialImplSampleNormal(
		materialProperties.normalTexture, fragmentInput.localNormal, textureCoordinates, blend);
	normal = normalize(normal * vec3(materialProperties.normalScale, materialProperties.normalScale, 1.0));
	vec3 detailNormal = normalize(normal + fragmentInput.normal);

	fragmentOutput.normal = baseNormal; // ratBlendNormal(baseNormal, detailNormal);

	vec2 metallicRoughness = ratApplyTriplanarFragmentMaterialImplSampleLinear(
								 materialProperties.metallicRoughnessTexture, textureCoordinates, blend)
								 .gb;

	fragmentOutput.metal = 0.0;		// metallicRoughness.x * materialProperties.metallicFactor;
	fragmentOutput.roughness = 1.0; // metallicRoughness.y * materialProperties.roughnessFactor;

	// fragmentOutput.albedo = vec4(ratNormalToTexture(fragmentInput.normal), 1.0);
	// fragmentOutput.normal = vec3(0.0, 0.0, 1.0);
}
