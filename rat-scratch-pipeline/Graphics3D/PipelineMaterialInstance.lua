local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local Text = require("rat-scratch-common").Text
local assert = require("rat-scratch-common").Debug.assert
local EventSource = require("rat-scratch-common").EventSource
local PipelineMaterialInstanceEvent =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialInstanceEvent")
local PropertySchemaEvent =
	require("rat-scratch-pipeline.Buffer.PropertySchemaEvent")
local TexturePipeline = require("rat-scratch-pipeline.TexturePipeline")

--- @class RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance : RatScratch.Common.BaseObject
--- @field private materialPipeline RatScratch.Pipeline.MaterialPipeline
--- @field private material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @field private lightModelInstance RatScratch.Pipeline.LightModelInstance
--- @field private propertyInstance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
--- @field private eventSource RatScratch.Common.EventSource<RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance>
--- @field private alphaMode RatScratch.Graphics.Graphics3D.MaterialAlphaMode
--- @overload fun(materialPipeline: RatScratch.Pipeline.MaterialPipeline, material: RatScratch.Pipeline.Graphics3D.PipelineMaterial, lightModelInstance: RatScratch.Pipeline.LightModelInstance, propertyInstance: RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance): RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
local PipelineMaterialInstance = Object()

PipelineMaterialInstance.ALPHA_MODE_OPAQUE = 0
PipelineMaterialInstance.ALPHA_MODE_BLEND = 1
PipelineMaterialInstance.ALPHA_MODE_MASK = 2

PipelineMaterialInstance.ALPHA_MODE = {
	opaque = PipelineMaterialInstance.ALPHA_MODE_OPAQUE,
	blend = PipelineMaterialInstance.ALPHA_MODE_BLEND,
	mask = PipelineMaterialInstance.ALPHA_MODE_MASK,
}

--- @param materialPipeline RatScratch.Pipeline.MaterialPipeline
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModelInstance RatScratch.Pipeline.LightModelInstance
--- @param propertyInstance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PipelineMaterialInstance:new(
	materialPipeline,
	material,
	lightModelInstance,
	propertyInstance
)
	assert(
		propertyInstance:getSchema():getName() == material:getName(),
		"property instance schema '%s' does not match material '%s'",
		propertyInstance:getSchema():getName(),
		material:getName()
	)

	self.materialPipeline = materialPipeline
	self.material = material
	self.propertyInstance = propertyInstance
	self.alphaMode = "opaque"

	self.propertyInstance:listen(
		PropertySchemaEvent.MODIFY,
		self._onPropertyModify,
		self
	)
	self.propertyInstance:listen(
		PropertySchemaEvent.FREE,
		self._onPropertyFree,
		self
	)

	self.eventSource = EventSource(self)

	self:setLightModelInstance(lightModelInstance)
end

PipelineMaterialInstance.listen, PipelineMaterialInstance.silence =
	EventSource.mixin("eventSource")

function PipelineMaterialInstance:getMaterial()
	return self.material
end

--- @return RatScratch.Pipeline.LightModel
function PipelineMaterialInstance:getLightModel()
	return self.lightModelInstance:getLightModel()
end

--- @return RatScratch.Pipeline.LightModelInstance
function PipelineMaterialInstance:getLightModelInstance()
	return self.lightModelInstance
end

--- @param lightModelInstance RatScratch.Pipeline.LightModelInstance
function PipelineMaterialInstance:setLightModelInstance(lightModelInstance)
	assert(
		self:_setsMatch(lightModelInstance),
		"material '%s' declared property set does not match light model instance's property set for light model '%s'",
		self.material:getName(),
		lightModelInstance:getLightModel():getName()
	)

	self.lightModelInstance = lightModelInstance

	self.eventSource:process(PipelineMaterialInstanceEvent.fromModify())
end

do
	--- @private
	--- @param lightModelInstance RatScratch.Pipeline.LightModelInstance
	--- @return boolean
	function PipelineMaterialInstance:_setsMatch(lightModelInstance)
		local lightModel = lightModelInstance:getLightModel()
		local visited = {}
		local currentMaterial = self.material

		while currentMaterial and not visited[currentMaterial] do
			visited[currentMaterial] = true

			for index = 1, currentMaterial:getPropertyCount() do
				if
					not lightModel:hasProperty(
						currentMaterial:getProperty(index)
					)
				then
					return false
				end
			end

			currentMaterial =
				self.materialPipeline:getParentMaterial(currentMaterial)
		end

		return true
	end
end

--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PipelineMaterialInstance:getPropertyInstance()
	return self.propertyInstance
end

--- @private
--- @param uniformKey string | integer
--- @return string
function PipelineMaterialInstance:_getUniformName(uniformKey)
	local uniform = self.material:getUniform(uniformKey)

	local name = uniform ~= nil and uniform:getName() or uniformKey
	assert(
		type(name) == "string"
			and self.propertyInstance:getSchema():getFormat():hasAttribute(name),
		"material '%s' has no uniform matching key %s",
		self.material:getName(),
		tostring(uniformKey)
	)

	return name
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PropertySchemaEvent
function PipelineMaterialInstance:_onPropertyModify(event)
	local uniform = self.material:getUniform(event:getName())
	if uniform ~= nil then
		self.eventSource:process(PipelineMaterialInstanceEvent.fromSet(uniform))
	end
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PropertySchemaEvent
function PipelineMaterialInstance:_onPropertyFree(event)
	self.propertyInstance:silence(
		PropertySchemaEvent.MODIFY,
		self._onPropertyModify,
		self
	)
	self.propertyInstance:silence(
		PropertySchemaEvent.FREE,
		self._onPropertyFree,
		self
	)
end

--- @param uniformKey string | integer
--- @return boolean
function PipelineMaterialInstance:hasUniformValue(uniformKey)
	local uniform = self.material:getUniform(uniformKey)

	local name = uniform ~= nil and uniform:getName() or uniformKey
	local format = self.propertyInstance:getSchema():getFormat()

	return format:hasAttribute(name)
end

--- @generic T
--- @param uniformKey string | integer
--- @param value? number[]
--- @return T ...
function PipelineMaterialInstance:getUniformValue(uniformKey, value)
	local name = self:_getUniformName(uniformKey)

	if value == nil then
		return self.propertyInstance:getUniform(name)
	end

	local result = self.propertyInstance:getUniform(name, value)
	return Table.unpack(result, 1, #result)
end

--- @param uniformKey string | integer
function PipelineMaterialInstance:unsetUniformValue(uniformKey)
	local uniform = self.material:getUniform(uniformKey)
	if uniform == nil then
		return
	end

	if uniform:getFormat() == "texture" then
		self.propertyInstance:setUniformByArguments(
			self:_getUniformName(uniformKey),
			TexturePipeline.MISSING_TEXTURE_INDEX
		)
		return
	end

	self:setUniformByValue(uniformKey, uniform:getDefaultValue())
end

--- @param uniformKey string | integer
--- @param value number[] | love.ImageData
function PipelineMaterialInstance:setUniformByValue(uniformKey, value)
	local name = self:_getUniformName(uniformKey)

	self.propertyInstance:setUniformByValue(name, value)
end

--- @param uniformKey string | integer
--- @param ... number | love.ImageData
function PipelineMaterialInstance:setUniformByArguments(uniformKey, ...)
	local name = self:_getUniformName(uniformKey)
	self.propertyInstance:setUniformByArguments(name, ...)
end

--- @param value RatScratch.Graphics.Graphics3D.MaterialAlphaMode
function PipelineMaterialInstance:setAlphaMode(value)
	if value == "mask" then
		assert(
			self.materialPipeline:getResolvedMaskMaterial(self.material),
			"%s has no mask shader source (own or inherited)",
			self.material:getName()
		)
	end

	self.alphaMode = value

	self.eventSource:process(PipelineMaterialInstanceEvent.fromModify())
end

function PipelineMaterialInstance:getAlphaMode()
	return self.alphaMode
end

return PipelineMaterialInstance
