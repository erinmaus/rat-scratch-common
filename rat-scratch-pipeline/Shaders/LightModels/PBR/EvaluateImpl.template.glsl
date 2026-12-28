<% if material.properties.anisotropy then %>

#include "./Properties/Anisotropy.common.glsl"

<% end %>
#include "./Properties/IOR.common.glsl"
<% if material.properties.dispersion then %>

#include "./Properties/Dispersion.common.glsl"

<% end %>
<% if material.properties.iridescence then %>

#include "./Properties/Iridescence.common.glsl"

<% end %>
<% if material.properties.retroreflection then %>

#include "./Properties/Retroreflection.common.glsl"

<% end %>
<% if material.properties.transmission or material.properties.thickness then %>

#include "./Properties/Transmission.common.glsl"

<% end %>
<% if material.properties.transmission or material.properties.thickness then %>

#include "./Properties/Volume.common.glsl"

<% end %>
#include "./Properties/Roughness.common.glsl"
#include "@Pipeline/Common/PBR.common.glsl"

vec3 ratPBREvaluateImplGetNormal(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.normal then -%>
	vec3 normal = properties.normal;
<% else -%>
	vec3 normal = vec3(<%- material.defaults.normal[1] -%>, <%- material.defaults.normal[2] -%>, <%- material.defaults.normal[3] -%>);
<% end -%>
	return normal;
}

float ratPBREvaluateImplGetIOR(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.ior then -%>
	float ior = properties.ior;
<% else -%>
	float ior = <%- material.defaults.ior -%>;
<% end -%>
	return ior;
}

float ratPBREvaluateImplGetRoughness(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.roughness then -%>
	float roughness = properties.roughness;
<% else -%>
	float roughness = <%- material.defaults.roughness -%>;
<% end -%>
	return roughness;
}

vec3 ratPBREvaluateImplGetAlbedo(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.albedo then -%>
	vec3 albedo = properties.albedo.rgb;
<% else -%>
	vec3 albedo = vec3(<%- material.defaults.albedo[1] -%>, <%- material.defaults.albedo[2] -%>, <%- material.defaults.albedo[3] -%>);
<% end -%>
	return albedo;
}

float ratPBREvaluateImplGetMetal(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.metal then -%>
	float metal = properties.metal;
<% else -%>
	float metal = <%- material.defaults.metal -%>;
<% end -%>
	return metal;
}

vec3 ratPBREvaluateImplCalculateReflectionHalfVector(vec3 V, vec3 N, vec3 L)
{
	vec3 halfVector = L + V;
	if (dot(halfVector, halfVector) < RAT_SCRATCH_EPSILON * RAT_SCRATCH_EPSILON)
	{
		return N;
	}

	return normalize(halfVector);
}

vec3 ratPBREvaluateImplCalculateF0(float baseIOR)
{
	if (baseIOR <= 0.0)
	{
		return vec3(1.0);
	}

	return ratPBREvaluateImplIORToF0(vec3(baseIOR), RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR_XYZ);
}

vec3 ratPBREvaluateImplDiffuseBRDF(vec3 color, float NdotL, float NdotV)
{
	if (NdotL > 0.0 && NdotV > 0.0)
	{
		return (color * NdotL) / vec3(RAT_SCRATCH_PI);
	}

	return vec3(0.0);
}

vec3 ratPBREvaluateImplDiffuseBTDF(vec3 color, float NdotL, float NdotV)
{
	if (NdotL < 0.0 && NdotV > 0.0)
	{
		return (color * -NdotL) / vec3(RAT_SCRATCH_PI);
	}

	return vec3(0.0);
}

<% if material.properties.transmission or material.properties.thickness then %>

vec3 ratPBREvaluateImplCalculateTransmissionSpecular(RatScratchPipelineLightModelInput geometry,
													 RatScratchPipelineMaterialProperties material, vec3 N, float ior,
													 float alpha)
{
	vec3 L = geometry.lightDirection;
	vec3 V = geometry.viewDirection;
	float NdotL = dot(N, L);
	float NdotV = dot(N, V);

	float transmissionAlpha = ratPBREvaluateImplApplyIORToRoughness(alpha, ior);

	vec3 H = ratPBREvaluateImplCalculateTransmissionHalfVector(V, N, L, NdotL);
	float specular = ratPBREvaluateImplTransmissionSpecularBTDF(N, L, V, H, NdotL, NdotV, transmissionAlpha);

	return vec3(specular);
}

<% end %>

<% if material.properties.thickness then %>

vec3 ratPBREvaluateImplCalculateVolumeTransmissionSpecular(RatScratchPipelineLightModelInput geometry,
														   RatScratchPipelineMaterialProperties material, vec3 N,
														   float ior, float alpha)
{
	vec3 L = geometry.lightDirection;
	vec3 V = geometry.viewDirection;
	float NdotL = dot(N, L);
	float NdotV = dot(N, V);

	float transmissionAlpha = ratPBREvaluateImplApplyIORToRoughness(alpha, ior);

<% if material.properties.dispersion then %>

	vec3 specular;
	if (material.dispersion > 0.0)
	{
		vec3 iors = ratPBREvaluateImplCalculateIORWithDispersion(ior, material.dispersion);

		vec3 halfVectorRed =
			ratPBREvaluateImplCalculateVolumeHalfVector(V, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.r);
		vec3 halfVectorGreen =
			ratPBREvaluateImplCalculateVolumeHalfVector(V, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.g);
		vec3 halfVectorBlue =
			ratPBREvaluateImplCalculateVolumeHalfVector(V, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.b);

		specular = vec3(ratPBREvaluateImplVolumeSpecularBTDF(N, L, V, halfVectorRed, NdotL, NdotV,
															 RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.r,
															 transmissionAlpha),
						ratPBREvaluateImplVolumeSpecularBTDF(N, L, V, halfVectorGreen, NdotL, NdotV,
															 RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.g,
															 transmissionAlpha),
						ratPBREvaluateImplVolumeSpecularBTDF(N, L, V, halfVectorBlue, NdotL, NdotV,
															 RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.b,
															 transmissionAlpha));
	}
	else
	{
		vec3 H = ratPBREvaluateImplCalculateVolumeHalfVector(V, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, ior);
		specular = vec3(ratPBREvaluateImplVolumeSpecularBTDF(
			N, L, V, H, NdotL, NdotV, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, ior, transmissionAlpha));
	}

<% else %>

	vec3 H = ratPBREvaluateImplCalculateVolumeHalfVector(V, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, ior);
	vec3 specular = vec3(ratPBREvaluateImplVolumeSpecularBTDF(
		N, L, V, H, NdotL, NdotV, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, ior, transmissionAlpha));

<% end %>

<% if material.properties.attenuationDistance and material.properties.attenuationColor then %>

	if (material.attenuationDistance > 0.0 && material.thickness > 0.0)
	{
		specular *= pow(material.attenuationColor.rgb, vec3(material.thickness / material.attenuationDistance));
	}

<% end %>

	return specular;
}

<% end %>

<% if material.properties.transmission or material.properties.thickness then %>

vec3 ratPBREvaluateImplCalculateTransmissionTerm(RatScratchPipelineLightModelInput geometry,
												 RatScratchPipelineMaterialProperties material, vec3 albedo, vec3 N,
												 float ior, float alpha)
{
<% if material.properties.thickness then %>

	vec3 specular;
	if (material.thickness > 0.0)
	{
		specular = ratPBREvaluateImplCalculateVolumeTransmissionSpecular(geometry, material, N, ior, alpha);
	}
	else
	{
		specular = ratPBREvaluateImplCalculateTransmissionSpecular(geometry, material, N, ior, alpha);
	}

<% else %>

	vec3 specular = ratPBREvaluateImplCalculateTransmissionSpecular(geometry, material, N, ior, alpha);

<% end %>

	return albedo * specular * abs(dot(N, geometry.lightDirection));
}

<% end %>

vec3 ratPBREvaluateImplCalculateDiffuseTerm(RatScratchPipelineLightModelInput geometry,
											RatScratchPipelineMaterialProperties material, vec3 N, float ior,
											float NdotL, float NdotV, float alpha)
{
	vec3 albedo = ratPBREvaluateImplGetAlbedo(material);

	vec3 diffuseTerm = ratPBREvaluateImplDiffuseBRDF(albedo, NdotL, NdotV);

<% if material.properties.diffuseTransmission and material.properties.diffuseTransmissionColor then %>

	vec3 diffuseTransmissionTerm =
		ratPBREvaluateImplDiffuseBTDF(material.diffuseTransmissionColor.rgb, NdotL, NdotV);

<% if material.properties.thickness and material.properties.attenuationDistance and material.properties.attenuationColor then %>

	if (material.attenuationDistance > 0.0 && material.thickness > 0.0)
	{
		diffuseTransmissionTerm *=
			pow(material.attenuationColor.rgb, vec3(material.thickness / material.attenuationDistance));
	}

<% end %>

	diffuseTerm = mix(diffuseTerm, diffuseTransmissionTerm, material.diffuseTransmission);

<% end %>

<% if material.properties.transmission then %>

	vec3 transmissionTerm = ratPBREvaluateImplCalculateTransmissionTerm(geometry, material, albedo, N, ior, alpha);
	diffuseTerm = mix(diffuseTerm, transmissionTerm, material.transmission);

<% end %>

	return diffuseTerm;
}

float ratPBREvaluateImplSpecularBRDF(float NdotL, float NdotV, float NdotH, float alpha)
{
	float alphaSquared = alpha * alpha;
	float sqrtTermL = NdotV * sqrt(alphaSquared + (1.0 - alphaSquared) * (NdotL * NdotL));
	float sqrtTermV = NdotL * sqrt(alphaSquared + (1.0 - alphaSquared) * (NdotV * NdotV));
	float g = (2.0 * NdotL * NdotV) / max(sqrtTermL + sqrtTermV, RAT_SCRATCH_EPSILON);
	float v = g / max(4.0 * NdotL * NdotV, RAT_SCRATCH_EPSILON);
	float d = ratPBRDistributionGGX(NdotH, alpha);

	return v * d;
}

vec3 ratPBREvaluateImplCalculateSpecularTerm(RatScratchPipelineLightModelInput geometry,
											 RatScratchPipelineMaterialProperties material, vec3 viewDirection, vec3 N,
											 vec3 H, float NdotL, float NdotV, float NdotH, float alpha)
{
	NdotL = max(NdotL, 0.0);
	NdotV = max(NdotV, 0.0);

<% if material.properties.anisotropy and material.properties.anisotropyDirection and material.properties.tangent and material.properties.bitangent then %>

	float alphaT = mix(alpha, 1.0, material.anisotropy * material.anisotropy);
	float alphaB = alpha;

	NdotH = max(NdotH, 0.0);

	vec2 direction = material.anisotropyDirection;
	if (dot(direction, direction) < RAT_SCRATCH_EPSILON * RAT_SCRATCH_EPSILON)
	{
		direction = vec2(<%- material.defaults.anisotropyDirection[1] -%>, <%- material.defaults.anisotropyDirection[2] -%>);
	}

	mat3 tangentBasis = mat3(material.tangent, material.bitangent, N);
	vec3 anisotropicT = normalize(tangentBasis * vec3(direction, 0.0));
	vec3 anisotropicB = normalize(cross(N, anisotropicT));

	float TdotL = dot(anisotropicT, geometry.lightDirection);
	float BdotL = dot(anisotropicB, geometry.lightDirection);
	float TdotV = dot(anisotropicT, viewDirection);
	float BdotV = dot(anisotropicB, viewDirection);
	float TdotH = dot(anisotropicT, H);
	float BdotH = dot(anisotropicB, H);

	return ratPBREvaluateImplAnisotropySpecularBRDF(alphaT, alphaB, NdotL, NdotV, NdotH, TdotL, TdotV, TdotH, BdotL,
													BdotV, BdotH);

<% else %>

	NdotH = max(NdotH, 0.0);

	float scalarSpecular = ratPBREvaluateImplSpecularBRDF(NdotL, NdotV, NdotH, alpha);

	return vec3(scalarSpecular);

<% end %>
}

<% if material.properties.iridescence then %>

vec3 ratPBREvaluateImplCalculateIridescenceFresnel(RatScratchPipelineMaterialProperties material, float cosTheta,
												   vec3 F0)
{
<% if material.properties.iridescenceIOR then %>

	float iridescenceIOR = material.iridescenceIOR;

<% else %>

	float iridescenceIOR = <%- material.defaults.iridescenceIOR -%>;

<% end %>

<% if material.properties.iridescenceThickness then %>

	float iridescenceThickness = material.iridescenceThickness;

<% else %>

	float iridescenceThickness = <%- material.defaults.iridescenceThickness -%>;

<% end %>

	return ratPBREvaluateImplIridescentFresnel(RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iridescenceIOR,
											   iridescenceThickness, max(cosTheta, 0.0), F0);
}

<% end %>

vec3 ratPBREvaluateImplMixDielectricMetalTerms(RatScratchPipelineMaterialProperties material, float NdotV,
											   vec3 diffuseTerm, vec3 specularTerm, vec3 F, vec3 F0, float VdotH)
{
	vec3 albedo = ratPBREvaluateImplGetAlbedo(material);

	vec3 dielectricTerm = mix(diffuseTerm, specularTerm, F);

<% if material.properties.iridescence then %>

	float iridescenceWeight = material.iridescence;

<% if material.properties.iridescenceThickness then %>

	if (material.iridescenceThickness <= 0.0)
	{
		iridescenceWeight = 0.0;
	}

<% end %>

	vec3 iridescenceFresnelDielectric = ratPBREvaluateImplCalculateIridescenceFresnel(material, NdotV, F0);
	dielectricTerm = mix(
		dielectricTerm, ratPBREvaluateImplIridescentRGBMix(diffuseTerm, specularTerm, iridescenceFresnelDielectric),
		iridescenceWeight);

<% end %>

	vec3 metalTerm = specularTerm * ratPBRFresnelSchlick(VdotH, albedo);

<% if material.properties.iridescence then %>

	vec3 iridescenceFresnelMetal = ratPBREvaluateImplCalculateIridescenceFresnel(material, NdotV, albedo);
	metalTerm = mix(metalTerm, specularTerm * iridescenceFresnelMetal, iridescenceWeight);

<% end %>

	return mix(dielectricTerm, metalTerm, ratPBREvaluateImplGetMetal(material));
}

<% if material.properties.thickness then %>

vec3 ratPBREvaluateImplCalculateVolumeInterfaceFresnel(RatScratchPipelineLightModelInput geometry,
													   RatScratchPipelineMaterialProperties material,
													   vec3 viewDirection)
{
	vec3 L = geometry.lightDirection;
	float ior = ratPBREvaluateImplGetIOR(material);

<% if material.properties.dispersion then %>

	if (material.dispersion > 0.0)
	{
		vec3 iors = ratPBREvaluateImplCalculateIORWithDispersion(ior, material.dispersion);

		vec3 halfVectorRed = ratPBREvaluateImplCalculateVolumeHalfVector(
			viewDirection, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.r);
		vec3 halfVectorGreen = ratPBREvaluateImplCalculateVolumeHalfVector(
			viewDirection, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.g);
		vec3 halfVectorBlue = ratPBREvaluateImplCalculateVolumeHalfVector(
			viewDirection, L, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.b);

		return vec3(ratPBREvaluateImplVolumeTransmissionFresnel(
						ratPBREvaluateImplIORToF0(iors.r, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR),
						RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.r, dot(halfVectorRed, viewDirection)),
					ratPBREvaluateImplVolumeTransmissionFresnel(
						ratPBREvaluateImplIORToF0(iors.g, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR),
						RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.g, dot(halfVectorGreen, viewDirection)),
					ratPBREvaluateImplVolumeTransmissionFresnel(
						ratPBREvaluateImplIORToF0(iors.b, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR),
						RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, iors.b, dot(halfVectorBlue, viewDirection)));
	}

<% end %>

	vec3 H = ratPBREvaluateImplCalculateVolumeHalfVector(viewDirection, L,
														 RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, ior);
	return vec3(ratPBREvaluateImplVolumeTransmissionFresnel(
		ratPBREvaluateImplIORToF0(ior, RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR),
		RAT_SCRATCH_PIPELINE_PBR_EVALUATE_IMPL_AIR_IOR, ior, dot(H, viewDirection)));
}

<% end %>

vec3 ratPBREvaluateImplCalculateLightingTermWithView(RatScratchPipelineLightModelInput geometry,
													 RatScratchPipelineMaterialProperties material, vec3 N,
													 vec3 viewDirection, float NdotL, float NdotV, vec3 F0, float alpha,
													 vec3 diffuseTerm)
{
	vec3 L = geometry.lightDirection;

	vec3 H = ratPBREvaluateImplCalculateReflectionHalfVector(viewDirection, N, L);
	float NdotH = dot(N, H);
	float VdotH = dot(viewDirection, H);
	vec3 F = ratPBRFresnelSchlick(VdotH, F0);

<% if material.properties.thickness then %>

	if (material.thickness > 0.0)
	{
		F = ratPBREvaluateImplCalculateVolumeInterfaceFresnel(geometry, material, viewDirection);
	}

<% end %>

	vec3 specularTerm =
		ratPBREvaluateImplCalculateSpecularTerm(geometry, material, viewDirection, N, H, NdotL, NdotV, NdotH, alpha);
	specularTerm *= max(NdotL, 0.0);

	return ratPBREvaluateImplMixDielectricMetalTerms(material, NdotV, diffuseTerm, specularTerm, F, F0, VdotH);
}

vec3 ratPBREvaluateImplCalculateLightingTerm(RatScratchPipelineLightModelInput geometry,
											 RatScratchPipelineMaterialProperties material, vec3 N, float NdotL,
											 float NdotV, vec3 F0, float alpha, vec3 diffuseTerm)
{
	return ratPBREvaluateImplCalculateLightingTermWithView(geometry, material, N, geometry.viewDirection, NdotL, NdotV,
														   F0, alpha, diffuseTerm);
}

vec3 ratPBREvaluateImplApplyRetroreflection(RatScratchPipelineLightModelInput geometry,
											RatScratchPipelineMaterialProperties material, vec3 N, float NdotL,
											float NdotV, vec3 F0, float alpha, vec3 diffuseTerm, vec3 color)
{
<% if material.properties.retroreflection then %>

	vec3 viewRetro = ratPBREvaluateImplRetroreflectiveTransform(geometry.viewDirection, N);

	vec3 colorRetro = ratPBREvaluateImplCalculateLightingTermWithView(geometry, material, N, viewRetro, NdotL,
																	  NdotV, F0, alpha, diffuseTerm);

	return mix(color, colorRetro, material.retroreflection);

<% else %>

	return color;

<% end %>
}
