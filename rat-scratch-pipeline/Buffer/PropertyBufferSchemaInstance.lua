local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local EventSource = require("rat-scratch-common").EventSource
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PropertySchemaEvent =
	require("rat-scratch-pipeline.Buffer.PropertySchemaEvent")
local TexturePipeline = require("rat-scratch-pipeline.TexturePipeline")

--- @class RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance : RatScratch.Common.BaseObject
--- @field private schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @field private registry RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry?
--- @field private values number[]
--- @field private pendingValues number[]
--- @field private data love.ByteData
--- @field private isDirty boolean
--- @field private eventSource RatScratch.Common.EventSource
--- @overload fun(schema: RatScratch.Pipeline.Buffer.PropertyBufferSchema, registry?: RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry): RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
local PropertyBufferSchemaInstance = Object()

--- @param schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @param registry RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry?
function PropertyBufferSchemaInstance:new(schema, registry)
	self.schema = schema
	self.registry = registry

	local format = schema:getFormat()
	self.values = Table.new(format:getComponentCount(), 0)
	self.pendingValues = Table.new(format:getComponentCount(), 0)
	self.data = love.data.newByteData(format:getStride())

	self.eventSource = EventSource(self)

	BufferFormat.copyFromByteDataToFlatTable(
		format,
		0,
		1,
		1,
		schema:getDefaultData(),
		self.values
	)

	self.isDirty = false
	self:_flush()
end

PropertyBufferSchemaInstance.listen, PropertyBufferSchemaInstance.silence =
	EventSource.mixin("eventSource")

--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchema
function PropertyBufferSchemaInstance:getSchema()
	return self.schema
end

--- @param name string
--- @param value number[]|love.ImageData
function PropertyBufferSchemaInstance:setUniformByValue(name, value)
	local format = self.schema:getFormat()
	local count = format:getCountOffset(name)
	local pendingValues = self.pendingValues

	if self.schema:getIsTexture(name) == true then
		pendingValues[1] = self.registry
			:getPipelines()
			:get(TexturePipeline)
			:getTextureIndex(value) - 1
	else
		for componentIndex = 1, count do
			pendingValues[componentIndex] = value[componentIndex] or 0
		end
	end

	self:_updateUniform(name)
end

--- @param name string
--- @param ... number | love.ImageData
function PropertyBufferSchemaInstance:setUniformByArguments(name, ...)
	local format = self.schema:getFormat()
	local count = format:getCountOffset(name)
	local components = self.pendingValues

	for componentIndex = 1, count do
		components[componentIndex] = select(componentIndex, ...) or 0
	end

	self:_updateUniform(name)
end

--- @private
--- @param name string
function PropertyBufferSchemaInstance:_updateUniform(name)
	local format = self.schema:getFormat()
	local count, offset = format:getCountOffset(name)
	local values = self.values
	local pendingValues = self.pendingValues

	local isDirty = false
	for componentIndex = 1, count do
		if
			values[offset + componentIndex - 1] ~= pendingValues[componentIndex]
		then
			isDirty = true
			break
		end
	end

	if not isDirty then
		return
	end

	Table.transfer(values, pendingValues, count, offset, 1)
	self.isDirty = true

	self.eventSource:process(PropertySchemaEvent.fromModify(name))
end

--- @param name string | integer
--- @return number ...
--- @overload fun(self: RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance, name: string | integer, result: (number | love.ImageData)[]): (number | love.ImageData)[]
function PropertyBufferSchemaInstance:getUniform(name, result)
	local format = self.schema:getFormat()
	local count = format:getCountOffset(name)

	if count == 1 then
		--- @type number | love.ImageData
		local value = format:getValue(self.values, name)

		if self.schema:getIsTexture(name) then
			value = self.registry
				:getPipelines()
				:get(TexturePipeline)
				:getTextureByIndex(value + 1)
		end

		if not result then
			return value
		end

		result[1] = value
		return value
	end

	if not result then
		return format:getValue(self.values, name)
	end

	Table.clear(result)
	Table.append(result, format:getValue(self.values, name))

	return result
end

--- @private
function PropertyBufferSchemaInstance:_flush()
	BufferFormat.copyFromFlatTableToByteData(
		self.schema:getFormat(),
		1,
		0,
		1,
		self.values,
		self.data
	)

	self.isDirty = false
end

--- @return love.ByteData
function PropertyBufferSchemaInstance:getData()
	if self.isDirty then
		self:_flush()
	end

	return self.data
end

function PropertyBufferSchemaInstance:free()
	self.eventSource:process(PropertySchemaEvent.fromFree())
end

return PropertyBufferSchemaInstance
