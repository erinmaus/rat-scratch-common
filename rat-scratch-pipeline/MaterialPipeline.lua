local PATH = ...
local assert = require("rat-scratch-common").Debug.assert
local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local Text = require("rat-scratch-common").Text
local LightModelRegistry =
	require("rat-scratch-pipeline.impl.LightModelRegistry")
local MaterialRegistry = require("rat-scratch-pipeline.impl.MaterialRegistry")
local MaterialShaders = require("rat-scratch-pipeline.impl.MaterialShaders")
local Pipeline = require("rat-scratch-pipeline.impl.Pipeline")
local PipelineBuffer = require("rat-scratch-pipeline.Buffer.PipelineBuffer")
local PipelineMaterial =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterial")
local PipelineMaterialInstance =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialInstance")
local PipelineMaterialInstanceEvent =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialInstanceEvent")
local PropertyBufferSchemaRegistry =
	require("rat-scratch-pipeline.Buffer.PropertyBufferSchemaRegistry")
local RatScratchModule = require("lib.rat-scratch-module")
local json = require("lib.json")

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
--- | "shadeLight"

--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderSlot string | integer
--- @alias RatScratch.Pipeline.MaterialPipeline.ShaderResource RatScratch.Resource.Resource<love.Shader>

--- @alias RatScratch.Pipeline.MaterialPipeline.TechniqueShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderSlot, RatScratch.Pipeline.MaterialPipeline.ShaderResource>
--- @alias RatScratch.Pipeline.MaterialPipeline.PassShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderTechnique, RatScratch.Pipeline.MaterialPipeline.TechniqueShaders>
--- @alias RatScratch.Pipeline.MaterialPipeline.PresetShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderPass, RatScratch.Pipeline.MaterialPipeline.PassShaders>
--- @alias RatScratch.Pipeline.MaterialPipeline.Shaders table<string, RatScratch.Pipeline.MaterialPipeline.PresetShaders>

--- @alias RatScratch.Pipeline.MaterialPipeline.ComputeStageShaders table<integer, RatScratch.Pipeline.MaterialPipeline.ShaderResource>
--- @alias RatScratch.Pipeline.MaterialPipeline.ComputePresetShaders table<RatScratch.Pipeline.MaterialPipeline.ShaderStage, RatScratch.Pipeline.MaterialPipeline.ComputeStageShaders>
--- @alias RatScratch.Pipeline.MaterialPipeline.ComputeShaders table<string, RatScratch.Pipeline.MaterialPipeline.ComputePresetShaders>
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

--- @class RatScratch.Pipeline.MaterialPipeline : RatScratch.Pipeline.impl.Pipeline
--- @field private materialIndexesDirty boolean
--- @field private materialRegistry RatScratch.Pipeline.impl.MaterialRegistry
--- @field private materialInstancesByIndex RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance[]
--- @field private materialInstancesBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance>
--- @field private materialDefinitionsBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<RatScratch.Pipeline.Graphics3D.PipelineMaterial>
--- @field private propertySchemas RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry
--- @field private materialShaders RatScratch.Pipeline.impl.MaterialShaders
--- @field private lightModelRegistry RatScratch.Pipeline.impl.LightModelRegistry
--- @field private lightModelRegistryRevision integer
--- @field private defaultLightModelName string
--- @field private maxMaterialReservedComponents integer
--- @overload fun(pipelines: RatScratch.Pipeline.Pipelines): RatScratch.Pipeline.MaterialPipeline
local MaterialPipeline = Object(Pipeline)

MaterialPipeline.DEFAULT_LIGHT_MODEL_NAME = "PBR"

MaterialPipeline.DEFAULT_LIGHT_MATERIAL =
	MaterialRegistry.DEFAULT_LIGHT_MATERIAL

MaterialPipeline.MATERIAL_INSTANCES_FORMAT = {
	{ location = 0, name = "materialDefinitionIndex", format = "uint32" },
	{ location = 1, name = "alphaMode", format = "uint32" },
	{ location = 2, name = "propertyIndexCount", format = "uint32vec2" },
	{ location = 3, name = "lightModelInstanceIndex", format = "uint32" },
	{ location = 4, name = "materialLightModelIndex", format = "uint32" },
}

MaterialPipeline.DEFAULT_MATERIAL_INSTANCES_COUNT = 1024

MaterialPipeline.DEFAULT_MATERIAL_DEFINITIONS_COUNT = 1024

MaterialPipeline.MATERIAL_DEFINITIONS_FORMAT = {
	{ location = 0, name = "lightModelIndex", format = "uint32" },
	{ location = 1, name = "reservedComponents", format = "uint32" },
	{ location = 2, name = "maskMaterialDefinitionIndex", format = "uint32" },
	{ location = 3, name = "blendMaterialDefinitionIndex", format = "uint32" },
}

MaterialPipeline.MASK_MATERIAL_NONE = 0xFFFFFFFF

--- @param pipelines RatScratch.Pipeline.Pipelines
function MaterialPipeline:new(pipelines)
	Pipeline.new(self, pipelines)

	self.defaultLightModelName = MaterialPipeline.DEFAULT_LIGHT_MODEL_NAME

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

	self.materialIndexesDirty = true
end

function MaterialPipeline:attach()
	self.materialRegistry = MaterialRegistry(self:getPipelineConfig())
	self.lightModelRegistry =
		LightModelRegistry(self.materialRegistry, self.defaultLightModelName)
	self.lightModelRegistryRevision = 0
	self.propertySchemas =
		PropertyBufferSchemaRegistry("Material", self:getPipelines())
	self.materialShaders = MaterialShaders(
		self:getPipelineRuntime(),
		self:getPipelineConfig(),
		self.propertySchemas,
		self.materialRegistry,
		self.lightModelRegistry
	)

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
		not self.materialRegistry:has(material),
		"material %s already exists in material pipeline",
		material:getName()
	)

	assert(
		not self.materialRegistry:getByName(material:getName()),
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

	local defaultLightModel = self.lightModelRegistry:getLightModel()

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
		self:_assertParentVertexOutputs(material, maskMaterial, "mask")
	end

	local blendMaterial = self:getResolvedBlendMaterial(material)
	if blendMaterial and blendMaterial ~= material then
		self:_assertParentVertexOutputs(material, blendMaterial, "blend")
	end

	self.materialRegistry:register(material)
	self.lightModelRegistry:registerMaterial(material)
	self:_syncLightModelRegistryRevision()

	local maskMaterialDefinitionIndex = maskMaterial
			and (self.materialRegistry:getIndex(maskMaterial) - 1)
		or MaterialPipeline.MASK_MATERIAL_NONE

	local blendMaterialDefinitionIndex = blendMaterial
			and (self.materialRegistry:getIndex(blendMaterial) - 1)
		or MaterialPipeline.MASK_MATERIAL_NONE

	local reservedComponents =
		self.materialRegistry:getReservedComponents(material)
	self.maxMaterialReservedComponents =
		math.max(self.maxMaterialReservedComponents, reservedComponents)

	local defaultLightModelIndex =
		self.lightModelRegistry:getLightModelIndex(defaultLightModel)

	assert(
		defaultLightModelIndex,
		"light model '%s' has no registered index",
		defaultLightModel:getName()
	)

	self.materialDefinitionsBuffer:register(material, 1)
	self.materialDefinitionsBuffer:set(
		material,
		1,
		1,
		defaultLightModelIndex - 1,
		reservedComponents,
		maskMaterialDefinitionIndex,
		blendMaterialDefinitionIndex
	)

	local schema = self.propertySchemas:registerSchema(
		self:_getMaterialSchemaDefinition(material)
	)
	assert(
		self.propertySchemas:getSchemaIndex(schema)
			== self.materialRegistry:getCount(),
		"material and schema registration order diverged"
	)

	self.materialShaders:markVirtualShadersDirty()
	self.materialShaders:markMaterialsDirty()
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param parentMaterial RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param sourceName string
function MaterialPipeline:_assertParentVertexOutputs(
	material,
	parentMaterial,
	sourceName
)
	local vertexOutputs = {}
	for vertexOutputIndex = 1, material:getVertexOutputCount() do
		local output = material:getVertexOutput(vertexOutputIndex)
		vertexOutputs[output] = true
	end

	for vertexOutputIndex = 1, parentMaterial:getVertexOutputCount() do
		local output = parentMaterial:getVertexOutput(vertexOutputIndex)
		assert(
			vertexOutputs[output],
			"material %s inherits %s from '%s' but does not declare vertex output '%s'",
			material:getName(),
			sourceName,
			parentMaterial:getName(),
			output
		)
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
	return self.materialRegistry:getByName(name)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:getParentMaterial(material)
	return self.materialRegistry:getParent(material)
end

--- @private
--- @param name string?
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:_resolveMaterialByName(name)
	return self.materialRegistry:resolveByName(name)
end

--- @protected
--- @return RatScratch.Pipeline.impl.MaterialRegistry
function MaterialPipeline:getMaterialRegistry()
	return self.materialRegistry
end

--- @protected
--- @return RatScratch.Pipeline.impl.LightModelRegistry
function MaterialPipeline:getLightModelRegistry()
	return self.lightModelRegistry
end

--- @protected
--- @return RatScratch.Pipeline.impl.MaterialShaders
function MaterialPipeline:getMaterialShaders()
	return self.materialShaders
end

--- @private
function MaterialPipeline:_syncLightModelRegistryRevision()
	local revision = self.lightModelRegistry:getRevision()
	if revision == self.lightModelRegistryRevision then
		return
	end

	self.lightModelRegistryRevision = revision
	self.materialShaders:markVirtualShadersDirty()
	self.materialIndexesDirty = true
end

--- @param definition RatScratch.Pipeline.LightModelDefinition
function MaterialPipeline:registerLightModel(definition)
	self.lightModelRegistry:registerLightModel(definition)
	self:_syncLightModelRegistryRevision()
end

--- @return integer
function MaterialPipeline:getMaterialCount()
	return self.materialRegistry:getCount()
end

--- @param index integer
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialPipeline:getMaterialByIndex(index)
	return self.materialRegistry:getByIndex(index)
end

--- @return integer
function MaterialPipeline:getMaxMaterialReservedComponents()
	return self.maxMaterialReservedComponents
end

--- @return integer
function MaterialPipeline:getLightModelCount()
	return self.lightModelRegistry:getLightModelCount()
end

--- @param index integer
--- @return RatScratch.Pipeline.LightModel
function MaterialPipeline:getLightModelByIndex(index)
	return self.lightModelRegistry:getLightModelByIndex(index)
end

--- @param name string?
--- @return RatScratch.Pipeline.LightModel
function MaterialPipeline:getLightModel(name)
	return self.lightModelRegistry:getLightModel(name)
end

--- @return integer
function MaterialPipeline:getLightModelInstanceCount()
	return self.lightModelRegistry:getLightModelInstanceCount()
end

--- @param index integer
--- @return RatScratch.Pipeline.LightModelInstance
function MaterialPipeline:getLightModelInstanceByIndex(index)
	return self.lightModelRegistry:getLightModelInstanceByIndex(index)
end

--- @return integer
function MaterialPipeline:getMaterialLightModelCount()
	return self.lightModelRegistry:getMaterialLightModelCount()
end

--- @param index integer
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.LightModel
function MaterialPipeline:getMaterialLightModel(index)
	return self.lightModelRegistry:getMaterialLightModel(index)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.LightModelInstance?
function MaterialPipeline:getLightModelInstance(material, lightModel)
	return self.lightModelRegistry:getLightModelInstance(material, lightModel)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return integer?
function MaterialPipeline:getLightModelInstanceIndex(material, lightModel)
	return self.lightModelRegistry:getLightModelInstanceIndex(
		material,
		lightModel
	)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:getResolvedMaskMaterial(material)
	return self.materialRegistry:getResolvedMaskMaterial(material)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialPipeline:getIsMaskParent(material)
	return self.materialRegistry:getIsMaskParent(material)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialPipeline:getResolvedBlendMaterial(material)
	return self.materialRegistry:getResolvedBlendMaterial(material)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialPipeline:getIsBlendParent(material)
	return self.materialRegistry:getIsBlendParent(material)
end

--- @param key integer | string | RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialPipeline:getMaterialReservedComponents(key)
	local material = self.materialRegistry:getByIndex(key)
		or self.materialRegistry:getByName(key)
		or key
	assert(
		Object.isDerived(PipelineMaterial, Object.getType(material)),
		"material could not be found by key '%s'",
		Object.getType(material) and material:getDebugInfo().shortName or key
	)

	local reserved = self.materialRegistry:getReservedComponents(material)
	self.maxMaterialReservedComponents =
		math.max(self.maxMaterialReservedComponents, reserved)

	return reserved
end

--- @param material string | RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModelName? string
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterialInstance
function MaterialPipeline:newMaterialInstance(material, lightModelName)
	material = self.materialRegistry:getByName(material) or material
	--- @cast material RatScratch.Pipeline.Graphics3D.PipelineMaterial

	if not self.materialRegistry:has(material) then
		error(
			string.format(
				"material %s not in material pipeline",
				Object.isType(material) and material:getName() or material
			)
		)
	end

	local lightModel = self.lightModelRegistry:getLightModel(lightModelName)

	assert(
		self.lightModelRegistry:isMaterialCompatible(material, lightModel),
		"material %s is not compatible with light model '%s'",
		material:getName(),
		lightModel:getName()
	)

	local lightModelInstance =
		self.lightModelRegistry:getLightModelInstance(material, lightModel)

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
function MaterialPipeline:_rebuildMaterials()
	local maxMaterialReservedComponents = 0

	for index = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(index)
		local reservedComponents =
			self.materialRegistry:calculateReservedComponents(material)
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
	local index = self.materialRegistry:getIndex(material)

	local propertyInstance = materialInstance:getPropertyInstance()
	local propertyIndex, propertyCount = 0, 0
	if self.propertySchemas:getUniformsBuffer():has(propertyInstance) then
		propertyIndex, propertyCount =
			self.propertySchemas:getIndexCount(propertyInstance)
		propertyIndex = propertyIndex - 1
	end

	local lightModelInstance = materialInstance:getLightModelInstance()
	local lightModelInstanceIndex = lightModelInstance:getIndex() - 1

	local lightModel = materialInstance:getLightModel()
	local materialLightModelIndex =
		self.lightModelRegistry:getMaterialLightModelIndex(material, lightModel)
	assert(
		materialLightModelIndex,
		"no material-light-model pair registered for material '%s' with light model '%s'",
		material:getName(),
		lightModel:getName()
	)

	self.materialInstancesBuffer:set(
		materialInstance,
		1,
		1,
		index - 1,
		PipelineMaterialInstance.ALPHA_MODE[materialInstance:getAlphaMode()],
		propertyIndex,
		propertyCount,
		lightModelInstanceIndex,
		materialLightModelIndex - 1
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

MaterialPipeline.DUMMY_SHADER_RESOURCE = MaterialShaders.DUMMY_SHADER_RESOURCE

--- @param qualityPreset string
--- @param stage RatScratch.Pipeline.MaterialPipeline.ShaderStage
--- @param shaderIndex integer
--- @return RatScratch.Resource.Resource<love.Shader>?
function MaterialPipeline:getComputeShader(qualityPreset, stage, shaderIndex)
	return self.materialShaders:getComputeShader(
		qualityPreset,
		stage,
		shaderIndex
	)
end

--- @param qualityPreset string
--- @param pass RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- @return boolean
function MaterialPipeline:getIsPending(qualityPreset, pass, technique)
	return self.materialIndexesDirty
		or self.materialShaders:getIsPending(qualityPreset, pass, technique)
end

--- @param qualityPreset string
--- @param pass RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- @param slot RatScratch.Pipeline.MaterialPipeline.ShaderSlot
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialPipeline:getShader(qualityPreset, pass, technique, slot)
	return self.materialShaders:getShader(qualityPreset, pass, technique, slot)
end

function MaterialPipeline:flush()
	if self.propertySchemas:getIsPending() then
		self.materialShaders:markVirtualShadersDirty()
	end

	if self.materialIndexesDirty then
		self:_rebuildMaterials()
		self.materialIndexesDirty = false
	end

	if self.materialShaders:flush() then
		self:_rebuildAllMaterialInstanceUniforms()
	end
end

function MaterialPipeline:update()
	self:_flushMaterialInstances()
end

return MaterialPipeline
