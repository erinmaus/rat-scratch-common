void ratApply<%- ancestor.name -%>Light(in RatScratchPipelineLightGeometry geometry,
										 in RatScratchPipelineMaterialProperties properties,
										 in <%- lightType.parameterType -%> light,
										 inout RatScratchPipelineLightResult result)
{
<% if ancestor.source then -%>
	ratApply<%- ancestor.name -%>LightImpl(geometry, properties, light, result);
<% else -%>
	ratApplyParentLight(geometry, properties, light, result);
	ratApplyDefaultLight(geometry, properties, light, result);
<% end -%>
}
