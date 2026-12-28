local PATH = ...
local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local assert = require("rat-scratch-common").Debug.assert
local RatScratchModule = require("lib.rat-scratch-module")
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local ResourceEvent = require("rat-scratch-resource").ResourceEvent
local ShaderPreprocessor = require("rat-scratch-graphics").ShaderPreprocessor
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PipelineBuffer = require("rat-scratch-pipeline.Buffer.PipelineBuffer")
local Text = require("rat-scratch-common").Text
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
---   schema: RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariable,
---   path: { parent?: string },
--- }

--- @alias RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemasShaderVariables {
---   paths: string[],
--- }

--- @class RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.Build
--- @field isActive boolean
--- @field needsAdvance boolean
--- @field phase "idle" | "buffer" | "schemas" | "root" | "done"
--- @field resources table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @field bufferResource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>?
--- @field pending table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @field pendingResources table<RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>, boolean>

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
--- @field private needsRebuild boolean
--- @field private uniformsBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Buffer.PropertyBufferSchemaInstance>
--- @field private schemaVirtualShaders table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @field private bufferResource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>?
--- @field private parentToChildren table<string, table<string, true>>
--- @field private rootSchemas table<string, true>
--- @field private build RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.Build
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

PropertyBufferSchemaRegistry.DEFAULT_UNIFORMS_COUNT = 16 * 1024

PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_NAMESPACE = "builtin::"
PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_DEFAULT_NAME = "builtin::default"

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

	self.uniformsBuffer = PipelineBuffer(
		PropertyBufferSchemaRegistry.UNIFORMS_FORMAT,
		{ shaderstorage = true },
		PropertyBufferSchemaRegistry.DEFAULT_UNIFORMS_COUNT
	)

	self.schemaVirtualShaders = {}
	self.bufferResource = nil

	self.parentToChildren = {}
	self.rootSchemas = {}

	self.needsRebuild = false
	self.build = {
		isActive = false,
		needsAdvance = false,
		phase = "idle",
		resources = {},
		bufferResource = nil,
		pending = {},
		pendingResources = {},
	}
end

--- @param definition RatScratch.Pipeline.Buffer.PropertyBufferSchemaDefinition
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
	local extends = definition.extends

	if
		extends ~= nil
		and extends
			~= PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_DEFAULT_NAME
	then
		assert(
			not Text.startsWith(
				extends,
				PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_NAMESPACE
			),
			"unknown builtin material '%s'",
			extends
		)

		parent = self.schemasByName[extends]
		assert(
			parent ~= nil,
			"thing '%s' extends '%s' but '%s' is not registered (register parents first)",
			definition.name,
			extends,
			extends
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

	local parentName = schema:getParentName()
	if parentName ~= nil then
		local children = self.parentToChildren[parentName]

		if children == nil then
			children = {}
			self.parentToChildren[parentName] = children
		end

		children[schema:getName()] = true
	else
		self.rootSchemas[schema:getName()] = true
	end

	self.needsRebuild = true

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

--- @private
--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchema
function PropertyBufferSchemaRegistry:_getRegisteredSchema(schema)
	schema = self.schemasByName[schema] or schema
	--- @cast schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
	if self.schemaIndexes[schema] == nil then
		local name = type(schema) == "table" and schema:getName()
			or tostring(schema)
		assert(
			false,
			"schema '%s' is not registered with category '%s'",
			name,
			self.category
		)
	end
	return schema
end

--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return integer
function PropertyBufferSchemaRegistry:getSchemaIndex(schema)
	schema = self:_getRegisteredSchema(schema)

	return self.schemaIndexes[schema]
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

--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function PropertyBufferSchemaRegistry:getSchemaVirtualShaders(schema)
	schema = self:_getRegisteredSchema(schema)

	local virtualPath = self:_getSchemaVirtualPath(schema)
	local resource = self.schemaVirtualShaders[virtualPath]
	assert(
		resource ~= nil,
		"thing '%s' has no generated shader resource in category '%s'",
		schema:getName(),
		self.category
	)

	return { [virtualPath] = resource }
end

--- @private
--- @param schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return string
function PropertyBufferSchemaRegistry:_getSchemaGeneratedFilename(schema)
	return ("PropertySchemas/%s/%s.common.glsl"):format(
		self.category,
		schema:getName()
	)
end

--- @private
--- @param schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return string
function PropertyBufferSchemaRegistry:_getSchemaVirtualPath(schema)
	local name = schema:getName()
	assert(
		name:match("[/\\:]") == nil,
		"thing '%s' name must not contain path separators",
		name
	)
	return ("generated:/%s"):format(self:_getSchemaGeneratedFilename(schema))
end

--- @private
--- @return string
function PropertyBufferSchemaRegistry:_getBufferVirtualPath()
	return ("generated:/PropertySchemas/%sBuffer.common.glsl"):format(
		self.category
	)
end

--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return string
function PropertyBufferSchemaRegistry:getSchemaIncludePath(schema)
	schema = self:_getRegisteredSchema(schema)

	return ("@Generated/%s"):format(self:_getSchemaGeneratedFilename(schema))
end

--- @private
--- @return string
function PropertyBufferSchemaRegistry:_getRootVirtualPath()
	return ("generated:/PropertySchemas/%s.common.glsl"):format(self.category)
end

--- @private
--- @param schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
function PropertyBufferSchemaRegistry:_loadSchema(schema)
	local build = self.build
	local bufferResource = build.bufferResource

	local virtualPathSources = {
		[self:_getBufferVirtualPath()] = {
			source = bufferResource:get().source,
			dependencies = ResourceLoader.getDependencies(
				bufferResource:getID()
			) or {},
		},
	}

	local parentName = schema:getParentName()
	if parentName ~= nil then
		local parentSchema = self.schemasByName[parentName]
		local parentVirtualPath = self:_getSchemaVirtualPath(parentSchema)
		local parentResource = build.resources[parentVirtualPath]

		virtualPathSources[parentVirtualPath] = {
			source = parentResource:get().source,
			dependencies = ResourceLoader.getDependencies(
				parentResource:getID()
			) or {},
		}
	end

	local resource = ResourceLoader.load(ShaderFragmentResourceType, {
		filename = PropertyBufferSchemaRegistry.SCHEMA_TEMPLATE_FILENAME,
		options = self:_getPreprocessOptions(
			self:_generateSchemaShaderVariables(schema),
			virtualPathSources
		),
	})

	build.resources[self:_getSchemaVirtualPath(schema)] = resource
	self:_listenSchemaResource(resource)
	build.pending[schema:getName()] = resource
	build.pendingResources[resource] = true
	build.needsAdvance = true
end

--- @private
function PropertyBufferSchemaRegistry:_finishLoad()
	local build = self.build
	local virtualPathSources = {}

	for _, schema in ipairs(self.schemas) do
		local virtualPath = self:_getSchemaVirtualPath(schema)
		local resource = build.resources[virtualPath]

		virtualPathSources[virtualPath] = {
			source = resource:get().source,
			dependencies = ResourceLoader.getDependencies(resource:getID())
				or {},
		}
	end

	local resource = ResourceLoader.load(ShaderFragmentResourceType, {
		filename = PropertyBufferSchemaRegistry.SCHEMAS_TEMPLATE_FILENAME,
		options = self:_getPreprocessOptions(
			self:_generateSchemaPathsShaderVariables(),
			virtualPathSources
		),
	})

	build.resources[self:_getRootVirtualPath()] = resource
	self:_listenSchemaResource(resource)
	build.pending[self:_getRootVirtualPath()] = resource
	build.pendingResources[resource] = true
	build.needsAdvance = true
end

--- @private
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function PropertyBufferSchemaRegistry:_listenSchemaResource(resource)
	resource:listen(ResourceEvent.MODIFY, self._onSchemaResourceEvent, self)
	resource:listen(ResourceEvent.RELEASE, self._onSchemaResourceEvent, self)
end

--- @private
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function PropertyBufferSchemaRegistry:_silenceSchemaResource(resource)
	resource:silence(ResourceEvent.MODIFY, self._onSchemaResourceEvent, self)
	resource:silence(ResourceEvent.RELEASE, self._onSchemaResourceEvent, self)
end

--- @private
function PropertyBufferSchemaRegistry:_silenceSchemaResources()
	for _, resource in pairs(self.schemaVirtualShaders) do
		self:_silenceSchemaResource(resource)
	end

	if self.bufferResource ~= nil then
		self:_silenceSchemaResource(self.bufferResource)
	end

	local build = self.build
	for _, resource in pairs(build.resources) do
		self:_silenceSchemaResource(resource)
	end

	if build.bufferResource ~= nil then
		self:_silenceSchemaResource(build.bufferResource)
	end
end

--- @private
function PropertyBufferSchemaRegistry:_beginBuild()
	self:_silenceSchemaResources()
	Table.clear(self.schemaVirtualShaders)
	self.bufferResource = nil

	local build = self.build
	Table.clear(build.resources)
	Table.clear(build.pending)
	Table.clear(build.pendingResources)
	build.bufferResource = nil
	build.isActive = true
	build.needsAdvance = true
	build.phase = "buffer"
	self.needsRebuild = false

	local resource = ResourceLoader.load(ShaderFragmentResourceType, {
		filename = PropertyBufferSchemaRegistry.BUFFER_TEMPLATE_FILENAME,
		options = self:_getPreprocessOptions({ category = self.category }),
	})

	build.bufferResource = resource
	self:_listenSchemaResource(resource)
	build.pending[self:_getBufferVirtualPath()] = resource
	build.pendingResources[resource] = true
end

--- @private
--- @param key string
function PropertyBufferSchemaRegistry:_loadNextSchemas(key)
	if key == self:_getBufferVirtualPath() then
		for schemaName in pairs(self.rootSchemas) do
			self:_loadSchema(self.schemasByName[schemaName])
		end
	else
		local children = self.parentToChildren[key]

		if children ~= nil then
			for childName in pairs(children) do
				self:_loadSchema(self.schemasByName[childName])
			end
		end
	end
end

--- @private
function PropertyBufferSchemaRegistry:_publishBuild()
	local build = self.build

	self.schemaVirtualShaders, build.resources =
		build.resources, self.schemaVirtualShaders

	Table.clear(build.resources)
	Table.clear(build.pending)
	Table.clear(build.pendingResources)

	self.bufferResource = build.bufferResource

	build.bufferResource = nil
	build.phase = "idle"
	build.isActive = false
end

do
	local _pendingSchemaKeys = {}

	--- @private
	function PropertyBufferSchemaRegistry:_advanceBuild()
		local build = self.build
		build.needsAdvance = false

		while true do
			local progressed = false

			Table.clear(_pendingSchemaKeys)
			for key in pairs(build.pending) do
				table.insert(_pendingSchemaKeys, key)
			end

			for _, key in ipairs(_pendingSchemaKeys) do
				local resource = build.pending[key]
				if resource and resource:getIsReady() then
					build.pending[key] = nil
					build.pendingResources[resource] = nil
					progressed = true

					if build.phase == "buffer" then
						build.phase = "schemas"
						self:_loadNextSchemas(key)
					elseif build.phase == "schemas" then
						self:_loadNextSchemas(key)
					elseif build.phase == "root" then
						build.phase = "done"
					end
				end
			end

			if build.phase == "schemas" and next(build.pending) == nil then
				build.phase = "root"
				self:_finishLoad()
				progressed = true
			end

			if build.phase == "done" or not progressed then
				break
			end
		end

		if build.phase == "done" and not self.needsRebuild then
			self:_publishBuild()
		end
	end
end

--- @private
--- @param event RatScratch.Resource.ResourceEvent
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function PropertyBufferSchemaRegistry:_onSchemaResourceEvent(event, resource)
	local build = self.build

	if build.isActive and build.pendingResources[resource] then
		build.needsAdvance = true
		return
	end

	self.needsRebuild = true
end

--- @private
--- @return boolean
function PropertyBufferSchemaRegistry:_getIsPublishedReady()
	if next(self.schemaVirtualShaders) == nil then
		return false
	end

	for _, resource in pairs(self.schemaVirtualShaders) do
		if not resource:getIsReady() then
			return false
		end
	end

	return true
end

--- @return boolean
function PropertyBufferSchemaRegistry:getIsPending()
	return self.needsRebuild
		or self.build.isActive
		or not self:_getIsPublishedReady()
end

--- @param virtualShaders table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema?
--- @return boolean
function PropertyBufferSchemaRegistry:mergeVirtualShaders(
	virtualShaders,
	schema
)
	if self:getIsPending() then
		return false
	end

	local schemaVirtualShaders = schema ~= nil
			and self:getSchemaVirtualShaders(schema)
		or self.schemaVirtualShaders

	ShaderPreprocessor.mergeVirtualShaders(virtualShaders, schemaVirtualShaders)

	return true
end

--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param schema string | RatScratch.Pipeline.Buffer.PropertyBufferSchema?
--- @return boolean
function PropertyBufferSchemaRegistry:mergeVirtualPaths(virtualPaths, schema)
	if self:getIsPending() then
		return false
	end

	local schemaVirtualShaders = schema ~= nil
			and self:getSchemaVirtualShaders(schema)
		or self.schemaVirtualShaders

	local virtualPathSources = {}
	for filename, shaderFragmentResource in pairs(schemaVirtualShaders) do
		virtualPathSources[filename] = {
			source = shaderFragmentResource:get().source,
			dependencies = ResourceLoader.getDependencies(
				shaderFragmentResource:getID()
			) or {},
		}
	end

	ShaderPreprocessor.mergeVirtualShaders(virtualPaths, virtualPathSources)

	return true
end

--- @private
--- @param schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariable
function PropertyBufferSchemaRegistry:_generateSchemaShaderVariable(schema)
	local format = schema:getFormat()

	local fields = {}
	for _, attribute in ipairs(format:getFormat()) do
		local name = attribute.name
		local scalarType = format:getScalarType(name)
		local scalarByteSize = BufferFormat.getScalarSize(scalarType)
		table.insert(fields, {
			name = name,
			type = format:getShaderType(name),
			componentOffset = format:getByteOffset(name) / scalarByteSize,
			componentCount = format:getCountOffset(name),
			isFloat = scalarType == "float",
			isSigned = scalarType == "int32",
			isMatrix = BufferFormat.isFormatMatrix(attribute.format),
		})
	end

	return {
		name = schema:getName(),
		id = self.schemaIndexes[schema] - 1,
		offset = schema:getOffset(),
		fields = fields,
	}
end

--- @private
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemasShaderVariables
function PropertyBufferSchemaRegistry:_generateSchemaPathsShaderVariables()
	local paths = {}

	for _, schema in ipairs(self.schemas) do
		table.insert(
			paths,
			("@Generated/%s"):format(self:_getSchemaGeneratedFilename(schema))
		)
	end

	return { paths = paths }
end

--- @private
--- @param schema RatScratch.Pipeline.Buffer.PropertyBufferSchema
--- @return RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry.SchemaShaderVariables
function PropertyBufferSchemaRegistry:_generateSchemaShaderVariables(schema)
	local parentName = schema:getParentName()

	return {
		category = self.category,
		schema = self:_generateSchemaShaderVariable(schema),
		path = {
			parent = parentName ~= nil
					and ("@Generated/PropertySchemas/%s/%s.common.glsl"):format(
						self.category,
						parentName
					)
				or nil,
		},
	}
end

--- @private
--- @param variables table
--- @param virtualPathSources table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function PropertyBufferSchemaRegistry:_getPreprocessOptions(
	variables,
	virtualPathSources
)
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
		virtualPaths = virtualPathSources or false,
		variables = variables,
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
--- @return boolean
function PropertyBufferSchemaRegistry:_refreshInstances()
	local relocated = self.uniformsBuffer:compact()

	for index = 1, #self.dirtyInstancesByIndex do
		self:_refreshInstance(self.dirtyInstancesByIndex[index])
	end

	Table.clear(self.dirtyInstancesByIndex)
	Table.clear(self.dirtyInstances)

	self.uniformsBuffer:flush()

	return relocated
end

--- @return boolean
function PropertyBufferSchemaRegistry:update()
	if self.needsRebuild then
		self:_beginBuild()
	end

	if self.build.isActive and self.build.needsAdvance then
		self:_advanceBuild()
	end

	if next(self.dirtyInstances) ~= nil then
		return self:_refreshInstances()
	end

	return false
end

return PropertyBufferSchemaRegistry
