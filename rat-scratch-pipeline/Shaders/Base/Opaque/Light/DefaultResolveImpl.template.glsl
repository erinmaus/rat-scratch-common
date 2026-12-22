vec3 ratDefaultResolveImplGetEmissive(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.emissive then -%>
	vec3 emissive = properties.emissive;
<% elseif material.defaults.emissive then -%>
	vec3 emissive = vec3(<%- material.defaults.emissive[1] -%>, <%- material.defaults.emissive[2] -%>, <%- material.defaults.emissive[3] -%>);
<% else -%>
	vec3 emissive = vec3(0.0);
<% end -%>
	return emissive;
}

float ratDefaultResolveImplGetAlpha(in RatScratchPipelineMaterialProperties properties)
{
<% if material.properties.albedo then -%>
	float alpha = properties.albedo.a;
<% elseif material.defaults.albedo then -%>
	float alpha = <%- material.defaults.albedo[4] -%>;
<% else -%>
	float alpha = 1.0;
<% end -%>
	return alpha;
}
