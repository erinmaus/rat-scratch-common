local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local BinResult = require("rat-scratch-pipeline.impl.BinResult")
local IndirectDispatch = require("rat-scratch-pipeline.IndirectDispatch")

--- @class RatScratch.Pipeline.TranslucentBinResult : RatScratch.Pipeline.impl.BinResult
--- @field private materialLightModelPixelCountsBuffer love.GraphicsBuffer?
--- @field private materialLightModelIndicesBuffer love.GraphicsBuffer?
--- @field private materialLightModelIndirectDispatchBuffer love.GraphicsBuffer?
--- @field private fragmentBuffer love.GraphicsBuffer?
--- @field private fragmentCountRenderBuffer RatScratch.Pipeline.RenderBuffer?
--- @field private materialLightModelCount? integer
--- @field private sampleCount? integer
--- @field private fragmentCapacity integer
--- @overload fun(): RatScratch.Pipeline.TranslucentBinResult
local TranslucentBinResult = Object(BinResult)

TranslucentBinResult.DEFAULT_SAMPLE_COUNT = 16
TranslucentBinResult.MAX_SAMPLE_COUNT = 255

function TranslucentBinResult:new()
	self.fragmentCapacity = 0
end

--- @param materialLightModelCount integer
function TranslucentBinResult:reserve(materialLightModelCount)
	assert(
		materialLightModelCount >= 1,
		"material light model count must be >= 1, got %d",
		materialLightModelCount
	)

	self.materialLightModelCount = materialLightModelCount

	if
		not self.materialLightModelPixelCountsBuffer
		or self.materialLightModelPixelCountsBuffer:getElementCount()
			< materialLightModelCount
	then
		self.materialLightModelPixelCountsBuffer = love.graphics.newBuffer(
			BinResult.PIXEL_COUNTS_FORMAT,
			materialLightModelCount,
			{ shaderstorage = true }
		)
	end

	if
		not self.materialLightModelIndirectDispatchBuffer
		or self.materialLightModelIndirectDispatchBuffer:getElementCount()
			< materialLightModelCount
	then
		self.materialLightModelIndirectDispatchBuffer = love.graphics.newBuffer(
			IndirectDispatch.INDIRECT_DISPATCH_FORMAT,
			materialLightModelCount,
			{ shaderstorage = true, indirectarguments = true }
		)
	end
end

--- @param width integer
--- @param height integer
--- @param cameraCount integer
--- @param sampleCount integer
function TranslucentBinResult:resize(width, height, cameraCount, sampleCount)
	assert(sampleCount >= 1, "sample count must be >= 1, got %d", sampleCount)
	assert(
		sampleCount <= TranslucentBinResult.MAX_SAMPLE_COUNT,
		"sample count must be <= %d, got %d",
		TranslucentBinResult.MAX_SAMPLE_COUNT,
		sampleCount
	)

	width = math.max(math.floor(width), 1)
	height = math.max(math.floor(height), 1)
	cameraCount = math.max(math.floor(cameraCount), 1)

	self.width = width
	self.height = height
	self.cameraCount = cameraCount
	self.sampleCount = sampleCount

	local fragmentCapacity = width * height * cameraCount * sampleCount
	self.fragmentCapacity = fragmentCapacity

	if
		not self.materialLightModelIndicesBuffer
		or fragmentCapacity
			> self.materialLightModelIndicesBuffer:getElementCount()
	then
		self.materialLightModelIndicesBuffer = love.graphics.newBuffer(
			BinResult.PIXEL_INDEX_FORMAT,
			fragmentCapacity,
			{ shaderstorage = true }
		)
	end
end

--- @return boolean
function TranslucentBinResult:getIsReady()
	return self.materialLightModelPixelCountsBuffer ~= nil
		and self.materialLightModelIndicesBuffer ~= nil
		and self.materialLightModelIndirectDispatchBuffer ~= nil
		and self.fragmentBuffer ~= nil
		and self.fragmentCountRenderBuffer ~= nil
end

--- @return integer
function TranslucentBinResult:getMaterialLightModelCount()
	return self.materialLightModelCount
end

--- @return integer
function TranslucentBinResult:getSampleCount()
	return self.sampleCount
end

--- @return integer
function TranslucentBinResult:getFragmentCapacity()
	return self.fragmentCapacity
end

--- @return love.GraphicsBuffer
function TranslucentBinResult:getMaterialLightModelPixelCountsBuffer()
	return self.materialLightModelPixelCountsBuffer
end

--- @return love.GraphicsBuffer
function TranslucentBinResult:getMaterialLightModelIndicesBuffer()
	return self.materialLightModelIndicesBuffer
end

--- @return love.GraphicsBuffer
function TranslucentBinResult:getMaterialLightModelIndirectDispatchBuffer()
	return self.materialLightModelIndirectDispatchBuffer
end

--- @param buffer love.GraphicsBuffer
function TranslucentBinResult:setFragmentBuffer(buffer)
	assert(buffer ~= nil, "fragment buffer is required")

	self.fragmentBuffer = buffer
end

--- @return love.GraphicsBuffer
function TranslucentBinResult:getFragmentBuffer()
	return self.fragmentBuffer
end

--- @param renderBuffer RatScratch.Pipeline.RenderBuffer
function TranslucentBinResult:setFragmentCountRenderBuffer(renderBuffer)
	assert(renderBuffer ~= nil, "fragment count render buffer is required")

	self.fragmentCountRenderBuffer = renderBuffer
end

--- @return RatScratch.Pipeline.RenderBuffer
function TranslucentBinResult:getFragmentCountRenderBuffer()
	return self.fragmentCountRenderBuffer
end

return TranslucentBinResult
