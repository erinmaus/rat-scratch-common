local PATH = ...
local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Table = require("rat-scratch-common").Table
local GBufferConfig = require("rat-scratch-pipeline.GBufferConfig")
local IndexBufferInfo = require("rat-scratch-pipeline.IndexBufferInfo")
local MeshletFormat = require("rat-scratch-pipeline.MeshletFormat")
local PipelineMeshShaderConfig =
	require("rat-scratch-pipeline.PipelineMeshShaderConfig")
local RatScratchModule = require("lib.rat-scratch-module")
local ShaderPreprocessor = require("rat-scratch-graphics").ShaderPreprocessor
local LightModelProperties =
	require("rat-scratch-pipeline.LightModelProperties")
local VertexBufferInfo = require("rat-scratch-pipeline.VertexBufferInfo")
local json = require("lib.json")
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local ResourceLoader = require("rat-scratch-resource.ResourceLoader")
local ShaderFragmentResourceType =
	require("rat-scratch-pipeline.ShaderFragmentResourceType")

--- @class RatScratch.Pipeline.PipelineConfig.VertexAttribute
--- @field public name string
--- @field public field string
--- @field public buffer string
--- @field public type string
--- @field public inputType string
--- @field public inputScalar string
--- @field public componentStride integer
--- @field public unpack string
--- @field public role string
--- @field public count integer
--- @field public offset integer

--- @class RatScratch.Pipeline.PipelineConfig : RatScratch.Common.BaseObject
--- @overload fun(definition: RatScratch.Pipeline.PipelineDefinition): RatScratch.Pipeline.PipelineConfig
--- @field private vertexBuffers RatScratch.Pipeline.VertexBufferInfo[]
--- @field private vertexBufferByRole table<RatScratch.Pipeline.PipelineDefinitionVertexBufferRole, RatScratch.Pipeline.VertexBufferInfo[]>
--- @field private vertexBufferToRole table<RatScratch.Pipeline.VertexBufferInfo, RatScratch.Pipeline.PipelineDefinitionVertexBufferRole>
--- @field private indexFormat RatScratch.Pipeline.IndexBufferInfo
--- @field private meshletFormat RatScratch.Pipeline.MeshletFormat
--- @field private meshShader RatScratch.Pipeline.PipelineMeshShaderConfig?
--- @field private definition RatScratch.Pipeline.PipelineDefinition
--- @field private virtualShaders table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @field private vertexAttributes RatScratch.Pipeline.PipelineConfig.VertexAttribute[]?
--- @field private lightModelProperties RatScratch.Pipeline.LightModelProperties?
--- @field private gbuffer RatScratch.Pipeline.GBufferConfig
local PipelineConfig = Object()

PipelineConfig.VERTEX_BUFFER_ROLES = { "static", "skinned" }

--- @return RatScratch.Graphics.ShaderPreprocessOptions
function PipelineConfig.getDefaultShaderRoots()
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
	}
end

--- @param definition RatScratch.Pipeline.PipelineDefinition
function PipelineConfig:new(definition)
	local moduleVersion = RatScratchModule.getSelfVersion(PATH) or "???"
	assert(
		RatScratchModule.isCompatible(PATH, definition.pipeline.version),
		"pipeline config version %s might be incompatible with Rat Scratch Pipeline module version %s",
		definition.pipeline.version,
		moduleVersion
	)

	self.vertexBuffers = {}
	self.vertexBufferByRole = {}
	self.vertexBufferToRole = {}

	for _, vertexBuffer in ipairs(definition.mesh.vertexBuffers) do
		for _, otherVertexBuffer in ipairs(self.vertexBuffers) do
			for _, attribute in ipairs(vertexBuffer.format) do
				assert(
					not otherVertexBuffer
						:getInputFormat()
						:hasAttribute(attribute.role),
					"vertex attribute role %s already configured",
					attribute.role
				)
			end
		end

		local buffer = VertexBufferInfo(vertexBuffer)
		table.insert(self.vertexBuffers, buffer)

		local vertexBuffersByRole = self.vertexBufferByRole[vertexBuffer.role]
		if not vertexBuffersByRole then
			vertexBuffersByRole = {}
			self.vertexBufferByRole[vertexBuffer.role] = vertexBuffersByRole
		end

		table.insert(vertexBuffersByRole, buffer)

		self.vertexBufferToRole[buffer] = vertexBuffer.role
	end

	self.indexFormat = IndexBufferInfo(definition.mesh.indexBuffer)
	self.meshletFormat = MeshletFormat(definition.mesh.meshletFormat)

	if definition.shader then
		local attributesByRole = {}
		for role, vertexBuffersByRole in pairs(self.vertexBufferByRole) do
			local roleAttributes = {}
			for _, buffer in ipairs(vertexBuffersByRole) do
				local vertexFormat = buffer:getVertexFormat():getFormat()
				for _, attribute in ipairs(vertexFormat) do
					roleAttributes[attribute.name] = true
				end
			end
			attributesByRole[role] = roleAttributes
		end

		local staticAttributes = attributesByRole.static
		local skinnedAttributes = attributesByRole.skinned
		if staticAttributes and skinnedAttributes then
			for attribute in pairs(staticAttributes) do
				skinnedAttributes[attribute] = true
			end
		end

		self.meshShader =
			PipelineMeshShaderConfig(definition.shader, attributesByRole)
	end

	if definition.material then
		self.lightModelProperties =
			LightModelProperties.fromDefinition(definition.material)
		self.gbuffer = GBufferConfig(self)
	end

	self.virtualShaders = {
		["generated:/Pipeline/Vertex/Vertex.vert.glsl"] = self:_loadBaseVertexShader(),
	}

	self.definition = Table.deepClone(definition)
end

function PipelineConfig:getMeshletFormat()
	return self.meshletFormat
end

function PipelineConfig:getGBufferConfig()
	return self.gbuffer
end

--- @return RatScratch.Pipeline.LightModelProperties
function PipelineConfig:getLightModelProperties()
	return self.lightModelProperties
end

--- @return integer
function PipelineConfig:getVertexFormatCount()
	return #self.vertexBuffers
end

--- @param index integer
--- @return RatScratch.Pipeline.VertexBufferInfo
function PipelineConfig:getVertexFormat(index)
	return self.vertexBuffers[index]
end

--- @param role RatScratch.Pipeline.PipelineDefinitionVertexBufferRole
function PipelineConfig:getVertexFormatCountByRole(role)
	local buffers = self.vertexBufferByRole[role]
	return buffers and #buffers or 0
end

--- @param role RatScratch.Pipeline.PipelineDefinitionVertexBufferRole
--- @param index integer
--- @return RatScratch.Pipeline.VertexBufferInfo
function PipelineConfig:getVertexFormatByRole(role, index)
	local buffers = self.vertexBufferByRole[role]
	return buffers and buffers[index]
end

--- @return RatScratch.Pipeline.PipelineConfig.VertexAttribute[]
function PipelineConfig:_getVertexAttributes()
	if not self.vertexAttributes then
		self.vertexAttributes = {}

		for _, vertexBufferInfo in ipairs(self.vertexBuffers) do
			local vertexFormatInstance = vertexBufferInfo:getVertexFormat()
			local vertexFormat = vertexFormatInstance:getFormat()
			local inputFormatInstance = vertexBufferInfo:getInputFormat()
			local inputFormat = inputFormatInstance:getFormat()

			local role = self.vertexBufferToRole[vertexBufferInfo]
			for i, attribute in ipairs(vertexFormat) do
				local attributeInfo = {
					name = inputFormat[i].name,
					field = attribute.name,
					buffer = vertexBufferInfo:getBufferName(),
					type = vertexFormatInstance:getShaderType(attribute.name),
					inputType = inputFormatInstance:getShaderType(
						attribute.location
					),
					inputScalar = BufferFormat.getFormatShaderType(
						inputFormatInstance:getScalarType(attribute.location)
					),
					componentStride = inputFormatInstance:getComponentCount(),
					unpack = vertexBufferInfo:getUnpackTransform(
						inputFormat[i].name
					) or vertexFormatInstance:getShaderType(attribute.name),
					role = role,
				}

				attributeInfo.count, attributeInfo.offset =
					inputFormatInstance:getCountOffset(inputFormat[i].name)

				table.insert(self.vertexAttributes, attributeInfo)
			end
		end
	end

	return self.vertexAttributes
end

--- @return RatScratch.Pipeline.PipelineMeshShaderConfig
function PipelineConfig:getShader()
	return self.meshShader
end

--- @return RatScratch.Pipeline.IndexBufferInfo
function PipelineConfig:getIndexFormat()
	return self.indexFormat
end

--- @return RatScratch.Pipeline.PipelineDefinition
function PipelineConfig:serialize()
	local result = {
		pipeline = Table.deepClone(self.definition.pipeline),
		mesh = Table.deepClone(self.definition.mesh),
	}

	if self.definition.material then
		result.material = Table.deepClone(self.definition.material)
	end

	if self.definition.shader then
		result.shader = Table.deepClone(self.definition.shader)
	end

	return result
end

--- @param virtualShaders table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return boolean
function PipelineConfig:mergeVirtualShaders(virtualShaders)
	for _, shaderFragmentResource in pairs(self.virtualShaders) do
		if not shaderFragmentResource:getIsReady() then
			return false
		end
	end

	ShaderPreprocessor.mergeVirtualShaders(virtualShaders, self.virtualShaders)

	return true
end

--- @param other RatScratch.Pipeline.PipelineConfig
--- @return boolean
function PipelineConfig:isMatch(other)
	if
		self.definition.pipeline.version ~= other.definition.pipeline.version
	then
		return false
	end

	if
		self.meshletFormat:getTriangleCount()
		~= other.meshletFormat:getTriangleCount()
	then
		return false
	end

	if
		self.indexFormat:getBufferName() ~= other.indexFormat:getBufferName()
	then
		return false
	end

	if
		not self.indexFormat
			:getIndexFormat()
			:isMatch(other.indexFormat:getIndexFormat())
	then
		return false
	end

	if #self.vertexBuffers ~= #other.vertexBuffers then
		return false
	end

	for i = 1, #self.vertexBuffers do
		local selfVertexBuffer = self.vertexBuffers[i]
		local otherVertexBuffer = other.vertexBuffers[i]

		if
			selfVertexBuffer:getBufferName()
			~= otherVertexBuffer:getBufferName()
		then
			return false
		end

		local selfRole = self.vertexBufferToRole[selfVertexBuffer]
		local otherRole = other.vertexBufferToRole[otherVertexBuffer]
		if selfRole ~= otherRole then
			return false
		end

		if
			not (
				selfVertexBuffer
					:getInputFormat()
					:isMatch(otherVertexBuffer:getInputFormat())
				and selfVertexBuffer
					:getVertexFormat()
					:isMatch(otherVertexBuffer:getVertexFormat())
			)
		then
			return false
		end

		local format = selfVertexBuffer:getInputFormat()
		for _, attribute in ipairs(format) do
			local selfUnpackTransform =
				selfVertexBuffer:getUnpackTransform(attribute.name)
			local otherUnpackTransform =
				otherVertexBuffer:getUnpackTransform(attribute.name)

			if selfUnpackTransform ~= otherUnpackTransform then
				return false
			end

			local selfPackTransform =
				selfVertexBuffer:getPackTransform(attribute.name)
			local otherPackTransform =
				otherVertexBuffer:getPackTransform(attribute.name)
			if selfPackTransform ~= otherPackTransform then
				return false
			end
		end
	end

	return true
end

function PipelineConfig.loadDefault()
	local path = RatScratchModule.getSelfPath(PATH)
	local meshFilename = ("%s/Config/Default/Mesh.json"):format(path)
	local meshSource = love.filesystem.read(meshFilename)

	assert(
		meshSource,
		"could not load default pipeline config at path '%s'",
		meshFilename
	)

	local materialFilename = ("%s/Config/Default/Material.json"):format(path)
	local materialSource = love.filesystem.read(materialFilename)

	assert(
		materialSource,
		"could not load default material config at path '%s'",
		materialFilename
	)

	--- @type RatScratch.Pipeline.PipelineDefinition
	local meshJson = json.decode(meshSource)

	--- @type RatScratch.Pipeline.LightModelPropertiesDefinition
	local materialJson = json.decode(materialSource)

	return PipelineConfig({
		pipeline = meshJson.pipeline,
		mesh = meshJson.mesh,
		shader = meshJson.shader,
		material = materialJson,
	})
end

--- @alias RatScratch.Pipeline.PipelineConfig.VertexShaderVariables { vertex: { attributes: RatScratch.Pipeline.PipelineConfig.VertexAttribute[] }, buffers: { name: string, scalar: string }[] }

--- @private
--- @param attributes string[]?
--- @return RatScratch.Pipeline.PipelineConfig.VertexShaderVariables
function PipelineConfig:_generateVertexShaderVariables(attributes)
	local vertexAttributes = self:_getVertexAttributes()
	local selectedBuffers

	if attributes then
		local selectedAttributes = {}
		for _, attribute in ipairs(attributes) do
			selectedAttributes[attribute] = true
		end

		selectedBuffers = {}
		for _, attribute in ipairs(vertexAttributes) do
			if selectedAttributes[attribute.field] then
				selectedBuffers[attribute.buffer] = true
			end
		end

		local filteredAttributes = {}
		for _, attribute in ipairs(vertexAttributes) do
			if selectedBuffers[attribute.buffer] then
				table.insert(filteredAttributes, attribute)
			end
		end

		vertexAttributes = filteredAttributes
	end

	local buffers = {}

	for _, vertexBufferInfo in ipairs(self.vertexBuffers) do
		local bufferName = vertexBufferInfo:getBufferName()
		if not selectedBuffers or selectedBuffers[bufferName] then
			local inputFormatInstance = vertexBufferInfo:getInputFormat()
			local inputFormat = inputFormatInstance:getFormat()

			table.insert(buffers, {
				name = bufferName,
				scalar = BufferFormat.getFormatShaderType(
					inputFormatInstance:getScalarType(inputFormat[1].name)
				),
			})
		end
	end

	--- @type RatScratch.Pipeline.PipelineConfig.VertexShaderVariables
	local variables = {
		vertex = {
			attributes = vertexAttributes,
		},

		buffers = buffers,
	}

	return variables
end

--- @param attributes string[]?
--- @return RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function PipelineConfig:loadVertexShader(attributes)
	local roots = PipelineConfig.getDefaultShaderRoots()
	return ResourceLoader.load(ShaderFragmentResourceType, {
		filename = "@Pipeline/Base/Vertex/Vertex.template.glsl",
		options = {
			variables = self:_generateVertexShaderVariables(attributes),
			rootPath = roots.rootPath,
			rootPaths = roots.rootPaths,
		},
	})
end

--- @private
--- @return RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function PipelineConfig:_loadBaseVertexShader()
	return self:loadVertexShader()
end

return PipelineConfig
