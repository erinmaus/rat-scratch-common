local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PipelineMaterialShaderSource =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialShaderSource")
local PipelineMaterialUniform =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialUniform")

--- @alias RatScratch.Pipeline.Graphics3D.PipelineMaterial.Pass "deferred" | "forward"
--- @alias RatScratch.Pipeline.Graphics3D.PipelineMaterial.Feature "discard"

--- @class RatScratch.Pipeline.Graphics3D.PipelineMaterial : RatScratch.Common.BaseObject
--- @field private name string
--- @field private extends? string
--- @field private format RatScratch.Graphics.Graphics3D.BufferFormat
--- @field private uniforms RatScratch.Pipeline.Graphics3D.PipelineMaterialUniform[]
--- @field private uniformsByName table<string, RatScratch.Pipeline.Graphics3D.PipelineMaterialUniform>
--- @field private passes table<RatScratch.Pipeline.Graphics3D.PipelineMaterial.Pass, boolean>
--- @field private shader RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource
--- @field private properties string[]
--- @field private propertiesByName table<string, boolean>
--- @field private vertexOutputs RatScratch.Pipeline.Graphics3D.MaterialVertexOutput[]
--- @field private vertexOutputsByName table<string, integer>
--- @overload fun(name: string, extends?: string, features: table<RatScratch.Pipeline.Graphics3D.PipelineMaterial.Feature, boolean>, format: RatScratch.Graphics.Graphics3D.BufferFormat, uniforms: RatScratch.Pipeline.Graphics3D.PipelineMaterialUniform[], passes: table<string, RatScratch.Pipeline.Graphics3D.PipelineMaterial.Pass>, shader: RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource, properties: string[], vertexOutputs: RatScratch.Pipeline.Graphics3D.MaterialVertexOutput[]): RatScratch.Pipeline.Graphics3D.PipelineMaterial
local PipelineMaterial = Object()

--- @param name string
--- @param extends? string
--- @param features table<RatScratch.Pipeline.Graphics3D.PipelineMaterial.Feature, boolean>
--- @param format RatScratch.Graphics.Graphics3D.BufferFormat
--- @param uniforms RatScratch.Pipeline.Graphics3D.PipelineMaterialUniform[]
--- @param passes table<string, RatScratch.Pipeline.Graphics3D.PipelineMaterial.Pass>
--- @param shader RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource
--- @param properties string[]
--- @param vertexOutputs RatScratch.Pipeline.Graphics3D.MaterialVertexOutput[]
function PipelineMaterial:new(
	name,
	extends,
	features,
	format,
	uniforms,
	passes,
	shader,
	properties,
	vertexOutputs
)
	self.name = name
	self.extends = extends
	self.features = features
	self.format = format

	self.uniforms = uniforms
	self.uniformsByName = {}
	for _, uniform in ipairs(uniforms) do
		self.uniformsByName[uniform:getName()] = uniform
	end

	self.shader = shader

	self.passes = {
		forward = not not passes.forward,
		deferred = not not passes.deferred,
	}

	self.properties = properties or {}
	self.propertiesByName = Table.arrayToSet(self.properties)

	self.vertexOutputs = vertexOutputs or {}
	self.vertexOutputsByName = {}
	for vertexOutputIndex, vertexOutput in ipairs(self.vertexOutputs) do
		self.vertexOutputsByName[vertexOutput.output] = vertexOutputIndex
	end
end

function PipelineMaterial:getName()
	return self.name
end

function PipelineMaterial:getParentName()
	return self.extends
end

function PipelineMaterial:getFormat()
	return self.format
end

function PipelineMaterial:getUniformCount()
	return #self.uniforms
end

--- @param key integer | string
--- @return boolean
function PipelineMaterial:hasUniform(key)
	return self:getUniform(key) ~= nil
end

--- @param key integer | string
--- @return RatScratch.Pipeline.Graphics3D.PipelineMaterialUniform
function PipelineMaterial:getUniform(key)
	return self.uniformsByName[key] or self.uniforms[key]
end

function PipelineMaterial:getShader()
	return self.shader
end

function PipelineMaterial:getIsForwardCompatible()
	return self.passes.forward
end

function PipelineMaterial:getIsDeferredCompatible()
	return self.passes.deferred
end

--- @return integer
function PipelineMaterial:getPropertyCount()
	return #self.properties
end

--- @param index integer
--- @return string
function PipelineMaterial:getProperty(index)
	return self.properties[index]
end

--- @param name string
--- @return boolean
function PipelineMaterial:hasProperty(name)
	return self.propertiesByName[name] ~= nil
end

--- @return integer
function PipelineMaterial:getVertexOutputCount()
	return #self.vertexOutputs
end

--- @param key string | integer
--- @return string, boolean
function PipelineMaterial:getVertexOutput(key)
	local vertexOutputIndex = self.vertexOutputsByName[key] or key
	local vertexOutput = self.vertexOutputs[vertexOutputIndex]
	return vertexOutput.output, vertexOutput.gradients
end

--- @param feature RatScratch.Pipeline.Graphics3D.PipelineMaterial.Feature
--- @return boolean
function PipelineMaterial:hasFeature(feature)
	return not not self.features[feature]
end

--- @param materialDefinition RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinition
function PipelineMaterial.fromDefinition(materialDefinition)
	local shader = materialDefinition.shader
			and PipelineMaterialShaderSource.fromDefinition(
				materialDefinition.shader
			)
		or PipelineMaterialShaderSource()

	--- @type RatScratch.Graphics.Graphics3D.InputBufferFormatAttribute[]
	local format = {}
	if not materialDefinition.uniforms or #materialDefinition.uniforms == 0 then
		table.insert(format, {
			name = "x_empty",
			format = "float",
		})
	else
		for i, uniform in ipairs(materialDefinition.uniforms) do
			if uniform.format == "texture" then
				table.insert(format, {
					location = i - 1,
					name = uniform.name,
					format = "uint32",
				})
			else
				table.insert(format, {
					location = i - 1,
					name = uniform.name,
					format = uniform.format,
				})
			end
		end
	end

	local formatInstance = BufferFormat(format)

	--- @type RatScratch.Pipeline.Graphics3D.PipelineMaterialUniform[]
	local uniforms = {}
	if not materialDefinition.uniforms or #materialDefinition.uniforms == 0 then
		table.insert(
			uniforms,
			PipelineMaterialUniform("x_empty", "float", { 0 }, 0)
		)
	else
		for _, uniform in ipairs(materialDefinition.uniforms) do
			table.insert(
				uniforms,
				PipelineMaterialUniform(
					uniform.name,
					uniform.format,
					uniform.value,
					formatInstance:getByteOffset(uniform.name)
				)
			)
		end
	end

	local passes = {}
	for _, pass in ipairs(materialDefinition.passes) do
		passes[pass] = true
	end
	assert(next(passes), "material must have at least one pass")

	local features = { discard = false }
	if materialDefinition.features then
		for _, flag in ipairs(materialDefinition.features) do
			features[flag] = true
		end
	end

	local properties = materialDefinition.properties or {}
	local propertiesByName = {}
	for _, propertyName in ipairs(properties) do
		assert(
			type(propertyName) == "string" and #propertyName > 0,
			"material %s declares an invalid lighting property name",
			materialDefinition.name
		)
		assert(
			not propertiesByName[propertyName],
			"material %s declares lighting property '%s' more than once",
			materialDefinition.name,
			propertyName
		)
		propertiesByName[propertyName] = true
	end

	local vertexOutputDefinitions = materialDefinition.vertexOutputs or {}
	local vertexOutputs = {}
	local vertexOutputsByName = {}
	for i, vertexOutputDefinition in ipairs(vertexOutputDefinitions) do
		local output
		local gradients = false
		if type(vertexOutputDefinition) == "string" then
			output = vertexOutputDefinition
		elseif type(vertexOutputDefinition) == "table" then
			output = vertexOutputDefinition.output
			gradients = vertexOutputDefinition.gradients == true
		end

		assert(
			type(output) == "string" and #output > 0,
			"material %s declares an invalid vertex output name at index %d",
			materialDefinition.name,
			i
		)

		assert(
			not vertexOutputsByName[output],
			"material %s declares vertex output '%s' more than once",
			materialDefinition.name,
			output
		)
		vertexOutputsByName[output] = true
		table.insert(vertexOutputs, { output = output, gradients = gradients })
	end

	return PipelineMaterial(
		materialDefinition.name,
		materialDefinition.extends,
		features,
		formatInstance,
		uniforms,
		passes,
		shader,
		properties,
		vertexOutputs
	)
end

return PipelineMaterial
