local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local assert = require("rat-scratch-common").Debug.assert
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local TexturePipeline = require("rat-scratch-pipeline.TexturePipeline")

--- @class RatScratch.Pipeline.Buffer.PropertyBufferSchema : RatScratch.Common.BaseObject
--- @field private name string
--- @field private parentName? string
--- @field private format RatScratch.Graphics.Graphics3D.BufferFormat
--- @field private textures table<string, true>
--- @field private defaultBytes love.ByteData?
--- @overload fun(name: string, parentName?: string): RatScratch.Pipeline.Buffer.PropertyBufferSchema
local PropertyBufferSchema = Object()

PropertyBufferSchema.UNIFORM_SCALAR_BYTE_SIZE = 4

--- @private
PropertyBufferSchema._NIL_BUFFER_FORMAT = {
	{ location = 0, name = "value", format = "uint32" },
}

--- @private
PropertyBufferSchema._NIL_BUFFER_FORMAT_INSTANCE =
	BufferFormat(PropertyBufferSchema._NIL_BUFFER_FORMAT, true)

--- @private
PropertyBufferSchema._NIL_BUFFER_DEFAULT_BYTES = love.data.newByteData(
	PropertyBufferSchema._NIL_BUFFER_FORMAT_INSTANCE:getStride()
)

--- @param name string
--- @param parentName? string
function PropertyBufferSchema:new(name, parentName)
	self.name = name
	self.parentName = parentName
	self.offset = 0
	self.format = PropertyBufferSchema._NIL_BUFFER_FORMAT_INSTANCE
	self.textures = {}
	self.defaultBytes = PropertyBufferSchema._NIL_BUFFER_DEFAULT_BYTES
end

--- @return string
function PropertyBufferSchema:getName()
	return self.name
end

--- @return string?
function PropertyBufferSchema:getParentName()
	return self.parentName
end

function PropertyBufferSchema:getOffset()
	return self.offset
end

--- @return RatScratch.Graphics.Graphics3D.BufferFormat
function PropertyBufferSchema:getFormat()
	return self.format
end

--- @param key string | integer
function PropertyBufferSchema:getIsTexture(key)
	local name = self.format:getAttributeName(key)
	return self.textures[name] == true
end

--- @return love.ByteData
function PropertyBufferSchema:getDefaultBytes()
	return self.defaultBytes
end

--- @private
--- @param uniform RatScratch.Pipeline.Buffer.PropertyBufferSchemaDefinitionUniform
--- @param index integer
--- @param isDuplicate boolean
function PropertyBufferSchema._validateUniform(
	definition,
	uniform,
	index,
	isDuplicate
)
	assert(
		type(uniform) == "table",
		"thing '%s' uniform %d must be a table",
		definition.name,
		index
	)
	assert(
		type(uniform.name) == "string" and #uniform.name > 0,
		"thing '%s' uniform %d name must be a non-empty string",
		definition.name,
		index
	)
	assert(
		type(uniform.format) == "string",
		"thing '%s' uniform '%s' format must be a string, got %s",
		definition.name,
		uniform.name,
		type(uniform.format)
	)
	assert(
		not isDuplicate,
		"thing '%s' declares duplicate uniform name '%s'",
		definition.name,
		uniform.name
	)

	local isTexture = uniform.format == "texture"
	local bufferFormat = isTexture and "uint32" or uniform.format

	assert(
		BufferFormat.isValidAttributeFormat(bufferFormat),
		"thing '%s' uniform '%s' has unsupported format '%s'",
		definition.name,
		uniform.name,
		uniform.format
	)

	local scalar = BufferFormat.getFormatScalar(bufferFormat)
	assert(
		BufferFormat.getScalarSize(scalar)
			== PropertyBufferSchema.UNIFORM_SCALAR_BYTE_SIZE,
		"thing '%s' uniform '%s' format '%s' is not %d-byte-aligned",
		definition.name,
		uniform.name,
		uniform.format,
		PropertyBufferSchema.UNIFORM_SCALAR_BYTE_SIZE
	)

	local value = uniform.value
	if value == nil then
		return
	end

	assert(
		type(value) == "number" or type(value) == "table",
		"thing '%s' uniform '%s' (%s) value must be a number or a numeric array",
		definition.name,
		uniform.name,
		uniform.format
	)

	if type(value) ~= "table" then
		return
	end

	local componentCount = BufferFormat.getFormatComponentCount(bufferFormat)
	for componentIndex = 1, componentCount do
		local component = value[componentIndex]
		assert(
			component == nil or type(component) == "number",
			"thing '%s' uniform '%s' component %d must be a number",
			definition.name,
			uniform.name,
			componentIndex
		)
	end
end

--- @param definition RatScratch.Pipeline.Buffer.PropertyBufferSchemaDefinition
function PropertyBufferSchema._validateDefinition(definition)
	assert(
		type(definition) == "table",
		"definition must be a table, got %s",
		type(definition)
	)
	assert(
		type(definition.name) == "string" and #definition.name > 0,
		"definition name must be a non-empty string"
	)

	local parentName = definition.extends
	if parentName ~= nil then
		assert(
			type(parentName) == "string" and #parentName > 0,
			"thing '%s' extends (parent) must be a non-empty string or nil",
			definition.name
		)
	end

	local uniforms = definition.uniforms
	assert(
		type(uniforms) == "table",
		"thing '%s' uniforms must be a table, got %s",
		definition.name,
		type(uniforms)
	)

	local uniformNames = {}
	for index, uniform in ipairs(uniforms) do
		PropertyBufferSchema._validateUniform(
			definition,
			uniform,
			index,
			uniformNames[uniform.name] == true
		)
		uniformNames[uniform.name] = true
	end
end

--- @param definition RatScratch.Pipeline.Buffer.PropertyBufferSchemaDefinition
--- @param parentSchema RatScratch.Pipeline.Buffer.PropertyBufferSchema?
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchema
function PropertyBufferSchema.fromDefinition(definition, parentSchema)
	PropertyBufferSchema._validateDefinition(definition)

	local schema = PropertyBufferSchema(
		definition.name,
		parentSchema ~= nil and parentSchema:getName() or nil
	)
	local uniforms = definition.uniforms

	local attributes = {}
	local textures = {}
	local componentCount = 0

	if parentSchema ~= nil then
		local parentFormat = parentSchema:getFormat()
		for _, attribute in ipairs(parentFormat:getFormat()) do
			table.insert(attributes, {
				location = attribute.location,
				name = attribute.name,
				format = attribute.format,
			})
		end

		for name in pairs(parentSchema.textures) do
			textures[name] = true
		end

		componentCount = parentFormat:getComponentCount()
	end

	local attributeLocation = #attributes
	for _, uniform in ipairs(uniforms) do
		local name = uniform.name
		assert(
			parentSchema == nil
				or not parentSchema:getFormat():hasAttribute(name),
			"thing '%s' redeclares field '%s' already declared by an ancestor",
			schema.name,
			name
		)

		local isTexture = uniform.format == "texture"
		local bufferFormat = isTexture and "uint32" or uniform.format
		local uniformComponentCount =
			BufferFormat.getFormatComponentCount(bufferFormat)

		table.insert(attributes, {
			location = attributeLocation,
			name = name,
			format = bufferFormat,
		})

		if isTexture then
			textures[name] = true
		end

		attributeLocation = attributeLocation + 1
		componentCount = componentCount + uniformComponentCount
	end

	local format = BufferFormat(attributes, true)
	local indexCount = format:getComponentCount()
	assert(
		indexCount == componentCount,
		"thing '%s' component count mismatch (%d expected %d)",
		schema.name,
		indexCount,
		componentCount
	)
	assert(
		format:getStride()
			== indexCount * PropertyBufferSchema.UNIFORM_SCALAR_BYTE_SIZE,
		"thing '%s' packed stride must equal index count times %d",
		schema.name,
		PropertyBufferSchema.UNIFORM_SCALAR_BYTE_SIZE
	)

	local defaultValues = Table.new(indexCount, 0)
	if parentSchema ~= nil then
		BufferFormat.copyFromByteDataToFlatTable(
			parentSchema:getFormat(),
			0,
			1,
			1,
			parentSchema:getDefaultBytes(),
			defaultValues
		)
	end

	local parentComponentCount = parentSchema ~= nil
			and parentSchema:getFormat():getComponentCount()
		or 0
	local offset = parentComponentCount

	for _, uniform in ipairs(uniforms) do
		local isTexture = uniform.format == "texture"
		local bufferFormat = isTexture and "uint32" or uniform.format
		local uniformComponentCount =
			BufferFormat.getFormatComponentCount(bufferFormat)
		local isIntegerScalar = BufferFormat.isFormatScalarInteger(
			BufferFormat.getFormatScalar(bufferFormat)
		)

		local value = uniform.value
		for componentIndex = 1, uniformComponentCount do
			local component
			if isTexture then
				component = TexturePipeline.MISSING_TEXTURE_INDEX
			elseif value ~= nil then
				if type(value) == "number" then
					component = value
				else
					component = value[componentIndex]
				end

				if component ~= nil and isIntegerScalar then
					component = math.floor(component)
				end
			end

			defaultValues[offset + componentIndex] = component or 0
		end

		offset = offset + uniformComponentCount
	end

	schema.offset = parentComponentCount
	schema.format = format
	schema.textures = textures
	schema.defaultBytes = love.data.newByteData(format:getStride())
	BufferFormat.copyFromFlatTableToByteData(
		format,
		1,
		0,
		1,
		defaultValues,
		schema.defaultBytes
	)

	return schema
end

return PropertyBufferSchema
