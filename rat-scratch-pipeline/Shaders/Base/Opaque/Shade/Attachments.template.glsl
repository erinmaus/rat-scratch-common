<% for _, attachment in ipairs(attachments) do %>

layout(<%- attachment.format -%>) restrict uniform <%- attachment.imageType -%> rat_GBuffer<%- attachment.name -%>;

<% end %>
