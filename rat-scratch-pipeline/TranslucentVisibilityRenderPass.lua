local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local DrawBin = require("rat-scratch-pipeline.DrawBin")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderPass = require("rat-scratch-pipeline.RenderPass")
local SortedCullResult = require("rat-scratch-pipeline.SortedCullResult")
local TranslucentBinResult =
	require("rat-scratch-pipeline.TranslucentBinResult")
local VisibilityRenderPass =
	require("rat-scratch-pipeline.VisibilityRenderPass")

--- @class RatScratch.Pipeline.TranslucentVisibilityRenderPass : RatScratch.Pipeline.RenderPass
--- @field private visibilityRenderPass RatScratch.Pipeline.VisibilityRenderPass
--- @field private cullResult RatScratch.Pipeline.SortedCullResult
--- @field private countRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @field private lockRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @field private fragmentBuffer love.GraphicsBuffer
--- @field private clearShader RatScratch.Resource.Resource<love.Shader>
--- @field private drawBin RatScratch.Pipeline.DrawBin
--- @field private width integer
--- @field private height integer
--- @field private sampleCount integer
--- @field private cameraCount integer
--- @field private isRenderBufferDirty boolean
--- @overload fun(): RatScratch.Pipeline.TranslucentVisibilityRenderPass
local TranslucentVisibilityRenderPass = Object(RenderPass)

TranslucentVisibilityRenderPass.FRAGMENT_FORMAT = {
	{ location = 0, name = "drawTriangleIndex", format = "uint32" },
	{ location = 1, name = "depth", format = "float" },
}

TranslucentVisibilityRenderPass.COUNT_RENDER_BUFFER_FORMAT = { "r8ui" }

TranslucentVisibilityRenderPass.LOCK_RENDER_BUFFER_FORMAT = { "r32ui" }

TranslucentVisibilityRenderPass.DEFAULT_SAMPLE_COUNT =
	TranslucentBinResult.DEFAULT_SAMPLE_COUNT

TranslucentVisibilityRenderPass.MAX_SAMPLE_COUNT =
	TranslucentBinResult.MAX_SAMPLE_COUNT

TranslucentVisibilityRenderPass.SAMPLE_COUNT_PROPERTY =
	"pipeline.properties.translucent.sampleCount"

function TranslucentVisibilityRenderPass:new()
	RenderPass.new(self)

	self:addDependencyRequirement(VisibilityRenderPass, "hard")

	self.width, self.height = love.graphics.getDimensions()
	self.isRenderBufferDirty = true
	self.drawBin = DrawBin()
end

--- @param value RatScratch.Pipeline.SortedCullResult
function TranslucentVisibilityRenderPass:setCullResult(value)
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
function TranslucentVisibilityRenderPass:getCullResult()
	return self.cullResult
end

--- @param width integer
--- @param height integer
function TranslucentVisibilityRenderPass:resize(width, height)
	local clampedWidth = math.max(width, 1)
	local clampedHeight = math.max(height, 1)
	if not (self.width == clampedWidth and self.height == clampedHeight) then
		self.width = clampedWidth
		self.height = clampedHeight
		self.isRenderBufferDirty = true
	end
end

--- @return integer
function TranslucentVisibilityRenderPass:getWidth()
	return self.width
end

--- @return integer
function TranslucentVisibilityRenderPass:getHeight()
	return self.height
end

--- @return integer
function TranslucentVisibilityRenderPass:getSampleCount()
	return self.sampleCount
end

--- @return integer
function TranslucentVisibilityRenderPass:getCameraCount()
	return self.cameraCount
end

--- @return RatScratch.Pipeline.RenderBuffer
function TranslucentVisibilityRenderPass:getFragmentCountRenderBuffer()
	return self.countRenderBuffer
end

--- @return RatScratch.Pipeline.RenderBuffer
function TranslucentVisibilityRenderPass:getFragmentLockRenderBuffer()
	return self.lockRenderBuffer
end

--- @return love.GraphicsBuffer
function TranslucentVisibilityRenderPass:getFragmentBuffer()
	return self.fragmentBuffer
end

function TranslucentVisibilityRenderPass:attached()
	RenderPass.attached(self)

	assert(
		self.cullResult,
		"expected cull result to be set before being attached"
	)

	self.visibilityRenderPass = self:getDependency(VisibilityRenderPass)

	self.clearShader = self:getPipelineRuntime():loadComputeShader(
		"@Pipeline/Base/Translucent/Clear.compute.glsl",
		self:getQualityPreset()
	)
end

function TranslucentVisibilityRenderPass:start()
	RenderPass.start(self)

	self:_updateBuffers()
end

--- @private
function TranslucentVisibilityRenderPass:_updateBuffers()
	local cameraCount = self.cullResult:getCamerasBuffer():getCameraCount()
	assert(cameraCount >= 1, "camera count must be >= 1, got %d", cameraCount)

	local depthRenderBuffer = self.visibilityRenderPass:getRenderBuffer()
	local depthLayerCount = depthRenderBuffer:getLayers()
	assert(
		cameraCount == depthLayerCount,
		"camera count %d must match visibility depth layer count %d",
		cameraCount,
		depthLayerCount
	)

	local preset = self:getQualityPreset()
	local sampleCount = math.floor(
		self:getPipelineRuntime():getCurrentProperty(
			preset,
			TranslucentVisibilityRenderPass.SAMPLE_COUNT_PROPERTY
		) or TranslucentVisibilityRenderPass.DEFAULT_SAMPLE_COUNT
	)
	assert(sampleCount >= 1, "sample count must be >= 1, got %d", sampleCount)
	assert(
		sampleCount <= TranslucentVisibilityRenderPass.MAX_SAMPLE_COUNT,
		"sample count must be <= %d, got %d",
		TranslucentVisibilityRenderPass.MAX_SAMPLE_COUNT,
		sampleCount
	)

	if
		self.isRenderBufferDirty
		or not self.countRenderBuffer
		or not self.lockRenderBuffer
		or not self.fragmentBuffer
		or self.cameraCount ~= cameraCount
		or self.sampleCount ~= sampleCount
	then
		if not self.countRenderBuffer then
			self.countRenderBuffer = RenderBuffer(
				TranslucentVisibilityRenderPass.COUNT_RENDER_BUFFER_FORMAT
			)
		end

		if not self.lockRenderBuffer then
			self.lockRenderBuffer = RenderBuffer(
				TranslucentVisibilityRenderPass.LOCK_RENDER_BUFFER_FORMAT
			)
		end

		self.countRenderBuffer:resize(self.width, self.height, cameraCount)
		self.lockRenderBuffer:resize(self.width, self.height, cameraCount)

		if self.fragmentBuffer then
			self.fragmentBuffer:release()
		end

		local fragmentCount = self.width
			* self.height
			* cameraCount
			* sampleCount
		self.fragmentBuffer = love.graphics.newBuffer(
			TranslucentVisibilityRenderPass.FRAGMENT_FORMAT,
			fragmentCount,
			{ shaderstorage = true }
		)

		self.sampleCount = sampleCount
		self.cameraCount = cameraCount
		self.isRenderBufferDirty = false
	end
end

--- @private
--- @param drawShader love.Shader
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
function TranslucentVisibilityRenderPass:_bindDrawShader(
	drawShader,
	pipelineRenderer,
	sortedCullResult
)
	pipelineRenderer:bind(drawShader, self)

	sortedCullResult:getCamerasBuffer():bind(drawShader)

	if drawShader:hasUniform("rat_DrawsBuffer") then
		drawShader:send("rat_DrawsBuffer", sortedCullResult:getDrawsBuffer())
	end

	if drawShader:hasUniform("rat_TranslucentFragmentsBuffer") then
		drawShader:send("rat_TranslucentFragmentsBuffer", self.fragmentBuffer)
	end

	if drawShader:hasUniform("rat_TranslucentFragmentCount") then
		drawShader:send(
			"rat_TranslucentFragmentCount",
			self.countRenderBuffer:getCanvas(1)
		)
	end

	if drawShader:hasUniform("rat_TranslucentFragmentLock") then
		drawShader:send(
			"rat_TranslucentFragmentLock",
			self.lockRenderBuffer:getCanvas(1)
		)
	end
end

--- @private
--- @return boolean
function TranslucentVisibilityRenderPass:_clearCounts()
	if not self.clearShader:getIsReady() then
		return false
	end

	local camerasBuffer = self.cullResult:getCamerasBuffer()
	local activeCameraBuffer = camerasBuffer:getActiveCameraBuffer()
	if activeCameraBuffer:getCount() == 0 then
		return true
	end

	local shader = self.clearShader:get()

	if shader:hasUniform("rat_LayersBuffer") then
		shader:send("rat_LayersBuffer", activeCameraBuffer:getBuffer())
	end

	if shader:hasUniform("rat_TranslucentFragmentCount") then
		shader:send(
			"rat_TranslucentFragmentCount",
			self.countRenderBuffer:getCanvas(1)
		)
	end

	local localX, localY = shader:getLocalThreadgroupSize()

	love.graphics.dispatchThreadgroups(
		shader,
		math.max(math.ceil(self.width / localX), 1),
		math.max(math.ceil(self.height / localY), 1),
		math.max(camerasBuffer:getActiveCameraCount(), 1)
	)

	return true
end

--- @private
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @param materialPipeline RatScratch.Pipeline.MaterialPipeline
--- @param qualityPreset string
--- @param materialCount integer
function TranslucentVisibilityRenderPass:_drawBlend(
	pipelineRenderer,
	materialPipeline,
	qualityPreset,
	materialCount
)
	love.graphics.push("all")
	love.graphics.setDepthMode("lequal", false)

	RenderBuffer.multibindDepth(
		self.visibilityRenderPass:getRenderBuffer():newDepthCanvasPointer()
	)

	local commandsBuffer = self.drawBin:getCommandsBuffer()

	for materialIndex = 1, materialCount do
		local material = materialPipeline:getMaterialByIndex(materialIndex)

		if materialPipeline:getIsBlendParent(material) then
			local shaderResource = materialPipeline:getShader(
				qualityPreset,
				"visibility",
				"blend",
				materialIndex
			)

			if shaderResource ~= MaterialPipeline.DUMMY_SHADER_RESOURCE then
				local shader = shaderResource:get()

				self:_bindDrawShader(shader, pipelineRenderer, self.cullResult)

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
function TranslucentVisibilityRenderPass:draw(pipelineRenderer)
	local qualityPreset = self:getQualityPreset()
	local materialPipeline = self:getWorld():getPipeline(MaterialPipeline)
	local materialCount = materialPipeline:getMaterialCount()

	if
		materialPipeline:getIsPending(qualityPreset, "visibility", "blend")
		or not self.clearShader:getIsReady()
		or not self.cullResult:getDrawsBuffer()
		or not self.countRenderBuffer
		or not self.lockRenderBuffer
		or not self.fragmentBuffer
	then
		return
	end

	local triangleCount = self:getPipelineRuntime()
		:getConfig()
		:getMeshletFormat()
		:getTriangleCount()
	self.drawBin:reserve(materialCount, triangleCount)

	if not self:_clearCounts() then
		return
	end

	if
		not self.drawBin:update(
			pipelineRenderer,
			qualityPreset,
			self.cullResult
		)
	then
		return
	end

	self:_drawBlend(
		pipelineRenderer,
		materialPipeline,
		qualityPreset,
		materialCount
	)
end

return TranslucentVisibilityRenderPass
