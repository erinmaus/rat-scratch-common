local ffi = require("ffi")
local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Table = require("rat-scratch-common").Table
local Common = require("rat-scratch-math").Common

--- @alias RatScratch.Graphics.Graphics3D.BufferAttributeFormat
--- | "float"
--- | "floatvec2"
--- | "floatvec3"
--- | "floatvec4"
--- | "int32"
--- | "int32vec2"
--- | "int32vec3"
--- | "int32vec4"
--- | "uint32"
--- | "uint32vec2"
--- | "uint32vec3"
--- | "uint32vec4"
--- | "int16"
--- | "int16vec2"
--- | "int16vec3"
--- | "int16vec4"
--- | "uint16"
--- | "uint16vec2"
--- | "uint16vec3"
--- | "uint16vec4"
--- | "floatmat2x2"
--- | "floatmat2x3"
--- | "floatmat2x4"
--- | "floatmat3x2"
--- | "floatmat3x3"
--- | "floatmat3x4"
--- | "floatmat4x2"
--- | "floatmat4x3"
--- | "floatmat4x4"

--- @alias RatScratch.Graphics.Graphics3D.BufferAttributeName
--- | "VertexPosition"
--- | "VertexTexCoord"
--- | "VertexColor"
--- | "VertexNormal"
--- | "VertexTangent"
--- | "VertexBoneIndex"
--- | "VertexBoneWeight"

--- @class RatScratch.Graphics.Graphics3D.BufferFormatAttribute
--- @field public location integer
--- @field public name RatScratch.Graphics.Graphics3D.BufferAttributeName | string
--- @field public format RatScratch.Graphics.Graphics3D.BufferAttributeFormat | string
--- @field public arraylength integer
local BufferFormatAttribute = {}

--- @class RatScratch.Graphics.Graphics3D.InputBufferFormatAttribute
--- @field public location? integer
--- @field public name RatScratch.Graphics.Graphics3D.BufferAttributeName | string
--- @field public format RatScratch.Graphics.Graphics3D.BufferAttributeFormat | string
--- @field public arraylength? integer
local InputBufferFormatAttribute = {}

--- @class RatScratch.Graphics.Graphics3D.BufferFormat : RatScratch.Common.BaseObject
--- @overload fun(format: RatScratch.Graphics.Graphics3D.InputBufferFormatAttribute[], packed?: boolean): RatScratch.Graphics.Graphics3D.BufferFormat
--- @field private format RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
--- @field private locationToAttribute table<integer, string>
--- @field private attributeToLocation table<string, integer>
--- @field private index table<string | integer, integer>
--- @field private preprocessedAttributes any[][]
local BufferFormat = Object()

local ATTRIBUTE_NAME_TO_LOCATION = {
	VertexPosition = 0,
	VertexTexCoord = 1,
	VertexColor = 2,
	VertexNormal = 10,
	VertexBoneIndex = 20,
	VertexBoneWeight = 21,
}

local RESERVED_LOCATIONS = {
	[0] = true,
	[1] = true,
	[2] = true,
	[10] = true,
	[20] = true,
	[21] = true,
}

--- @param name RatScratch.Graphics.Graphics3D.BufferAttributeName | string
--- @return number
function BufferFormat.getFormatAttributeLocationFromName(name)
	return ATTRIBUTE_NAME_TO_LOCATION[name] or -1
end

--- @param name RatScratch.Graphics.Graphics3D.BufferAttributeName | string
--- @return boolean
function BufferFormat.isValidAttributeName(name)
	return ATTRIBUTE_NAME_TO_LOCATION[name] ~= nil
end

--- @param location number
--- @return boolean
function BufferFormat.isReservedLocation(location)
	return RESERVED_LOCATIONS[location] == true
end

local ATTRIBUTE_COMPONENTS = {
	float = 1,
	floatvec2 = 2,
	floatvec3 = 3,
	floatvec4 = 4,
	int32 = 1,
	int32vec2 = 2,
	int32vec3 = 3,
	int32vec4 = 4,
	uint32 = 1,
	uint32vec2 = 2,
	uint32vec3 = 3,
	uint32vec4 = 4,
	int16 = 1,
	int16vec2 = 2,
	int16vec4 = 4,
	uint16 = 1,
	uint16vec2 = 2,
	uint16vec4 = 4,
	floatmat2x2 = 4,
	floatmat2x3 = 6,
	floatmat2x4 = 8,
	floatmat3x2 = 6,
	floatmat3x3 = 9,
	floatmat3x4 = 12,
	floatmat4x2 = 8,
	floatmat4x3 = 12,
	floatmat4x4 = 16,
}

function BufferFormat.isValidAttributeFormat(format)
	return ATTRIBUTE_COMPONENTS[format] ~= nil
end

local EXPANDED_ATTRIBUTE_FORMAT = {
	float = "floatvec4",
	floatvec2 = "floatvec4",
	floatvec3 = "floatvec4",
	floatvec4 = "floatvec4",
	int32 = "int32vec4",
	int32vec2 = "int32vec4",
	int32vec3 = "int32vec4",
	int32vec4 = "int32vec4",
	uint32 = "uint32vec4",
	uint32vec2 = "uint32vec4",
	uint32vec3 = "uint32vec4",
	uint32vec4 = "uint32vec4",
	int16 = "int16vec4",
	int16vec2 = "int16vec4",
	int16vec4 = "int16vec4",
	uint16 = "uint16vec4",
	uint16vec2 = "uint16vec4",
	uint16vec4 = "uint16vec4",
	floatmat2x2 = "floatmat4x4",
	floatmat2x3 = "floatmat4x4",
	floatmat2x4 = "floatmat4x4",
	floatmat3x2 = "floatmat4x4",
	floatmat3x3 = "floatmat4x4",
	floatmat3x4 = "floatmat4x4",
	floatmat4x2 = "floatmat4x4",
	floatmat4x3 = "floatmat4x4",
	floatmat4x4 = "floatmat4x4",
}

local SCALAR_SIZE = {
	float = 4,
	int32 = 4,
	uint32 = 4,
	int16 = 2,
	uint16 = 2,
}

local SHADER_TYPE = {
	float = "float",
	floatvec2 = "vec2",
	floatvec3 = "vec3",
	floatvec4 = "vec4",
	int32 = "int",
	int32vec2 = "ivec2",
	int32vec3 = "ivec3",
	int32vec4 = "ivec4",
	uint32 = "uint",
	uint32vec2 = "uvec2",
	uint32vec3 = "uvec3",
	uint32vec4 = "uvec4",
	floatmat2x2 = "mat2",
	floatmat2x3 = "mat2x3",
	floatmat2x4 = "mat2x4",
	floatmat3x2 = "mat3x2",
	floatmat3x3 = "mat3",
	floatmat3x4 = "mat3x4",
	floatmat4x2 = "mat4x2",
	floatmat4x3 = "mat4x3",
	floatmat4x4 = "mat4",
}

local SCALAR_TYPE = {
	float = "float",
	floatvec2 = "float",
	floatvec3 = "float",
	floatvec4 = "float",
	int32 = "int32",
	int32vec2 = "int32",
	int32vec3 = "int32",
	int32vec4 = "int32",
	uint32 = "uint32",
	uint32vec2 = "uint32",
	uint32vec3 = "uint32",
	uint32vec4 = "uint32",
	int16 = "int16",
	int16vec2 = "int16",
	int16vec4 = "int16",
	uint16 = "uint16",
	uint16vec2 = "uint16",
	uint16vec4 = "uint16",
	floatmat2x2 = "float",
	floatmat2x3 = "float",
	floatmat2x4 = "float",
	floatmat3x2 = "float",
	floatmat3x3 = "float",
	floatmat3x4 = "float",
	floatmat4x2 = "float",
	floatmat4x3 = "float",
	floatmat4x4 = "float",
}

local MATRIX_COLUMN_ROWS = {
	floatmat2x2 = { 2, 2 },
	floatmat2x3 = { 2, 3 },
	floatmat2x4 = { 2, 4 },
	floatmat3x2 = { 3, 2 },
	floatmat3x3 = { 3, 3 },
	floatmat3x4 = { 3, 4 },
	floatmat4x2 = { 4, 2 },
	floatmat4x3 = { 4, 3 },
	floatmat4x4 = { 4, 4 },
}

local SCALAR_TO_FORMAT = {
	float = {
		"float",
		"floatvec2",
		"floatvec3",
		"floatvec4",
	},
	int32 = {
		"int32",
		"int32vec2",
		"int32vec3",
		"int32vec4",
	},
	uint32 = {
		"uint32",
		"uint32vec2",
		"uint32vec3",
		"uint32vec4",
	},
	int16 = {
		"int16",
		"int16vec2",
		"int16vec4",
		"int16vec4",
	},
	uint16 = {
		"uint16",
		"uint16vec2",
		"uint16vec4",
		"uint16vec4",
	},
}

local ATTRIBUTE_NAME_DEFAULT_COMPONENT_VALUES = {
	VertexPosition = { 0, 0, 0, 1 },
	VertexTexCoord = { 0, 0, 0, 0 },
	VertexColor = { 1, 1, 1, 1 },
	VertexNormal = { 0, 0, 1, 0 },
	VertexTangent = { 0, 0, 1, 1 },
	VertexBoneIndex = { 0, 0, 0, 0 },
	VertexBoneWeight = { 1, 0, 0, 0 },
}

local INT_SCALAR_TYPES = {
	int32 = true,
	uint32 = true,
	int16 = true,
	uint16 = true,
}

local FLOAT_SCALAR_TYPES = {
	float = true,
}

local SCALAR_MARSHAL_TRANSFORMS = {
	float = {
		uint32 = "floatBitsToUint",
		int32 = "floatBitsToInt",
	},
	int32 = {
		float = "intBitsToFloat",
		uint32 = "uint",
	},
	uint32 = {
		float = "uintBitsToFloat",
		int32 = "int",
	},
	int16 = {},
	uint16 = {},
}

local DEFAULT_MISSING_COMPONENT_VALUES =
	{ 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }

--- @param format string
--- @return integer, integer
function BufferFormat.getFormatDimensions(format)
	local matrix = MATRIX_COLUMN_ROWS[format]

	if matrix then
		return unpack(matrix)
	end

	return BufferFormat.getFormatComponentCount(format), 1
end

--- @param format string
function BufferFormat.isFormatMatrix(format)
	return MATRIX_COLUMN_ROWS[format] ~= nil
end

--- @param format string
function BufferFormat.getFormatScalar(format)
	return SCALAR_TYPE[format] or "float"
end

--- @param scalar string
function BufferFormat.isFormatScalarInteger(scalar)
	return INT_SCALAR_TYPES[scalar] == true
end

--- @param scalar string
function BufferFormat.isFormatScalarFloat(scalar)
	return FLOAT_SCALAR_TYPES[scalar] == true
end

--- @param format string
function BufferFormat.getFormatShaderType(format)
	return SHADER_TYPE[format]
end

--- @param fromFormat string
--- @param toFormat string
--- @return string
function BufferFormat.getFormatMarshalTransform(fromFormat, toFormat)
	local fromScalar = BufferFormat.getFormatScalar(fromFormat)
	local toScalar = BufferFormat.getFormatScalar(toFormat)

	if fromScalar == toScalar then
		return BufferFormat.getFormatShaderType(toFormat)
	end

	local transform = SCALAR_MARSHAL_TRANSFORMS[fromScalar]
		and SCALAR_MARSHAL_TRANSFORMS[fromScalar][toScalar]
	assert(
		transform,
		"no lossless marshal transform from format '%s' to format '%s'",
		fromFormat,
		toFormat
	)

	return transform
end

--- @param scalar string
--- @return integer
function BufferFormat.getScalarSize(scalar)
	return SCALAR_SIZE[scalar] or 4
end

--- @param scalar string
--- @param componentCount integer
--- @return string?
function BufferFormat.getFormatFromScalarComponentCount(scalar, componentCount)
	return SCALAR_TO_FORMAT[scalar] and SCALAR_TO_FORMAT[scalar][componentCount]
end

--- @param format RatScratch.Graphics.Graphics3D.BufferFormatAttribute[] | string
--- @return integer
function BufferFormat.getFormatComponentCount(format)
	local count = ATTRIBUTE_COMPONENTS[format]
	if count then
		return count
	else
		count = 0
	end

	--- @cast format RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
	for i, attribute in ipairs(format) do
		local componentCount = ATTRIBUTE_COMPONENTS[attribute.format]
		assert(
			componentCount,
			"attribute %s (index = %d) does not have a valid format: %s",
			attribute.name,
			i,
			attribute.format
		)

		count = count + componentCount * (attribute.arraylength or 1)
	end

	return count
end

--- @param format RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
--- @param packed? boolean
--- @return integer
function BufferFormat.getFormatStride(format, packed)
	local stride = 0
	local totalComponentCount = 0
	local largestAlignment = 0

	for i, attribute in ipairs(format) do
		local componentCount = ATTRIBUTE_COMPONENTS[attribute.format]
		local arrayLength = attribute.arraylength or 1
		local effectiveCount = componentCount * arrayLength
		totalComponentCount = totalComponentCount + effectiveCount

		local componentSize = BufferFormat.getScalarSize(
			BufferFormat.getFormatScalar(attribute.format)
		)

		assert(
			componentCount,
			"attribute %s (index = %d) does not have a valid format: %s",
			attribute.name,
			i,
			attribute.format
		)

		if not packed then
			local adjustedComponentCount
			if
				not Common.isMultipleOf(effectiveCount, 4)
				and not Common.isMultipleOf(effectiveCount, 2)
				and effectiveCount ~= 1
			then
				adjustedComponentCount = 4
			else
				adjustedComponentCount = math.min(effectiveCount, 4)
			end

			local alignmentBytes = adjustedComponentCount * componentSize
			local nextStride = stride

			local strideRemainder = nextStride % alignmentBytes
			if strideRemainder == 0 then
				stride = nextStride
			else
				stride = nextStride + alignmentBytes - strideRemainder
			end

			largestAlignment = math.max(largestAlignment, alignmentBytes)
		end

		stride = stride + effectiveCount * componentSize
	end

	if
		largestAlignment > 0
		and not Common.isMultipleOf(stride, largestAlignment)
	then
		stride = Common.nextMultiple(stride, largestAlignment)
	end

	return stride
end

--- @param format RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
--- @param attributeName string
--- @param packed? boolean
--- @return integer?
function BufferFormat.getFormatByteOffset(format, attributeName, packed)
	local byteIndex = 0
	for i, attribute in ipairs(format) do
		local componentCount = ATTRIBUTE_COMPONENTS[attribute.format]
		assert(
			componentCount,
			"attribute %s (index = %d) does not have a valid format: %s",
			attribute.name,
			i,
			attribute.format
		)

		local arrayLength = attribute.arraylength or 1
		local effectiveCount = componentCount * arrayLength

		local componentSize = BufferFormat.getScalarSize(
			BufferFormat.getFormatScalar(attribute.format)
		)

		if not packed then
			local adjustedComponentCount
			if
				not Common.isMultipleOf(effectiveCount, 4)
				and not Common.isMultipleOf(effectiveCount, 2)
				and effectiveCount ~= 1
			then
				adjustedComponentCount = 4
			else
				adjustedComponentCount = math.min(effectiveCount, 4)
			end

			local alignmentBytes = adjustedComponentCount * componentSize
			local nextByteIndex = byteIndex

			local bytesRemainder = nextByteIndex % alignmentBytes
			if bytesRemainder == 0 then
				byteIndex = nextByteIndex
			else
				byteIndex = nextByteIndex + alignmentBytes - bytesRemainder
			end
		end

		if attribute.name == attributeName then
			return byteIndex
		end

		byteIndex = byteIndex + effectiveCount * componentSize
	end

	return nil
end

--- @param format RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
--- @param attributeName string
--- @return integer?, integer?
function BufferFormat.getFormatAttributeCountOffset(format, attributeName)
	local index = 0
	for _, attribute in ipairs(format) do
		local componentCount = ATTRIBUTE_COMPONENTS[attribute.format]
		assert(
			componentCount,
			"attribute format not valid for %s: %s",
			attribute.name,
			attribute.format
		)

		local count = componentCount * (attribute.arraylength or 1)

		if attribute.name == attributeName then
			return count, index + 1
		end

		index = index + count
	end

	return nil, nil
end

local FORMAT_POOL = setmetatable({}, { __mode = "k" })

--- @param format RatScratch.Graphics.Graphics3D.InputBufferFormatAttribute[]
--- @return RatScratch.Graphics.Graphics3D.BufferFormat
function BufferFormat.get(format)
	if Object.getType(format) == BufferFormat then
		return format
	end

	local result = FORMAT_POOL[format]
	if not result then
		result = BufferFormat(format)
		FORMAT_POOL[format] = result
	end

	return result
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param baseFormat RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
--- @return RatScratch.Graphics.Graphics3D.BufferFormat
function BufferFormat.extendFormat(format, baseFormat)
	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)

	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local baseFormatInstance = Object.isDerived(
		Object.getType(baseFormat),
		BufferFormat
	) and baseFormat or BufferFormat.get(baseFormat)

	return baseFormatInstance:extend(formatInstance)
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param vertex number[]
--- @param offset? number
function BufferFormat.resetValue(format, vertex, offset)
	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)
	offset = offset or 0

	for _, attribute in ipairs(formatInstance.format) do
		formatInstance:fillExpandedValues(attribute.location, vertex, offset)
	end
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param vertex number[]
--- @param attribute number | string
--- @param offset? integer
--- @return number ...
function BufferFormat.getValue(format, vertex, attribute, offset)
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)
	offset = offset or 0

	local c, o = formatInstance:getCountOffset(attribute)
	local i = o + offset
	local j = o + c + offset - 1
	return Table.unpack(vertex, i, j)
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param vertex number[]
--- @param attribute number | string
--- @param offset? integer
--- @param ... number
function BufferFormat.setValue(format, vertex, attribute, offset, ...)
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)
	offset = offset or 0

	local c, o = formatInstance:getCountOffset(attribute)
	local i = o + offset
	local j = o + c + offset - 1
	Table.copy(vertex, i, j, ...)
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param vertex number[]
--- @param attribute number | string
--- @param count? integer
--- @param index? integer
--- @param offset? integer
--- @param ... number
function BufferFormat.setArrayValue(
	format,
	vertex,
	attribute,
	count,
	index,
	offset,
	...
)
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)
	offset = offset or 0

	local c, o = formatInstance:getCountOffset(attribute)
	local i = o + c * ((index or 1) - 1) + offset
	local j = i + c * (count or 1) - 1
	Table.copy(vertex, i, j, ...)
end

--- @param inputFormat RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param inputVertex number[]
--- @param outputFormat RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param outputVertex number[]
--- @param inputVertexOffset? integer
--- @param outputVertexOffset? integer
function BufferFormat.marshalFromInputFormatToOutputFormat(
	inputFormat,
	inputVertex,
	outputFormat,
	outputVertex,
	inputVertexOffset,
	outputVertexOffset
)
	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local inputFormatInstance = Object.isDerived(
		Object.getType(inputFormat),
		BufferFormat
	) and inputFormat or BufferFormat.get(inputFormat)

	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local outputFormatInstance = Object.isDerived(
		Object.getType(outputFormat),
		BufferFormat
	) and outputFormat or BufferFormat.get(outputFormat)

	inputVertexOffset = inputVertexOffset or 0
	outputVertexOffset = outputVertexOffset or 0

	for _, attribute in ipairs(inputFormatInstance.format) do
		if outputFormatInstance:hasAttribute(attribute.location) then
			local inputCount, inputOffset =
				inputFormatInstance:getCountOffset(attribute.location)

			outputFormatInstance:fillExpandedValues(
				attribute.location,
				outputVertex,
				outputVertexOffset,
				Table.unpack(
					inputVertex,
					inputOffset + inputVertexOffset,
					inputOffset + inputVertexOffset + (inputCount - 1)
				)
			)
		end
	end

	for _, attribute in ipairs(outputFormatInstance.format) do
		if not inputFormatInstance:hasAttribute(attribute.location) then
			outputFormatInstance:fillExpandedValues(
				attribute.location,
				outputVertex,
				outputVertexOffset
			)
		end
	end
end

--- @type table<string, fun<T>(data: T, offset: integer, count?: integer, result: number[], resultOffset: integer): ...: number>
local GET_FUNCS

--- @type fun(data: love.Data): ffi.cdata* | love.Data
local _dataGetPointer

if jit.status() then
	local dataPointerCache = setmetatable({}, { __mode = "k" })

	_dataGetPointer = function(data)
		local pointer = dataPointerCache[data]
		if not pointer then
			pointer = ffi.cast("uint8_t *", data:getFFIPointer())
			dataPointerCache[data] = pointer
		end

		return pointer
	end

	local function _get(pointer, count, result, resultOffset)
		for i = 1, count do
			result[resultOffset + i - 1] = pointer[0]
			pointer = pointer + 1
		end
	end

	local function _dataGetFloat(data, offset, count, result, resultOffset)
		local pointer = ffi.cast("float *", data + offset)
		return _get(pointer, count, result, resultOffset)
	end

	local function _dataGetUInt32(data, offset, count, result, resultOffset)
		local pointer = ffi.cast("uint32_t *", data + offset)
		return _get(pointer, count, result, resultOffset)
	end

	local function _dataGetInt32(data, offset, count, result, resultOffset)
		local pointer = ffi.cast("int32_t *", data + offset)
		return _get(pointer, count, result, resultOffset)
	end

	local function _dataGetUInt16(data, offset, count, result, resultOffset)
		local pointer = ffi.cast("uint16_t *", data + offset)
		return _get(pointer, count, result, resultOffset)
	end

	local function _dataGetInt16(data, offset, count, result, resultOffset)
		local pointer = ffi.cast("int16_t *", data + offset)
		return _get(pointer, count, result, resultOffset)
	end

	GET_FUNCS = {
		float = _dataGetFloat,
		uint32 = _dataGetUInt32,
		int32 = _dataGetInt32,
		uint16 = _dataGetUInt16,
		int16 = _dataGetInt16,
	}
else
	_dataGetPointer = function(data)
		return data
	end

	local function _dataGetFloat(data, offset, count, result, resultOffset)
		return Table.copy(
			result,
			resultOffset,
			resultOffset + count - 1,
			data:getFloat(offset, count)
		)
	end

	local function _dataGetUInt32(data, offset, count, result, resultOffset)
		return Table.copy(
			result,
			resultOffset,
			resultOffset + count - 1,
			data:getUInt32(offset, count)
		)
	end

	local function _dataGetInt32(data, offset, count, result, resultOffset)
		return Table.copy(
			result,
			resultOffset,
			resultOffset + count - 1,
			data:getInt32(offset, count)
		)
	end

	local function _dataGetUInt16(data, offset, count, result, resultOffset)
		return Table.copy(
			result,
			resultOffset,
			resultOffset + count - 1,
			data:getUInt16(offset, count)
		)
	end

	local function _dataGetInt16(data, offset, count, result, resultOffset)
		return Table.copy(
			result,
			resultOffset,
			resultOffset + count - 1,
			data:getInt16(offset, count)
		)
	end

	GET_FUNCS = {
		float = _dataGetFloat,
		uint32 = _dataGetUInt32,
		int32 = _dataGetInt32,
		uint16 = _dataGetUInt16,
		int16 = _dataGetInt16,
	}
end

--- @type table<string, fun<T>(data: T, offset: integer, count?: integer, source: number[], sourceOffset: integer): ...: number>
local SET_FUNCS

if jit.status() then
	local function _set(pointer, count, source, sourceOffset)
		for i = 1, count do
			pointer[0] = source[sourceOffset + i - 1]
			pointer = pointer + 1
		end
	end

	local function _dataSetFloat(data, offset, count, source, sourceOffset)
		local pointer = ffi.cast("float *", data + offset)
		return _set(pointer, count, source, sourceOffset)
	end

	local function _dataSetUInt32(data, offset, count, source, sourceOffset)
		local pointer = ffi.cast("uint32_t *", data + offset)
		return _set(pointer, count, source, sourceOffset)
	end

	local function _dataSetInt32(data, offset, count, source, sourceOffset)
		local pointer = ffi.cast("int32_t *", data + offset)
		return _set(pointer, count, source, sourceOffset)
	end

	local function _dataSetUInt16(data, offset, count, source, sourceOffset)
		local pointer = ffi.cast("uint16_t *", data + offset)
		return _set(pointer, count, source, sourceOffset)
	end

	local function _dataSetInt16(data, offset, count, source, sourceOffset)
		local pointer = ffi.cast("int16_t *", data + offset)
		return _set(pointer, count, source, sourceOffset)
	end

	SET_FUNCS = {
		float = _dataSetFloat,
		uint32 = _dataSetUInt32,
		int32 = _dataSetInt32,
		uint16 = _dataSetUInt16,
		int16 = _dataSetInt16,
	}
else
	local function _dataSetFloat(data, offset, count, source, sourceOffset)
		data:setFloat(
			offset,
			Table.unpack(source, sourceOffset, sourceOffset + count - 1)
		)
	end

	local function _dataSetUInt32(data, offset, count, source, sourceOffset)
		data:setUInt32(
			offset,
			Table.unpack(source, sourceOffset, sourceOffset + count - 1)
		)
	end

	local function _dataSetInt32(data, offset, count, source, sourceOffset)
		data:setInt32(
			offset,
			Table.unpack(source, sourceOffset, sourceOffset + count - 1)
		)
	end

	local function _dataSetUInt16(data, offset, count, source, sourceOffset)
		data:setUInt16(
			offset,
			Table.unpack(source, sourceOffset, sourceOffset + count - 1)
		)
	end

	local function _dataSetInt16(data, offset, count, source, sourceOffset)
		data:setInt16(
			offset,
			Table.unpack(source, sourceOffset, sourceOffset + count - 1)
		)
	end

	SET_FUNCS = {
		float = _dataSetFloat,
		uint32 = _dataSetUInt32,
		int32 = _dataSetInt32,
		uint16 = _dataSetUInt16,
		int16 = _dataSetInt16,
	}
end

--- @param formatInstance RatScratch.Graphics.Graphics3D.BufferFormat
local function _preprocessAttributeFormat(formatInstance)
	local result = Table.new(#formatInstance:getFormat(), 0)

	for i, attribute in ipairs(formatInstance:getFormat()) do
		local f = {}

		f[1], f[2] = formatInstance:getCountOffset(attribute.location)
		f[1] = f[1] * formatInstance:getAttributeArrayLength(attribute.location)
		f[3] = formatInstance:getByteOffset(attribute.location)
		f[4] = GET_FUNCS[formatInstance:getScalarType(attribute.location)]
		f[5] = SET_FUNCS[formatInstance:getScalarType(attribute.location)]

		result[i] = f
	end

	return result
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param sourceIndex integer
--- @param destinationOffset integer
--- @param count integer
--- @param source number[]
--- @param destination love.Data
function BufferFormat.copyFromFlatTableToByteData(
	format,
	sourceIndex,
	destinationOffset,
	count,
	source,
	destination
)
	local pointer = _dataGetPointer(destination)

	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)

	local attributeInfo = formatInstance.preprocessedAttributes
	local componentCount = formatInstance:getComponentCount()
	local stride = formatInstance:getStride()

	for offset = 1, count do
		local k =
			Table.indexToStride(sourceIndex + (offset - 1), componentCount)

		for index in ipairs(formatInstance.format) do
			local info = attributeInfo[index]
			local attributeComponentCount, attributeOffset = info[1], info[2]
			local byteOffset = info[3]
			local set = info[5]

			local i = k + (attributeOffset - 1)
			set(
				pointer,
				(offset - 1) * stride + byteOffset + destinationOffset,
				attributeComponentCount,
				source,
				i
			)
		end
	end
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param sourceIndex integer
--- @param destinationOffset integer
--- @param count integer
--- @param source number[][]
--- @param destination love.Data
function BufferFormat.copyFromTableToByteData(
	format,
	sourceIndex,
	destinationOffset,
	count,
	source,
	destination
)
	local pointer = _dataGetPointer(destination)

	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)

	local attributeInfo = formatInstance.preprocessedAttributes
	local stride = formatInstance:getStride()

	for offset = 1, count do
		local k = sourceIndex + (offset - 1)
		local vertex = source[k]

		for index in ipairs(formatInstance.format) do
			local info = attributeInfo[index]
			local attributeComponentCount, attributeOffset = info[1], info[2]
			local byteOffset = info[3]
			local set = info[5]

			set(
				pointer,
				(offset - 1) * stride + byteOffset + destinationOffset,
				attributeComponentCount,
				vertex,
				attributeOffset
			)
		end
	end
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param sourceOffset integer
--- @param destinationIndex integer
--- @param count integer
--- @param source love.Data
--- @param destination number[]
function BufferFormat.copyFromByteDataToFlatTable(
	format,
	sourceOffset,
	destinationIndex,
	count,
	source,
	destination
)
	local funcs = GET_FUNCS
	local pointer = _dataGetPointer(source)

	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)

	local attributeInfo = formatInstance.preprocessedAttributes

	local componentCount = formatInstance:getComponentCount()
	local stride = formatInstance:getStride()

	for offset = 1, count do
		local k = Table.indexToStride(
			destinationIndex + (offset - 1),
			componentCount
		) - 1

		for index in ipairs(formatInstance.format) do
			local info = attributeInfo[index]
			local attributeComponentCount, attributeOffset = info[1], info[2]
			local byteOffset = info[3]
			local get = info[4]

			local i = k + attributeOffset

			get(
				pointer,
				(offset - 1) * stride + byteOffset + sourceOffset,
				attributeComponentCount,
				destination,
				i
			)
		end
	end
end

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[] | RatScratch.Graphics.Graphics3D.BufferFormat
--- @param sourceOffset integer
--- @param destinationIndex integer
--- @param count integer
--- @param source love.Data
--- @param destination number[][]
function BufferFormat.copyFromByteDataToTable(
	format,
	sourceOffset,
	destinationIndex,
	count,
	source,
	destination
)
	local funcs = GET_FUNCS
	local pointer = _dataGetPointer(source)

	--- @type RatScratch.Graphics.Graphics3D.BufferFormat
	local formatInstance = Object.isDerived(
		Object.getType(format),
		BufferFormat
	) and format or BufferFormat.get(format)

	local attributeInfo = formatInstance.preprocessedAttributes

	local stride = formatInstance:getStride()

	for offset = 1, count do
		local k = destinationIndex + (offset - 1)
		local vertex = destination[k]

		for index in ipairs(formatInstance.format) do
			local info = attributeInfo[index]
			local attributeComponentCount, attributeOffset = info[1], info[2]
			local byteOffset = info[3]
			local get = info[4]

			get(
				pointer,
				(offset - 1) * stride + byteOffset + sourceOffset,
				attributeComponentCount,
				vertex,
				attributeOffset
			)
		end
	end
end

--- @param format RatScratch.Graphics.Graphics3D.InputBufferFormatAttribute[]
--- @param packed? boolean
function BufferFormat:new(format, packed)
	self.packed = not not packed
	self.format = Table.new(#format, 0)

	self.locationToAttribute = {}
	self.attributeToLocation = {}
	self.index = {}
	self.attributeInfo = Table.new(#format, 0)

	for i, attribute in ipairs(format) do
		-- We don't include 'arraylength' right now since LOVE 12
		-- doesn't allow creating SSBOs with that set.
		local remappedAttribute = {
			location = attribute.location
				or BufferFormat.getFormatAttributeLocationFromName(
					attribute.name
				),
			name = attribute.name,
			format = attribute.format,
		}

		local arrayLength = attribute.arraylength or 1

		assert(
			remappedAttribute.location,
			"attribute %s missing location",
			attribute.name
		)
		table.insert(self.format, remappedAttribute)

		local count, offset = BufferFormat.getFormatAttributeCountOffset(
			self.format,
			remappedAttribute.name
		)
		assert(
			count and offset,
			"expected count and offset for attribute '%s'",
			remappedAttribute.name
		)

		local byteOffset = BufferFormat.getFormatByteOffset(
			format,
			remappedAttribute.name,
			self.packed
		)

		assert(
			not self.locationToAttribute[remappedAttribute.location],
			"attribute location '%d' already reserved",
			remappedAttribute.location
		)
		assert(
			not self.attributeToLocation[remappedAttribute.name],
			"attribute name '%s' already reserved",
			remappedAttribute.name
		)

		self.locationToAttribute[remappedAttribute.location] =
			remappedAttribute.name
		self.attributeToLocation[remappedAttribute.name] =
			remappedAttribute.location

		self.index[remappedAttribute.location] = i
		self.index[remappedAttribute.name] = i

		local defaultValues =
			ATTRIBUTE_NAME_DEFAULT_COMPONENT_VALUES[remappedAttribute.name]
		if defaultValues and arrayLength > 1 then
			local baseCount = #defaultValues
			local repeated = Table.new(baseCount * arrayLength, 0)
			for i = 1, arrayLength do
				for j = 1, baseCount do
					repeated[(i - 1) * baseCount + j] = defaultValues[j]
				end
			end
			defaultValues = repeated
		elseif not defaultValues then
			defaultValues = Table.new(count, 0)
			for i = 1, count do
				defaultValues[i] = 0
			end
		end

		self.attributeInfo[i] = {
			location = remappedAttribute.location,
			name = remappedAttribute.name,
			format = remappedAttribute.format,
			scalar = BufferFormat.getFormatScalar(remappedAttribute.format),
			shaderType = BufferFormat.getFormatShaderType(
				remappedAttribute.format
			),
			arrayLength = arrayLength,
			count = count,
			offset = offset,
			byteOffset = byteOffset,
			defaultValues = defaultValues,
		}
	end

	self.stride = BufferFormat.getFormatStride(self.format, self.packed)
	self.componentCount = BufferFormat.getFormatComponentCount(self.format)

	self.preprocessedAttributes = _preprocessAttributeFormat(self)

	FORMAT_POOL[self.format] = self
end

function BufferFormat:getIsPacked()
	return self.packed
end

function BufferFormat:getAttributeCount()
	return #self.format
end

--- @param index integer
--- @return integer, string | RatScratch.Graphics.Graphics3D.MeshVertexAttributeName, string | RatScratch.Graphics.Graphics3D.MeshVertexAttributeFormat, integer
function BufferFormat:getAttribute(index)
	local attribute = self.format[index]
	return attribute and attribute.location,
		attribute and attribute.name,
		attribute and attribute.format,
		attribute and attribute.arraylength
end

function BufferFormat:getFormat()
	return self.format
end

function BufferFormat:getComponentCount()
	return self.componentCount
end

function BufferFormat:getStride()
	return self.stride
end

--- @param key1 string | integer
--- @param key2? string | integer
function BufferFormat:hasAttribute(key1, key2)
	if key1 and key2 then
		return self.index[key1] == self.index[key2] and self.index[key1]
	end

	return self.index[key1] ~= nil
end

--- @param key string | integer
function BufferFormat:getAttributeName(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.name
end

--- @param key string | integer
function BufferFormat:getAttributeLocation(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.location
end

--- @param key string | integer
function BufferFormat:getAttributeFormat(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.format
end

--- @param key string | integer
--- @return integer
function BufferFormat:getAttributeArrayLength(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.arrayLength
end

--- @param key string | integer
--- @return integer, integer
function BufferFormat:getCountOffset(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.count, attributeInfo.offset
end

--- @param key string | integer
--- @return string
function BufferFormat:getShaderType(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.shaderType
end

--- @param key string | integer
--- @return integer
function BufferFormat:getByteOffset(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.byteOffset
end

--- @param key string | integer
function BufferFormat:getScalarType(key)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return attributeInfo.scalar
end

local function _getOrDefault(defaultValues, index, value, ...)
	if index >= #defaultValues then
		return value or defaultValues[index] or 0
	end

	return value or defaultValues[index],
		_getOrDefault(defaultValues, index + 1, ...)
end

--- @param key string | integer
--- @param ... number | nil
--- @return number ...
function BufferFormat:getExpandedValues(key, ...)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return _getOrDefault(attributeInfo.defaultValues, 1, ...)
end

local function _copyOrDefault(
	defaultValues,
	destination,
	offset,
	index,
	value,
	...
)
	destination[offset + index] = value or defaultValues[index] or 0

	if index >= #defaultValues then
		return
	end

	return _copyOrDefault(defaultValues, destination, offset, index + 1, ...)
end

--- @param key string | integer
--- @param destination number[]
--- @param destinationOffset integer
--- @param ... number | nil
function BufferFormat:fillExpandedValues(
	key,
	destination,
	destinationOffset,
	...
)
	local attributeInfo = self.attributeInfo[self.index[key]]
	assert(
		attributeInfo,
		"attribute location/name '%s' not valid for format",
		key
	)

	return _copyOrDefault(
		attributeInfo.defaultValues,
		destination,
		destinationOffset + attributeInfo.offset - 1,
		1,
		...
	)
end

--- @param other RatScratch.Graphics.Graphics3D.BufferFormat
--- @return RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
function BufferFormat:extend(other)
	--- @type RatScratch.Graphics.Graphics3D.BufferFormatAttribute[]
	local result = {}

	for _, attribute in ipairs(self.format) do
		local format = attribute.format
		local arraylength = attribute.arraylength

		if other:hasAttribute(attribute.location, attribute.name) then
			local selfComponentCount = self:getCountOffset(attribute.location)
			local otherComponentCount = other:getCountOffset(attribute.location)

			if selfComponentCount > otherComponentCount then
				format = attribute.format
				arraylength = attribute.arraylength
			else
				format = other:getAttributeFormat(attribute.location)
				arraylength = other:getAttributeArrayLength(attribute.location)
			end
		end

		table.insert(result, {
			location = attribute.location,
			name = attribute.name,
			format = format,
			arraylength = arraylength,
		})
	end

	for _, attribute in ipairs(other.format) do
		if not self:hasAttribute(attribute.location, attribute.name) then
			table.insert(result, {
				location = attribute.location,
				name = attribute.name,
				format = attribute.format,
				arraylength = attribute.arraylength,
			})
		end
	end

	return result
end

--- @param other RatScratch.Graphics.Graphics3D.BufferFormat
--- @return boolean
function BufferFormat:isMatch(other)
	if #self.format ~= #other.format then
		return false
	end

	if self.packed ~= other.packed then
		return false
	end

	for i = 1, #self.format do
		local selfAttribute = self.format[i]
		local otherAttribute = other.format[i]

		if
			not (
				selfAttribute.location == otherAttribute.location
				and selfAttribute.name == otherAttribute.name
				and selfAttribute.format == otherAttribute.format
			)
		then
			return false
		end
	end

	return true
end

return BufferFormat
