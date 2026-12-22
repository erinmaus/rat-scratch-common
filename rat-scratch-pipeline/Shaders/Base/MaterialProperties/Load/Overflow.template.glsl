uint overflowBaseIndex = imageLoad(rat_GBufferBuiltin, pixel)[1];
if (overflowBaseIndex != RAT_SCRATCH_PIPELINE_SENTINEL) {
	uint overflowOffset = 0u;

<% for _, property in ipairs(material.properties.overflow) do -%>

<% local transform = property.transformFrom -%>
<% local inputCount = transform and Pack.getInputComponentCount(transform) or property.packedComponents -%>
<% local groupCount = transform and (property.packedComponents / inputCount) or 1 -%>

<% if groupCount == 1 then -%>

	properties.<%- property.name -%> = <%- property.loadTransform -%>(<%- include("./OverflowInput.template.glsl", variables({ property = property, slotBase = 0, inputCount = inputCount })) -%>);

<% else -%>

<% local outputCount = transform and Pack.getOutputComponentCount(transform) -%>
<% for groupIndex = 1, groupCount do -%>

<% for outputIndex = 1, outputCount do -%>

	properties.<%- property.name -%>[<%- (groupIndex - 1) * outputCount + outputIndex - 1 -%>] = <%- transform -%>(<%- include("./OverflowInput.template.glsl", variables({ property = property, slotBase = (groupIndex - 1) * inputCount, inputCount = inputCount })) -%>)[<%- outputIndex - 1 -%>];

<% end -%>
<% end -%>
<% end -%>
	overflowOffset += <%- property.packedComponents -%>u;

<% end -%>
}
