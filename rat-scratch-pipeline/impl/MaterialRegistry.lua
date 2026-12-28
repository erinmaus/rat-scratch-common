local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local Text = require("rat-scratch-common").Text
local assert = require("rat-scratch-common").Debug.assert
local PipelineMaterial =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterial")
local PropertyBufferSchemaRegistry =
	require("rat-scratch-pipeline.Buffer.PropertyBufferSchemaRegistry")

--- @class RatScratch.Pipeline.impl.MaterialRegistry : RatScratch.Common.BaseObject
--- @field private pipelineConfig RatScratch.Pipeline.PipelineConfig
--- @field private materials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, true>
--- @field private materialsByName table<string, RatScratch.Pipeline.Graphics3D.PipelineMaterial>
--- @field private materialsByIndex RatScratch.Pipeline.Graphics3D.PipelineMaterial[]
--- @field private materialToIndex table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, integer>
--- @field private reservedComponents table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, integer>
--- @field private resolvedLightMaterials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.Graphics3D.PipelineMaterial>
--- @field private resolvedMaskMaterials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.Graphics3D.PipelineMaterial | false>
--- @field private resolvedBlendMaterials table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, RatScratch.Pipeline.Graphics3D.PipelineMaterial | false>
--- @overload fun(pipelineConfig: RatScratch.Pipeline.PipelineConfig): RatScratch.Pipeline.impl.MaterialRegistry
local MaterialRegistry = Object()

MaterialRegistry.DEFAULT_LIGHT_MATERIAL = PipelineMaterial.fromDefinition({
	name = "builtin::default",
	passes = { "deferred", "forward" },
	features = {},
	uniforms = {},
	properties = {},
})

--- @param pipelineConfig RatScratch.Pipeline.PipelineConfig
function MaterialRegistry:new(pipelineConfig)
	self.pipelineConfig = pipelineConfig

	self.materials = {}
	self.materialsByName = {}
	self.materialsByIndex = {}
	self.materialToIndex = {}
	self.reservedComponents = {}
	self.resolvedLightMaterials = {}
	self.resolvedMaskMaterials = {}
	self.resolvedBlendMaterials = {}
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialRegistry:register(material)
	self.materials[material] = true
	table.insert(self.materialsByIndex, material)
	local index = #self.materialsByIndex
	self.materialToIndex[material] = index
	self.materialsByName[material:getName()] = material

	return index
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialRegistry:has(material)
	return self.materials[material] == true
end

--- @return integer
function MaterialRegistry:getCount()
	return #self.materialsByIndex
end

--- @param index integer
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialRegistry:getByIndex(index)
	return self.materialsByIndex[index]
end

--- @param name string
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialRegistry:getByName(name)
	return self.materialsByName[name]
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialRegistry:getIndex(material)
	return self.materialToIndex[material]
end

--- @param name string?
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialRegistry:resolveByName(name)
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

		material = MaterialRegistry.DEFAULT_LIGHT_MATERIAL
	end

	return material
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialRegistry:getParent(material)
	return self:getByName(material:getParentName())
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return table<string, boolean>
function MaterialRegistry:getProperties(material)
	local properties = {}
	local visited = {}
	local currentMaterial = material

	while currentMaterial and not visited[currentMaterial] do
		visited[currentMaterial] = true

		for index = 1, currentMaterial:getPropertyCount() do
			properties[currentMaterial:getProperty(index)] = true
		end

		local parentName = currentMaterial:getParentName()
		currentMaterial = parentName and self:resolveByName(parentName) or nil
	end

	return properties
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return string[]
function MaterialRegistry:getOrderedProperties(material)
	local properties = {}
	local fields = self:getProperties(material)
	for propertyName in pairs(fields) do
		table.insert(properties, propertyName)
	end

	Table.sort(properties, 1, #properties, Text.compare)
	return properties
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialRegistry:getDepth(material)
	local depth = 0
	local currentMaterial = material
	while currentMaterial do
		local parentName = currentMaterial:getParentName()
		if not parentName then
			break
		end

		depth = depth + 1
		currentMaterial = self:resolveByName(parentName)
	end

	return depth
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialRegistry:verifyParents(material)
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
			not parentName or self:resolveByName(parentName),
			"material %s has missing parent (%s)",
			currentMaterial:getName(),
			parentName
		)

		parents[currentMaterial] = true
		currentMaterial = self:resolveByName(parentName)
	end
end

--- @param ancestor RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialRegistry:isAncestorOf(ancestor, material)
	local currentMaterial = self:resolveByName(material:getParentName())
	while currentMaterial do
		if currentMaterial == ancestor then
			return true
		end

		currentMaterial = self:resolveByName(currentMaterial:getParentName())
	end

	return false
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialRegistry:getReservedComponents(material)
	local reserved = self.reservedComponents[material]
	if reserved ~= nil then
		return reserved
	end

	return self:calculateReservedComponents(material)
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return integer
function MaterialRegistry:calculateReservedComponents(material)
	local lightModelProperties = self.pipelineConfig:getLightModelProperties()
	local properties = self:getProperties(material)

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

	self.reservedComponents[material] = components
	return components
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial
function MaterialRegistry:getResolvedLightMaterial(material)
	local resolved = self.resolvedLightMaterials[material]
	if resolved ~= nil then
		return resolved
	end

	local result
	if material:getShader():hasLightShader() then
		result = material
	else
		local parent = self:resolveByName(material:getParentName())
		result = parent and self:getResolvedLightMaterial(parent)
			or MaterialRegistry.DEFAULT_LIGHT_MATERIAL
	end

	self.resolvedLightMaterials[material] = result
	return result
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialRegistry:getResolvedMaskMaterial(material)
	local resolved = self.resolvedMaskMaterials[material]
	if resolved ~= nil then
		return resolved or nil
	end

	local result
	if material:getShader():hasMaskShader() then
		result = material
	else
		local parent = self:resolveByName(material:getParentName())
		result = parent and self:getResolvedMaskMaterial(parent)
	end

	if self:has(material) then
		self.resolvedMaskMaterials[material] = result or false
	end

	return result
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialRegistry:getIsMaskParent(material)
	return self:getResolvedMaskMaterial(material) == material
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial?
function MaterialRegistry:getResolvedBlendMaterial(material)
	local resolved = self.resolvedBlendMaterials[material]
	if resolved ~= nil then
		return resolved or nil
	end

	local result
	if material:getShader():hasBlendShader() then
		result = material
	else
		local parent = self:resolveByName(material:getParentName())
		result = parent and self:getResolvedBlendMaterial(parent)
	end

	if self:has(material) then
		self.resolvedBlendMaterials[material] = result or false
	end

	return result
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return boolean
function MaterialRegistry:getIsBlendParent(material)
	return self:getResolvedBlendMaterial(material) == material
end

return MaterialRegistry
