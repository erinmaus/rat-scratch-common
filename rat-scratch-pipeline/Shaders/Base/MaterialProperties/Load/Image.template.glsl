<% for _, load in ipairs(material.properties.loads) do -%>

<% if load.transformFrom then -%>

<% local inputCount = Pack.getInputComponentCount(load.transformFrom) -%>
<% local groupCount = #load.channels / inputCount -%>

<% if groupCount == 1 then -%>

	properties.<%- load.name -%> = <%- load.transformFrom -%>(<%- include("./TransformedInput.template.glsl", variables({ load = load, channelStart = 1, channelCount = #load.channels })) -%>);

<% else -%>

<% local outputCount = Pack.getOutputComponentCount(load.transformFrom) -%>
<% for groupIndex = 1, groupCount do -%>

<% for outputIndex = 1, outputCount do -%>

	properties.<%- load.name -%>[<%- (groupIndex - 1) * outputCount + outputIndex - 1 -%>] = <%- load.transformFrom -%>(<%- include("./TransformedInput.template.glsl", variables({ load = load, channelStart = (groupIndex - 1) * inputCount + 1, channelCount = inputCount })) -%>)[<%- outputIndex - 1 -%>];

<% end -%>
<% end -%>
<% end -%>

<% else -%>

<% for _, channel in ipairs(load.channels) do -%>

	<%- include("./Target.template.glsl", variables({ load = load, channel = channel })) -%> = <%- include("./Value.template.glsl", variables({ channel = channel })) -%>;

<% end -%>
<% end -%>

<% end -%>
