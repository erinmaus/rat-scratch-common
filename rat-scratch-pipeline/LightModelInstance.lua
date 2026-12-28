local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert

--- @class RatScratch.Pipeline.LightModelInstance : RatScratch.Common.BaseObject
--- @field private lightModel RatScratch.Pipeline.LightModel
--- @field private properties string[]
--- @field private index integer
--- @field private material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @overload fun(lightModel: RatScratch.Pipeline.LightModel, properties: string[], index: integer, material: RatScratch.Pipeline.Graphics3D.PipelineMaterial): RatScratch.Pipeline.LightModelInstance
local LightModelInstance = Object()

--- @param lightModel RatScratch.Pipeline.LightModel
--- @param properties string[]
--- @param index integer
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
function LightModelInstance:new(lightModel, properties, index, material)
	self.lightModel = lightModel
	self.properties = properties
	self.index = index
	self.material = material
end

--- @return RatScratch.Pipeline.LightModel
function LightModelInstance:getLightModel()
	return self.lightModel
end

--- @param index integer
--- @return string
function LightModelInstance:getProperty(index)
	return self.properties[index]
end

--- @return integer
function LightModelInstance:getPropertyCount()
	return #self.properties
end

--- @return integer
function LightModelInstance:getIndex()
	return self.index
end

--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterial
function LightModelInstance:getMaterial()
	return self.material
end

return LightModelInstance
