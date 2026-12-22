local PATH = ...
local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local assert = require("rat-scratch-common").Debug.assert
local RatScratchModule = require("lib.rat-scratch-module")
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local ShaderPreprocessor = require("rat-scratch-graphics").ShaderPreprocessor
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PipelineBuffer = require("rat-scratch-pipeline.Buffer.PipelineBuffer")
local PropertyBufferSchema =
	require("rat-scratch-pipeline.Buffer.PropertyBufferSchema")
local PropertyBufferSchemaInstance =
	require("rat-scratch-pipeline.Buffer.PropertyBufferSchemaInstance")
local PropertySchemaEvent =
	require("rat-scratch-pipeline.Buffer.PropertySchemaEvent")
local ShaderFragmentResourceType =
	require("rat-scratch-pipeline.ShaderFragmentResourceType")

--- @alias RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariableField {
---   name: string,
---   type: string,
---   componentOffset: number,
---   componentCount: integer,
---   isFloat: boolean,
---   isSigned: boolean,
---   isMatrix: boolean,
--- }

--- @alias RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariable {
---   name: string,
---   id: integer,
---   offset: integer,
---   fields: RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariableField[],
--- }

--- @alias RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariables {
---   category: string,
---   schemas: RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariable[],
--- }

--- @class RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry : RatScratch.Common.BaseObject
--- @field private category string
--- @field private pipelines RatScratch.Pipeline.Pipelines
--- @field private schemas RatScratch.Pipeline.Buffer.PropertyBufferSchema[]
--- @field private schemasByName table<string, RatScratch.Pipeline.Buffer.PropertyBufferSchema>
--- @field private schemaIndexes table<RatScratch.Pipeline.Buffer.PropertyBufferSchema, integer>
--- @field private instances table<RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance, true>
--- @field private instancesByIndex RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance[]
--- @field private dirtyInstancesByIndex RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance[]
--- @field private dirtyInstances table<RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance, boolean>
--- @field private isDirty boolean
--- @field private uniformsBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance>
--- @field private schemaVirtualShaders table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @overload fun(category: string, pipelines: RatScratch.Pipeline.Pipelines): RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry
local PropertyBufferSchemaRegistry = Object()

PropertyBufferSchemaRegistry.UNIFORMS_FORMAT = {
	{ location = 0, name = "value", format = "uint32" },
}

PropertyBufferSchemaRegistry.BUFFER_TEMPLATE_FILENAME =
	"@Pipeline/Base/PropertySchema/Buffer.template.glsl"

PropertyBufferSchemaRegistry.SCHEMA_TEMPLATE_FILENAME =
	"@Pipeline/Base/PropertySchema/Property.template.glsl"

PropertyBufferSchemaRegistry.SCHEMAS_TEMPLATE_FILENAME =
	"@Pipeline/Base/PropertySchema/Properties.template.glsl"

PropertyBufferSchemaRegistry.DEFAULT_UNFIORMS_COUNT = 16 * 1024

--- @param category string
--- @param pipelines RatScratch.Pipeline.Pipelines
function PropertyBufferSchemaRegistry:new(category, pipelines)
	local categoryName = tostring(category)
	assert(
		type(category) == "string" and #category > 0,
		"category must be a non-empty string, got %s",
		categoryName
	)

	self.category = category
	self.pipelines = pipelines

	self.schemas = {}
	self.schemasByName = {}
	self.schemaIndexes = {}
	self.instances = {}
	self.instancesByIndex = {}
	self.dirtyInstancesByIndex = {}
	self.dirtyInstances = {}
	self.isDirty = false

	self.uniformsBuffer = PipelineBuffer(
		PropertyBufferSchemaRegistry.UNIFORMS_FORMAT,
		{ shaderstorage = true },
		PropertyBufferSchemaRegistry.DEFAULT_UNFIORMS_COUNT
	)

	self.schemaVirtualShaders = {}
end

--- @param definition table
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchema
function PropertyBufferSchemaRegistry:registerSchema(definition)
	assert(
		type(definition) == "table",
		"definition must be a table, got %s",
		type(definition)
	)
	assert(
		self.schemasByName[definition.name] == nil,
		"thing '%s' is already registered in category '%s'",
		definition.name,
		self.category
	)

	local parent
	if definition.extends ~= nil then
		parent = self.schemasByName[definition.extends]
		assert(
			parent ~= nil,
			"thing '%s' extends '%s' but '%s' is not registered (register parents first)",
			definition.name,
			definition.extends,
			definition.extends
		)

		local visited = {}
		local current = parent
		while current ~= nil do
			assert(
				visited[current:getName()] == nil,
				"extends chain of thing '%s' has a cycle at '%s'",
				definition.name,
				current:getName()
			)
			visited[current:getName()] = true

			local nextName = current:getParentName()
			current = nextName ~= nil and self.schemasByName[nextName] or nil
		end
	end

	local schema = PropertyBufferSchema.fromDefinition(definition, parent)

	table.insert(self.schemas, schema)
	self.schemaIndexes[schema] = #self.schemas
	self.schemasByName[schema:getName()] = schema

	self.isDirty = true

	return schema
end

--- @param schemaName string
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PropertyBufferSchemaRegistry:newInstance(schemaName)
	local schema = self.schemasByName[schemaName]
	local schemaKey = tostring(schemaName)
	assert(
		schema ~= nil,
		"category '%s' has no thing named '%s'",
		self.category,
		schemaKey
	)

	local instance = PropertyBufferSchemaInstance(schema, self)

	instance:listen(PropertySchemaEvent.MODIFY, self._onInstanceModify, self)
	self.instances[instance] = true

	self.uniformsBuffer:registerOrResize(
		instance,
		schema:getFormat():getComponentCount()
	)
	self:_markInstanceDirty(instance)

	table.insert(self.instancesByIndex, instance)
	return instance
end

--- @param instance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PropertyBufferSchemaRegistry:removeInstance(instance)
	assert(
		self.instances[instance],
		"instance is not registered with category '%s'",
		self.category
	)

	instance:silence(PropertySchemaEvent.MODIFY, self._onInstanceModify, self)

	self:_clearInstanceDirty(instance)

	self.uniformsBuffer:unregister(instance)

	self.instances[instance] = nil
	Table.remove(self.instancesByIndex, instance)

	instance:free()
end

--- @param instance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
--- @return integer, integer
function PropertyBufferSchemaRegistry:getIndexCount(instance)
	return self.uniformsBuffer:getIndexCount(instance)
end

--- @return RatScratch.Pipeline.Pipelines
function PropertyBufferSchemaRegistry:getPipelines()
	return self.pipelines
end

--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return integer
function PropertyBufferSchemaRegistry:getSchemaIndex(schema)
	schema = self.schemasByName[schema] or schema
	--- @cast schema RatScratch.Pipeline.Buffer.PropertyBufferSchema

	local index = self.schemaIndexes[schema]
	assert(
		index ~= nil,
		"schema '%s' is not registered with category '%s'",
		schema and schema:getName() or "<nil>",
		self.category
	)
	return index
end

--- @param name string
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchema?
function PropertyBufferSchemaRegistry:getSchemaByName(name)
	return self.schemasByName[name]
end

--- @return integer
function PropertyBufferSchemaRegistry:getSchemaCount()
	return #self.schemas
end

--- @param index integer
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchema
function PropertyBufferSchemaRegistry:getSchema(index)
	return self.schemas[index]
end

--- @return string
function PropertyBufferSchemaRegistry:getCategory()
	return self.category
end

--- @return RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance>
function PropertyBufferSchemaRegistry:getUniformsBuffer()
	return self.uniformsBuffer
end

--- @private
function PropertyBufferSchemaRegistry:_refreshSchemas()
	local options = self:_getPreprocessOptions()

	local resource = ResourceLoader.load(ShaderFragmentResourceType, {
		filename = PropertyBufferSchemaRegistry.SCHEMAS_TEMPLATE_FILENAME,
		options = options,
	})

	self.schemaVirtualShaders = {
		[("generated:/PropertySchemas/%s.common.glsl"):format(self.category)] = resource,
	}
end

--- @param virtualShaders table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return boolean
function PropertyBufferSchemaRegistry:mergeVirtualShaders(virtualShaders)
	for _, shaderFragmentResource in pairs(self.schemaVirtualShaders) do
		if not shaderFragmentResource:getIsReady() then
			return false
		end
	end

	ShaderPreprocessor.mergeVirtualShaders(
		virtualShaders,
		self.schemaVirtualShaders
	)

	return true
end

--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @return boolean
function PropertyBufferSchemaRegistry:mergeVirtualPaths(virtualPaths)
	for _, shaderFragmentResource in pairs(self.schemaVirtualShaders) do
		if not shaderFragmentResource:getIsReady() then
			return false
		end
	end

	local entries = {}
	for filename, shaderFragmentResource in pairs(self.schemaVirtualShaders) do
		entries[filename] = {
			source = shaderFragmentResource:get().source,
			dependencies = ResourceLoader.getDependencies(
				shaderFragmentResource:getID()
			) or {},
		}
	end

	ShaderPreprocessor.mergeVirtualShaders(virtualPaths, entries)

	return true
end

--- @private
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariables
function PropertyBufferSchemaRegistry:_generateSchemaShaderVariables()
	local schemas = {}

	for _, schema in ipairs(self.schemas) do
		local format = schema:getFormat()

		local fields = {}
		for _, attribute in ipairs(format:getFormat()) do
			local name = attribute.name
			local scalarType = format:getScalarType(name)
			table.insert(fields, {
				name = name,
				type = format:getShaderType(name),
				componentOffset = format:getByteOffset(name) / 4,
				componentCount = format:getCountOffset(name),
				isFloat = scalarType == "float",
				isSigned = scalarType == "int32",
				isMatrix = BufferFormat.isFormatMatrix(attribute.format),
			})
		end

		table.insert(schemas, {
			name = schema:getName(),
			id = self.schemaIndexes[schema] - 1,
			offset = schema:getOffset(),
			fields = fields,
		})
	end

	return {
		category = self.category,
		schemas = schemas,
	}
end

--- @private
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function PropertyBufferSchemaRegistry:_getPreprocessOptions()
	return {
		rootPath = ("%s/Shaders"):format(
			RatScratchModule.getSelfPath("rat-scratch-graphics")
		),
		rootPaths = {
			Pipeline = ("%s/Shaders"):format(
				RatScratchModule.getSelfPath(PATH)
			),
			Generated = "generated:/",
		},
		variables = self:_generateSchemaShaderVariables(),
		dependencies = true,
	}
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PropertySchemaEvent
--- @param instance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PropertyBufferSchemaRegistry:_onInstanceModify(event, instance)
	if self.instances[instance] == nil then
		return
	end

	self:_markInstanceDirty(instance)
end

--- @private
--- @param instance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PropertyBufferSchemaRegistry:_markInstanceDirty(instance)
	if self.dirtyInstances[instance] then
		return
	end

	self.dirtyInstances[instance] = true
	table.insert(self.dirtyInstancesByIndex, instance)
end

--- @private
--- @param instance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PropertyBufferSchemaRegistry:_clearInstanceDirty(instance)
	if not self.dirtyInstances[instance] then
		return
	end

	self.dirtyInstances[instance] = nil
	Table.remove(self.dirtyInstancesByIndex, instance)
end

--- @private
--- @param instance RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance
function PropertyBufferSchemaRegistry:_refreshInstance(instance)
	self.uniformsBuffer:copyData(instance, instance:getBytes())
end

--- @private
function PropertyBufferSchemaRegistry:_refreshInstances()
	self.uniformsBuffer:compact()

	for index = 1, #self.dirtyInstancesByIndex do
		self:_refreshInstance(self.dirtyInstancesByIndex[index])
	end

	Table.clear(self.dirtyInstancesByIndex)
	Table.clear(self.dirtyInstances)

	self.uniformsBuffer:flush()
end

function PropertyBufferSchemaRegistry:update()
	if self.isDirty then
		self:_refreshSchemas()
		self.isDirty = false
	end

	if next(self.dirtyInstances) ~= nil then
		self:_refreshInstances()
	end
end

return PropertyBufferSchemaRegistry
