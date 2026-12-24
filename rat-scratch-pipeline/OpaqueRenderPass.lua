local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local PixelFormat = require("rat-scratch-graphics").PixelFormat
local LightPipeline = require("rat-scratch-pipeline.LightPipeline")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local OpaqueBinResult = require("rat-scratch-pipeline.OpaqueBinResult")
local OpaqueLightRenderComputeStage =
	require("rat-scratch-pipeline.OpaqueLightRenderComputeStage")
local OpaqueShadeRenderComputeStage =
	require("rat-scratch-pipeline.OpaqueShadeRenderComputeStage")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderPass = require("rat-scratch-pipeline.RenderPass")
local ScanChain = require("rat-scratch-pipeline.ScanChain")
local ShadowRenderPass = require("rat-scratch-pipeline.ShadowRenderPass")
local VisibilityRenderPass =
	require("rat-scratch-pipeline.VisibilityRenderPass")

--- @class RatScratch.Pipeline.OpaqueRenderPass : RatScratch.Pipeline.RenderPass
--- @field private visibilityRenderPass RatScratch.Pipeline.VisibilityRenderPass
--- @field private sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @field private binResult? RatScratch.Pipeline.OpaqueBinResult
--- @field private scanChain? RatScratch.Pipeline.ScanChain
--- @field private gbufferRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @field private lightRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @field private lightClusterResult RatScratch.Pipeline.LightClusterResult
--- @field private shade RatScratch.Pipeline.OpaqueShadeRenderComputeStage
--- @field private light RatScratch.Pipeline.OpaqueLightRenderComputeStage
--- @field private overflowPercent number
--- @field private builtinAttachmentIndex? integer
--- @field private canvasPointers RatScratch.Pipeline.RenderBuffer.CanvasPointer[]
--- @field private clearColors number[][]
--- @overload fun(): RatScratch.Pipeline.OpaqueRenderPass
local OpaqueRenderPass = Object(RenderPass)

OpaqueRenderPass.SENTINEL_CLEAR_COLOR = {
	0xFFFFFFFF,
	0xFFFFFFFF,
	0xFFFFFFFF,
	0xFFFFFFFF,
}

function OpaqueRenderPass:new()
	RenderPass.new(self)

	self:addDependencyRequirement(ShadowRenderPass, "soft")
	self:addDependencyRequirement(VisibilityRenderPass, "hard")

	self.overflowPercent = 1
	self.canvasPointers = {}
	self.clearColors = {}
end

--- @param value RatScratch.Pipeline.SortedCullResult
function OpaqueRenderPass:setCullResult(value)
	assert(
		not self.sortedCullResult,
		"cull result already set; cannot change once set"
	)
	self.sortedCullResult = value
end

--- @param value number
function OpaqueRenderPass:setOverflowPercent(value)
	self.overflowPercent = value
end

function OpaqueRenderPass:attached()
	assert(
		self.sortedCullResult,
		"expected cull result to be set before being attached"
	)

	self.visibilityRenderPass = self:getDependency(VisibilityRenderPass)

	local world = self:getWorld()

	local lightModelProperties =
		world:getPipelineConfig():getLightModelProperties()

	self.shade = OpaqueShadeRenderComputeStage(self)
	self.light = OpaqueLightRenderComputeStage(self)

	self.lightClusterResult = self:getScene():newLightClusterResult()

	self.gbufferRenderBuffer =
		self:getPipelineConfig():getGBufferConfig():createRenderBuffer()

	self.lightRenderBuffer =
		RenderBuffer({ lightModelProperties:getLightOutputFormat() })

	self.lightRenderBuffer:resize(1, 1, 1)

	for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
		local attachmentName =
			lightModelProperties:getAttachmentName(attachmentIndex)
		local attachmentFormat =
			lightModelProperties:getAttachmentFormat(attachmentIndex)

		assert(
			attachmentName ~= "Builtin" or not self.builtinAttachmentIndex,
			"g-buffer declares more than one 'Builtin' attachment"
		)

		if attachmentName == "Builtin" then
			self.builtinAttachmentIndex = attachmentIndex
		end

		if PixelFormat.getFormatScalarType(attachmentFormat) == "uint" then
			self.clearColors[attachmentIndex] =
				OpaqueRenderPass.SENTINEL_CLEAR_COLOR
		else
			self.clearColors[attachmentIndex] = { 0, 0, 0, 0 }
		end

		self.canvasPointers[attachmentIndex] =
			self.gbufferRenderBuffer:newCanvasPointer(attachmentIndex)
	end

	assert(
		self.builtinAttachmentIndex,
		"g-buffer declares no 'Builtin' attachment"
	)

	self.clearColors[#self.canvasPointers + 1] = { 0, 0, 0, 0 }
	self.canvasPointers[#self.canvasPointers + 1] =
		self.lightRenderBuffer:newCanvasPointer(1)

	self.shade:attach(
		OpaqueShadeRenderComputeStage.CULL_RESULT_ROLE,
		self.sortedCullResult
	)
	self.shade:attach(
		OpaqueShadeRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE,
		self.visibilityRenderPass:getRenderBuffer()
	)
	self.shade:attach(
		OpaqueShadeRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE,
		self.gbufferRenderBuffer
	)

	self.light:attach(
		OpaqueLightRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE,
		self.visibilityRenderPass:getRenderBuffer()
	)
	self.light:attach(
		OpaqueLightRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE,
		self.gbufferRenderBuffer
	)
	self.light:attach(
		OpaqueLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE,
		self.lightClusterResult
	)
	self.light:attach(
		OpaqueLightRenderComputeStage.LIGHT_RENDER_BUFFER_ROLE,
		self.lightRenderBuffer
	)

	if self:hasDependency(ShadowRenderPass) then
		self.light:attach(
			OpaqueLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE,
			self:getDependency(ShadowRenderPass)
		)
	end
end

--- @return RatScratch.Pipeline.RenderBuffer
function OpaqueRenderPass:getLightRenderBuffer()
	return self.lightRenderBuffer
end

--- @private
function OpaqueRenderPass:_update()
	local visibilityRenderBuffer = self.visibilityRenderPass:getRenderBuffer()
	local cameraCount =
		self.sortedCullResult:getCamerasBuffer():getCameraCount()

	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)

	local materialCount = materialPipeline:getMaterialCount()
	local lightModelInstanceCount =
		materialPipeline:getLightModelInstanceCount()

	local maxReservedComponents = 0

	for materialIndex = 1, materialCount do
		maxReservedComponents = math.max(
			maxReservedComponents,
			materialPipeline:getMaterialReservedComponents(materialIndex)
		)
	end

	if not self.binResult then
		self.binResult = OpaqueBinResult()

		self.binResult:setGBuffer(self.gbufferRenderBuffer)
		self.binResult:setGBufferMaterialBuiltinPointer(
			self.gbufferRenderBuffer:newCanvasPointer(
				self.builtinAttachmentIndex
			)
		)

		self.shade:attach(
			OpaqueShadeRenderComputeStage.BIN_RESULT_ROLE,
			self.binResult
		)
		self.light:attach(
			OpaqueLightRenderComputeStage.BIN_RESULT_ROLE,
			self.binResult
		)
	end

	if not self.scanChain then
		self.scanChain = ScanChain(
			self:getWorld():getPipelineRuntime(),
			self:getWorld():getPipelineRuntime():getDefaultQualityPreset(),
			OpaqueBinResult.DEFAULT_SCAN_CHAIN_VARIABLES
		)
	end

	self.binResult:reserve(
		materialCount,
		maxReservedComponents,
		lightModelInstanceCount
	)

	self.gbufferRenderBuffer:resize(
		visibilityRenderBuffer:getWidth(),
		visibilityRenderBuffer:getHeight(),
		cameraCount
	)

	self.lightRenderBuffer:resize(
		visibilityRenderBuffer:getWidth(),
		visibilityRenderBuffer:getHeight(),
		cameraCount
	)

	self.binResult:resize(
		visibilityRenderBuffer:getWidth(),
		visibilityRenderBuffer:getHeight(),
		cameraCount,
		self.overflowPercent
	)
end

--- @private
function OpaqueRenderPass:_clearBuffers()
	self.binResult:getMaterialPixelCountsBuffer():clear()
	self.binResult:getLightModelInstancePixelCountsBuffer():clear()
	self.binResult:getOverflowCounterBuffer():clear()

	love.graphics.push("all")
	do
		love.graphics.setDepthMode()

		RenderBuffer.multibind(unpack(self.canvasPointers))

		love.graphics.clear(unpack(self.clearColors))
	end
	love.graphics.pop()
end

--- @private
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @return boolean
function OpaqueRenderPass:_dispatchResolve(pipelineRenderer)
	return pipelineRenderer:resolve(
		self:getQualityPreset(),
		self.sortedCullResult,
		self.visibilityRenderPass:getRenderBuffer(),
		self.binResult
	)
end

--- @private
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @return boolean
function OpaqueRenderPass:_dispatchScans(pipelineRenderer)
	return pipelineRenderer:scan(
		self:getQualityPreset(),
		self.binResult,
		self.scanChain
	)
end

--- @private
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @return boolean
function OpaqueRenderPass:_dispatchScatter(pipelineRenderer)
	return pipelineRenderer:scatter(self:getQualityPreset(), self.binResult)
end

--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
function OpaqueRenderPass:draw(pipelineRenderer)
	self:_update()

	local qualityPreset = self:getQualityPreset()
	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)

	local opaqueVisibilityShaderResource = materialPipeline:getShader(
		qualityPreset,
		"visibility",
		"opaque",
		"draw"
	)
	local maskVisibilityShaderResource =
		materialPipeline:getShader(qualityPreset, "visibility", "mask", "draw")

	if
		not opaqueVisibilityShaderResource:getIsReady()
		or not maskVisibilityShaderResource:getIsReady()
	then
		return
	end

	local width = self.binResult:getWidth()
	local height = self.binResult:getHeight()

	local clustered = self:getScene():getPipeline(LightPipeline):clusterLights(
		qualityPreset,
		width,
		height,
		self.lightClusterResult
	)

	if not clustered then
		return
	end

	self:_clearBuffers()

	if not self:_dispatchResolve(pipelineRenderer) then
		return
	end

	if not self:_dispatchScans(pipelineRenderer) then
		return
	end

	if not self:_dispatchScatter(pipelineRenderer) then
		return
	end

	if
		not pipelineRenderer:prepareShadeIndirect(qualityPreset, self.binResult)
	then
		return
	end

	if
		not pipelineRenderer:prepareLightIndirect(qualityPreset, self.binResult)
	then
		return
	end

	if not self.shade:dispatch(qualityPreset, pipelineRenderer) then
		return
	end

	if not self.light:dispatch(qualityPreset, pipelineRenderer) then
		return
	end
end

return OpaqueRenderPass
