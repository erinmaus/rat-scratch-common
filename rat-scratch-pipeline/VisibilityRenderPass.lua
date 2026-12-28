local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local DrawBin = require("rat-scratch-pipeline.DrawBin")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderPass = require("rat-scratch-pipeline.RenderPass")
local SortedCullResult = require("rat-scratch-pipeline.SortedCullResult")

--- @class RatScratch.Pipeline.VisibilityRenderPass : RatScratch.Pipeline.RenderPass
--- @field private renderBufferOverride? RatScratch.Pipeline.RenderBuffer.CanvasPointer[]
--- @field private renderBuffer RatScratch.Pipeline.RenderBuffer
--- @field private opaqueResult RatScratch.Pipeline.SortedCullResult
--- @field private maskResult RatScratch.Pipeline.SortedCullResult
--- @field private drawBin RatScratch.Pipeline.DrawBin
--- @field private width integer
--- @field private height integer
--- @overload fun(): RatScratch.Pipeline.VisibilityRenderPass
local VisibilityRenderPass = Object(RenderPass)

VisibilityRenderPass.RENDER_BUFFER_FORMAT = { "r32ui" }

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
	self.drawBin = DrawBin()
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
	if self:hasRenderBufferOverride() then
		self.isRenderBufferDirty = false
		return
	end

	if not self.renderBuffer then
		return
	end

	local cameraCount = self.opaqueResult:getCamerasBuffer():getCameraCount()
	if
		self.isRenderBufferDirty
		or self.renderBuffer:getLayers() < cameraCount
	then
		self.renderBuffer:resize(self.width, self.height, cameraCount)
		self.isRenderBufferDirty = false
	end
end

--- @return RatScratch.Pipeline.RenderBuffer
function VisibilityRenderPass:getRenderBuffer()
	assert(self:getIsAttached(), "cannot get render buffer until attached")
	assert(not self:hasRenderBufferOverride(), "render buffer is overriden")

	return self.renderBuffer
end

function VisibilityRenderPass:attached()
	RenderPass.attached(self)

	assert(
		self.opaqueResult and self.maskResult,
		"expected cull results to be set before being attached"
	)

	if not self:hasRenderBufferOverride() then
		self.renderBuffer = RenderBuffer(
			VisibilityRenderPass.RENDER_BUFFER_FORMAT,
			VisibilityRenderPass.RENDER_BUFFER_DEPTH_FORMAT
		)
	end
end

function VisibilityRenderPass:start()
	RenderPass.start(self)

	self:_updateRenderBuffer()
end

--- @return RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:getOpaqueResult()
	return self.opaqueResult
end

--- @return RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:getMaskResult()
	return self.maskResult
end

--- @param value RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:setOpaqueResult(value)
	assert(value, "opaque result must not be nil")
	assert(
		not self.opaqueResult,
		"opaque result already set; cannot change once set"
	)
	self.opaqueResult = value
end

--- @param value RatScratch.Pipeline.SortedCullResult
function VisibilityRenderPass:setMaskResult(value)
	assert(value, "mask result must not be nil")
	assert(
		not self.maskResult,
		"mask result already set; cannot change once set"
	)
	assert(
		value:getSortMode() == SortedCullResult.SORT_MODE_MATERIAL_DEPTH,
		"mask result must use SORT_MODE_MATERIAL_DEPTH"
	)
	self.maskResult = value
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

--- @private
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @param materialPipeline RatScratch.Pipeline.MaterialPipeline
--- @param qualityPreset string
--- @param materialCount integer
function VisibilityRenderPass:_drawMask(
	pipelineRenderer,
	materialPipeline,
	qualityPreset,
	materialCount
)
	love.graphics.push("all")
	love.graphics.setDepthMode("lequal", true)

	local commandsBuffer = self.drawBin:getCommandsBuffer()

	for materialIndex = 1, materialCount do
		local material = materialPipeline:getMaterialByIndex(materialIndex)

		if materialPipeline:getIsMaskParent(material) then
			local shaderResource = materialPipeline:getShader(
				qualityPreset,
				"visibility",
				"mask",
				materialIndex
			)

			if shaderResource ~= MaterialPipeline.DUMMY_SHADER_RESOURCE then
				local shader = shaderResource:get()

				self:_bindDrawShader(shader, pipelineRenderer, self.maskResult)

				love.graphics.setShader(shader)
				love.graphics.drawFromShaderIndirect(
					"triangles",
					commandsBuffer,
					materialIndex
				)
			end
		end
	end

	love.graphics.pop()
end

--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
function VisibilityRenderPass:draw(pipelineRenderer)
	local qualityPreset = self:getQualityPreset()
	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)
	local materialCount = materialPipeline:getMaterialCount()

	if
		materialPipeline:getIsPending(qualityPreset, "visibility", "opaque")
		or materialPipeline:getIsPending(qualityPreset, "visibility", "mask")
	then
		return
	end

	self:_updateRenderBuffer()

	local triangleCount = self:getPipelineRuntime()
		:getConfig()
		:getMeshletFormat()
		:getTriangleCount()
	self.drawBin:reserve(materialCount, triangleCount)
	self:_bindRenderTarget()

	local opaqueShader = materialPipeline
		:getShader(qualityPreset, "visibility", "opaque", "draw")
		:get()
	self:_bindDrawShader(opaqueShader, pipelineRenderer, self.opaqueResult)
	self:_drawVisibility(opaqueShader, self.opaqueResult)

	if
		not self.drawBin:update(
			pipelineRenderer,
			qualityPreset,
			self.maskResult
		)
	then
		return
	end

	self:_drawMask(
		pipelineRenderer,
		materialPipeline,
		qualityPreset,
		materialCount
	)
end

return VisibilityRenderPass
