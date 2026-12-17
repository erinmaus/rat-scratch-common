local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderPass = require("rat-scratch-pipeline.RenderPass")

--- @class RatScratch.Pipeline.VisibilityRenderPass : RatScratch.Pipeline.RenderPass
--- @field private renderBufferOverride? RatScratch.Pipeline.RenderBuffer.CanvasPointer[]
--- @field private renderBuffer RatScratch.Pipeline.RenderBuffer
--- @field private opaqueResult RatScratch.Pipeline.SortedCullResult
--- @field private maskResult RatScratch.Pipeline.SortedCullResult
--- @field private width integer
--- @field private height integer
--- @overload fun(): RatScratch.Pipeline.VisibilityRenderPass
local VisibilityRenderPass = Object(RenderPass)

VisibilityRenderPass.RENDER_BUFFER_FORMAT = { "rg32ui" }

VisibilityRenderPass.RENDER_BUFFER_DEPTH_FORMAT = "depth32f"

VisibilityRenderPass.CLEAR_COLOR = {
	0xFFFFFFFF,
	0xFFFFFFFF,
	0xFFFFFFFF,
	0xFFFFFFFF,
}

function VisibilityRenderPass:new()
	RenderPass.new(self)

	self.width, self.height = love.graphics.getDimensions()
	self.isRenderBufferDirty = true
end

--- @param width integer
--- @param height integer
function VisibilityRenderPass:resize(width, height)
	local w, h = math.max(width, 1), math.max(height, 1)
	if not (self.width == w and self.height == h) then
		self.width = w
		self.height = h
		self.isRenderBufferDirty = true
	end
end

function VisibilityRenderPass:getWidth()
	return self.width
end

function VisibilityRenderPass:getHeight()
	return self.height
end

function VisibilityRenderPass:setRenderBufferOverride(...)
	self.renderBufferOverride = { ... }
end

function VisibilityRenderPass:getRenderBufferOverride()
	return unpack(self.renderBufferOverride)
end

function VisibilityRenderPass:hasRenderBufferOverride()
	return not not self.renderBufferOverride
end

--- @private
function VisibilityRenderPass:_updateRenderBuffer()
	local cameraCount = self.opaqueResult:getCamerasBuffer():getCameraCount()
	if
		self.isRenderBufferDirty
		or (self.renderBuffer and self.renderBuffer:getLayers() < cameraCount)
	then
		if not self:hasRenderBufferOverride() then
			if not self.renderBuffer then
				self.renderBuffer = RenderBuffer(
					VisibilityRenderPass.RENDER_BUFFER_FORMAT,
					VisibilityRenderPass.RENDER_BUFFER_DEPTH_FORMAT
				)
			end

			self.renderBuffer:resize(self.width, self.height, cameraCount)
		end

		self.isRenderBufferDirty = false
	end
end

--- @return RatScratch.Pipeline.RenderBuffer
function VisibilityRenderPass:getRenderBuffer()
	assert(self:getIsAttached(), "cannot get render buffer until attached")
	assert(not self:hasRenderBufferOverride(), "render buffer is overriden")

	self:_updateRenderBuffer()
	return self.renderBuffer
end

function VisibilityRenderPass:attached()
	RenderPass.attached(self)

	assert(
		self.opaqueResult and self.maskResult,
		"expected cull results to be set before being attached"
	)
end

--- @return RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:getOpaqueResult()
	return self.opaqueResult
end

--- @return RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:getMaskResult()
	return self.maskResult
end

--- @param opaqueResult RatScratch.Pipeline.SortedCullResult
--- @param maskResult RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:setCullResults(opaqueResult, maskResult)
	assert(
		not self.opaqueResult and not self.maskResult,
		"cull results already set; cannot change once set"
	)
	self.opaqueResult = opaqueResult
	self.maskResult = maskResult
end

--- @private
--- @param drawShader love.Shader
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:_bindDrawShader(
	drawShader,
	pipelineRenderer,
	sortedCullResult
)
	pipelineRenderer:bind(drawShader, self)

	sortedCullResult:getCamerasBuffer():bind(drawShader)

	if drawShader:hasUniform("rat_DrawsBuffer") then
		drawShader:send("rat_DrawsBuffer", sortedCullResult:getDrawsBuffer())
	end
end

--- @private
function VisibilityRenderPass:_bindRenderTarget()
	if self:hasRenderBufferOverride() then
		RenderBuffer.multibindDepth(unpack(self.renderBufferOverride))
	else
		self:getRenderBuffer():bind()
	end

	love.graphics.clear(VisibilityRenderPass.CLEAR_COLOR)
end

--- @private
--- @param drawShader love.Shader
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:_drawVisibility(drawShader, sortedCullResult)
	love.graphics.push("all")
	love.graphics.setShader(drawShader)

	love.graphics.setDepthMode("lequal", true)

	love.graphics.drawFromShaderIndirect(
		"triangles",
		sortedCullResult:getIndirectDrawBuffer()
	)

	love.graphics.pop()
end

--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
function VisibilityRenderPass:draw(pipelineRenderer)
	local material = self:getWorld():getPipeline(MaterialPipeline)

	local opaqueShaderResource = material:getShader(
		self:getQualityPreset(),
		"visibility",
		"opaque",
		"draw"
	)
	local maskShaderResource = material:getShader(
		self:getQualityPreset(),
		"visibility",
		"mask",
		"draw"
	)

	if
		not opaqueShaderResource:getIsReady()
		or not maskShaderResource:getIsReady()
	then
		return
	end

	self:_bindRenderTarget()

	local opaqueShader = opaqueShaderResource:get()
	self:_bindDrawShader(opaqueShader, pipelineRenderer, self.opaqueResult)
	self:_drawVisibility(opaqueShader, self.opaqueResult)

	local maskShader = maskShaderResource:get()
	self:_bindDrawShader(maskShader, pipelineRenderer, self.maskResult)
	self:_drawVisibility(maskShader, self.maskResult)
end

return VisibilityRenderPass
