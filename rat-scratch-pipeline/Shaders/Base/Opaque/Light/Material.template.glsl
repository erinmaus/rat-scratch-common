#include "<%- typesPath -%>"
#include "./Types.common.glsl"

#include "<%- material.path.properties -%>"
#include "<%- material.path.evaluate -%>"

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineAmbientLight light,
						  inout RatScratchPipelineLightResult result);

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties,
						  in RatScratchPipelineDirectionalLight light, inout RatScratchPipelineLightResult result);

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in RatScratchPipelinePointLight light,
						  inout RatScratchPipelineLightResult result);

void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineSpotLight light,
						  inout RatScratchPipelineLightResult result);

void ratDefaultResolve(in RatScratchPipelineLightResult light, in RatScratchPipelineMaterialProperties properties,
					   inout RatScratchPipelineResolvedFragment result);

bool ratLightImplLoadMaterialProperties(uint pixelIndex,
										out RatScratchPipelineMaterialProperties properties)
{
	ivec3 pixel = ivec3(indexToCoordinate(pixelIndex, uvec3(rat_ScreenSize.x, rat_ScreenSize.y, rat_CameraCount)));

	ratLoad<%- material.name -%>Properties(pixel, properties);
<% if material.properties.albedo then -%>
	if (properties.albedo.a == 0.0)
	{
		return false;
	}
<% end -%>
	return true;
}

void ratApplyNoneLight(in RatScratchPipelineLightGeometry geometry,
					   in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineAmbientLight light,
					   inout RatScratchPipelineLightResult result)
{
}

void ratApplyNoneLight(in RatScratchPipelineLightGeometry geometry,
					   in RatScratchPipelineMaterialProperties properties,
					   in RatScratchPipelineDirectionalLight light, inout RatScratchPipelineLightResult result)
{
}

void ratApplyNoneLight(in RatScratchPipelineLightGeometry geometry,
					   in RatScratchPipelineMaterialProperties properties, in RatScratchPipelinePointLight light,
					   inout RatScratchPipelineLightResult result)
{
}

void ratApplyNoneLight(in RatScratchPipelineLightGeometry geometry,
					   in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineSpotLight light,
					   inout RatScratchPipelineLightResult result)
{
}

<% for _, ancestor in ipairs(material.ancestors.apply) do %>
#define ratApplyLight ratApply<%- ancestor.name -%>LightImpl
#define ratApplyParentLight <%- ancestor.parent and ("ratApply%sLight"):format(ancestor.parent) or "ratApplyNoneLight" -%>

<% if ancestor.source then %>
#embed "<%- ancestor.source -%>"
<% end %>

void ratApply<%- ancestor.name -%>Light(in RatScratchPipelineLightGeometry geometry,
										 in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineAmbientLight light,
										 inout RatScratchPipelineLightResult result)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>LightImpl(geometry, properties, light, result);
<% else -%>
	ratApplyParentLight(geometry, properties, light, result);
	ratApplyDefaultLight(geometry, properties, light, result);
<% end %>
}

void ratApply<%- ancestor.name -%>Light(in RatScratchPipelineLightGeometry geometry,
										 in RatScratchPipelineMaterialProperties properties,
										 in RatScratchPipelineDirectionalLight light, inout RatScratchPipelineLightResult result)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>LightImpl(geometry, properties, light, result);
<% else -%>
	ratApplyParentLight(geometry, properties, light, result);
	ratApplyDefaultLight(geometry, properties, light, result);
<% end %>
}

void ratApply<%- ancestor.name -%>Light(in RatScratchPipelineLightGeometry geometry,
										 in RatScratchPipelineMaterialProperties properties, in RatScratchPipelinePointLight light,
										 inout RatScratchPipelineLightResult result)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>LightImpl(geometry, properties, light, result);
<% else -%>
	ratApplyParentLight(geometry, properties, light, result);
	ratApplyDefaultLight(geometry, properties, light, result);
<% end %>
}

void ratApply<%- ancestor.name -%>Light(in RatScratchPipelineLightGeometry geometry,
										 in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineSpotLight light,
										 inout RatScratchPipelineLightResult result)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>LightImpl(geometry, properties, light, result);
<% else -%>
	ratApplyParentLight(geometry, properties, light, result);
	ratApplyDefaultLight(geometry, properties, light, result);
<% end %>
}

#undef ratApplyLight
#undef ratApplyParentLight
<% end %>

void ratLightImplApplyLight(in RatScratchPipelineLightGeometry geometry,
							in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineLight light,
							inout RatScratchPipelineLightResult result)
{
	RatScratchPipelineAmbientLight ambientLight;
	RatScratchPipelineDirectionalLight directionalLight;
	RatScratchPipelinePointLight pointLight;
	RatScratchPipelineSpotLight spotLight;

	switch (ratGetLightType(light))
	{
	case RAT_SCRATCH_LIGHT_TYPE_AMBIENT:
		ratGetLight(light, ambientLight);

		ratApply<%- material.name -%>Light(geometry, properties, ambientLight, result);
		break;
	case RAT_SCRATCH_LIGHT_TYPE_DIRECTIONAL:
		ratGetLight(light, directionalLight);

		ratApply<%- material.name -%>Light(geometry, properties, directionalLight, result);
		break;
	case RAT_SCRATCH_LIGHT_TYPE_POINT:
		ratGetLight(light, pointLight);

		ratApply<%- material.name -%>Light(geometry, properties, pointLight, result);
		break;
	case RAT_SCRATCH_LIGHT_TYPE_SPOT:
		ratGetLight(light, spotLight);

		ratApply<%- material.name -%>Light(geometry, properties, spotLight, result);
		break;
	}
}

void ratApplyNoneResolve(in RatScratchPipelineLightResult light, in RatScratchPipelineMaterialProperties properties,
						 inout RatScratchPipelineResolvedFragment result)
{
}

<% for _, ancestor in ipairs(material.ancestors.resolve) do %>
#define ratResolve ratResolve<%- ancestor.name -%>Impl
#define ratApplyParentResolve <%- ancestor.parent and ("ratResolve%s"):format(ancestor.parent) or "ratApplyNoneResolve" -%>

<% if ancestor.source then %>
#embed "<%- ancestor.source -%>"
<% end %>

void ratResolve<%- ancestor.name -%>(in RatScratchPipelineLightResult light,
									  in RatScratchPipelineMaterialProperties properties,
									  inout RatScratchPipelineResolvedFragment result)
{
<% if ancestor.source then -%>
	ratResolve<%- ancestor.name -%>Impl(light, properties, result);
<% else -%>
	ratApplyParentResolve(light, properties, result);
	ratDefaultResolve(light, properties, result);
<% end %>
}

#undef ratResolve
#undef ratApplyParentResolve
<% end %>

void ratLightImplResolve(in RatScratchPipelineLightResult light,
						 in RatScratchPipelineMaterialProperties properties, out RatScratchPipelineResolvedFragment result)
{
	ratResolve<%- material.name -%>(light, properties, result);
}
