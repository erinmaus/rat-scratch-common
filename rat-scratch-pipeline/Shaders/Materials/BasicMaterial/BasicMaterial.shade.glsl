#include "@Pipeline/Common/Types/Materials.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Textures/Sample.common.glsl"

void ratApplyMaterial(in RatScratchPipelineVertexOutput fragment, in RatScratchPipelineDraw draw,
					  inout RatScratchPipelineMaterialProperties result)
{
	ratApplyParentMaterial(fragment, draw, result);

	RatScratchBasicMaterialProperties materialProperties;
	ratGetBasicMaterialProperties(ratGetMaterialPropertyUniformsBase(draw), materialProperties);

	result.albedo = ratSampleTexture(materialProperties.albedoTexture, fragment.textureCoordinate,
									 rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate)) *
					materialProperties.albedoFactor;

	if (materialProperties.alphaMode == RAT_SCRATCH_PIPELINE_ALPHA_MODE_MASK &&
		result.albedo.a <= materialProperties.alphaCutoff)
	{
		ratDiscard(result);
		return;
	}

	result.occlusion =
		1.0 + materialProperties.occlusionStrength *
				  (ratSampleOcclusionTexture(materialProperties.occlusionTexture, fragment.textureCoordinate,
											 rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate)) -
				   1.0);

	vec3 normalTextureSample =
		ratSampleNormalTexture(materialProperties.normalTexture, fragment.textureCoordinate,
							   rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate));
	normalTextureSample =
		normalize(normalTextureSample * vec3(materialProperties.normalScale, materialProperties.normalScale, 1.0));

	vec3 t = vec3(normalTextureSample.x) * fragment.tangent.xyz;
	vec3 b = vec3(normalTextureSample.y) * fragment.bitangent;
	vec3 n = vec3(normalTextureSample.z) * fragment.normal;
	result.normal = normalize(t + b + n);

	vec2 metallicRoughness =
		ratSampleLinearTexture(materialProperties.metallicRoughnessTexture, fragment.textureCoordinate,
							   rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate))
			.gb;

	result.roughness = metallicRoughness.x * materialProperties.roughnessFactor;
	result.metal = metallicRoughness.y * materialProperties.metallicFactor;

	result.emissive = ratSampleTexture(materialProperties.emissiveTexture, fragment.textureCoordinate,
									   rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate))
						  .rgb *
					  materialProperties.emissiveFactor;

	result.fluorescence = ratSampleTexture(materialProperties.fluorescenceTexture, fragment.textureCoordinate,
										   rGrx(fragment.textureCoordinate), rGry(fragment.textureCoordinate))
							  .rgb *
						  materialProperties.fluorescenceFactor;
}
