local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert

--- @alias RatScratch.Pipeline.RenderComputeStage.RoleDefinition {
---   type: RatScratch.Common.BaseObject,
---   required: boolean?,
--- }

--- @class RatScratch.Pipeline.RenderComputeStage : RatScratch.Common.BaseObject
--- @field private renderPass RatScratch.Pipeline.RenderPass
--- @field private resources table<string, RatScratch.Common.BaseObject>
--- @overload fun(renderPass: RatScratch.Pipeline.RenderPass): RatScratch.Pipeline.RenderComputeStage
local RenderComputeStage = Object()

--- @protected
RenderComputeStage.ROLES = {}

do
	local screenSize = { 0, 0 }

	--- @param shader love.Shader
	--- @param width integer
	--- @param height integer
	function RenderComputeStage.sendScreenSize(shader, width, height)
		screenSize[1], screenSize[2] = width, height
		shader:send("rat_ScreenSize", screenSize)
	end
end

--- @param resource RatScratch.Pipeline.RenderBuffer
--- @param format love.PixelFormat
--- @param label string
function RenderComputeStage.validateSingleAttachmentFormat(
	resource,
	format,
	label
)
	assert(
		resource:getFormatCount() == 1,
		"%s must have exactly one attachment, has %d",
		label,
		resource:getFormatCount()
	)

	assert(
		resource:getFormat(1) == format,
		"%s format must be '%s', got '%s'",
		label,
		format,
		resource:getFormat(1)
	)
end

--- @param renderPass RatScratch.Pipeline.RenderPass
function RenderComputeStage:new(renderPass)
	self.renderPass = renderPass
	self.resources = {}
end

--- @return RatScratch.Pipeline.RenderPass
function RenderComputeStage:getRenderPass()
	return self.renderPass
end

--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function RenderComputeStage:attach(role, resource)
	local roleDefinition = self.ROLES[role]
	local roleKey = tostring(role)
	assert(roleDefinition, "render compute stage has no '%s' role", roleKey)

	assert(
		Object.isDerived(roleDefinition.type, Object.getType(resource)),
		"resource attached to the '%s' role must be a '%s'",
		role,
		roleDefinition.type._DEBUG.requireName
	)

	self.resources[role] = resource

	self:validateResource(role, resource)
end

--- @param role string
function RenderComputeStage:detach(role)
	assert(self.ROLES[role], "render compute stage has no '%s' role", role)

	self.resources[role] = nil
end

--- @param role string
--- @return boolean
function RenderComputeStage:has(role)
	return self.resources[role] ~= nil
end

--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @return R
function RenderComputeStage:get(role)
	local resource = self.resources[role]

	assert(
		resource ~= nil,
		"render compute stage has no '%s' resource attached",
		role
	)

	return resource
end

--- @return boolean
function RenderComputeStage:getIsValid()
	for role, roleDefinition in pairs(self.ROLES) do
		if roleDefinition.required and not self.resources[role] then
			return false
		end
	end

	return true
end

function RenderComputeStage:validate()
	if not self:getIsValid() then
		error(
			string.format(
				"render compute stage '%s' is not valid",
				self:getType()._DEBUG.requireName
			)
		)
	end
end

--- @protected
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function RenderComputeStage:validateResource(role, resource)
	-- Nothing.
end

--- @param qualityPreset string
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
function RenderComputeStage:dispatch(...)
	self:ABSTRACT()
end

return RenderComputeStage
