local PATH = ...
local assert = require("rat-scratch-common").Debug.assert
local Object = require("rat-scratch-common").Object
local Search = require("rat-scratch-common").Search
local Table = require("rat-scratch-common").Table
local Text = require("rat-scratch-common").Text
local Pipeline = require("rat-scratch-pipeline.impl.Pipeline")
local PipelineBuffer = require("rat-scratch-pipeline.Buffer.PipelineBuffer")
local PropertyBufferSchemaRegistry =
	require("rat-scratch-pipeline.Buffer.PropertyBufferSchemaRegistry")
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local ShaderFragmentResourceType =
	require("rat-scratch-pipeline.ShaderFragmentResourceType")
local ResourceEvent = require("rat-scratch-resource").ResourceEvent
local Resource = require("rat-scratch-resource").Resource
local GBuffer = require("rat-scratch-pipeline.GBufferConfig")
local LightModel = require("rat-scratch-pipeline.LightModel")
local LightModelInstance = require("rat-scratch-pipeline.LightModelInstance")
local Pack = require("rat-scratch-graphics").Pack
local PipelineMaterial =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterial")
local PipelineMaterialInstance =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialInstance")
local PipelineMaterialInstanceEvent =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialInstanceEvent")
local PipelineMaterialShaderSource =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialShaderSource")
local RatScratchModule = require("lib.rat-scratch-module")
local json = require("lib.json")
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PixelFormat = require("rat-scratch-graphics").PixelFormat
local PipelineConfig = require("rat-scratch-pipeline.PipelineConfig")

--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- | "deferred"
--- | "forward"
--- | "depth"
--- | "shadow"
--- | "visibility"

--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- | "blend"
--- | "opaque"
--- | "mask"

--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderType
--- | "draw"
--- | "light"

--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderStage
--- | "shade"
--- | "light"

--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderSlot string | integer
--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderResource RatScratch.Resource.Resource<love.Shader>

--- @alias RatScratch.Pipeline.MaterialPipeline.TechniqueShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderSlot, RatScratch.Pipeline.MaterialPipeline.ShaderResource>
--- @alias RatScratch.Pipeline.MaterialPipeline.PassShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderTechnique, RatScratch.Pipeline.MaterialPipeline.TechniqueShaders>
--- @alias RatScratch.Pipeline.MaterialPipeline.PresetShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderPass, RatScratch.Pipeline.MaterialPipeline.PassShaders>
--- @alias RatScratch.Pipeline.MaterialPipeline.Shaders table<string, RatScratch.Pipeline.MaterialPipeline.PresetShaders>

--- @alias RatScratch.Pipeline.MaterialPipeline.ComputeStageShaders table<integer, RatScratch.Pipeline.MaterialPipeline.ShaderResource>
--- @alias RatScratch.Pipeline.MaterialPipeline.ComputePresetShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderStage, RatScratch.Pipeline.MaterialPipeline.ComputeStageShaders>
--- @alias RatScratch.Pipeline.MaterialPipeline.ComputeShaders table<string, RatScratch.Pipeline.MaterialPipeline.ComputePresetShaders>

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialPropertyShaderVariableChannel {
---   attachment: string,
---   component: integer,
---   propertyComponent: integer,
---   propertyRow: integer,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialPropertyShaderVariable {
---   name: string,
---   type: string,
---   packedType: string,
---   matrix: boolean,
---   transformTo?: string,
---   transformFrom?: string,
---   unpackedComponents: integer,
---   packedComponents: integer,
---   packedHeight: integer,
---   packedScalarType: string,
---   storeTransform?: string,
---   loadTransform?: string,
---   packedGroupType?: string,
---   packedGroupComponents?: integer,
---   scalar?: boolean,
---   channels?: RatScratch.Pipeline.MaterialPipeline.MaterialPropertyShaderVariableChannel[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialPropertiesShaderVariables {
---   reservedComponents: integer,
---   packed: { name: string, type: string, transformTo: string }[],
---   stores: {
---     name: string,
---     scalarType: string,
---     componentCount: integer,
---     channels: table<integer, { value: string, component: integer, row: integer }>,
---   }[],
---   loads: RatScratch.Pipeline.MaterialPipeline.MaterialPropertyShaderVariable[],
---   overflow: RatScratch.Pipeline.MaterialPipeline.MaterialPropertyShaderVariable[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialSchemaUniform {
---   name: string,
---   format: RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionUniformFormat,
---   value: number[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialSchemaDefinition {
---   name: string,
---   extends: string?,
---   uniforms: RatScratch.Pipeline.MaterialPipeline.MaterialSchemaUniform[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.ShadePropertiesShaderVariables {
---   material: RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariables,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaskPropertiesShaderVariables {
---   material: RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariables,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialsShaderVariables {
---   materials: {
---     name: string,
---     parent: string,
---     source: { vertex?: string, fragment?: string },
---   }[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialLightModelShaderVariablesEntry {
---   properties: table<string, boolean>,
---   defaults: table<string, number | number[]>,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialLightModelShaderVariables {
---   material: RatScratch.Pipeline.MaterialPipeline.MaterialLightModelShaderVariablesEntry,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.GBufferAttachmentShaderVariables {
---   name: string,
---   format: string,
---   imageType: string,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.ShadeVertexOutputFieldShaderVariables {
---   name: string,
---   shaderType: string,
---   gradient: boolean,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.ShadeVertexOutputShaderVariables {
---   name: string,
---   fields: RatScratch.Pipeline.MaterialPipeline.ShadeVertexOutputFieldShaderVariables[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.VertexBuildFunctionShaderVariables {
---   role: RatScratch.Pipeline.PipelineDefinitionVertexBufferRole,
---   output: string,
---   source: string,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables {
---   name: string,
---   parent: string?,
---   source: string?,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.LightMaterialShaderVariables {
---   name: string,
---   properties: table<string, boolean>,
---   defaults: table<string, number | number[]>,
---   path: { properties: string, evaluate: string },
---   ancestors: {
---     apply: RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[],
---     resolve: RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[],
---   },
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariablesField {
---   name: string,
---   type: string,
---   scalarType: string,
---   scalar: boolean,
---   values: string[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariables {
---   name: string,
---   fields: RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariablesField[],
---   properties: RatScratch.Pipeline.MaterialPipeline.MaterialPropertiesShaderVariables,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.ShadeShaderVariables {
---   material: {
---     name: string,
---     vertex: {
---       outputs: RatScratch.Pipeline.MaterialPipeline.ShadeVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.MaterialPipeline.VertexBuildFunctionShaderVariables[],
---     },
---     ancestors: {
---       apply: RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[],
---     },
---   },
---   path: { properties: string, schema: string },
---   attachments: RatScratch.Pipeline.MaterialPipeline.GBufferAttachmentShaderVariables[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.LightShaderVariables {
---   material: RatScratch.Pipeline.MaterialPipeline.LightMaterialShaderVariables,
---   path: { schema: string },
---   attachments: RatScratch.Pipeline.MaterialPipeline.GBufferAttachmentShaderVariables[],
---   outputFormat: string,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputFieldShaderVariables {
---   name: string,
---   shaderType: string,
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputShaderVariables {
---   name: string,
---   fields: RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputFieldShaderVariables[],
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.MaskShaderVariables {
---   material: {
---     name: string,
---     vertex: {
---       outputs: RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.MaterialPipeline.VertexBuildFunctionShaderVariables[],
---     },
---     ancestors: {
---       apply: RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[],
---     },
---   },
---   path: { properties: string, schema: string, vertex: string },
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.OpaqueShaderVariables {
---   material: {
---     vertex: {
---       outputs: RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.MaterialPipeline.VertexBuildFunctionShaderVariables[],
---     },
---   },
---   path: { vertex: string },
--- }

--- @alias RatScratch.Pipeline.MaterialPipeline.LightModelInstanceEntry {
---   light: RatScratch.Pipeline.LightModel,
---   material: RatScratch.Pipeline.Graphics3D.PipelineMaterial,
---   properties: string[],
--- }

--- @class RatScratch.Pipeline.MaterialPipeline : RatScratch.Pipeline.impl.Pipeline
--- @field private shaders RatScratch.Pipeline.MaterialPipeline.Shaders
--- @field private virtualShaders table<string, table<RatScratch.Pipeline.MaterialPipeline.ShaderPass, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>>
--- @field private virtualShadersDirty boolean
--- @field private materialIndexesDirty boolean
--- @field private materials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, true>
--- @field private materialsByName table<string, RatScratch.Pipeline.Graphics3D.PipelineMaterial>
--- @field private materialsDirty boolean
--- @field private materialsByIndex RatScratch.Pipeline.Graphics3D.PipelineMaterial[]
--- @field private materialToIndex table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, integer>
--- @field private materialInstancesByIndex RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance[]
--- @field private materialInstancesBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance>
--- @field private materialDefinitionsBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Graphics3D.PipelineMaterial>
--- @field private propertySchemas RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry
--- @field private lightModels RatScratch.Pipeline.LightModel[]
--- @field private lightModelsByName table<string, RatScratch.Pipeline.LightModel>
--- @field private lightModelsToIndex table<RatScratch.Pipeline.LightModel, integer>
--- @field private defaultLightModelName string
--- @field private reservedComponents table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, integer>
--- @field private maxMaterialReservedComponents integer
--- @field private lightModelByMaterial table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.LightModel>
--- @field private lightModelInstances RatScratch.Pipeline.LightModelInstance[]
--- @field private lightModelInstancesByLightModel table<RatScratch.Pipeline.LightModel, table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.LightModelInstance>>
--- @field private sortedLightModelInstanceEntries RatScratch.Pipeline.MaterialPipeline.LightModelInstanceEntry[]
--- @field private lightModelInstancesByKey table<RatScratch.Pipeline.MaterialPipeline.LightModelInstanceEntry, RatScratch.Pipeline.LightModelInstance>
--- @field private resolvedLightMaterials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.Graphics3D.PipelineMaterial>
--- @field private resolvedMaskMaterials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.Graphics3D.PipelineMaterial | false>
--- @field private materialLightModels table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, table<RatScratch.Pipeline.LightModel, true>>
--- @field private computeShaders RatScratch.Pipeline.MaterialPipeline.ComputeShaders
--- @overload fun(pipelines: RatScratch.Pipeline.Pipelines): RatScratch.Pipeline.MaterialPipeline
local MaterialPipeline = Object(Pipeline)

MaterialPipeline.DEFAULT_LIGHT_MODEL_NAME = "PBR"

MaterialPipeline.APPLY_LIGHTS_VIRTUAL_PATH =
	"generated:/Pipeline/Path/Opaque/Light/ApplyLights.common.glsl"

MaterialPipeline.VERTEX_FULL_VIRTUAL_PATH =
	"generated:/Pipeline/Vertex/Vertex.vert.glsl"

MaterialPipeline.VERTEX_VARIANT_KIND_OPAQUE = "Opaque"

MaterialPipeline.VERTEX_VARIANT_KIND_MASK = "Mask"

MaterialPipeline.VERTEX_VARIANT_KIND_SHADE = "Shade"

MaterialPipeline.VERTEX_OPAQUE_ATTRIBUTES = {
	"position",
	"boneIndex",
	"boneWeight",
}

MaterialPipeline.DEFAULT_LIGHT_MATERIAL = PipelineMaterial.fromDefinition({
	name = "builtin::default",
	passes = { "deferred", "forward" },
	features = {},
	uniforms = {},
	properties = {},
})

MaterialPipeline.MATERIAL_INSTANCES_FORMAT = {
	{ location = 0, name = "materialDefinitionIndex", format = "uint32" },
	{ location = 1, name = "alphaMode", format = "uint32" },
	{ location = 2, name = "propertyIndexCount", format = "uint32vec2" },
	{ location = 3, name = "lightModelInstanceIndex", format = "uint32" },
}

MaterialPipeline.DEFAULT_MATERIAL_INSTANCES_COUNT = 1024

MaterialPipeline.DEFAULT_MATERIAL_DEFINITIONS_COUNT = 1024

MaterialPipeline.MATERIAL_DEFINITIONS_FORMAT = {
	{ location = 0, name = "lightModelIndex", format = "uint32" },
	{ location = 1, name = "reservedComponents", format = "uint32" },
	{ location = 2, name = "maskMaterialDefinitionIndex", format = "uint32" },
}

MaterialPipeline.MASK_MATERIAL_NONE = 0xFFFFFFFF

--- @param pipelines RatScratch.Pipeline.Pipelines
function MaterialPipeline:new(pipelines)
	Pipeline.new(self, pipelines)

	self.defaultLightModelName = MaterialPipeline.DEFAULT_LIGHT_MODEL_NAME

	self.shaders = {}

	self.materials = {}
	self.materialsByName = {}
	self.materialsByIndex = {}
	self.materialToIndex = {}
	self.materialsDirty = false

	self.materialInstancesByIndex = {}
	self.materialInstancesBuffer = PipelineBuffer(
		MaterialPipeline.MATERIAL_INSTANCES_FORMAT,
		{ shaderstorage = true },
		MaterialPipeline.DEFAULT_MATERIAL_INSTANCES_COUNT
	)

	self.materialDefinitionsBuffer = PipelineBuffer(
		MaterialPipeline.MATERIAL_DEFINITIONS_FORMAT,
		{ shaderstorage = true },
		MaterialPipeline.DEFAULT_MATERIAL_DEFINITIONS_COUNT
	)

	self.lightModelByMaterial = {}
	self.materialLightModels = {}

	self.lightModelInstances = {}
	self.lightModelInstancesByLightModel = {}
	self.sortedLightModelInstanceEntries = {}
	self.lightModelInstancesByKey = {}
	self.resolvedLightMaterials = {}
	self.resolvedMaskMaterials = {}

	self.computeShaders = {}

	self.virtualShadersDirty = true
	self.materialIndexesDirty = true
end

function MaterialPipeline:attach()
	self.propertySchemas =
		PropertyBufferSchemaRegistry("Material", self:getPipelines())

	self.lightModels = {}
	self.lightModelsByName = {}
	self.lightModelsToIndex = {}
	self.reservedComponents = {}
	self.maxMaterialReservedComponents = 0

	local lightModelSource = love.filesystem.read(
		("%s/Config/Default/PBRLightModel.json"):format(
			RatScratchModule.getSelfPath(PATH)
		)
	)
	self:registerLightModel(json.decode(lightModelSource))

	local defaultMaterialData = love.filesystem.read(
		("%s/Config/Default/BasicMaterial.json"):format(
			RatScratchModule.getSelfPath(PATH)
		)
	)
	local defaultMaterialJSON = json.decode(defaultMaterialData)

	self.defaultMaterial =
		PipelineMaterial.fromDefinition(defaultMaterialJSON.material)
	self:addMaterial(self.defaultMaterial)

	self.propertySchemas:update()
end

function MaterialPipeline:bind(shader, qualityPreset)
	if shader:hasUniform("rat_MaterialPropertyUniforms") then
		shader:send(
			"rat_MaterialPropertyUniforms",
			self.propertySchemas:getUniformsBuffer():getBuffer()
		)
	end

	if shader:hasUniform("rat_MaterialInstancesBuffer") then
		shader:send(
			"rat_MaterialInstancesBuffer",
			self.materialInstancesBuffer:getBuffer()
		)
	end

	if shader:hasUniform("rat_MaterialDefinitionsBuffer") then
		shader:send(
			"rat_MaterialDefinitionsBuffer",
			self.materialDefinitionsBuffer:getBuffer()
		)
	end
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialPipeline:addMaterial(material)
	assert(
		not self.materials[material],
		"material %s already exists in material pipeline",
		material:getName()
	)

	assert(
		not self.materialsByName[material:getName()],
		"material with name %s already exists in material pipeline",
		material:getName()
	)

	assert(
		not Text.startsWith(
			material:getName(),
			PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_NAMESPACE
		),
		"material name %s uses the reserved builtin:: namespace",
		material:getName()
	)

	if material:getParentName() then
		assert(
			self:_resolveMaterialByName(material:getParentName()),
			"material %s extends '%s' but it is not registered (register parents first)",
			material:getName(),
			material:getParentName()
		)
	end

	assert(
		material:getPropertyCount() > 0,
		"material %s declares no properties",
		material:getName()
	)

	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()

	for i = 1, material:getPropertyCount() do
		local property = material:getProperty(i)
		assert(
			lightModelProperties:hasProperty(property),
			"material %s declares unknown lighting property '%s'",
			material:getName(),
			property
		)
	end

	local defaultLightModel = self:getLightModel(self.defaultLightModelName)

	for i = 1, material:getPropertyCount() do
		local property = material:getProperty(i)
		assert(
			defaultLightModel:hasProperty(property),
			"material %s declares property '%s' not supported by default light model '%s'",
			material:getName(),
			property,
			defaultLightModel:getName()
		)
	end

	for vertexOutputIndex = 1, material:getVertexOutputCount() do
		local output = material:getVertexOutput(vertexOutputIndex)
		assert(
			self:getPipelineConfig():getShader():hasOutput(output),
			"material %s requires vertex output '%s' not defined in pipeline config",
			material:getName(),
			output
		)
	end

	local maskMaterial = self:getResolvedMaskMaterial(material)
	if maskMaterial and maskMaterial ~= material then
		local vertexOutputs = {}
		for vertexOutputIndex = 1, material:getVertexOutputCount() do
			local output = material:getVertexOutput(vertexOutputIndex)
			vertexOutputs[output] = true
		end

		for vertexOutputIndex = 1, maskMaterial:getVertexOutputCount() do
			local output = maskMaterial:getVertexOutput(vertexOutputIndex)
			assert(
				vertexOutputs[output],
				"material %s inherits mask from '%s' but does not declare vertex output '%s'",
				material:getName(),
				maskMaterial:getName(),
				output
			)
		end
	end

	self.materials[material] = true
	table.insert(self.materialsByIndex, material)
	self.materialToIndex[material] = #self.materialsByIndex
	self.materialsByName[material:getName()] = material

	local maskMaterialDefinitionIndex = maskMaterial
			and (self.materialToIndex[maskMaterial] - 1)
		or MaterialPipeline.MASK_MATERIAL_NONE

	self.lightModelByMaterial[material] = defaultLightModel
	self:_registerMaterialLightModelPair(material, defaultLightModel)

	local reservedComponents =
		self:_calculateMaterialReservedComponents(material)
	self.reservedComponents[material] = reservedComponents
	self.maxMaterialReservedComponents =
		math.max(self.maxMaterialReservedComponents, reservedComponents)

	self.materialDefinitionsBuffer:register(material, 1)
	self.materialDefinitionsBuffer:set(
		material,
		1,
		1,
		self.lightModelsToIndex[defaultLightModel] - 1,
		reservedComponents,
		maskMaterialDefinitionIndex
	)

	local schema = self.propertySchemas:registerSchema(
		self:_getMaterialSchemaDefinition(material)
	)
	assert(
		self.propertySchemas:getSchemaIndex(schema) == #self.materialsByIndex,
		"material and schema registration order diverged"
	)

	self.virtualShadersDirty = true
	self.materialIndexesDirty = true
	self.materialsDirty = true

	for _, lightModel in ipairs(self.lightModels) do
		if lightModel:isMaterialCompatible(material, self) then
			self:_registerLightModelInstanceEntryPair(material, lightModel)
		end
	end
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.MaterialSchemaDefinition
function MaterialPipeline:_getMaterialSchemaDefinition(material)
	local uniforms = Table.new(material:getUniformCount())
	for index = 1, material:getUniformCount() do
		local uniform = material:getUniform(index)
		uniforms[index] = {
			name = uniform:getName(),
			format = uniform:getFormat(),
			value = uniform:getDefaultValue(),
		}
	end

	return {
		name = material:getName(),
		extends = material:getParentName(),
		uniforms = uniforms,
	}
end

--- @param name string
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialPipeline:getMaterialByName(name)
	return self.materialsByName[name]
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:getParentMaterial(material)
	return self:getMaterialByName(material:getParentName())
end

--- @private
--- @param name string?
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:_resolveMaterialByName(name)
	if not name then
		return nil
	end

	local material = self.materialsByName[name]
	if material then
		return material
	end

	if
		Text.startsWith(
			name,
			PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_NAMESPACE
		)
	then
		assert(
			name == PropertyBufferSchemaRegistry.BUILTIN_SCHEMA_DEFAULT_NAME,
			"unknown builtin material '%s'",
			name
		)

		material = MaterialPipeline.DEFAULT_LIGHT_MATERIAL
	end

	return material
end

--- @param definition RatScratch.Pipeline.LightModelDefinition
function MaterialPipeline:registerLightModel(definition)
	local lightModel = LightModel.fromDefinition(definition.model)

	assert(
		not self.lightModelsByName[lightModel:getName()],
		"light model '%s' is registered more than once",
		lightModel:getName()
	)

	table.insert(self.lightModels, lightModel)
	self.lightModelsByName[lightModel:getName()] = lightModel
	self.lightModelsToIndex[lightModel] = #self.lightModels

	self.lightModelInstancesByLightModel[lightModel] = {}

	for _, material in ipairs(self.materialsByIndex) do
		if lightModel:isMaterialCompatible(material, self) then
			self:_registerLightModelInstanceEntryPair(material, lightModel)
		end
	end
end

--- @return integer
function MaterialPipeline:getMaterialCount()
	return #self.materialsByIndex
end

--- @param index integer
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialPipeline:getMaterialByIndex(index)
	return self.materialsByIndex[index]
end

--- @return integer
function MaterialPipeline:getMaxMaterialReservedComponents()
	return self.maxMaterialReservedComponents
end

--- @return integer
function MaterialPipeline:getLightModelCount()
	return #self.lightModels
end

--- @param index integer
--- @return RatScratch.Pipeline.LightModel
function MaterialPipeline:getLightModelByIndex(index)
	return self.lightModels[index]
end

--- @param name string?
--- @return RatScratch.Pipeline.LightModel
function MaterialPipeline:getLightModel(name)
	name = name or self.defaultLightModelName
	local lightModel = self.lightModelsByName[name]

	assert(lightModel, "unknown light model '%s'", name)

	return lightModel
end

--- @return integer
function MaterialPipeline:getLightModelInstanceCount()
	return #self.lightModelInstances
end

--- @param index integer
--- @return RatScratch.Pipeline.LightModelInstance
function MaterialPipeline:getLightModelInstanceByIndex(index)
	return self.lightModelInstances[index]
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.LightModelInstance?
function MaterialPipeline:getLightModelInstance(material, lightModel)
	local instances = self.lightModelInstancesByLightModel[lightModel]
	return instances and instances[material] or nil
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return integer?
function MaterialPipeline:getLightModelInstanceIndex(material, lightModel)
	local lightModelInstance = self:getLightModelInstance(material, lightModel)
	return lightModelInstance and lightModelInstance:getIndex()
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return string[]
function MaterialPipeline:_getOrderedMaterialProperties(material)
	local properties = {}
	local fields = self:_getMaterialProperties(material)
	for propertyName in pairs(fields) do
		table.insert(properties, propertyName)
	end

	Table.sort(properties, 1, #properties, Text.compare)
	return properties
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:getResolvedMaskMaterial(material)
	local resolved = self.resolvedMaskMaterials[material]
	if resolved ~= nil then
		return resolved or nil
	end

	local result
	if material:getShader():hasMaskShader() then
		result = material
	else
		local parent = self:_resolveMaterialByName(material:getParentName())
		result = parent and self:getResolvedMaskMaterial(parent)
	end

	if self.materials[material] then
		self.resolvedMaskMaterials[material] = result or false
	end

	return result
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialPipeline:getIsMaskParent(material)
	return self:getResolvedMaskMaterial(material) == material
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialPipeline:_getResolvedLightMaterial(material)
	local resolved = self.resolvedLightMaterials[material]
	if resolved ~= nil then
		return resolved
	end

	local result
	if material:getShader():hasLightShader() then
		result = material
	else
		local parent = self:_resolveMaterialByName(material:getParentName())
		result = parent and self:_getResolvedLightMaterial(parent)
			or MaterialPipeline.DEFAULT_LIGHT_MATERIAL
	end

	self.resolvedLightMaterials[material] = result
	return result
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return table<string, boolean>
function MaterialPipeline:_getMaterialProperties(material)
	local properties = {}
	local visited = {}
	local currentMaterial = material

	while currentMaterial and not visited[currentMaterial] do
		visited[currentMaterial] = true

		for index = 1, currentMaterial:getPropertyCount() do
			properties[currentMaterial:getProperty(index)] = true
		end

		local parentName = currentMaterial:getParentName()
		currentMaterial = parentName and self:_resolveMaterialByName(parentName)
			or nil
	end

	return properties
end

--- @private
--- @param left RatScratch.Pipeline.MaterialPipeline.LightModelInstanceEntry
--- @param right RatScratch.Pipeline.MaterialPipeline.LightModelInstanceEntry
--- @return RatScratch.Common.Search.CompareResult
function MaterialPipeline._compareLightModelInstanceEntry(left, right)
	local lightCompare =
		Text.compare(left.light:getName(), right.light:getName())
	if lightCompare ~= 0 then
		return lightCompare
	end

	local materialCompare =
		Text.compare(left.material:getName(), right.material:getName())
	if materialCompare ~= 0 then
		return materialCompare
	end

	local leftProperties = left.properties
	local rightProperties = right.properties
	local count = math.min(#leftProperties, #rightProperties)

	for index = 1, count do
		local compare =
			Text.compare(leftProperties[index], rightProperties[index])
		if compare ~= 0 then
			return compare
		end
	end

	if #leftProperties == #rightProperties then
		return 0
	end

	return #leftProperties < #rightProperties and -1 or 1
end

--- @private
--- @param lightModel RatScratch.Pipeline.LightModel
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.LightModelInstanceEntry
function MaterialPipeline:_getLightModelInstanceEntry(lightModel, material)
	local properties = self:_getOrderedMaterialProperties(material)

	return {
		light = lightModel,
		material = self:_getResolvedLightMaterial(material),
		properties = properties,
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
function MaterialPipeline:_registerLightModelInstanceEntryPair(
	material,
	lightModel
)
	local entry = self:_getLightModelInstanceEntry(lightModel, material)
	local entries = self.sortedLightModelInstanceEntries

	local entryIndex = Search.lessThanEqual(
		entries,
		entry,
		MaterialPipeline._compareLightModelInstanceEntry
	)

	local existingEntry = entries[entryIndex]

	local lightModelInstance
	if
		existingEntry
		and MaterialPipeline._compareLightModelInstanceEntry(
				existingEntry,
				entry
			)
			== 0
	then
		lightModelInstance = self.lightModelInstancesByKey[existingEntry]
	end

	if not lightModelInstance then
		local index = #self.lightModelInstances + 1
		lightModelInstance =
			LightModelInstance(entry.light, entry.properties, index, material)

		table.insert(self.lightModelInstances, lightModelInstance)
		table.insert(entries, entryIndex + 1, entry)
		self.lightModelInstancesByKey[entry] = lightModelInstance

		self:_registerMaterialLightModelPair(material, lightModel)
	end

	self.lightModelInstancesByLightModel[lightModel][material] =
		lightModelInstance

	self.materialIndexesDirty = true
end

--- @param key integer | string | RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialPipeline:getMaterialReservedComponents(key)
	local material = self.materialsByIndex[key]
		or self.materialsByName[key]
		or key
	assert(
		Object.isDerived(PipelineMaterial, Object.getType(material)),
		"material could not be found by key '%s'",
		Object.getType(material) and material:getDebugInfo().shortName or key
	)

	local reserved = self.reservedComponents[material]
	if not reserved then
		reserved = self:_calculateMaterialReservedComponents(material)
		self.reservedComponents[material] = reserved
		self.maxMaterialReservedComponents =
			math.max(self.maxMaterialReservedComponents, reserved)
	end

	return reserved
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialPipeline:_calculateMaterialReservedComponents(material)
	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()
	local properties = self:_getMaterialProperties(material)

	local components = 0
	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)
		if
			properties[propertyName]
			and lightModelProperties:getPropertyStorage(propertyName)
				== "overflow"
		then
			components = components
				+ lightModelProperties:getOverflowComponentCount(propertyName)
		end
	end

	return components
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return { name: string, fields: RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariablesField[] }
function MaterialPipeline:_generateMaterialFieldValues(material, lightModel)
	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()
	local properties = self:_getMaterialProperties(material)
	local fields = {}

	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)

		if
			properties[propertyName] and lightModel:hasProperty(propertyName)
		then
			local unpackedFormat =
				lightModelProperties:getPropertyUnpackedFormat(propertyName)
			local componentCount =
				BufferFormat.getFormatComponentCount(unpackedFormat)

			local values = {}
			for componentIndex = 1, componentCount do
				values[componentIndex] = lightModelProperties:getPropertyValueComponent(
					propertyName,
					componentIndex
				) or 0
			end

			table.insert(fields, {
				name = propertyName,
				type = BufferFormat.getFormatShaderType(unpackedFormat),
				scalarType = BufferFormat.getFormatShaderType(
					BufferFormat.getFormatScalar(unpackedFormat)
				),
				scalar = componentCount == 1,
				values = values,
			})
		end
	end

	return {
		name = material:getName(),
		fields = fields,
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param materialIndex integer
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.MaterialPipeline.MaterialFieldShaderVariables
function MaterialPipeline:_generateMaterialFieldShaderVariables(
	material,
	materialIndex,
	lightModel
)
	local materialFieldValues =
		self:_generateMaterialFieldValues(material, lightModel)
	materialFieldValues.properties =
		self:_generateMaterialPropertiesShaderVariables(material, materialIndex)
	return materialFieldValues
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param materialIndex integer
--- @return RatScratch.Pipeline.MaterialPipeline.MaterialPropertiesShaderVariables
function MaterialPipeline:_generateMaterialPropertiesShaderVariables(
	material,
	materialIndex
)
	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()
	local properties = self:_getMaterialProperties(material)

	local packed = {}
	local stores = {}
	for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
		local attachmentName =
			lightModelProperties:getAttachmentName(attachmentIndex)
		local attachmentFormat =
			lightModelProperties:getAttachmentFormat(attachmentIndex)
		local componentCount =
			PixelFormat.getFormatComponentCount(attachmentFormat)
		local channels = {}
		local materialChannelCount = 0

		for channelIndex = 1, lightModelProperties:getAttachmentChannelCount(attachmentIndex) do
			local propertyName =
				lightModelProperties:getAttachmentChannelProperty(
					attachmentIndex,
					channelIndex
				)

			if
				not propertyName:match("^builtin::")
				and properties[propertyName]
			then
				local transform =
					lightModelProperties:getPropertyTransformTo(propertyName)

				channels[lightModelProperties:getAttachmentChannelComponent(
					attachmentIndex,
					channelIndex
				)] =
					{
						value = transform and (propertyName .. "Packed")
							or ("fragmentOutput." .. propertyName),
						component = lightModelProperties:getAttachmentChannelPropertyComponent(
							attachmentIndex,
							channelIndex
						),
						row = lightModelProperties:getAttachmentChannelPropertyRow(
							attachmentIndex,
							channelIndex
						),
					}

				materialChannelCount = materialChannelCount + 1
			end
		end

		if materialChannelCount > 0 then
			table.insert(stores, {
				name = attachmentName,
				scalarType = PixelFormat.getFormatScalarType(attachmentFormat),
				componentCount = componentCount,
				channels = channels,
			})
		end
	end

	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)

		if
			properties[propertyName]
			and lightModelProperties:getPropertyStorage(propertyName)
				== "gbuffer"
		then
			local transform =
				lightModelProperties:getPropertyTransformTo(propertyName)

			if transform then
				table.insert(packed, {
					name = propertyName,
					type = BufferFormat.getFormatShaderType(
						lightModelProperties:getPropertyPackedFormat(
							propertyName
						)
					),
					transformTo = transform,
				})
			end
		end
	end

	local loads = {}
	local overflow = {}
	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)

		if properties[propertyName] then
			local unpackedFormat =
				lightModelProperties:getPropertyUnpackedFormat(propertyName)
			local packedFormat =
				lightModelProperties:getPropertyPackedFormat(propertyName)
			local unpackedComponentCount =
				BufferFormat.getFormatComponentCount(unpackedFormat)
			local packedComponentCount =
				lightModelProperties:getOverflowComponentCount(propertyName)
			local packedWidth, packedHeight =
				BufferFormat.getFormatDimensions(packedFormat)

			local property = {
				name = propertyName,
				type = BufferFormat.getFormatShaderType(unpackedFormat),
				packedType = BufferFormat.getFormatShaderType(packedFormat),
				matrix = BufferFormat.isFormatMatrix(unpackedFormat),
				transformTo = lightModelProperties:getPropertyTransformTo(
					propertyName
				),
				transformFrom = lightModelProperties:getPropertyTransformFrom(
					propertyName
				),
				unpackedComponents = unpackedComponentCount,
				packedComponents = packedComponentCount,
				packedHeight = packedHeight,
				packedScalarType = BufferFormat.getFormatScalar(packedFormat),
			}

			if
				lightModelProperties:getPropertyStorage(propertyName)
				== "overflow"
			then
				property.storeTransform = property.transformTo
					or BufferFormat.getFormatMarshalTransform(
						unpackedFormat,
						packedFormat
					)
				property.loadTransform = property.transformFrom
					or BufferFormat.getFormatMarshalTransform(
						packedFormat,
						unpackedFormat
					)
				property.packedGroupType = property.transformTo
						and BufferFormat.getFormatShaderType(
							Pack.getOutputFormat(property.transformTo)
						)
					or property.packedType
				property.packedGroupComponents = property.transformTo
						and Pack.getOutputComponentCount(property.transformTo)
					or packedWidth * packedHeight

				table.insert(overflow, property)
			else
				local channels = {}
				for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
					for channelIndex = 1, lightModelProperties:getAttachmentChannelCount(
						attachmentIndex
					) do
						if
							lightModelProperties:getAttachmentChannelProperty(
								attachmentIndex,
								channelIndex
							) == propertyName
						then
							table.insert(channels, {
								attachment = lightModelProperties:getAttachmentName(
									attachmentIndex
								),
								component = lightModelProperties:getAttachmentChannelComponent(
									attachmentIndex,
									channelIndex
								),
								propertyComponent = lightModelProperties:getAttachmentChannelPropertyComponent(
									attachmentIndex,
									channelIndex
								),
								propertyRow = lightModelProperties:getAttachmentChannelPropertyRow(
									attachmentIndex,
									channelIndex
								),
							})
						end
					end
				end

				table.sort(channels, function(a, b)
					if a.propertyComponent ~= b.propertyComponent then
						return a.propertyComponent < b.propertyComponent
					end

					return a.propertyRow < b.propertyRow
				end)

				property.scalar = unpackedComponentCount == 1
				property.channels = channels

				table.insert(loads, property)
			end
		end
	end

	return {
		reservedComponents = self:getMaterialReservedComponents(materialIndex),
		packed = packed,
		stores = stores,
		loads = loads,
		overflow = overflow,
	}
end

--- @private
--- @param materialName string
--- @param lightModelName string
--- @return string
function MaterialPipeline._getMaterialLightModelVirtualPath(
	materialName,
	lightModelName
)
	return ("generated:/Pipeline/MaterialLightModel/%s/%s.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return string[]
function MaterialPipeline:_getVertexVariantAttributes(material)
	local shader = self:getPipelineConfig():getShader()

	local outputs = { ["position"] = true }
	for vertexOutputIndex = 1, material:getVertexOutputCount() do
		local output = material:getVertexOutput(vertexOutputIndex)
		outputs[output] = true
	end

	local attributes = { ["position"] = true }
	for output in pairs(outputs) do
		for _, role in ipairs(PipelineConfig.VERTEX_BUFFER_ROLES) do
			local attributeCount = shader:getBuildAttributeCount(role, output)
			for attributeIndex = 1, attributeCount do
				local attribute =
					shader:getBuildAttribute(role, output, attributeIndex)
				if attribute then
					attributes[attribute] = true
				end
			end
		end
	end

	local result = {}
	for attribute in pairs(attributes) do
		table.insert(result, attribute)
	end
	Table.sort(result, 1, #result, Text.compare)

	return result
end

--- @private
--- @param kind string
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial?
--- @return string
function MaterialPipeline:_getVertexVariantPath(kind, material)
	if material then
		return ("generated:/Pipeline/Vertex/%s/%s/Vertex.vert.glsl"):format(
			kind,
			material:getName()
		)
	end

	return ("generated:/Pipeline/Vertex/%s/Vertex.vert.glsl"):format(kind)
end

--- @private
--- @param kind string
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial?
--- @return string
function MaterialPipeline:_getVertexVariantIncludePath(kind, material)
	if material then
		return ("@Generated/Pipeline/Vertex/%s/%s/Vertex.vert.glsl"):format(
			kind,
			material:getName()
		)
	end

	return ("@Generated/Pipeline/Vertex/%s/Vertex.vert.glsl"):format(kind)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.MaterialLightModelShaderVariablesEntry
function MaterialPipeline:_generateMaterialLightModelShaderVariables(material)
	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()

	local materialProperties = self:_getMaterialProperties(material)

	local defaults = {}
	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)
		local unpackedFormat =
			lightModelProperties:getPropertyUnpackedFormat(propertyName)
		local componentCount =
			BufferFormat.getFormatComponentCount(unpackedFormat)

		local values = {}
		for componentIndex = 1, componentCount do
			values[componentIndex] = lightModelProperties:getPropertyValueComponent(
				propertyName,
				componentIndex
			) or 0
		end

		defaults[propertyName] = componentCount == 1 and values[1] or values
	end

	return {
		properties = materialProperties,
		defaults = defaults,
	}
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialPipeline:_generateMaterialLightModelShaderConfig(
	baseConfig,
	material
)
	return self:_generateShaderConfig(baseConfig, {
		variables = {
			material = self:_generateMaterialLightModelShaderVariables(
				material
			),
		},
		dependencies = true,
	})
end

--- @private
--- @param lightModelName string
--- @param materialName string
--- @return string
function MaterialPipeline._getShadePropertiesVirtualPath(
	lightModelName,
	materialName
)
	return ("generated:/Pipeline/Path/Opaque/Shade/%s/%s/Properties.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @param lightModelName string
--- @param materialName string
--- @return string
function MaterialPipeline._getShadePropertiesIncludePath(
	lightModelName,
	materialName
)
	return ("@Generated/Pipeline/Path/Opaque/Shade/%s/%s/Properties.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @param materialName string
--- @param lightModelName string
--- @return string
function MaterialPipeline._getMaterialLightModelIncludePath(
	materialName,
	lightModelName
)
	return ("@Generated/Pipeline/MaterialLightModel/%s/%s.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @return RatScratch.Pipeline.MaterialPipeline.GBufferAttachmentShaderVariables[]
function MaterialPipeline:_generateGBufferAttachmentShaderVariables()
	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()

	local attachments = {}

	for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
		local format = lightModelProperties:getAttachmentFormat(attachmentIndex)

		table.insert(attachments, {
			name = lightModelProperties:getAttachmentName(attachmentIndex),
			format = format,
			imageType = PixelFormat.getFormatImageType(format),
		})
	end

	return attachments
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.ShadeVertexOutputShaderVariables[]
function MaterialPipeline:_generateShadeVertexOutputsShaderVariables(material)
	local vertexOutputs = {}
	local hasPositionOutput = false

	local vertexOutputCount = material:getVertexOutputCount()
	for vertexOutputIndex = 1, vertexOutputCount do
		local output, gradients = material:getVertexOutput(vertexOutputIndex)
		if output == "position" then
			hasPositionOutput = true
		end

		table.insert(vertexOutputs, {
			name = output,
			fields = self:_generateShadeVertexOutputFieldsShaderVariables(
				output,
				gradients
			),
		})
	end

	if not hasPositionOutput then
		table.insert(vertexOutputs, 1, {
			name = "position",
			fields = self:_generateShadeVertexOutputFieldsShaderVariables(
				"position",
				false
			),
		})
	end

	return vertexOutputs
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputShaderVariables[]
function MaterialPipeline:_generateMaskVertexOutputsShaderVariables(material)
	local vertexOutputs = {}
	local hasPositionOutput = false

	local vertexOutputCount = material:getVertexOutputCount()
	for vertexOutputIndex = 1, vertexOutputCount do
		local output = material:getVertexOutput(vertexOutputIndex)
		if output == "position" then
			hasPositionOutput = true
		end

		table.insert(vertexOutputs, {
			name = output,
			fields = self:_generateMaskVertexOutputFieldsShaderVariables(
				output
			),
		})
	end

	if not hasPositionOutput then
		table.insert(vertexOutputs, 1, {
			name = "position",
			fields = self:_generateMaskVertexOutputFieldsShaderVariables(
				"position"
			),
		})
	end

	return vertexOutputs
end

--- @private
--- @param output string
--- @return RatScratch.Pipeline.MaterialPipeline.MaskVertexOutputFieldShaderVariables[]
function MaterialPipeline:_generateMaskVertexOutputFieldsShaderVariables(output)
	local fields = {}

	local shader = self:getPipelineConfig():getShader()
	local fieldCount = shader:getOutputFieldCount(output)
	for fieldIndex = 1, fieldCount do
		local name, shaderType = shader:getOutputField(output, fieldIndex)

		table.insert(fields, {
			name = name,
			shaderType = shaderType,
		})
	end

	return fields
end

--- @private
--- @param output string
--- @param gradients boolean
--- @return RatScratch.Pipeline.MaterialPipeline.ShadeVertexOutputFieldShaderVariables[]
function MaterialPipeline:_generateShadeVertexOutputFieldsShaderVariables(
	output,
	gradients
)
	local fields = {}

	local shader = self:getPipelineConfig():getShader()
	local fieldCount = shader:getOutputFieldCount(output)
	for fieldIndex = 1, fieldCount do
		local name, shaderType, gradient =
			shader:getOutputField(output, fieldIndex)

		table.insert(fields, {
			name = name,
			shaderType = shaderType,
			gradient = gradient or gradients,
		})
	end

	return fields
end

--- @private
--- @param outputs table<string, boolean>
--- @return RatScratch.Pipeline.MaterialPipeline.VertexBuildFunctionShaderVariables[]
function MaterialPipeline:_generateBuildFunctionsShaderVariables(outputs)
	local buildFunctions = {}

	local shader = self:getPipelineConfig():getShader()
	for outputIndex = 1, shader:getOutputCount() do
		local output = shader:getOutput(outputIndex)
		if outputs[output] then
			for _, role in ipairs(PipelineConfig.VERTEX_BUFFER_ROLES) do
				local source = shader:getBuildFunction(role, output)

				if source then
					table.insert(buildFunctions, {
						role = role,
						output = output,
						source = source,
					})
				end
			end
		end
	end

	return buildFunctions
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.VertexBuildFunctionShaderVariables[]
function MaterialPipeline:_generateMaterialBuildFunctionsShaderVariables(material)
	local outputs = { position = true }

	local vertexOutputCount = material:getVertexOutputCount()
	for vertexOutputIndex = 1, vertexOutputCount do
		local output = material:getVertexOutput(vertexOutputIndex)
		outputs[output] = true
	end

	return self:_generateBuildFunctionsShaderVariables(outputs)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param getSource fun(shader: RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource): string
--- @return RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[]
function MaterialPipeline:_generateAncestors(material, getSource)
	local parents = {}

	local currentMaterial = material
	while currentMaterial do
		table.insert(parents, currentMaterial)
		currentMaterial = self.materialsByName[currentMaterial:getParentName()]
	end

	local ancestors = {}
	local parent

	for index = #parents, 1, -1 do
		local parentMaterial = parents[index]

		--- @type string?
		local source = getSource(parentMaterial:getShader())
		if source == "" then
			source = nil
		end

		if source or parentMaterial == material then
			table.insert(ancestors, {
				name = parentMaterial:getName(),
				parent = parent,
				source = source,
			})

			parent = parentMaterial:getName()
		end
	end

	return ancestors
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[]
function MaterialPipeline:_generateShadeAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getShadeShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[]
function MaterialPipeline:_generateMaskAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getMaskShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[]
function MaterialPipeline:_generateLightAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getLightShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.AncestorEntryShaderVariables[]
function MaterialPipeline:_generateLightResolveAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getResolveShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.ShadeShaderVariables
function MaterialPipeline:_generateShadeShaderVariables(material)
	local lightModel = self.lightModelByMaterial[material]

	assert(
		lightModel,
		"material %s has no registered light model",
		material:getName()
	)

	return {
		material = {
			name = material:getName(),
			vertex = {
				outputs = self:_generateShadeVertexOutputsShaderVariables(
					material
				),
				builders = self:_generateMaterialBuildFunctionsShaderVariables(
					material
				),
			},
			ancestors = {
				apply = self:_generateShadeAncestors(material),
			},
		},
		path = {
			properties = MaterialPipeline._getShadePropertiesIncludePath(
				lightModel:getName(),
				material:getName()
			),
			schema = self.propertySchemas:getSchemaIncludePath(
				material:getName()
			),
		},
		attachments = self:_generateGBufferAttachmentShaderVariables(),
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.MaterialPipeline.MaskShaderVariables
function MaterialPipeline:_generateMaskShaderVariables(material)
	local materialName = material:getName()

	return {
		material = {
			name = materialName,
			vertex = {
				outputs = self:_generateMaskVertexOutputsShaderVariables(
					material
				),
				builders = self:_generateMaterialBuildFunctionsShaderVariables(
					material
				),
			},
			ancestors = {
				apply = self:_generateMaskAncestors(material),
			},
		},
		path = {
			properties = MaterialPipeline._getMaskPropertiesIncludePath(
				materialName
			),
			schema = self.propertySchemas:getSchemaIncludePath(materialName),
			vertex = self:_getVertexVariantIncludePath(
				MaterialPipeline.VERTEX_VARIANT_KIND_MASK,
				material
			),
		},
	}
end

--- @private
--- @return RatScratch.Pipeline.MaterialPipeline.OpaqueShaderVariables
function MaterialPipeline:_generateOpaqueShaderVariables()
	local positionOutput = "position"
	return {
		material = {
			vertex = {
				outputs = {
					{
						name = positionOutput,
						fields = self:_generateMaskVertexOutputFieldsShaderVariables(
							positionOutput
						),
					},
				},
				builders = self:_generateBuildFunctionsShaderVariables({
					[positionOutput] = true,
				}),
			},
		},
		path = {
			vertex = self:_getVertexVariantIncludePath(
				MaterialPipeline.VERTEX_VARIANT_KIND_OPAQUE
			),
		},
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.MaterialPipeline.LightMaterialShaderVariables
function MaterialPipeline:_generateLightMaterialShaderVariables(
	material,
	lightModel
)
	local materialVariables =
		self:_generateMaterialLightModelShaderVariables(material)

	return {
		name = material:getName(),
		properties = materialVariables.properties,
		defaults = materialVariables.defaults,
		path = {
			properties = MaterialPipeline._getShadePropertiesIncludePath(
				lightModel:getName(),
				material:getName()
			),
			evaluate = MaterialPipeline._getMaterialLightModelIncludePath(
				material:getName(),
				lightModel:getName()
			),
		},
		ancestors = {
			apply = self:_generateLightAncestors(material),
			resolve = self:_generateLightResolveAncestors(material),
		},
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.MaterialPipeline.LightShaderVariables
function MaterialPipeline:_generateLightShaderVariables(material, lightModel)
	local instanceIndex = self:getLightModelInstanceIndex(material, lightModel)

	assert(
		instanceIndex,
		"material %s has no light model instance for light model %s",
		material:getName(),
		lightModel:getName()
	)

	return {
		material = self:_generateLightMaterialShaderVariables(
			material,
			lightModel
		),
		path = {
			schema = self.propertySchemas:getSchemaIncludePath(
				material:getName()
			),
		},
		attachments = self:_generateGBufferAttachmentShaderVariables(),
		outputFormat = self:getPipelineConfig()
			:getLightModelProperties()
			:getLightOutputFormat(),
	}
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialPipeline:_rebuildMaterialLightModelShaders(baseConfig)
	local result = {}
	for material, lightModels in pairs(self.materialLightModels) do
		for lightModel in pairs(lightModels) do
			result[MaterialPipeline._getMaterialLightModelVirtualPath(
				material:getName(),
				lightModel:getName()
			)] =
				self:_rebuildMaterialTemplateShader(
					lightModel:getTemplateSource("raster"),
					self:_generateMaterialLightModelShaderConfig(
						baseConfig,
						material
					)
				)
		end
	end

	return result
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
function MaterialPipeline:_registerMaterialLightModelPair(material, lightModel)
	local lightModels = self.materialLightModels[material]

	if not lightModels then
		lightModels = {}
		self.materialLightModels[material] = lightModels
	end

	if not lightModels[lightModel] then
		lightModels[lightModel] = true
		self.virtualShadersDirty = true
	end
end

--- @param material string | RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModelName? string
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
function MaterialPipeline:newMaterialInstance(material, lightModelName)
	material = self.materialsByName[material] or material
	--- @cast material RatScratch.Pipeline.Graphics3D.PipelineMaterial

	if not self.materials[material] then
		error(
			string.format(
				"material %s not in material pipeline",
				Object.isType(material) and material:getName() or material
			)
		)
	end

	local lightModel = self:getLightModel(lightModelName)

	assert(
		lightModel:isMaterialCompatible(material, self),
		"material %s is not compatible with light model '%s'",
		material:getName(),
		lightModel:getName()
	)

	local lightModelInstance = self:getLightModelInstance(material, lightModel)

	assert(
		lightModelInstance,
		"no light model instance registered for material '%s' with light model '%s'",
		material:getName(),
		lightModel:getName()
	)

	local propertyInstance =
		self.propertySchemas:newInstance(material:getName())

	local materialInstance = PipelineMaterialInstance(
		self,
		material,
		lightModelInstance,
		propertyInstance
	)
	materialInstance:listen(
		PipelineMaterialInstanceEvent.MODIFY,
		self._onMaterialInstanceModify,
		self
	)

	self.materialInstancesBuffer:register(materialInstance, 1)
	table.insert(self.materialInstancesByIndex, materialInstance)
	self:_rebuildMaterialInstanceUniforms(materialInstance)
	self:_registerMaterialLightModelPair(material, lightModel)

	return materialInstance
end

--- @param materialInstance RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
function MaterialPipeline:freeMaterialInstance(materialInstance)
	assert(
		self.materialInstancesBuffer:has(materialInstance),
		"material instance is not in material pipeline"
	)

	materialInstance:silence(
		PipelineMaterialInstanceEvent.MODIFY,
		self._onMaterialInstanceModify,
		self
	)

	self.materialInstancesBuffer:unregister(materialInstance)

	local propertyInstance = materialInstance:getPropertyInstance()
	propertyInstance:free()
	self.propertySchemas:removeInstance(propertyInstance)

	Table.remove(self.materialInstancesByIndex, materialInstance)
end

--- @private
--- @param event RatScratch.Pipeline.Graphics3D.PipelineMaterialInstanceEvent
--- @param materialInstance RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
function MaterialPipeline:_onMaterialInstanceModify(event, materialInstance)
	self:_rebuildMaterialInstanceUniforms(materialInstance)
end

--- @param materialInstance RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
--- @return integer
function MaterialPipeline:getMaterialInstanceIndex(materialInstance)
	assert(
		self.materialInstancesBuffer:has(materialInstance),
		"material instance is not in material pipeline"
	)

	local index = self.materialInstancesBuffer:getIndexCount(materialInstance)
	return index
end

function MaterialPipeline:compact() end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialPipeline:_verifyParents(material)
	local currentMaterial = material
	local parents = {}

	while currentMaterial do
		assert(
			not parents[currentMaterial],
			"material %s loops (encountered parent %s more than once)",
			material:getName(),
			currentMaterial:getName()
		)

		local parentName = currentMaterial:getParentName()
		assert(
			not parentName or self:_resolveMaterialByName(parentName),
			"material %s has missing parent (%s)",
			currentMaterial:getName(),
			parentName
		)

		parents[currentMaterial] = true
		currentMaterial = self:_resolveMaterialByName(parentName)
	end
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialPipeline:_getMaterialDepth(material)
	local depth = 0
	local currentMaterial = material
	while currentMaterial do
		local parentName = currentMaterial:getParentName()
		if not parentName then
			break
		end

		depth = depth + 1
		currentMaterial = self:_resolveMaterialByName(parentName)
	end

	return depth
end

--- @private
--- @return RatScratch.Pipeline.MaterialPipeline.MaterialsShaderVariables
function MaterialPipeline:_generateMaterialsShaderVariables()
	local materials = {}

	--- @type RatScratch.Pipeline.Graphics3D.PipelineMaterial[]
	local sortedMaterials = {}
	for _, material in ipairs(self.materialsByIndex) do
		self:_verifyParents(material)
		table.insert(sortedMaterials, material)
	end

	--- @type table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, integer>
	local depthByMaterial = {}
	for _, material in ipairs(sortedMaterials) do
		depthByMaterial[material] = self:_getMaterialDepth(material)
	end

	Table.sort(sortedMaterials, 1, #sortedMaterials, function(a, b)
		if a == b then
			return 0
		end

		local aDepth = depthByMaterial[a]
		local bDepth = depthByMaterial[b]
		if aDepth < bDepth then
			return -1
		elseif aDepth > bDepth then
			return 1
		end

		return 0
	end)

	for _, material in ipairs(sortedMaterials) do
		local shader = material:getShader()
		local parentMaterial = self.materialsByName[material:getParentName()]

		local materialInfo = {
			name = material:getName(),
			parent = parentMaterial and parentMaterial:getName() or "None",
			source = {
				vertex = shader:hasVertexShader()
						and shader:getVertexShaderSource()
					or nil,

				fragment = shader:hasFragmentShader()
						and shader:getFragmentShaderSource()
					or nil,
			},
		}

		table.insert(materials, materialInfo)
	end

	return { materials = materials }
end

--- @private
--- @param path string
--- @param config RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialPipeline:_rebuildMaterialTemplateShader(path, config)
	local resource = ResourceLoader.load(
		ShaderFragmentResourceType,
		{ filename = path, options = config }
	)
	if
		not resource:listening(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
	then
		resource:listen(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
		resource:listen(
			ResourceEvent.FREE,
			self._onMaterialTemplateShaderFree,
			self
		)
	end

	return resource
end

--- @private
--- @param event RatScratch.Resource.ResourceEvent
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialPipeline:_onMaterialTemplateShaderModify(event, resource)
	self.materialsDirty = true
end

--- @private
--- @param event RatScratch.Resource.ResourceEvent
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialPipeline:_onMaterialTemplateShaderFree(event, resource)
	resource:silence(
		ResourceEvent.MODIFY,
		self._onMaterialTemplateShaderModify,
		self
	)
	resource:silence(
		ResourceEvent.FREE,
		self._onMaterialTemplateShaderFree,
		self
	)
end

--- @private
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialPipeline:_getSchemaVirtualPaths()
	if self.propertySchemas:getIsPending() then
		return nil
	end

	local virtualPaths = {}

	if not self.propertySchemas:mergeVirtualPaths(virtualPaths) then
		return nil
	end

	return virtualPaths
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param materialIndex integer
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.MaterialPipeline.ShadePropertiesShaderVariables
function MaterialPipeline:_generateShadePropertiesShaderVariables(
	material,
	materialIndex,
	lightModel
)
	return {
		material = self:_generateMaterialFieldShaderVariables(
			material,
			materialIndex,
			lightModel
		),
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param materialIndex integer
--- @return RatScratch.Pipeline.MaterialPipeline.MaskPropertiesShaderVariables
function MaterialPipeline:_generateMaskPropertiesShaderVariables(
	material,
	materialIndex
)
	local materialFieldVariables = self:_generateMaterialFieldValues(
		material,
		self.lightModelByMaterial[material]
	)

	materialFieldVariables.properties = {
		reservedComponents = 0,
		packed = {},
		stores = {},
		loads = {},
		overflow = {},
	}

	return { material = materialFieldVariables }
end

--- @private
--- @param materialName string
--- @return string
function MaterialPipeline._getMaskPropertiesVirtualPath(materialName)
	return ("generated:/Pipeline/Path/Mask/%s/Properties.common.glsl"):format(
		materialName
	)
end

--- @private
--- @param materialName string
--- @return string
function MaterialPipeline._getMaskPropertiesIncludePath(materialName)
	return ("@Generated/Pipeline/Path/Mask/%s/Properties.common.glsl"):format(
		materialName
	)
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param variables? table
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialPipeline:_generateRasterShaderConfig(
	baseConfig,
	virtualPaths,
	variables
)
	return self:_generateShaderConfig(baseConfig, {
		virtualPaths = virtualPaths,
		variables = variables,
	})
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param variables table
--- @param schemaVirtualPaths? table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialPipeline:_getMaterialTemplateShaderConfig(
	baseConfig,
	variables,
	schemaVirtualPaths
)
	return self:_generateShaderConfig(baseConfig, {
		virtualPaths = schemaVirtualPaths,
		variables = variables,
		dependencies = true,
	})
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param fields {
---   virtualPaths?: table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>,
---   variables?: table,
---   dependencies?: boolean,
--- }
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialPipeline:_generateShaderConfig(baseConfig, fields)
	return {
		rootPath = baseConfig.rootPath,
		rootPaths = baseConfig.rootPaths,
		virtualPaths = fields.virtualPaths,
		variables = fields.variables,
		dependencies = fields.dependencies,
	}
end

--- @private
--- @param attributes string[]
--- @return RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialPipeline:_loadVertexVariantShader(attributes)
	local resource = self:getPipelineConfig():loadVertexShader(attributes)
	if
		not resource:listening(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
	then
		resource:listen(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
		resource:listen(
			ResourceEvent.FREE,
			self._onMaterialTemplateShaderFree,
			self
		)
	end

	return resource
end

--- @private
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>, table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialPipeline:_rebuildVertexVariantShaders()
	local visibilityShaders = {}
	local shadeShaders = {}

	visibilityShaders[self:_getVertexVariantPath(
		MaterialPipeline.VERTEX_VARIANT_KIND_OPAQUE
	)] =
		self:_loadVertexVariantShader(MaterialPipeline.VERTEX_OPAQUE_ATTRIBUTES)

	for _, material in ipairs(self.materialsByIndex) do
		if self:getIsMaskParent(material) then
			visibilityShaders[self:_getVertexVariantPath(
				MaterialPipeline.VERTEX_VARIANT_KIND_MASK,
				material
			)] =
				self:_loadVertexVariantShader(
					self:_getVertexVariantAttributes(material)
				)
		end
	end

	for _, material in ipairs(self.materialsByIndex) do
		shadeShaders[self:_getVertexVariantPath(
			MaterialPipeline.VERTEX_VARIANT_KIND_SHADE,
			material
		)] =
			self:_loadVertexVariantShader(
				self:_getVertexVariantAttributes(material)
			)
	end

	return visibilityShaders, shadeShaders
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialPipeline:_rebuildShadeTemplateShaders(baseConfig)
	local result = {}

	for materialIndex, material in ipairs(self.materialsByIndex) do
		local lightModel = self.lightModelByMaterial[material]

		result[MaterialPipeline._getShadePropertiesVirtualPath(
			lightModel:getName(),
			material:getName()
		)] =
			self:_rebuildMaterialTemplateShader(
				"@Pipeline/Base/MaterialProperties/MaterialProperties.template.glsl",
				self:_getMaterialTemplateShaderConfig(
					baseConfig,
					self:_generateShadePropertiesShaderVariables(
						material,
						materialIndex,
						lightModel
					)
				)
			)
	end

	for lightModelInstanceIndex = 1, self:getLightModelInstanceCount() do
		local lightModelInstance =
			self:getLightModelInstanceByIndex(lightModelInstanceIndex)
		local lightModel = lightModelInstance:getLightModel()
		local material = lightModelInstance:getMaterial()

		local propertiesPath = MaterialPipeline._getShadePropertiesVirtualPath(
			lightModel:getName(),
			material:getName()
		)

		if not result[propertiesPath] then
			result[propertiesPath] = self:_rebuildMaterialTemplateShader(
				"@Pipeline/Base/MaterialProperties/MaterialProperties.template.glsl",
				self:_getMaterialTemplateShaderConfig(
					baseConfig,
					self:_generateShadePropertiesShaderVariables(
						material,
						self.materialToIndex[material],
						lightModel
					)
				)
			)
		end
	end

	return result
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialPipeline:_rebuildMaskTemplateShaders(baseConfig)
	local result = {}

	for materialIndex, material in ipairs(self.materialsByIndex) do
		if self:getIsMaskParent(material) then
			result[MaterialPipeline._getMaskPropertiesVirtualPath(
				material:getName()
			)] =
				self:_rebuildMaterialTemplateShader(
					"@Pipeline/Base/MaterialProperties/MaterialProperties.template.glsl",
					self:_getMaterialTemplateShaderConfig(
						baseConfig,
						self:_generateMaskPropertiesShaderVariables(
							material,
							materialIndex
						)
					)
				)
		end
	end

	return result
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param variables table
--- @param schemaVirtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>?
function MaterialPipeline:_rebuildMaterialTemplateShadersPass(
	baseConfig,
	variables,
	schemaVirtualPaths
)
	local config = self:_getMaterialTemplateShaderConfig(
		baseConfig,
		variables,
		schemaVirtualPaths
	)

	local result = {
		["generated:/Pipeline/Material/Fragment.common.glsl"] = self:_rebuildMaterialTemplateShader(
			"@Pipeline/Base/Material/Fragment.template.glsl",
			config
		),
		["generated:/Pipeline/Material/Vertex.vert.glsl"] = self:_rebuildMaterialTemplateShader(
			"@Pipeline/Base/Material/Vertex.template.glsl",
			config
		),
		[MaterialPipeline.APPLY_LIGHTS_VIRTUAL_PATH] = self:_rebuildMaterialTemplateShader(
			"@Pipeline/Base/Light/ApplyLights.template.glsl",
			config
		),
	}

	local success = self.propertySchemas:mergeVirtualShaders(result)
	success = success and self:getPipelineConfig():mergeVirtualShaders(result)

	if not success then
		return nil
	end

	return result
end

--- @private
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param ... table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return boolean
function MaterialPipeline:_mergeVirtualPaths(virtualPaths, ...)
	for sourceIndex = 1, select("#", ...) do
		local shaderFragmentResources = select(sourceIndex, ...)

		for _, shaderFragmentResource in pairs(shaderFragmentResources) do
			if not shaderFragmentResource:getIsReady() then
				return false
			end
		end
	end

	for sourceIndex = 1, select("#", ...) do
		local shaderFragmentResources = select(sourceIndex, ...)

		for filename, shaderFragmentResource in pairs(shaderFragmentResources) do
			virtualPaths[filename] = {
				source = shaderFragmentResource:get().source,
				dependencies = ResourceLoader.getDependencies(
					shaderFragmentResource:getID()
				) or {},
			}
		end
	end

	return true
end

--- @private
--- @param ... table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
function MaterialPipeline:_getShaderVirtualPaths(...)
	local virtualPaths = {}

	assert(
		self:_mergeVirtualPaths(virtualPaths, ...),
		"virtual shader pool is not ready"
	)

	return virtualPaths
end

--- @private
--- @param requested table<string, boolean>
--- @param virtualPathOverrides? table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @param ... table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialPipeline:_resolveScopedVirtualPaths(
	requested,
	virtualPathOverrides,
	...
)
	local virtualPaths = {}

	for requestedPath in pairs(requested) do
		local shaderFragmentResource = virtualPathOverrides
			and virtualPathOverrides[requestedPath]

		if shaderFragmentResource == nil then
			for sourceIndex = 1, select("#", ...) do
				local bucketResource = select(sourceIndex, ...)[requestedPath]

				if bucketResource ~= nil then
					shaderFragmentResource = bucketResource
					break
				end
			end
		end

		if
			shaderFragmentResource == nil
			or not shaderFragmentResource:getIsReady()
		then
			return nil
		end

		virtualPaths[requestedPath] = {
			source = shaderFragmentResource:get().source,
			dependencies = ResourceLoader.getDependencies(
				shaderFragmentResource:getID()
			) or {},
		}
	end

	return virtualPaths
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @param extraVirtualPaths table<string, boolean>
--- @param virtualPathOverrides? table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialPipeline:_getComputeVirtualPaths(
	material,
	lightModel,
	extraVirtualPaths,
	virtualPathOverrides
)
	local lightModelName = lightModel:getName()
	local materialName = material:getName()

	local schemaVirtualShaders =
		self.propertySchemas:getSchemaVirtualShaders(materialName)

	local requested = {}
	for virtualPath in pairs(schemaVirtualShaders) do
		requested[virtualPath] = true
	end
	requested[MaterialPipeline._getShadePropertiesVirtualPath(
		lightModelName,
		materialName
	)] =
		true
	for extraVirtualPath in pairs(extraVirtualPaths) do
		requested[extraVirtualPath] = true
	end
	if virtualPathOverrides then
		for virtualPath in pairs(virtualPathOverrides) do
			requested[virtualPath] = true
		end
	end

	return self:_resolveScopedVirtualPaths(
		requested,
		virtualPathOverrides,
		schemaVirtualShaders,
		self.virtualShaders.deferred,
		self.virtualShaders.shade
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialPipeline:_getMaskVirtualPaths(material)
	local materialName = material:getName()
	local schemaVirtualShaders =
		self.propertySchemas:getSchemaVirtualShaders(materialName)

	local requested = {}
	for virtualPath in pairs(schemaVirtualShaders) do
		requested[virtualPath] = true
	end
	requested[MaterialPipeline._getMaskPropertiesVirtualPath(materialName)] =
		true
	requested[self:_getVertexVariantPath(
		MaterialPipeline.VERTEX_VARIANT_KIND_MASK,
		material
	)] =
		true

	return self:_resolveScopedVirtualPaths(
		requested,
		nil,
		schemaVirtualShaders,
		self.virtualShaders.mask
	)
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
function MaterialPipeline:_rebuildDeferredShaders(
	qualityPreset,
	baseConfig,
	virtualPaths
)
	local config = self:_generateRasterShaderConfig(baseConfig, virtualPaths)

	return {
		draw = self:getPipelineRuntime():loadShader(
			"@Pipeline/Base/Deferred/Fragment.frag.glsl",
			"@Pipeline/Base/Vertex/Vertex.vert.glsl",
			qualityPreset,
			config
		),
		light = self:getPipelineRuntime():loadShader(
			"@Pipeline/Base/Deferred/Light.frag.glsl",
			"@Pipeline/Base/Deferred/Light.vert.glsl",
			qualityPreset,
			config
		),
	}
end

local FORWARD_PATHS_BY_TECHNIQUE = {
	opaque = "@Pipeline/Base/Forward/Technique/Opaque.frag.glsl",
	blend = "@Pipeline/Base/Forward/Technique/Blend.frag.glsl",
	mask = "@Pipeline/Base/Forward/Technique/Mask.frag.glsl",
}

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
function MaterialPipeline:_rebuildForwardShaders(
	qualityPreset,
	baseConfig,
	virtualPaths,
	technique
)
	local config = self:_generateRasterShaderConfig(baseConfig, virtualPaths)

	return {
		draw = self:getPipelineRuntime():loadShader(
			FORWARD_PATHS_BY_TECHNIQUE[technique],
			"@Pipeline/Base/Vertex/Vertex.vert.glsl",
			qualityPreset,
			config
		),
	}
end

local DEPTH_PATHS_BY_TECHNIQUE = {
	opaque = "@Pipeline/Base/Depth/Technique/Opaque.frag.glsl",
	mask = "@Pipeline/Base/Depth/Technique/Mask.frag.glsl",
}

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
function MaterialPipeline:_rebuildDepthShaders(
	qualityPreset,
	baseConfig,
	virtualPaths,
	technique
)
	local config = self:_generateRasterShaderConfig(baseConfig, virtualPaths)

	return {
		draw = self:getPipelineRuntime():loadShader(
			DEPTH_PATHS_BY_TECHNIQUE[technique],
			"@Pipeline/Base/Vertex/Vertex.vert.glsl",
			qualityPreset,
			config
		),
	}
end

local OPAQUE_VERTEX_PATH = "@Pipeline/Base/Depth/Opaque/Vertex.vert.glsl"

local VISIBILITY_OPAQUE_PATHS = {
	fragment = "@Pipeline/Base/Visibility/Opaque/Fragment.frag.glsl",
	vertex = OPAQUE_VERTEX_PATH,
}

local SHADOW_OPAQUE_PATHS = {
	fragment = "@Pipeline/Base/Shadow/Opaque/Fragment.frag.glsl",
	vertex = OPAQUE_VERTEX_PATH,
}

local MASK_VERTEX_PATH = "@Pipeline/Base/Depth/Mask/Vertex.vert.glsl"

local VISIBILITY_MASK_FRAGMENT_PATH =
	"@Pipeline/Base/Visibility/Mask/Fragment.frag.glsl"

local SHADOW_MASK_FRAGMENT_PATH =
	"@Pipeline/Base/Shadow/Mask/Fragment.frag.glsl"

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialPipeline:_rebuildVisibilityOpaqueShader(
	qualityPreset,
	baseConfig
)
	local variantPath =
		self:_getVertexVariantPath(MaterialPipeline.VERTEX_VARIANT_KIND_OPAQUE)
	local virtualPaths = self:_resolveScopedVirtualPaths(
		{ [variantPath] = true },
		nil,
		self.virtualShaders.visibility
	)

	assert(
		virtualPaths,
		"virtual shader pool is not ready for opaque visibility"
	)

	local config = self:_generateRasterShaderConfig(
		baseConfig,
		virtualPaths,
		self:_generateOpaqueShaderVariables()
	)

	return self:getPipelineRuntime():loadShader(
		VISIBILITY_OPAQUE_PATHS.fragment,
		VISIBILITY_OPAQUE_PATHS.vertex,
		qualityPreset,
		config
	)
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialPipeline:_rebuildShadowOpaqueShader(qualityPreset, baseConfig)
	local variantPath =
		self:_getVertexVariantPath(MaterialPipeline.VERTEX_VARIANT_KIND_OPAQUE)
	local virtualPaths = self:_resolveScopedVirtualPaths(
		{ [variantPath] = true },
		nil,
		self.virtualShaders.shadow
	)

	assert(virtualPaths, "virtual shader pool is not ready for opaque shadow")

	local config = self:_generateRasterShaderConfig(
		baseConfig,
		virtualPaths,
		self:_generateOpaqueShaderVariables()
	)

	return self:getPipelineRuntime():loadShader(
		SHADOW_OPAQUE_PATHS.fragment,
		SHADOW_OPAQUE_PATHS.vertex,
		qualityPreset,
		config
	)
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param fragmentPath string
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialPipeline:_rebuildMaskShaders(
	qualityPreset,
	baseConfig,
	fragmentPath
)
	local result = {}

	for materialIndex, material in ipairs(self.materialsByIndex) do
		if self:getIsMaskParent(material) then
			local virtualPaths = self:_getMaskVirtualPaths(material)
			assert(
				virtualPaths,
				"virtual shader pool is not ready for mask material %s",
				material:getName()
			)

			local config = self:_getMaterialTemplateShaderConfig(
				baseConfig,
				self:_generateMaskShaderVariables(material),
				virtualPaths
			)

			result[materialIndex] = self:getPipelineRuntime():loadShader(
				fragmentPath,
				MASK_VERTEX_PATH,
				qualityPreset,
				config
			)
		end
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialPipeline:_rebuildShadeShaders(qualityPreset, baseConfig)
	local result = {}

	for materialIndex, material in ipairs(self.materialsByIndex) do
		local variables = self:_generateShadeShaderVariables(material)
		local shadeVariantPath = self:_getVertexVariantPath(
			MaterialPipeline.VERTEX_VARIANT_KIND_SHADE,
			material
		)
		local shadeVariantResource = self.virtualShaders.shade[shadeVariantPath]
		assert(
			shadeVariantResource,
			"shade vertex variant is not ready for material %s",
			material:getName()
		)
		local virtualPaths = self:_getComputeVirtualPaths(
			material,
			self.lightModelByMaterial[material],
			{},
			{
				[MaterialPipeline.VERTEX_FULL_VIRTUAL_PATH] = shadeVariantResource,
			}
		)

		assert(
			virtualPaths,
			"virtual shader pool is not ready for material %s",
			material:getName()
		)

		result[materialIndex] = self:getPipelineRuntime():loadComputeShader(
			"@Pipeline/Base/Opaque/Shade.compute.glsl",
			qualityPreset,
			self:_generateShaderConfig(baseConfig, {
				virtualPaths = virtualPaths,
				variables = variables,
			})
		)
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialPipeline:_rebuildLightShaders(qualityPreset, baseConfig)
	local result = {}

	for lightModelInstanceIndex = 1, self:getLightModelInstanceCount() do
		local lightModelInstance =
			self:getLightModelInstanceByIndex(lightModelInstanceIndex)
		local material = lightModelInstance:getMaterial()
		local lightModel = lightModelInstance:getLightModel()

		local variables =
			self:_generateLightShaderVariables(material, lightModel)
		local virtualPaths =
			self:_getComputeVirtualPaths(material, lightModel, {
				[MaterialPipeline._getMaterialLightModelVirtualPath(
					material:getName(),
					lightModel:getName()
				)] = true,
			})

		assert(
			virtualPaths,
			"virtual shader pool is not ready for light model %s",
			lightModel:getName()
		)

		result[lightModelInstanceIndex] = self:getPipelineRuntime()
			:loadComputeShader(
				"@Pipeline/Base/Opaque/Light.compute.glsl",
				qualityPreset,
				self:_generateShaderConfig(baseConfig, {
					virtualPaths = virtualPaths,
					variables = variables,
				})
			)
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
function MaterialPipeline:_rebuildShaders(qualityPreset, baseConfig)
	local deferredVirtualPaths =
		self:_getShaderVirtualPaths(self.virtualShaders.deferred)
	local forwardVirtualPaths =
		self:_getShaderVirtualPaths(self.virtualShaders.forward)
	local depthVirtualPaths =
		self:_getShaderVirtualPaths(self.virtualShaders.depth)

	self.shaders[qualityPreset] = {
		deferred = {
			opaque = self:_rebuildDeferredShaders(
				qualityPreset,
				baseConfig,
				deferredVirtualPaths
			),
		},
		forward = {
			opaque = self:_rebuildForwardShaders(
				qualityPreset,
				baseConfig,
				forwardVirtualPaths,
				"opaque"
			),
			blend = self:_rebuildForwardShaders(
				qualityPreset,
				baseConfig,
				forwardVirtualPaths,
				"blend"
			),
			mask = self:_rebuildForwardShaders(
				qualityPreset,
				baseConfig,
				forwardVirtualPaths,
				"mask"
			),
		},
		depth = {
			opaque = self:_rebuildDepthShaders(
				qualityPreset,
				baseConfig,
				depthVirtualPaths,
				"opaque"
			),
			mask = self:_rebuildDepthShaders(
				qualityPreset,
				baseConfig,
				depthVirtualPaths,
				"mask"
			),
		},
		shadow = {
			opaque = {
				draw = self:_rebuildShadowOpaqueShader(
					qualityPreset,
					baseConfig
				),
			},
			mask = self:_rebuildMaskShaders(
				qualityPreset,
				baseConfig,
				SHADOW_MASK_FRAGMENT_PATH
			),
		},
		visibility = {
			opaque = {
				draw = self:_rebuildVisibilityOpaqueShader(
					qualityPreset,
					baseConfig
				),
			},
			mask = self:_rebuildMaskShaders(
				qualityPreset,
				baseConfig,
				VISIBILITY_MASK_FRAGMENT_PATH
			),
		},
	}

	self.computeShaders[qualityPreset] = {
		shade = self:_rebuildShadeShaders(qualityPreset, baseConfig),
		light = self:_rebuildLightShaders(qualityPreset, baseConfig),
	}

	self:_validateShaderCompatibility(qualityPreset, "shade")
	self:_validateShaderCompatibility(qualityPreset, "light")
end

--- @private
--- @param qualityPreset string
--- @param stage string
function MaterialPipeline:_validateShaderCompatibility(qualityPreset, stage)
	local threadgroupSize
	local count = stage == "shade" and self:getMaterialCount()
		or self:getLightModelInstanceCount()

	for index = 1, count do
		local shaderResource =
			self:getComputeShader(qualityPreset, stage, index)

		if shaderResource and shaderResource:getIsReady() then
			local localX, localY =
				shaderResource:get():getLocalThreadgroupSize()
			local size = stage == "shade" and localX or localX * localY

			if not threadgroupSize then
				threadgroupSize = size
			else
				assert(
					threadgroupSize == size,
					"%s shader %d has local threadgroup size %d but an earlier shader used %d",
					stage,
					index,
					size,
					threadgroupSize
				)
			end
		end
	end
end

--- @private
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialPipeline:_getShaderPreprocessorBaseConfig()
	self.baseConfig = self.baseConfig or PipelineConfig.getDefaultShaderRoots()

	return self.baseConfig
end

--- @private
--- @return boolean
function MaterialPipeline:_buildVirtualShaders()
	if self.propertySchemas:update() then
		self:_rebuildAllMaterialInstanceUniforms()
	end

	local schemaVirtualPaths = self:_getSchemaVirtualPaths()
	if schemaVirtualPaths == nil then
		return false
	end

	local variables = self:_generateMaterialsShaderVariables()
	local baseConfig = self:_getShaderPreprocessorBaseConfig()

	local materialShaders = self:_rebuildMaterialTemplateShadersPass(
		baseConfig,
		variables,
		schemaVirtualPaths
	)
	local shadeShaders = self:_rebuildShadeTemplateShaders(baseConfig)
	local maskTemplateShaders = self:_rebuildMaskTemplateShaders(baseConfig)

	if materialShaders == nil or shadeShaders == nil then
		return false
	end

	local visibilityVertexVariants, shadeVertexVariants =
		self:_rebuildVertexVariantShaders()

	local deferredShaders = Table.cloneHash(materialShaders)
	local forwardShaders = Table.cloneHash(materialShaders)
	local depthShaders = Table.cloneHash(materialShaders)
	local visibilityShaders = Table.cloneHash(materialShaders)
	local shadowShaders = Table.cloneHash(materialShaders)
	local maskShaders = {}
	visibilityShaders[MaterialPipeline.APPLY_LIGHTS_VIRTUAL_PATH] = nil
	shadowShaders[MaterialPipeline.APPLY_LIGHTS_VIRTUAL_PATH] = nil
	for filename, shaderFragmentResource in pairs(visibilityVertexVariants) do
		visibilityShaders[filename] = shaderFragmentResource
		shadowShaders[filename] = shaderFragmentResource
		maskShaders[filename] = shaderFragmentResource
	end
	for filename, shaderFragmentResource in pairs(maskTemplateShaders) do
		maskShaders[filename] = shaderFragmentResource
	end
	for filename, shaderFragmentResource in pairs(shadeVertexVariants) do
		shadeShaders[filename] = shaderFragmentResource
	end

	local evaluateShaders = self:_rebuildMaterialLightModelShaders(baseConfig)
	for filename, shaderFragmentResource in pairs(evaluateShaders) do
		deferredShaders[filename] = shaderFragmentResource
	end

	self.virtualShaders = {
		deferred = deferredShaders,
		forward = forwardShaders,
		depth = depthShaders,
		visibility = visibilityShaders,
		shadow = shadowShaders,
		mask = maskShaders,
		shade = shadeShaders,
	}

	return true
end

--- @private
function MaterialPipeline:_rebuildMaterialShaders()
	local baseConfig = self:_getShaderPreprocessorBaseConfig()

	local runtime = self:getPipelineRuntime()
	for i = 1, runtime:getQualityPresetCount() do
		self:_rebuildShaders(runtime:getQualityPreset(i), baseConfig)
	end
end

--- @param qualityPreset string
--- @param stage RatScratch.Pipeline.MaterialPipeline.ShaderStage
--- @param lightModelInstanceIndex integer
--- @return RatScratch.Resource.Resource<love.Shader>?
function MaterialPipeline:getComputeShader(
	qualityPreset,
	stage,
	lightModelInstanceIndex
)
	local shaders = self.computeShaders[qualityPreset]

	return shaders
			and shaders[stage]
			and shaders[stage][lightModelInstanceIndex]
		or nil
end

MaterialPipeline.DUMMY_SHADER_RESOURCE = Resource(-1)

--- @param qualityPreset string
--- @param pass RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- @return boolean
function MaterialPipeline:getIsPending(qualityPreset, pass, technique)
	if
		self.materialsDirty
		or self.virtualShadersDirty
		or self.materialIndexesDirty
	then
		return true
	end

	local passShaders = self.shaders[qualityPreset]
		and self.shaders[qualityPreset][pass]
	local techniqueShaders = passShaders and passShaders[technique]
	if not techniqueShaders then
		return true
	end

	for _, resource in pairs(techniqueShaders) do
		if not resource:getIsReady() then
			return true
		end
	end

	return false
end

--- @param qualityPreset string
--- @param pass RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- @param slot RatScratch.Pipeline.MaterialPipeline.ShaderSlot
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialPipeline:getShader(qualityPreset, pass, technique, slot)
	return (
		self.shaders[qualityPreset]
		and self.shaders[qualityPreset][pass]
		and self.shaders[qualityPreset][pass][technique]
		and self.shaders[qualityPreset][pass][technique][slot]
	) or MaterialPipeline.DUMMY_SHADER_RESOURCE
end

--- @private
function MaterialPipeline:_rebuildMaterials()
	local maxMaterialReservedComponents = 0

	Table.clear(self.materialToIndex)
	for index, material in ipairs(self.materialsByIndex) do
		self.materialToIndex[material] = index
		local reservedComponents =
			self:_calculateMaterialReservedComponents(material)
		self.reservedComponents[material] = reservedComponents
		maxMaterialReservedComponents =
			math.max(maxMaterialReservedComponents, reservedComponents)
	end

	self.maxMaterialReservedComponents = maxMaterialReservedComponents
	self:_rebuildAllMaterialInstanceUniforms()
end

--- @private
function MaterialPipeline:_rebuildAllMaterialInstanceUniforms()
	for _, materialInstance in ipairs(self.materialInstancesByIndex) do
		self:_rebuildMaterialInstanceUniforms(materialInstance)
	end
end

--- @private
--- @param materialInstance RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
function MaterialPipeline:_rebuildMaterialInstanceUniforms(materialInstance)
	local material = materialInstance:getMaterial()
	local index = self.materialToIndex[material]

	local propertyInstance = materialInstance:getPropertyInstance()
	local propertyIndex, propertyCount = 0, 0
	if self.propertySchemas:getUniformsBuffer():has(propertyInstance) then
		propertyIndex, propertyCount =
			self.propertySchemas:getIndexCount(propertyInstance)
		propertyIndex = propertyIndex - 1
	end

	local lightModelInstanceIndex = materialInstance
		:getLightModelInstance()
		:getIndex() - 1

	self.materialInstancesBuffer:set(
		materialInstance,
		1,
		1,
		index - 1,
		PipelineMaterialInstance.ALPHA_MODE[materialInstance:getAlphaMode()],
		propertyIndex,
		propertyCount,
		lightModelInstanceIndex
	)
end

--- @private
function MaterialPipeline:_flushMaterialInstances()
	local relocated = self.propertySchemas:update()

	self.materialDefinitionsBuffer:flush()

	if relocated then
		self:_rebuildAllMaterialInstanceUniforms()
	end

	self.materialInstancesBuffer:flush()
end

--- @private
--- @return boolean
function MaterialPipeline:_getIsVirtualShaderPoolReady()
	if self.virtualShaders == nil then
		return false
	end

	for _, shaderFragmentResources in pairs(self.virtualShaders) do
		for _, shaderFragmentResource in pairs(shaderFragmentResources) do
			if not shaderFragmentResource:getIsReady() then
				return false
			end
		end
	end

	return true
end

function MaterialPipeline:flush()
	if self.propertySchemas:getIsPending() then
		self.virtualShadersDirty = true
	end

	if self.materialIndexesDirty then
		self:_rebuildMaterials()
		self.materialIndexesDirty = false
	end

	if self.virtualShadersDirty then
		if self:_buildVirtualShaders() then
			self.virtualShadersDirty = false
		end
	end

	if
		self.materialsDirty
		and not self.virtualShadersDirty
		and self:_getIsVirtualShaderPoolReady()
	then
		self:_rebuildMaterialShaders()
		self.materialsDirty = false
	end
end

function MaterialPipeline:update()
	self:_flushMaterialInstances()
end

return MaterialPipeline
