<% for _, material in ipairs(materials) do %>
<% if material.source.light then %>
#define ratApplyFragmentLight ratApply<%- material.name %>FragmentLight

#embed "<%- material.source.light -%>"

#undef ratApplyFragmentLight

<% end %>
<% end %>
