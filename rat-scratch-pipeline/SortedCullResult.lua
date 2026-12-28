local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Draw = require("rat-scratch-pipeline.Draw")
local IndirectDispatch = require("rat-scratch-pipeline.IndirectDispatch")

--- @class RatScratch.Pipeline.SortedCullResult : RatScratch.Common.BaseObject
--- @field private cullResult RatScratch.Pipeline.FilteredCullResult
--- @field private drawsBuffer love.GraphicsBuffer
--- @field private scratchDrawsBuffer love.GraphicsBuffer
--- @field private sortDepthBuffer love.GraphicsBuffer
--- @field private sortDepthScratchBuffer love.GraphicsBuffer
--- @field private multiSortDispatchBuffer love.GraphicsBuffer
--- @field private multiSortHistogramsBuffer love.GraphicsBuffer
--- @field private sortMode integer
--- @field private shaderSource integer
--- @overload fun(cullResult: RatScratch.Pipeline.FilteredCullResult, index: integer, sign: -1 | 1, sortMode?: integer, shaderSource?: integer): RatScratch.Pipeline.SortedCullResult
local SortedCullResult = Object()

SortedCullResult.SORT_SIGN_OPAQUE = -1
SortedCullResult.SORT_SIGN_BLEND = 1
SortedCullResult.SORT_SIGN_MASK = -1

SortedCullResult.SORT_MODE_DEPTH = 0
SortedCullResult.SORT_MODE_MATERIAL_DEPTH = 1

SortedCullResult.SHADER_SOURCE_SELF = 0
SortedCullResult.SHADER_SOURCE_MASK = 1
SortedCullResult.SHADER_SOURCE_BLEND = 2

SortedCullResult.MULTI_SORT_WORKGROUP_SIZE = 256
SortedCullResult.MULTI_SORT_BLOCKS_PER_WORKGROUP = 32
SortedCullResult.MULTI_SORT_BINS_COUNT = 256
SortedCullResult.MULTI_SORT_ITERATIONS = 4

SortedCullResult.SORT_CLUSTER_FORMAT = {
	{ location = 0, name = "depthKey", format = "uint32" },
	{ location = 1, name = "depthValue", format = "float" },
	{ location = 2, name = "drawIndex", format = "uint32" },
}

--- @param cullResult RatScratch.Pipeline.FilteredCullResult
--- @param index integer
--- @param sign -1 | 1
--- @param sortMode? integer
--- @param shaderSource? integer
function SortedCullResult:new(cullResult, index, sign, sortMode, shaderSource)
	sortMode = sortMode or SortedCullResult.SORT_MODE_DEPTH
	shaderSource = shaderSource or SortedCullResult.SHADER_SOURCE_SELF
	assert(
		sortMode == SortedCullResult.SORT_MODE_DEPTH
			or sortMode == SortedCullResult.SORT_MODE_MATERIAL_DEPTH,
		"sort mode must be SORT_MODE_DEPTH or SORT_MODE_MATERIAL_DEPTH, got %s",
		sortMode
	)
	assert(
		shaderSource == SortedCullResult.SHADER_SOURCE_SELF
			or shaderSource == SortedCullResult.SHADER_SOURCE_MASK
			or shaderSource == SortedCullResult.SHADER_SOURCE_BLEND,
		"shader source must be SHADER_SOURCE_SELF, SHADER_SOURCE_MASK, or SHADER_SOURCE_BLEND, got %s",
		shaderSource
	)

	self.cullResult = cullResult
	self.index = index
	self.sign = sign
	self.sortMode = sortMode
	self.shaderSource = shaderSource

	self.indirectDispatchBuffer = love.graphics.newBuffer(
		IndirectDispatch.INDIRECT_DISPATCH_FORMAT,
		1,
		{ shaderstorage = true, indirectarguments = true }
	)

	self.multiSortDispatchBuffer = love.graphics.newBuffer(
		IndirectDispatch.INDIRECT_DISPATCH_FORMAT,
		1,
		{ shaderstorage = true, indirectarguments = true }
	)
end

function SortedCullResult:getCamerasBuffer()
	return self.cullResult:getCamerasBuffer()
end

function SortedCullResult:getSign()
	return self.sign
end

--- @return integer
function SortedCullResult:getSortMode()
	return self.sortMode
end

--- @return integer
function SortedCullResult:getShaderSource()
	return self.shaderSource
end

--- @return love.GraphicsBuffer
function SortedCullResult:getDrawsBuffer()
	return self.drawsBuffer
end

--- @return love.GraphicsBuffer
function SortedCullResult:getSourceDrawsBuffer()
	return self.cullResult:getOutputDrawBuffer(self.index)
end

--- @return love.GraphicsBuffer
function SortedCullResult:getScratchDrawsBuffer()
	return self.scratchDrawsBuffer
end

function SortedCullResult:swapDrawBuffers()
	self.drawsBuffer, self.scratchDrawsBuffer =
		self.scratchDrawsBuffer, self.drawsBuffer
end

function SortedCullResult:getSortBuffer()
	return self.sortDepthBuffer
end

function SortedCullResult:getSortScratchBuffer()
	return self.sortDepthScratchBuffer
end

--- @return love.GraphicsBuffer
function SortedCullResult:getIndirectDrawBuffer()
	return self.cullResult:getIndirectDrawBuffer(self.index)
end

--- @return love.GraphicsBuffer
function SortedCullResult:getIndirectDispatchBuffer()
	return self.indirectDispatchBuffer
end

--- @return love.GraphicsBuffer
function SortedCullResult:getMultiSortDispatchBuffer()
	return self.multiSortDispatchBuffer
end

--- @return love.GraphicsBuffer
function SortedCullResult:getMultiSortHistogramsBuffer()
	return self.multiSortHistogramsBuffer
end

function SortedCullResult:reserveDraws()
	local count = self.cullResult:getInputDrawBuffer():getElementCount()

	if not self.drawsBuffer or count > self.drawsBuffer:getElementCount() then
		count = math.max(count, 1)

		self.drawsBuffer = love.graphics.newBuffer(
			Draw.DRAW_FORMAT,
			count,
			{ shaderstorage = true }
		)

		self.scratchDrawsBuffer = love.graphics.newBuffer(
			Draw.DRAW_FORMAT,
			count,
			{ shaderstorage = true }
		)

		self.sortDepthBuffer = love.graphics.newBuffer(
			SortedCullResult.SORT_CLUSTER_FORMAT,
			count,
			{ shaderstorage = true }
		)

		self.sortDepthScratchBuffer = love.graphics.newBuffer(
			SortedCullResult.SORT_CLUSTER_FORMAT,
			count,
			{ shaderstorage = true }
		)
	end

	local capacity = self.drawsBuffer:getElementCount()
	local workgroupCount = math.max(
		1,
		math.ceil(
			capacity
				/ (
					SortedCullResult.MULTI_SORT_WORKGROUP_SIZE
					* SortedCullResult.MULTI_SORT_BLOCKS_PER_WORKGROUP
				)
		)
	)
	local histogramCount = workgroupCount
		* SortedCullResult.MULTI_SORT_BINS_COUNT

	if
		not self.multiSortHistogramsBuffer
		or self.multiSortHistogramsBuffer:getElementCount() < histogramCount
	then
		self.multiSortHistogramsBuffer = love.graphics.newBuffer(
			"uint32",
			histogramCount,
			{ shaderstorage = true }
		)
	end
end

return SortedCullResult
