local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Common = require("rat-scratch-math").Common

--- @alias RatScratch.Pipeline.ScanChain.ScanShaderVariables { scan: { width: integer, threads: integer } }

--- @class RatScratch.Pipeline.ScanChain : RatScratch.Common.BaseObject
--- @field private qualityPreset string
--- @field private chunkWidth integer
--- @field private tailWidth integer
--- @field private tailThreads integer
--- @field private chunkScanShaderResource RatScratch.Resource.Resource<love.Shader>
--- @field private tailScanShaderResource RatScratch.Resource.Resource<love.Shader>
--- @field private countApplyShaderResource RatScratch.Resource.Resource<love.Shader>
--- @field private valueApplyShaderResource RatScratch.Resource.Resource<love.Shader>
--- @field private scratchBuffers love.GraphicsBuffer[]
--- @overload fun(pipelineRuntime: RatScratch.Pipeline.PipelineRuntime, qualityPreset: string, variables: RatScratch.Pipeline.OpaqueBinResult.ScanChainVariables): RatScratch.Pipeline.ScanChain
local ScanChain = Object()

ScanChain.MAX_WORKGROUP_THREADS = 1024

--- @param pipelineRuntime RatScratch.Pipeline.PipelineRuntime
--- @param qualityPreset string
--- @param variables RatScratch.Pipeline.OpaqueBinResult.ScanChainVariables
function ScanChain:new(pipelineRuntime, qualityPreset, variables)
	assert(
		pipelineRuntime:hasQualityPreset(qualityPreset),
		"quality preset invalid"
	)
	assert(
		Common.isPowerOfTwo(variables.chunkWidth),
		"chunk width must be a power of two"
	)
	assert(
		Common.isPowerOfTwo(variables.tailWidth),
		"tail width must be a power of two"
	)
	assert(
		variables.tailWidth >= 2,
		"tail width must be >= 2, got %d",
		variables.tailWidth
	)

	self.qualityPreset = qualityPreset
	self.chunkWidth = variables.chunkWidth
	self.tailWidth = variables.tailWidth
	self.tailThreads = math.min(self.tailWidth, ScanChain.MAX_WORKGROUP_THREADS)
	self.scratchBuffers = {}

	local chunkVariables = self:_generateChunkShaderVariables()
	local tailVariables = self:_generateTailShaderVariables()

	self.chunkScanShaderResource = pipelineRuntime:loadComputeShader(
		"@Pipeline/Bin/ScanCounts.compute.glsl",
		qualityPreset,
		{ variables = chunkVariables }
	)
	self.tailScanShaderResource = pipelineRuntime:loadComputeShader(
		"@Pipeline/Scan/ScanValues.compute.glsl",
		qualityPreset,
		{ variables = tailVariables }
	)
	self.countApplyShaderResource = pipelineRuntime:loadComputeShader(
		"@Pipeline/Bin/ApplyCountBases.compute.glsl",
		qualityPreset,
		{ variables = tailVariables }
	)
	self.valueApplyShaderResource = pipelineRuntime:loadComputeShader(
		"@Pipeline/Scan/ApplyValues.compute.glsl",
		qualityPreset,
		{ variables = tailVariables }
	)
end

--- @return string
function ScanChain:getQualityPreset()
	return self.qualityPreset
end

--- @return boolean
function ScanChain:getIsReady()
	return self.chunkScanShaderResource:getIsReady()
		and self.tailScanShaderResource:getIsReady()
		and self.countApplyShaderResource:getIsReady()
		and self.valueApplyShaderResource:getIsReady()
end

--- @param countsBuffer love.GraphicsBuffer
--- @param count integer
function ScanChain:dispatchCountScan(countsBuffer, count)
	assert(count >= 1, "count must be >= 1, got %d", count)

	local sizes, levelCount = self:_computeLevelSizes(count)

	for index = 1, levelCount do
		self:_getScratchBuffer(index, sizes[index + 1])
	end

	self:_getScratchBuffer(levelCount + 1, 1)

	for index = 1, math.max(levelCount, 1) do
		local isChunk = index == 1
		local width = isChunk and self.chunkWidth or self.tailWidth
		local shaderResource = isChunk and self.chunkScanShaderResource
			or self.tailScanShaderResource
		local sourceBuffer = isChunk and countsBuffer
			or self.scratchBuffers[index - 1]
		local sourceUniform = isChunk and "rat_PixelCountsBuffer"
			or "rat_ScanValuesBuffer"
		local shader = shaderResource:get()

		if shader:hasUniform("rat_ScanCount") then
			shader:send("rat_ScanCount", sizes[index])
		end

		if shader:hasUniform(sourceUniform) then
			shader:send(sourceUniform, sourceBuffer)
		end

		if shader:hasUniform("rat_ScanBlockSumsBuffer") then
			shader:send("rat_ScanBlockSumsBuffer", self.scratchBuffers[index])
		end

		love.graphics.dispatchThreadgroups(
			shader,
			math.ceil(sizes[index] / width),
			1,
			1
		)
	end

	if levelCount >= 1 then
		local shader = self.tailScanShaderResource:get()

		if shader:hasUniform("rat_ScanCount") then
			shader:send("rat_ScanCount", sizes[levelCount + 1])
		end

		if shader:hasUniform("rat_ScanValuesBuffer") then
			shader:send("rat_ScanValuesBuffer", self.scratchBuffers[levelCount])
		end

		if shader:hasUniform("rat_ScanBlockSumsBuffer") then
			shader:send(
				"rat_ScanBlockSumsBuffer",
				self.scratchBuffers[levelCount + 1]
			)
		end

		love.graphics.dispatchThreadgroups(shader, 1, 1, 1)
	end

	for index = levelCount, 1, -1 do
		local isCount = index == 1
		local width = isCount and self.chunkWidth or self.tailWidth
		local shaderResource = isCount and self.countApplyShaderResource
			or self.valueApplyShaderResource
		local targetBuffer = isCount and countsBuffer
			or self.scratchBuffers[index - 1]
		local targetUniform = isCount and "rat_PixelCountsBuffer"
			or "rat_ScanValuesBuffer"
		local shader = shaderResource:get()

		if shader:hasUniform("rat_ScanCount") then
			shader:send("rat_ScanCount", sizes[index])
		end

		if shader:hasUniform("rat_ScanStride") then
			shader:send("rat_ScanStride", width)
		end

		if shader:hasUniform(targetUniform) then
			shader:send(targetUniform, targetBuffer)
		end

		if shader:hasUniform("rat_ScanBasesBuffer") then
			shader:send("rat_ScanBasesBuffer", self.scratchBuffers[index])
		end

		love.graphics.dispatchThreadgroups(
			shader,
			math.ceil(sizes[index] / self.tailThreads),
			1,
			1
		)
	end
end

--- @private
--- @param count integer
--- @return integer[]
--- @return integer
function ScanChain:_computeLevelSizes(count)
	local sizes = { count }
	local levelCount = 0
	local width = self.chunkWidth

	while sizes[levelCount + 1] > width do
		levelCount = levelCount + 1
		sizes[levelCount + 1] = math.ceil(sizes[levelCount] / width)
		width = self.tailWidth
	end

	return sizes, levelCount
end

--- @private
--- @return RatScratch.Pipeline.ScanChain.ScanShaderVariables
function ScanChain:_generateChunkShaderVariables()
	local threads = math.min(self.chunkWidth, ScanChain.MAX_WORKGROUP_THREADS)

	return { scan = { width = self.chunkWidth, threads = threads } }
end

--- @private
--- @return RatScratch.Pipeline.ScanChain.ScanShaderVariables
function ScanChain:_generateTailShaderVariables()
	local threads = math.min(self.tailWidth, ScanChain.MAX_WORKGROUP_THREADS)

	return { scan = { width = self.tailWidth, threads = threads } }
end

--- @private
--- @param level integer
--- @param minimumCount integer
--- @return love.GraphicsBuffer
function ScanChain:_getScratchBuffer(level, minimumCount)
	local buffer = self.scratchBuffers[level]

	if not buffer or buffer:getElementCount() < minimumCount then
		buffer = love.graphics.newBuffer(
			"uint32",
			minimumCount,
			{ shaderstorage = true }
		)
		self.scratchBuffers[level] = buffer
	end

	return buffer
end

return ScanChain
