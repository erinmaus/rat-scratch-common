void ratResolve<%- ancestor.name -%>(in RatScratchPipelineLightResult light,
									  in RatScratchPipelineMaterialProperties properties,
									  inout RatScratchPipelineResolvedFragment result)
{
<% if ancestor.source then -%>
	ratResolve<%- ancestor.name -%>Impl(light, properties, result);
<% else -%>
	ratApplyParentResolve(light, properties, result);
	ratDefaultResolve(light, properties, result);
<% end -%>
}
