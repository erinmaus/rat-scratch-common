local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local BinResult = require("rat-scratch-pipeline.impl.BinResult")
local LightPipeline = require("rat-scratch-pipeline.LightPipeline")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderPass = require("rat-scratch-pipeline.RenderPass")
local ScanChain = require("rat-scratch-pipeline.ScanChain")
local ShadowRenderPass = require("rat-scratch-pipeline.ShadowRenderPass")
local SortedCullResult = require("rat-scratch-pipeline.SortedCullResult")
local TranslucentBinResult =
	require("rat-scratch-pipeline.TranslucentBinResult")
local TranslucentShadeLightRenderComputeStage =
	require("rat-scratch-pipeline.TranslucentShadeLightRenderComputeStage")
local TranslucentVisibilityRenderPass =
	require("rat-scratch-pipeline.TranslucentVisibilityRenderPass")

--- @class RatScratch.Pipeline.TranslucentShadeLightRenderPass : RatScratch.Pipeline.RenderPass
--- @field private cullResult RatScratch.Pipeline.SortedCullResult
--- @field private binResult? RatScratch.Pipeline.TranslucentBinResult
--- @field private scanChain? RatScratch.Pipeline.ScanChain
--- @field private lightClusterResult RatScratch.Pipeline.LightClusterResult
--- @field private stage RatScratch.Pipeline.TranslucentShadeLightRenderComputeStage
--- @field private colorRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @overload fun(): RatScratch.Pipeline.TranslucentShadeLightRenderPass
local TranslucentShadeLightRenderPass = Object(RenderPass)

function TranslucentShadeLightRenderPass:new()
	RenderPass.new(self)

	self:addDependencyRequirement(TranslucentVisibilityRenderPass, "hard")
	self:addDependencyRequirement(ShadowRenderPass, "soft")
end

--- @param value RatScratch.Pipeline.SortedCullResult
function TranslucentShadeLightRenderPass:setCullResult(value)
	assert(value, "cull result must not be nil")
	assert(
		not self.cullResult,
		"cull result already set; cannot change once set"
	)
	assert(
		value:getSortMode() == SortedCullResult.SORT_MODE_MATERIAL_DEPTH,
		"translucent cull result must use SORT_MODE_MATERIAL_DEPTH"
	)
	assert(
		value:getShaderSource() == SortedCullResult.SHADER_SOURCE_BLEND,
		"translucent cull result must use SHADER_SOURCE_BLEND"
	)
	self.cullResult = value
end

--- @return RatScratch.Pipeline.SortedCullResult
function TranslucentShadeLightRenderPass:getCullResult()
	return self.cullResult
end

--- @return RatScratch.Pipeline.TranslucentVisibilityRenderPass
function TranslucentShadeLightRenderPass:getVisibilityRenderPass()
	return self:getDependency(TranslucentVisibilityRenderPass)
end

--- @return RatScratch.Pipeline.RenderBuffer
function TranslucentShadeLightRenderPass:getColorRenderBuffer()
	return self.colorRenderBuffer
end

function TranslucentShadeLightRenderPass:attached()
	RenderPass.attached(self)

	assert(
		self.cullResult,
		"expected cull result to be set before being attached"
	)

	local visibilityRenderPass = self:getVisibilityRenderPass()
	local lightModelProperties = self:getPipelineConfig()
		:getLightModelProperties()

	self.colorRenderBuffer =
		RenderBuffer({ lightModelProperties:getLightOutputFormat() })

	self.stage = TranslucentShadeLightRenderComputeStage(self)
	self.lightClusterResult = self:getScene():newLightClusterResult()

	self.stage:attach(
		TranslucentShadeLightRenderComputeStage.CULL_RESULT_ROLE,
		self.cullResult
	)
	self.stage:attach(
		TranslucentShadeLightRenderComputeStage.VISIBILITY_RENDER_PASS_ROLE,
		visibilityRenderPass
	)
	self.stage:attach(
		TranslucentShadeLightRenderComputeStage.COLOR_RENDER_BUFFER_ROLE,
		self.colorRenderBuffer
	)
	self.stage:attach(
		TranslucentShadeLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE,
		self.lightClusterResult
	)

	if self:hasDependency(ShadowRenderPass) then
		self.stage:attach(
			TranslucentShadeLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE,
			self:getDependency(ShadowRenderPass)
		)
	end
end

function TranslucentShadeLightRenderPass:start()
	RenderPass.start(self)

	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)
	local visibilityRenderPass = self:getVisibilityRenderPass()
	local width = visibilityRenderPass:getWidth()
	local height = visibilityRenderPass:getHeight()
	local cameraCount = visibilityRenderPass:getCameraCount()
	local sampleCount = visibilityRenderPass:getSampleCount()

	if not self.binResult then
		self.binResult = TranslucentBinResult()
		self.stage:attach(
			TranslucentShadeLightRenderComputeStage.BIN_RESULT_ROLE,
			self.binResult
		)
	end

	if not self.scanChain then
		self.scanChain = ScanChain(
			self:getPipelineRuntime(),
			self:getQualityPreset(),
			BinResult.DEFAULT_SCAN_CHAIN_VARIABLES
		)
	end

	self.binResult:reserve(materialPipeline:getMaterialLightModelCount())
	self.binResult:resize(width, height, cameraCount, sampleCount)
	self.binResult:setFragmentBuffer(visibilityRenderPass:getFragmentBuffer())
	self.binResult:setFragmentCountRenderBuffer(
		visibilityRenderPass:getFragmentCountRenderBuffer()
	)
	self.colorRenderBuffer:resize(width, height, cameraCount * sampleCount)
end

--- @return boolean
function TranslucentShadeLightRenderPass:getIsReady()
	if not self:getIsAttached() or not self.binResult or not self.scanChain then
		return false
	end

	local qualityPreset = self:getQualityPreset()
	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)

	if materialPipeline:getIsPending(qualityPreset, "visibility", "blend") then
		return false
	end

	if not self.scanChain:getIsReady() or not self.binResult:getIsReady() then
		return false
	end

	local pairCount = materialPipeline:getMaterialLightModelCount()

	for shaderIndex = 1, pairCount do
		local shaderResource = materialPipeline:getComputeShader(
			qualityPreset,
			"shadeLight",
			shaderIndex
		)

		if not (shaderResource and shaderResource:getIsReady()) then
			return false
		end
	end

	return true
end

--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
function TranslucentShadeLightRenderPass:draw(pipelineRenderer)
	local qualityPreset = self:getQualityPreset()
	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)

	if materialPipeline:getIsPending(qualityPreset, "visibility", "blend") then
		return
	end

	local visibilityRenderPass = self:getVisibilityRenderPass()
	local width = visibilityRenderPass:getWidth()
	local height = visibilityRenderPass:getHeight()

	local clustered = self:getScene():getPipeline(LightPipeline):clusterLights(
		qualityPreset,
		width,
		height,
		self.lightClusterResult
	)

	if not clustered then
		return
	end

	self.binResult:getMaterialLightModelPixelCountsBuffer():clear()

	if
		not pipelineRenderer:resolveTranslucent(
			qualityPreset,
			self.cullResult,
			self.binResult
		)
	then
		return
	end

	if
		not pipelineRenderer:scan(qualityPreset, self.binResult, self.scanChain)
	then
		return
	end

	if
		not pipelineRenderer:scatter(
			qualityPreset,
			self.cullResult,
			self.binResult
		)
	then
		return
	end

	if
		not pipelineRenderer:prepareShadeIndirect(qualityPreset, self.binResult)
	then
		return
	end

	return self.stage:dispatch(qualityPreset, pipelineRenderer)
end

return TranslucentShadeLightRenderPass
