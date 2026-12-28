uint overflowBaseIndex = imageLoad(rat_GBufferBuiltin, pixel)[1];
if (
	overflowBaseIndex != RAT_SCRATCH_PIPELINE_SENTINEL
	&& overflowBaseIndex + RAT_SCRATCH_<%- Text.camelCaseToUpperSnakeCase(material.name) -%>_OVERFLOW_COMPONENTS <= rat_MaterialOverflowCapacity
) {
	uint overflowOffset = 0u;

<% for _, property in ipairs(material.properties.overflow) do -%>

<% local transform = property.transformTo -%>
<% local inputCount = transform and Pack.getInputComponentCount(transform) or property.unpackedComponents -%>
<% local groupCount = transform and (property.unpackedComponents / inputCount) or 1 -%>
<% local groupComponentCount = property.packedGroupComponents -%>
<% for groupIndex = 1, groupCount do -%>

<% local packedName = groupCount > 1 and format("%sPacked%d", property.name, groupIndex - 1) or format("%sPacked", property.name) -%>

	<%- property.packedGroupType -%> <%- packedName -%> = <%- property.storeTransform -%>(<%- include("./StoreInput.template.glsl", variables({ property = property, groupIndex = groupIndex, inputCount = inputCount })) -%>);

<% for slotIndex = 1, groupComponentCount do -%>
<% local slot = (groupIndex - 1) * groupComponentCount + slotIndex - 1 -%>
<% local component = property.packedHeight > 1 and math.floor((slotIndex - 1) / property.packedHeight) or slotIndex - 1 -%>
<% local row = (slotIndex - 1) % property.packedHeight -%>
	rat_MaterialPropertyOverflowData[overflowBaseIndex + overflowOffset + <%- slot -%>u] = <%- include("./SlotValue.template.glsl", variables({ property = property, packedName = packedName, component = component, row = row })) -%>;

<% end -%>
<% end -%>
	overflowOffset += <%- groupCount * groupComponentCount -%>u;

<% end -%>
}
