local assert = require("rat-scratch-common").Debug.assert

--- @alias RatScratch.Graphics.PixelFormat.ScalarType "float" | "int" | "uint"

--- @alias RatScratch.Graphics.PixelFormat.Format
--- | "r8"
--- | "rg8"
--- | "rgba8"
--- | "r16f"
--- | "rg16f"
--- | "rgba16f"
--- | "r32f"
--- | "rg32f"
--- | "rgba32f"
--- | "r32i"
--- | "rg32i"
--- | "rgba32i"
--- | "r32ui"
--- | "rg32ui"
--- | "rgba32ui"

--- @class RatScratch.Graphics.PixelFormat
local PixelFormat = {}

local FORMATS = {
	r8 = { components = 1, shaderType = "float", scalarType = "float" },
	rg8 = { components = 2, shaderType = "vec2", scalarType = "float" },
	rgba8 = { components = 4, shaderType = "vec4", scalarType = "float" },
	r16f = { components = 1, shaderType = "float", scalarType = "float" },
	rg16f = { components = 2, shaderType = "vec2", scalarType = "float" },
	rgba16f = { components = 4, shaderType = "vec4", scalarType = "float" },
	r32f = { components = 1, shaderType = "float", scalarType = "float" },
	rg32f = { components = 2, shaderType = "vec2", scalarType = "float" },
	rgba32f = { components = 4, shaderType = "vec4", scalarType = "float" },
	r32i = { components = 1, shaderType = "int", scalarType = "int" },
	rg32i = { components = 2, shaderType = "ivec2", scalarType = "int" },
	rgba32i = { components = 4, shaderType = "ivec4", scalarType = "int" },
	r32ui = { components = 1, shaderType = "uint", scalarType = "uint" },
	rg32ui = { components = 2, shaderType = "uvec2", scalarType = "uint" },
	rgba32ui = { components = 4, shaderType = "uvec4", scalarType = "uint" },
}

--- @param format string
--- @return boolean
function PixelFormat.isValidFormat(format)
	return FORMATS[format] ~= nil
end

--- @param format RatScratch.Graphics.PixelFormat.Format | string
--- @return integer
function PixelFormat.getFormatComponentCount(format)
	local formatDefinition = FORMATS[format]
	assert(formatDefinition, "unknown pixel format '%s'", format)

	return formatDefinition.components
end

--- @param format RatScratch.Graphics.PixelFormat.Format | string
--- @return string
function PixelFormat.getFormatShaderType(format)
	local formatDefinition = FORMATS[format]
	assert(formatDefinition, "unknown pixel format '%s'", format)

	return formatDefinition.shaderType
end

--- @param format RatScratch.Graphics.PixelFormat.Format | string
--- @return RatScratch.Graphics.PixelFormat.ScalarType
function PixelFormat.getFormatScalarType(format)
	local formatDefinition = FORMATS[format]
	assert(formatDefinition, "unknown pixel format '%s'", format)

	return formatDefinition.scalarType
end

local SCALAR_IMAGE_TYPES = {
	float = "image2DArray",
	int = "iimage2DArray",
	uint = "uimage2DArray",
}

--- @param format RatScratch.Graphics.PixelFormat.Format | string
--- @return string
function PixelFormat.getFormatImageType(format)
	local formatDefinition = FORMATS[format]
	assert(formatDefinition, "unknown pixel format '%s'", format)

	return SCALAR_IMAGE_TYPES[formatDefinition.scalarType]
end

local SCALAR_IMAGE_STORE_TYPES = {
	float = "vec4",
	int = "ivec4",
	uint = "uvec4",
}

--- @param scalarType RatScratch.Graphics.PixelFormat.ScalarType
--- @return string
function PixelFormat.getImageStoreType(scalarType)
	local imageStoreType = SCALAR_IMAGE_STORE_TYPES[scalarType]
	assert(imageStoreType, "unknown scalar type '%s'", scalarType)

	return imageStoreType
end

return PixelFormat
