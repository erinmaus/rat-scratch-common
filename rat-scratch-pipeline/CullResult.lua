local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Draw = require("rat-scratch-pipeline.Draw")
local IndirectDispatch = require("rat-scratch-pipeline.IndirectDispatch")
local IndirectDraw = require("rat-scratch-pipeline.IndirectDraw")

--- @class RatScratch.Pipeline.CullResult : RatScratch.Common.BaseObject
--- @field private camerasBuffer RatScratch.Pipeline.CameraBuffer
--- @field private inputDrawsBuffer love.GraphicsBuffer
--- @field private outputDrawsBuffer love.GraphicsBuffer
--- @field private indirectDrawBuffer love.GraphicsBuffer
--- @field private indirectDispatchBuffer love.GraphicsBuffer
--- @field private sortDepthBuffer love.GraphicsBuffer
--- @field private sortDepthScratchBuffer love.GraphicsBuffer
--- @field private lodErrorThresholdScale number
--- @overload fun(camerasBuffer: RatScratch.Pipeline.CameraBuffer, lodErrorThresholdScale?: number): RatScratch.Pipeline.CullResult
local CullResult = Object()

CullResult.SORT_CLUSTER_FORMAT = {
	{ location = 0, name = "depthKey", format = "uint32" },
	{ location = 1, name = "depthValue", format = "float" },
	{ location = 2, name = "drawIndex", format = "uint32" },
}

CullResult.DEFAULT_DRAW_PADDING = 16
CullResult.DRAW_INDEX_BIT_COUNT = 24
CullResult.MAX_DRAW_CAPACITY = 2 ^ CullResult.DRAW_INDEX_BIT_COUNT
CullResult.DEFAULT_LOD_ERROR_THRESHOLD_SCALE = 1

--- @param camerasBuffer RatScratch.Pipeline.CameraBuffer
--- @param lodErrorThresholdScale? number
function CullResult:new(camerasBuffer, lodErrorThresholdScale)
	self.camerasBuffer = camerasBuffer
	self.lodErrorThresholdScale = lodErrorThresholdScale
		or CullResult.DEFAULT_LOD_ERROR_THRESHOLD_SCALE

	self.indirectDrawBuffer = love.graphics.newBuffer(
		IndirectDraw.INDIRECT_DRAW_FORMAT,
		1,
		{ shaderstorage = true, indirectarguments = true }
	)

	self.indirectDispatchBuffer = love.graphics.newBuffer(
		IndirectDispatch.INDIRECT_DISPATCH_FORMAT,
		1,
		{ shaderstorage = true, indirectarguments = true }
	)
end

--- @return RatScratch.Pipeline.CameraBuffer
function CullResult:getCamerasBuffer()
	return self.camerasBuffer
end

--- @return number
function CullResult:getLODErrorThresholdScale()
	return self.lodErrorThresholdScale
end

--- @param value number
function CullResult:setLODErrorThresholdScale(value)
	assert(
		value > 0,
		"LOD error threshold scale must be > 0, got %s",
		tostring(value)
	)
	self.lodErrorThresholdScale = value
end

--- @return love.GraphicsBuffer
function CullResult:getDrawsBuffer()
	return self.inputDrawsBuffer
end

--- @return love.GraphicsBuffer
function CullResult:getOtherDrawsBuffer()
	return self.outputDrawsBuffer
end

function CullResult:swapDrawBuffers()
	self.inputDrawsBuffer, self.outputDrawsBuffer =
		self.outputDrawsBuffer, self.inputDrawsBuffer
end

function CullResult:getSortBuffer()
	return self.sortDepthBuffer
end

function CullResult:getSortScratchBuffer()
	return self.sortDepthScratchBuffer
end

--- @return love.GraphicsBuffer
function CullResult:getIndirectDrawBuffer()
	return self.indirectDrawBuffer
end

--- @return love.GraphicsBuffer
function CullResult:getIndirectDispatchBuffer()
	return self.indirectDispatchBuffer
end

function CullResult:hasResult()
	return self.drawsBuffer ~= nil
end

--- @param drawCount integer
function CullResult:reserveDraws(drawCount)
	local cameraCount = self.camerasBuffer:getActiveCameraCount()
	local count = math.min(
		drawCount * cameraCount * CullResult.DEFAULT_DRAW_PADDING,
		CullResult.MAX_DRAW_CAPACITY
	)

	if
		not self.inputDrawsBuffer
		or count > self.inputDrawsBuffer:getElementCount()
	then
		count = math.max(count, 1)

		self.inputDrawsBuffer = love.graphics.newBuffer(
			Draw.DRAW_FORMAT,
			count,
			{ shaderstorage = true }
		)

		self.outputDrawsBuffer = love.graphics.newBuffer(
			Draw.DRAW_FORMAT,
			count,
			{ shaderstorage = true }
		)

		self.sortDepthBuffer = love.graphics.newBuffer(
			CullResult.SORT_CLUSTER_FORMAT,
			count,
			{ shaderstorage = true }
		)

		self.sortDepthScratchBuffer = love.graphics.newBuffer(
			CullResult.SORT_CLUSTER_FORMAT,
			count,
			{ shaderstorage = true }
		)
	end

	return self.inputDrawsBuffer
end

return CullResult
