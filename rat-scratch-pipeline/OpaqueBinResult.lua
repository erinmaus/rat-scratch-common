local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Common = require("rat-scratch-math").Common
local IndirectDispatch = require("rat-scratch-pipeline.IndirectDispatch")

--- @class RatScratch.Pipeline.OpaqueBinResult : RatScratch.Common.BaseObject
--- @field private gBuffer RatScratch.Pipeline.RenderBuffer?
--- @field private gBufferMaterialBuiltinPointer RatScratch.Pipeline.RenderBuffer.CanvasPointer?
--- @field private materialPixelCountsBuffer love.GraphicsBuffer
--- @field private lightModelInstancePixelCountsBuffer love.GraphicsBuffer
--- @field private materialIndirectDispatchBuffer love.GraphicsBuffer
--- @field private lightModelInstanceIndirectDispatchBuffer love.GraphicsBuffer
--- @field private propertiesBuffer love.GraphicsBuffer?
--- @field private pixelIndicesBuffer love.GraphicsBuffer?
--- @field private lightModelInstancePixelIndicesBuffer love.GraphicsBuffer?
--- @field private prefixSumScratchBuffer love.GraphicsBuffer?
--- @field private prefixSumBlockSumsBuffer love.GraphicsBuffer?
--- @field private materialCount integer
--- @field private maxReservedComponents integer
--- @field private overflowCapacity integer
--- @field private lightModelInstanceCount integer
--- @field private width? integer
--- @field private height? integer
--- @field private cameraCount? integer
--- @overload fun(): RatScratch.Pipeline.OpaqueBinResult
local OpaqueBinResult = Object()

OpaqueBinResult.PROPERTIES_FORMAT = {
	{ location = 0, name = "value", format = "uint32" },
}

OpaqueBinResult.PIXEL_COUNTS_FORMAT = {
	{ location = 0, name = "currentCount", format = "uint32" },
	{ location = 1, name = "offset", format = "uint32" },
}

OpaqueBinResult.PIXEL_INDEX_FORMAT = {
	{ location = 0, name = "index", format = "uint32" },
}

OpaqueBinResult.SCAN_BLOCK_SIZE = 256

--- @alias RatScratch.Pipeline.OpaqueBinResult.ScanShaderVariables {
---   scanBlockSize: integer,
--- }

--- @alias RatScratch.Pipeline.OpaqueBinResult.ScanChainVariables {
---   chunkWidth: integer,
---   tailWidth: integer,
--- }

OpaqueBinResult.DEFAULT_SCAN_CHAIN_VARIABLES = {
	chunkWidth = 4096,
	tailWidth = 64,
}

function OpaqueBinResult:new()
	self.overflowCapacity = 0
end

--- @param materialCount integer
--- @param maxReservedComponents integer
--- @param lightModelInstanceCount integer
function OpaqueBinResult:reserve(
	materialCount,
	maxReservedComponents,
	lightModelInstanceCount
)
	assert(
		materialCount >= 1,
		"material count must be >= 1, got %d",
		materialCount
	)
	assert(
		maxReservedComponents >= 0,
		"max reserved components must be >= 0, got %d",
		maxReservedComponents
	)
	assert(
		lightModelInstanceCount >= 1,
		"light model instance count must be >= 1, got %d",
		lightModelInstanceCount
	)

	self.materialCount = materialCount
	self.maxReservedComponents = maxReservedComponents
	self.lightModelInstanceCount = lightModelInstanceCount

	if
		not self.materialPixelCountsBuffer
		or self.materialPixelCountsBuffer:getElementCount()
			< materialCount
	then
		self.materialPixelCountsBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PIXEL_COUNTS_FORMAT,
			materialCount,
			{ shaderstorage = true }
		)
	end

	if
		not self.lightModelInstancePixelCountsBuffer
		or self.lightModelInstancePixelCountsBuffer:getElementCount()
			< lightModelInstanceCount
	then
		self.lightModelInstancePixelCountsBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PIXEL_COUNTS_FORMAT,
			lightModelInstanceCount,
			{ shaderstorage = true }
		)
	end

	if
		not self.materialIndirectDispatchBuffer
		or self.materialIndirectDispatchBuffer:getElementCount()
			< materialCount
	then
		self.materialIndirectDispatchBuffer = love.graphics.newBuffer(
			IndirectDispatch.INDIRECT_DISPATCH_FORMAT,
			materialCount,
			{ shaderstorage = true, indirectarguments = true }
		)
	end

	if
		not self.lightModelInstanceIndirectDispatchBuffer
		or self.lightModelInstanceIndirectDispatchBuffer:getElementCount()
			< lightModelInstanceCount
	then
		self.lightModelInstanceIndirectDispatchBuffer = love.graphics.newBuffer(
			IndirectDispatch.INDIRECT_DISPATCH_FORMAT,
			lightModelInstanceCount,
			{ shaderstorage = true, indirectarguments = true }
		)
	end
end

--- @param width integer
--- @param height integer
--- @param cameraCount integer
--- @param percent? number
function OpaqueBinResult:resize(width, height, cameraCount, percent)
	width = math.max(math.floor(width), 1)
	height = math.max(math.floor(height), 1)
	cameraCount = math.max(math.floor(cameraCount), 1)
	percent = Common.clamp(percent or 1, 0, 1)

	self.width = width
	self.height = height
	self.cameraCount = cameraCount

	local pixelCount = width * height * cameraCount

	if
		not self.pixelIndicesBuffer
		or pixelCount > self.pixelIndicesBuffer:getElementCount()
	then
		self.pixelIndicesBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PIXEL_INDEX_FORMAT,
			pixelCount,
			{ shaderstorage = true }
		)

		self.lightModelInstancePixelIndicesBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PIXEL_INDEX_FORMAT,
			pixelCount,
			{ shaderstorage = true }
		)

		self.prefixSumScratchBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PIXEL_INDEX_FORMAT,
			pixelCount,
			{ shaderstorage = true }
		)

		self.prefixSumBlockSumsBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PIXEL_INDEX_FORMAT,
			math.ceil(pixelCount / OpaqueBinResult.SCAN_BLOCK_SIZE),
			{ shaderstorage = true }
		)
	end

	local overflowCapacity = math.ceil(pixelCount * percent)
		* self.maxReservedComponents
	self.overflowCapacity = overflowCapacity

	local allocationCount = math.max(overflowCapacity, 1)
	if
		not self.propertiesBuffer
		or allocationCount > self.propertiesBuffer:getElementCount()
	then
		self.propertiesBuffer = love.graphics.newBuffer(
			OpaqueBinResult.PROPERTIES_FORMAT,
			allocationCount,
			{ shaderstorage = true }
		)
	end
end

--- @return boolean
function OpaqueBinResult:getIsReady()
	return self.pixelIndicesBuffer ~= nil and self.propertiesBuffer ~= nil
end

--- @return integer
function OpaqueBinResult:getMaterialCount()
	return self.materialCount
end

--- @return integer
function OpaqueBinResult:getLightModelInstanceCount()
	return self.lightModelInstanceCount
end

--- @param renderBuffer RatScratch.Pipeline.RenderBuffer
function OpaqueBinResult:setGBuffer(renderBuffer)
	assert(renderBuffer ~= nil, "g-buffer render buffer is required")

	self.gBuffer = renderBuffer
end

--- @return RatScratch.Pipeline.RenderBuffer?
function OpaqueBinResult:getGBuffer()
	return self.gBuffer
end

--- @param pointer RatScratch.Pipeline.RenderBuffer.CanvasPointer
function OpaqueBinResult:setGBufferMaterialBuiltinPointer(pointer)
	assert(pointer ~= nil, "g-buffer material builtin pointer is required")

	self.gBufferMaterialBuiltinPointer = pointer
end

--- @return RatScratch.Pipeline.RenderBuffer.CanvasPointer?
function OpaqueBinResult:getGBufferMaterialBuiltinPointer()
	return self.gBufferMaterialBuiltinPointer
end

--- @return integer
function OpaqueBinResult:getWidth()
	return self.width
end

--- @return integer
function OpaqueBinResult:getHeight()
	return self.height
end

--- @return integer
function OpaqueBinResult:getCameraCount()
	return self.cameraCount
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getPropertiesBuffer()
	return self.propertiesBuffer
end

--- @return integer
function OpaqueBinResult:getOverflowCapacity()
	return self.overflowCapacity
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getMaterialPixelCountsBuffer()
	return self.materialPixelCountsBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getLightModelInstancePixelCountsBuffer()
	return self.lightModelInstancePixelCountsBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getMaterialIndirectDispatchBuffer()
	return self.materialIndirectDispatchBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getLightModelInstanceIndirectDispatchBuffer()
	return self.lightModelInstanceIndirectDispatchBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getPixelIndicesBuffer()
	return self.pixelIndicesBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getLightModelInstancePixelIndicesBuffer()
	return self.lightModelInstancePixelIndicesBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getPrefixSumScratchBuffer()
	return self.prefixSumScratchBuffer
end

--- @return love.GraphicsBuffer
function OpaqueBinResult:getPrefixSumBlockSumsBuffer()
	return self.prefixSumBlockSumsBuffer
end

return OpaqueBinResult
