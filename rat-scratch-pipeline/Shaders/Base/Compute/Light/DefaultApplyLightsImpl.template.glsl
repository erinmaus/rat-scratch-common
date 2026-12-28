float ratApplyDefaultLightImplGetOcclusion(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.occlusion then -%>
	float occlusion = properties.occlusion;
<% elseif material.defaults.occlusion then -%>
	float occlusion = <%- material.defaults.occlusion -%>;
<% else -%>
	float occlusion = 1.0;
<% end -%>
	return occlusion;
}

vec3 ratApplyDefaultLightImplGetNormal(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.normal then -%>
	vec3 normal = properties.normal;
<% elseif material.defaults.normal then -%>
	vec3 normal = vec3(<%- material.defaults.normal[1] -%>, <%- material.defaults.normal[2] -%>, <%- material.defaults.normal[3] -%>);
<% else -%>
	vec3 normal = vec3(0.0, 0.0, 1.0);
<% end -%>
	return normal;
}

vec3 ratApplyDefaultLightImplGetFluorescence(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.fluorescence then -%>
	vec3 fluorescence = properties.fluorescence;
<% elseif material.defaults.fluorescence then -%>
	vec3 fluorescence = vec3(<%- material.defaults.fluorescence[1] -%>, <%- material.defaults.fluorescence[2] -%>, <%- material.defaults.fluorescence[3] -%>);
<% else -%>
	vec3 fluorescence = vec3(0.0);
<% end -%>
	return fluorescence;
}

vec4 ratApplyDefaultLightImplGetAlbedo(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.albedo then -%>
	vec4 albedo = properties.albedo;
<% elseif material.defaults.albedo then -%>
	vec4 albedo = vec4(<%- material.defaults.albedo[1] -%>, <%- material.defaults.albedo[2] -%>, <%- material.defaults.albedo[3] -%>, <%- material.defaults.albedo[4] -%>);
<% else -%>
	vec4 albedo = vec4(1.0);
<% end -%>
	return albedo;
}
