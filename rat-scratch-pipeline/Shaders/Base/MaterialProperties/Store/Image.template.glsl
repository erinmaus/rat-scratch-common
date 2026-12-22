<% for _, store in ipairs(material.properties.stores) do -%>

	imageStore(rat_GBuffer<%- store.name -%>, pixel, <%- PixelFormat.getImageStoreType(store.scalarType) -%>(
	<% for componentIndex = 1, 4 do -%>

	<% if componentIndex <= store.componentCount and store.channels[componentIndex] then -%>

	<%- include("./Component.template.glsl", variables({ channel = store.channels[componentIndex] })) -%><%- comma(componentIndex, 4) %>

	<% else -%>

	<%- include("./Fill.template.glsl", variables({ scalarType = store.scalarType })) -%><%- comma(componentIndex, 4) %>

	<% end -%>
	<% end -%>
	));

<% end -%>
