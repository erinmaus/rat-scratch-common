#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Textures/Sample.common.glsl"

vec3 ratApplyTriplanarFragmentMaterialImplReorienteNormal(vec3 n1, vec3 n2)
{
	n1 += vec3(0, 0, 1);
	n2 *= vec3(-1, -1, 1);
	return n1 * dot(n1, n2) / n1.z - n2;
}

vec3 ratApplyTriplanarFragmentMaterialImplLocalTriplanarMapWithflow(uint albedoTexture, uint normalTexture,
																	vec3 localPosition, vec3 localNormal,
																	vec3 worldPosition, vec3 worldNormal, vec2 flow,
																	out vec4 resultAlbedo, out vec3 resultNormal)
{
	float xAxis = localPosition.zy + flow;
	float yAxis = localPosition.xz + flow;
	float zAxis = localPosition.xy + flow;

	vec4 albedoXAxis = ratSampleTexture(materialProperties.albedoTexture, xAxis);
	vec4 albedoYAxis = ratSampleTexture(materialProperties.albedoTexture, yAxis);
	vec4 albedoZAxis = ratSampleTexture(materialProperties.albedoTexture, zAxis);

	vec3 tangentXAxis = ratSampleNormalTexture(materialProperties.normalTexture, xAxis);
	vec3 tangentYAxis = ratSampleNormalTexture(materialProperties.normalTexture, yAxis);
	vec3 tangentZAxis = ratSampleNormalTexture(materialProperties.normalTexture, zAxis);

	vec3 absoluteNormal = abs(localNormal);

	tangentXAxis = ratSampleNormalTexture(localNormal.zy, absoluteNormal.x, normalXAxis);
	tangentYAxis = ratSampleNormalTexture(localNormal.xz, absoluteNormal.y, normalYAxis);
	tangentZAxis = ratSampleNormalTexture(localNormal.xy, absoluteNormal.z, normalZAxis);

	vec3 axisSign = sign(normal);

	tangentXAxis.z *= axisSign.x;
	tangentYAxis.z *= axisSign.y;
	tangentZAxis.z *= axisSign.z;

	vec3 blend = pow(localNormal.xyz, 4);
	blend /= dot(blend, vec3(1, 1, 1));

	resultAlbedo = albedoXAxis * vec3(blend.x) + albedoYAxis * vec3(blend.y) * albedoZAxis * vec3(blend.z);
	resultNormal = normalize(normalX.xyz * vec3(blend.x) + normalY.xyz * vec3(blend.y) + normalZ.xyz * vec3(blend.z) +
							 worldNormal);
}

void ratApplyFragmentMaterial(in RatScratchPipelineFragmentInput fragmentInput,
							  inout RatScratchPipelineFragmentOutput fragmentOutput)
{
	RatScratchFlowTriplanarMaterialProperties materialProperties;
	ratGetFlowTriplanarMaterialProperties(fragmentInput.materialInstance, materialProperties);

	vec3 flow = ratSampleTexture(fragmentInput.textureCoordinate, materialProperties.flowTexture)

		vec4 albedo = ratSampleTexture(materialProperties.albedoTexture, fragmentInput.textureCoordinate);
	fragmentOutput.albedo = albedo * materialProperties.albedoFactor;

	if (materialProperties.alphaMode == RAT_SCRATCH_PIPELINE_ALPHA_MODE_MASK &&
		fragmentOutput.albedo.a <= materialProperties.alphaCutoff)
	{
		ratDiscard(fragmentOutput);
		return;
	}

	float occlusion = ratSampleOcclusionTexture(materialProperties.occlusionTexture, fragmentInput.textureCoordinate);
	fragmentOutput.occlusion = 1.0 + materialProperties.occlusionStrength * (occlusion - 1.0);

	vec3 normalTextureSample =
		ratSampleNormalTexture(materialProperties.normalTexture, fragmentInput.textureCoordinate);
	normalTextureSample =
		normalize(normalTextureSample * vec3(materialProperties.normalScale, materialProperties.normalScale, 1.0));

	vec3 t = vec3(normalTextureSample.x) * fragmentInput.tangent;
	vec3 b = vec3(normalTextureSample.y) * fragmentInput.bitangent;
	vec3 n = vec3(normalTextureSample.z) * fragmentInput.normal;
	fragmentOutput.normal = normalize(t + b + n);

	vec2 metallicRoughness =
		ratSampleLinearTexture(materialProperties.metallicRoughnessTexture, fragmentInput.textureCoordinate).gb;

	fragmentOutput.metal = metallicRoughness.x * materialProperties.metallicFactor;
	fragmentOutput.roughness = metallicRoughness.y * materialProperties.roughnessFactor;

	vec3 emissive = ratSampleTexture(materialProperties.emissiveTexture, fragmentInput.textureCoordinate).rgb;
	fragmentOutput.emissive = emissive * materialProperties.emissiveFactor;

	vec3 fluorescence = ratSampleTexture(materialProperties.fluorescenceTexture, fragmentInput.textureCoordinate).rgb;
	fragmentOutput.fluorescence = fluorescence * materialProperties.fluorescenceFactor;
}
