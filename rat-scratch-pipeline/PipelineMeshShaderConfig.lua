local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat

--- @class RatScratch.Pipeline.PipelineMeshShaderConfig : RatScratch.Common.BaseObject
--- @overload fun(definition: RatScratch.Pipeline.PipelineMeshShaderDefinition, attributesByRole: table<string, table<string, boolean>>): RatScratch.Pipeline.PipelineMeshShaderConfig
--- @field private outputs string[]
--- @field private outputsByName table<string, boolean>
--- @field private fields table<string, { name: string, shaderType: string, gradient: boolean }[]>
--- @field private functions table<string, table<string, string>>
--- @field private buildAttributes table<string, table<string, string[]>>
local PipelineMeshShaderConfig = Object()

--- @param definition RatScratch.Pipeline.PipelineMeshShaderDefinition
--- @param attributesByRole table<string, table<string, boolean>>
function PipelineMeshShaderConfig:new(definition, attributesByRole)
	self.outputs, self.outputsByName =
		PipelineMeshShaderConfig._validateOutputs(definition.outputs)

	assert(
		self.outputsByName.position,
		"the shade path requires the position output"
	)

	self.fields = PipelineMeshShaderConfig._validateFields(
		definition.fields,
		self.outputs,
		self.outputsByName
	)

	self.functions, self.buildAttributes =
		PipelineMeshShaderConfig._validateFunctions(
			definition.functions,
			self.outputsByName,
			attributesByRole
		)
end

--- @private
--- @param outputsDefinition string[]
--- @return string[], table<string, boolean>
function PipelineMeshShaderConfig._validateOutputs(outputsDefinition)
	assert(
		type(outputsDefinition) == "table" and #outputsDefinition > 0,
		"mesh shader must declare at least one vertex output"
	)

	local outputs = {}
	local outputsByName = {}

	for index, output in ipairs(outputsDefinition) do
		assert(
			type(output) == "string" and output:match("[%a_][%w_]*") == output,
			"mesh shader output %d (%s) is not a valid GLSL identifier",
			index,
			output
		)

		assert(
			not outputsByName[output],
			"mesh shader output %s is declared more than once",
			output
		)

		table.insert(outputs, output)
		outputsByName[output] = true
	end

	return outputs, outputsByName
end

--- @private
--- @param fieldsDefinition RatScratch.Pipeline.MeshShaderOutputFieldsDefinition[]
--- @param outputs string[]
--- @param outputsByName table<string, boolean>
--- @return table<string, { name: string, shaderType: string, gradient: boolean }[]>
function PipelineMeshShaderConfig._validateFields(
	fieldsDefinition,
	outputs,
	outputsByName
)
	assert(
		type(fieldsDefinition) == "table",
		"mesh shader must declare output fields"
	)

	local fields = {}

	for index, outputFields in ipairs(fieldsDefinition) do
		assert(
			type(outputFields) == "table",
			"mesh shader output fields entry %d must be a table",
			index
		)

		local output = outputFields.output
		assert(
			type(output) == "string",
			"mesh shader output fields entry %d must declare an output name",
			index
		)

		assert(
			outputsByName[output],
			"mesh shader output fields entry %d declares unknown output %s",
			index,
			output
		)

		assert(
			not fields[output],
			"mesh shader output fields entry %d declares output %s more than once",
			index,
			output
		)

		fields[output] = PipelineMeshShaderConfig._validateOutputFields(
			output,
			outputFields.format
		)
	end

	for _, output in ipairs(outputs) do
		assert(
			fields[output],
			"mesh shader output %s does not declare any fields",
			output
		)
	end

	return fields
end

--- @private
--- @param output string
--- @param fieldsDefinition RatScratch.Pipeline.MeshShaderFieldDefinition[]
--- @return { name: string, shaderType: string, gradient: boolean }[]
function PipelineMeshShaderConfig._validateOutputFields(
	output,
	fieldsDefinition
)
	assert(
		type(fieldsDefinition) == "table",
		"mesh shader output %s must declare a format list",
		output
	)

	assert(
		#fieldsDefinition > 0,
		"mesh shader output %s must declare at least one field",
		output
	)

	local fields = {}
	local fieldsByName = {}
	local scalar

	for index, field in ipairs(fieldsDefinition) do
		assert(
			type(field) == "table",
			"mesh shader output %s field %d must be a table",
			output,
			index
		)

		local name = field.name
		assert(
			type(name) == "string" and #name > 0,
			"mesh shader output %s field %d must declare a non-empty name",
			output,
			index
		)

		assert(
			name:match("[%a_][%w_]*") == name,
			"mesh shader output %s field %s is not a valid GLSL identifier",
			output,
			name
		)

		assert(
			not fieldsByName[name],
			"mesh shader output %s field %s is declared more than once",
			output,
			name
		)
		fieldsByName[name] = true

		local shaderType = BufferFormat.getFormatShaderType(field.format)
		assert(
			shaderType,
			"mesh shader output %s field %s does not have a valid format: %s",
			output,
			name,
			field.format
		)

		local fieldScalar = BufferFormat.getFormatScalar(field.format)
		if not scalar then
			scalar = fieldScalar
		end

		assert(
			fieldScalar == scalar,
			"mesh shader output %s field %s format mis-match: all output fields must have same base scalar type, got %s, expected %s",
			output,
			name,
			fieldScalar,
			scalar
		)

		local gradient = field.gradient
		assert(
			gradient == nil or gradient == "auto" or gradient == "always",
			"mesh shader output %s field %s has unrecognized gradient %s: must be 'auto' or 'always'",
			output,
			name,
			gradient
		)

		table.insert(fields, {
			name = name,
			shaderType = shaderType,
			gradient = gradient == "always",
		})
	end

	return fields
end

--- @private
--- @param functionsDefinition RatScratch.Pipeline.MeshShaderFunctionDefinition[]
--- @param outputsByName table<string, boolean>
--- @param attributesByRole table<string, table<string, boolean>>
--- @return table<string, table<string, string>>, table<string, table<string, string[]>>
function PipelineMeshShaderConfig._validateFunctions(
	functionsDefinition,
	outputsByName,
	attributesByRole
)
	assert(
		type(functionsDefinition) == "table",
		"mesh shader must declare build functions"
	)

	local functions = {}
	local buildAttributes = {}

	for index, functionDefinition in ipairs(functionsDefinition) do
		assert(
			type(functionDefinition) == "table",
			"mesh shader build function entry %d must be a table",
			index
		)

		local role = functionDefinition.role
		assert(
			type(role) == "string",
			"mesh shader build function entry %d must declare a buffer role",
			index
		)

		local roleAttributes = attributesByRole[role]
		assert(
			roleAttributes,
			"mesh shader build function entry %d declares undeclared buffer role %s",
			index,
			role
		)

		local output = functionDefinition.output
		assert(
			type(output) == "string",
			"mesh shader build function entry %d must declare an output",
			index
		)

		assert(
			outputsByName[output],
			"mesh shader build function entry %d declares unknown output %s",
			index,
			output
		)

		local source = functionDefinition.source
		assert(
			type(source) == "string" and #source > 0,
			"mesh shader build function entry %d must declare a non-empty source",
			index
		)

		local attributes = PipelineMeshShaderConfig._validateFunctionAttributes(
			functionDefinition.attributes,
			index,
			role,
			roleAttributes
		)

		local roleFunctions = functions[role]
		if not roleFunctions then
			roleFunctions = {}
			functions[role] = roleFunctions
		end

		assert(
			not roleFunctions[output],
			"mesh shader build function for role %s output %s is declared more than once",
			role,
			output
		)

		roleFunctions[output] = source

		local roleBuildAttributes = buildAttributes[role]
		if not roleBuildAttributes then
			roleBuildAttributes = {}
			buildAttributes[role] = roleBuildAttributes
		end

		roleBuildAttributes[output] = attributes
	end

	return functions, buildAttributes
end

--- @private
--- @param attributesDefinition any
--- @param index integer
--- @param role string
--- @param roleAttributes table<string, boolean>
--- @return string[]
function PipelineMeshShaderConfig._validateFunctionAttributes(
	attributesDefinition,
	index,
	role,
	roleAttributes
)
	assert(
		type(attributesDefinition) == "table",
		"mesh shader build function entry %d must declare attributes",
		index
	)

	assert(
		#attributesDefinition > 0,
		"mesh shader build function entry %d must declare at least one attribute",
		index
	)

	local attributes = {}
	local attributesByName = {}

	for attributeIndex, attribute in ipairs(attributesDefinition) do
		assert(
			type(attribute) == "string",
			"mesh shader build function entry %d attribute %d must be a string",
			index,
			attributeIndex
		)

		assert(
			roleAttributes[attribute],
			"mesh shader build function entry %d declares attribute %s not mapped by any %s vertex buffer",
			index,
			attribute,
			role
		)

		assert(
			not attributesByName[attribute],
			"mesh shader build function entry %d declares attribute %s more than once",
			index,
			attribute
		)
		attributesByName[attribute] = true

		table.insert(attributes, attribute)
	end

	return attributes
end

--- @return integer
function PipelineMeshShaderConfig:getOutputCount()
	return #self.outputs
end

--- @param index integer
--- @return string
function PipelineMeshShaderConfig:getOutput(index)
	return self.outputs[index]
end

--- @param output string
--- @return integer
function PipelineMeshShaderConfig:getOutputFieldCount(output)
	local fields = self.fields[output]
	assert(fields, "mesh shader output %s is not declared", output)

	return #fields
end

--- @param output string
--- @param index integer
--- @return string, string, boolean
function PipelineMeshShaderConfig:getOutputField(output, index)
	local fields = self.fields[output]
	assert(fields, "mesh shader output %s is not declared", output)

	local field = fields[index]
	return field.name, field.shaderType, field.gradient
end

--- @param role string
--- @param output string
--- @return string?
function PipelineMeshShaderConfig:getBuildFunction(role, output)
	local roleFunctions = self.functions[role]
	return roleFunctions and roleFunctions[output] or nil
end

--- @param role string
--- @param output string
--- @return integer
function PipelineMeshShaderConfig:getBuildAttributeCount(role, output)
	local roleBuildAttributes = self.buildAttributes[role]
	local attributes = roleBuildAttributes and roleBuildAttributes[output]
	return attributes and #attributes or 0
end

--- @param role string
--- @param output string
--- @param index integer
--- @return string?
function PipelineMeshShaderConfig:getBuildAttribute(role, output, index)
	local roleBuildAttributes = self.buildAttributes[role]
	local attributes = roleBuildAttributes and roleBuildAttributes[output]
	return attributes and attributes[index] or nil
end

--- @param output string
--- @return boolean
function PipelineMeshShaderConfig:hasOutput(output)
	return self.outputsByName[output] == true
end

return PipelineMeshShaderConfig
