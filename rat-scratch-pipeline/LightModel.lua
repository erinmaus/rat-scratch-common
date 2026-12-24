local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert

--- @alias RatScratch.Pipeline.LightModel.Source "ray" | "raster"

--- @class RatScratch.Pipeline.LightModel : RatScratch.Common.BaseObject
--- @field private name string
--- @field private properties string[]
--- @field private propertyNameToIndex table<string, integer>
--- @field private templateSources table<RatScratch.Pipeline.LightModel.Source, string>
--- @overload fun(name: string, properties: string[], sources: table<RatScratch.Pipeline.LightModel.Source, string>): RatScratch.Pipeline.LightModel
local LightModel = Object()

--- @param name string
--- @param properties string[]
--- @param sources table<RatScratch.Pipeline.LightModel.Source, string>
function LightModel:new(name, properties, sources)
	self.name = name
	self.properties = properties
	self.templateSources = sources

	self.propertyNameToIndex = {}
	for index, property in ipairs(properties) do
		self.propertyNameToIndex[property] = index
	end
end

--- @param definition RatScratch.Pipeline.LightModelDefinitionModel
--- @return RatScratch.Pipeline.LightModel
function LightModel.fromDefinition(definition)
	local name = definition.name
	assert(
		type(name) == "string" and #name > 0,
		"light model must declare a non-empty 'name'"
	)

	assert(
		type(definition.shader) == "table",
		"light model '%s' must declare a 'shader' table",
		name
	)
	assert(
		type(definition.shader.raster) == "string"
			and #definition.shader.raster > 0,
		"light model '%s' must declare a 'shader.raster' template source",
		name
	)

	local properties = definition.properties or {}
	assert(
		#properties > 0,
		"light model '%s' must declare a non-empty 'properties' set",
		name
	)

	local propertiesByName = {}
	for index, property in ipairs(properties) do
		assert(
			type(property) == "string" and #property > 0,
			"light model '%s' declares an invalid property name at index %d",
			name,
			index
		)
		assert(
			not propertiesByName[property],
			"light model '%s' declares property '%s' more than once",
			name,
			property
		)

		propertiesByName[property] = true
	end

	local sources = {
		raster = definition.shader.raster,
		ray = definition.shader.ray,
	}

	return LightModel(name, properties, sources)
end

--- @return string
function LightModel:getName()
	return self.name
end

--- @return integer
function LightModel:getPropertyCount()
	return #self.properties
end

--- @param key string | integer
--- @return boolean
function LightModel:hasProperty(key)
	local property = self.properties[self.propertyNameToIndex[key]]
		or self.properties[key]

	return property ~= nil
end

--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param materialPipeline? RatScratch.Pipeline.MaterialPipeline
--- @return boolean
function LightModel:isMaterialCompatible(material, materialPipeline)
	local visited = {}
	local currentMaterial = material

	while currentMaterial and not visited[currentMaterial] do
		visited[currentMaterial] = true

		for index = 1, currentMaterial:getPropertyCount() do
			if not self:hasProperty(currentMaterial:getProperty(index)) then
				return false
			end
		end

		currentMaterial = materialPipeline
				and materialPipeline:getParentMaterial(currentMaterial)
			or nil
	end

	return true
end

--- @param key string | integer
--- @return string
function LightModel:getProperty(key)
	local property = self.properties[self.propertyNameToIndex[key]]
		or self.properties[key]
	assert(property, "unknown light model property '%s'", key)

	return property
end

--- @param source RatScratch.Pipeline.LightModel.Source
--- @return string
function LightModel:getTemplateSource(source)
	assert(
		source == "raster" or source == "ray",
		"unknown light model source '%s'",
		source
	)

	assert(source == "raster", "ray light models are not designed yet")

	return self.templateSources[source]
end

return LightModel
