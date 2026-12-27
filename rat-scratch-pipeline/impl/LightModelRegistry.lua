local Object = require("rat-scratch-common").Object
local Search = require("rat-scratch-common").Search
local Text = require("rat-scratch-common").Text
local assert = require("rat-scratch-common").Debug.assert
local LightModel = require("rat-scratch-pipeline.LightModel")
local LightModelInstance = require("rat-scratch-pipeline.LightModelInstance")

--- @alias RatScratch.Pipeline.impl.LightModelRegistry.LightModelInstanceEntry {
---   light: RatScratch.Pipeline.LightModel,
---   material: RatScratch.Pipeline.Graphics3D.PipelineMaterial,
---   properties: string[],
---   instance: RatScratch.Pipeline.LightModelInstance,
--- }

--- @class RatScratch.Pipeline.impl.LightModelRegistry : RatScratch.Common.BaseObject
--- @field private materialRegistry RatScratch.Pipeline.impl.MaterialRegistry
--- @field private defaultLightModelName string
--- @field private lightModels RatScratch.Pipeline.LightModel[]
--- @field private lightModelsByName table<string, RatScratch.Pipeline.LightModel>
--- @field private lightModelsToIndex table<RatScratch.Pipeline.LightModel, integer>
--- @field private lightModelByMaterial table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.LightModel>
--- @field private lightModelInstances RatScratch.Pipeline.LightModelInstance[]
--- @field private lightModelInstancesByLightModel table<RatScratch.Pipeline.LightModel, table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.LightModelInstance>>
--- @field private sortedLightModelInstanceEntries RatScratch.Pipeline.impl.LightModelRegistry.LightModelInstanceEntry[]
--- @field private materialLightModels table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, table<RatScratch.Pipeline.LightModel, integer>>
--- @field private materialLightModelPairs { material: RatScratch.Pipeline.Graphics3D.PipelineMaterial, lightModel: RatScratch.Pipeline.LightModel }[]
--- @field private revision integer
--- @overload fun(materialRegistry: RatScratch.Pipeline.impl.MaterialRegistry, defaultLightModelName: string): RatScratch.Pipeline.impl.LightModelRegistry
local LightModelRegistry = Object()

--- @param materialRegistry RatScratch.Pipeline.impl.MaterialRegistry
--- @param defaultLightModelName string
function LightModelRegistry:new(materialRegistry, defaultLightModelName)
	self.materialRegistry = materialRegistry
	self.defaultLightModelName = defaultLightModelName

	self.lightModels = {}
	self.lightModelsByName = {}
	self.lightModelsToIndex = {}
	self.lightModelByMaterial = {}
	self.lightModelInstances = {}
	self.lightModelInstancesByLightModel = {}
	self.sortedLightModelInstanceEntries = {}
	self.materialLightModels = {}
	self.materialLightModelPairs = {}
	self.revision = 0
end

--- @param definition RatScratch.Pipeline.LightModelDefinition
function LightModelRegistry:registerLightModel(definition)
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

	for index = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(index)
		if self:isMaterialCompatible(material, lightModel) then
			self:_registerLightModelInstanceEntryPair(material, lightModel)
		end
	end

	self.revision = self.revision + 1
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
function LightModelRegistry:registerMaterial(material)
	local defaultLightModel = self:getLightModel(self.defaultLightModelName)
	self.lightModelByMaterial[material] = defaultLightModel

	for index = 1, #self.lightModels do
		local lightModel = self.lightModels[index]
		if self:isMaterialCompatible(material, lightModel) then
			self:_registerLightModelInstanceEntryPair(material, lightModel)
		end
	end

	self.revision = self.revision + 1
end

--- @return integer
function LightModelRegistry:getLightModelCount()
	return #self.lightModels
end

--- @param index integer
--- @return RatScratch.Pipeline.LightModel
function LightModelRegistry:getLightModelByIndex(index)
	return self.lightModels[index]
end

--- @param name string?
--- @return RatScratch.Pipeline.LightModel
function LightModelRegistry:getLightModel(name)
	name = name or self.defaultLightModelName
	local lightModel = self.lightModelsByName[name]

	assert(lightModel, "unknown light model '%s'", name)

	return lightModel
end

--- @param lightModel RatScratch.Pipeline.LightModel
--- @return integer?
function LightModelRegistry:getLightModelIndex(lightModel)
	return self.lightModelsToIndex[lightModel]
end

--- @return integer
function LightModelRegistry:getLightModelInstanceCount()
	return #self.lightModelInstances
end

--- @param index integer
--- @return RatScratch.Pipeline.LightModelInstance
function LightModelRegistry:getLightModelInstanceByIndex(index)
	return self.lightModelInstances[index]
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.LightModelInstance?
function LightModelRegistry:getLightModelInstance(material, lightModel)
	local instances = self.lightModelInstancesByLightModel[lightModel]
	return instances and instances[material] or nil
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return integer?
function LightModelRegistry:getLightModelInstanceIndex(material, lightModel)
	local lightModelInstance = self:getLightModelInstance(material, lightModel)
	return lightModelInstance and lightModelInstance:getIndex()
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.LightModel?
function LightModelRegistry:getLightModelForMaterial(material)
	return self.lightModelByMaterial[material]
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return boolean
function LightModelRegistry:isMaterialCompatible(material, lightModel)
	local visited = {}
	local currentMaterial = material

	while currentMaterial and not visited[currentMaterial] do
		visited[currentMaterial] = true

		for index = 1, currentMaterial:getPropertyCount() do
			if
				not lightModel:hasProperty(currentMaterial:getProperty(index))
			then
				return false
			end
		end

		currentMaterial = self.materialRegistry:getParent(currentMaterial)
	end

	return true
end

--- @return integer
function LightModelRegistry:getMaterialLightModelCount()
	return #self.materialLightModelPairs
end

--- @param index integer
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.LightModel
function LightModelRegistry:getMaterialLightModel(index)
	local pair = self.materialLightModelPairs[index]
	return pair.material, pair.lightModel
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return integer?
function LightModelRegistry:getMaterialLightModelIndex(material, lightModel)
	local lightModels = self.materialLightModels[material]
	return lightModels and lightModels[lightModel] or nil
end

--- @return integer
function LightModelRegistry:getRevision()
	return self.revision
end

--- @private
--- @param left RatScratch.Pipeline.impl.LightModelRegistry.LightModelInstanceEntry
--- @param right RatScratch.Pipeline.impl.LightModelRegistry.LightModelInstanceEntry
--- @return RatScratch.Common.Search.CompareResult
function LightModelRegistry._compareLightModelInstanceEntry(left, right)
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
--- @return RatScratch.Pipeline.impl.LightModelRegistry.LightModelInstanceEntry
function LightModelRegistry:_getLightModelInstanceEntry(lightModel, material)
	local properties = self.materialRegistry:getOrderedProperties(material)

	return {
		light = lightModel,
		material = self.materialRegistry:getResolvedLightMaterial(material),
		properties = properties,
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
function LightModelRegistry:_registerLightModelInstanceEntryPair(
	material,
	lightModel
)
	local entry = self:_getLightModelInstanceEntry(lightModel, material)
	local entries = self.sortedLightModelInstanceEntries

	local entryIndex = Search.lessThanEqual(
		entries,
		entry,
		LightModelRegistry._compareLightModelInstanceEntry
	)

	local existingEntry = entries[entryIndex]

	local lightModelInstance
	if
		existingEntry
		and LightModelRegistry._compareLightModelInstanceEntry(
				existingEntry,
				entry
			)
			== 0
	then
		lightModelInstance = existingEntry.instance
	end

	if not lightModelInstance then
		lightModelInstance = LightModelInstance(
			entry.light,
			entry.properties,
			#self.lightModelInstances + 1,
			material
		)
		entry.instance = lightModelInstance

		table.insert(self.lightModelInstances, lightModelInstance)
		table.insert(entries, entryIndex + 1, entry)
	end

	self:_registerMaterialLightModelPair(material, lightModel)

	self.lightModelInstancesByLightModel[lightModel][material] =
		lightModelInstance
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
function LightModelRegistry:_registerMaterialLightModelPair(
	material,
	lightModel
)
	local lightModels = self.materialLightModels[material]

	if not lightModels then
		lightModels = {}
		self.materialLightModels[material] = lightModels
	end

	if not lightModels[lightModel] then
		local index = #self.materialLightModelPairs + 1
		lightModels[lightModel] = index
		table.insert(self.materialLightModelPairs, {
			material = material,
			lightModel = lightModel,
		})
	end
end

return LightModelRegistry
