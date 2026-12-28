#include "./Types.common.glsl"

#include "<%- material.path.properties -%>"
#include "<%- material.path.evaluate -%>"

<%
local lightTypes = {
	{
		parameterType = "RatScratchPipelineAmbientLight",
		variableName = "ambientLight",
		lightTypeConstant = "RAT_SCRATCH_LIGHT_TYPE_AMBIENT",
	},
	{
		parameterType = "RatScratchPipelineDirectionalLight",
		variableName = "directionalLight",
		lightTypeConstant = "RAT_SCRATCH_LIGHT_TYPE_DIRECTIONAL",
	},
	{
		parameterType = "RatScratchPipelinePointLight",
		variableName = "pointLight",
		lightTypeConstant = "RAT_SCRATCH_LIGHT_TYPE_POINT",
	},
	{
		parameterType = "RatScratchPipelineSpotLight",
		variableName = "spotLight",
		lightTypeConstant = "RAT_SCRATCH_LIGHT_TYPE_SPOT",
	},
}
-%>
<% for _, lightType in ipairs(lightTypes) do -%>
void ratApplyDefaultLight(in RatScratchPipelineLightGeometry geometry,
						  in RatScratchPipelineMaterialProperties properties, in <%- lightType.parameterType -%> light,
						  inout RatScratchPipelineLightResult result);

<% end -%>
void ratDefaultResolve(in RatScratchPipelineLightResult light, in RatScratchPipelineMaterialProperties properties,
					   inout RatScratchPipelineResolvedFragment result);

#ifndef RAT_SCRATCH_PIPELINE_SKIP_MATERIAL_PROPERTIES_IO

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

#endif

<% for _, lightType in ipairs(lightTypes) do -%>
void ratApplyNoneLight(in RatScratchPipelineLightGeometry geometry,
					   in RatScratchPipelineMaterialProperties properties, in <%- lightType.parameterType -%> light,
					   inout RatScratchPipelineLightResult result)
{
	// Nothing.
}

<% end -%>
<% for _, ancestor in ipairs(material.ancestors.light.apply) do %>
#define ratApplyLight ratApply<%- ancestor.name -%>LightImpl
#define ratApplyParentLight <%- ancestor.parent and ("ratApply%sLight"):format(ancestor.parent) or "ratApplyNoneLight" -%>

<% if ancestor.source then %>
#embed "<%- ancestor.source -%>"
<% end %>

<% for _, lightType in ipairs(lightTypes) do -%>
<%- include("./ApplyLight.template.glsl", variables({ ancestor = ancestor, lightType = lightType })) -%>
<% end -%>
#undef ratApplyLight
#undef ratApplyParentLight
<% end %>

void ratLightImplApplyLight(in RatScratchPipelineLightGeometry geometry,
							in RatScratchPipelineMaterialProperties properties, in RatScratchPipelineLight light,
							inout RatScratchPipelineLightResult result)
{
<% for _, lightType in ipairs(lightTypes) do -%>
	<%- lightType.parameterType -%> <%- lightType.variableName -%>;
<% end -%>

	switch (ratGetLightType(light))
	{
<% for _, lightType in ipairs(lightTypes) do -%>
	case <%- lightType.lightTypeConstant -%>:
		ratGetLight(light, <%- lightType.variableName -%>);

		ratApply<%- material.name -%>Light(geometry, properties, <%- lightType.variableName -%>, result);
		break;
<% end -%>
	}
}

void ratApplyNoneResolve(in RatScratchPipelineLightResult light, in RatScratchPipelineMaterialProperties properties,
						 inout RatScratchPipelineResolvedFragment result)
{
	// Nothing.
}

<% for _, ancestor in ipairs(material.ancestors.light.resolve) do %>
#define ratResolve ratResolve<%- ancestor.name -%>Impl
#define ratApplyParentResolve <%- ancestor.parent and ("ratResolve%s"):format(ancestor.parent) or "ratApplyNoneResolve" -%>

<% if ancestor.source then %>
#embed "<%- ancestor.source -%>"
<% end %>

<%- include("./Resolve.template.glsl", variables({ ancestor = ancestor })) -%>

#undef ratResolve
#undef ratApplyParentResolve
<% end %>

void ratLightImplResolve(in RatScratchPipelineLightResult light,
						 in RatScratchPipelineMaterialProperties properties, out RatScratchPipelineResolvedFragment result)
{
	ratResolve<%- material.name -%>(light, properties, result);
}
