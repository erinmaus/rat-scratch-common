local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local AnimationPipeline = require("rat-scratch-pipeline.AnimationPipeline")
local DrawPipeline = require("rat-scratch-pipeline.DrawPipeline")
local LightPipeline = require("rat-scratch-pipeline.LightPipeline")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local ModelPipeline = require("rat-scratch-pipeline.ModelPipeline")
local ObjectPipeline = require("rat-scratch-pipeline.ObjectPipeline")
local TexturePipeline = require("rat-scratch-pipeline.TexturePipeline")
local World = require("rat-scratch-pipeline.World")
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local FilteredCullResult = require("rat-scratch-pipeline.FilteredCullResult")
local IndirectDraw = require("rat-scratch-pipeline.IndirectDraw")
local OpaqueBinResult = require("rat-scratch-pipeline.OpaqueBinResult")
local PostProcess = require("rat-scratch-pipeline.PostProcess")
local ReflectionProbePipeline =
	require("rat-scratch-pipeline.ReflectionProbePipeline")

--- @class RatScratch.Pipeline.PipelineRenderer : RatScratch.Common.BaseObject
--- @field private pipelineRuntime RatScratch.Pipeline.PipelineRuntime
--- @field private world RatScratch.Pipeline.World
--- @overload fun(pipelineRuntime: RatScratch.Pipeline.PipelineRuntime): RatScratch.Pipeline.PipelineRenderer
local PipelineRenderer = Object()

--- @param pipelineRuntime RatScratch.Pipeline.PipelineRuntime
function PipelineRenderer:new(pipelineRuntime)
	self.pipelineRuntime = pipelineRuntime
	self.world = World(pipelineRuntime)

	self.indirectDrawBufferData = {}
	BufferFormat.resetValue(
		DrawPipeline.INDIRECT_DRAW_FORMAT,
		self.indirectDrawBufferData
	)
	BufferFormat.setValue(
		IndirectDraw.INDIRECT_DRAW_FORMAT,
		self.indirectDrawBufferData,
		"vertexCount",
		0,
		pipelineRuntime:getConfig():getMeshletFormat():getTriangleCount() * 3
	)

	self.cullShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Cull/Cull.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.prepareFilterCullShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Cull/PrepareIndirect.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.filterCullShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Cull/Filter.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.generateHiZShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/HiZ/Generate.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.prepareCubeMapHiZShader = pipelineRuntime:loadShader(
		"@Pipeline/HiZ/PrepareCubeMap.frag.glsl",
		"@Pipeline/PostProcess/SubsetLayeredVertex.vert.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.prepareDepthSortIndirectShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/PrepareIndirect.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.prepareDepthSortShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/PrepareSort.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.depthSortDrawsShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/SortDraws.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.finishDepthSortShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/FinishSort.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	local variables = {
		scanBlockSize = OpaqueBinResult.SCAN_BLOCK_SIZE,
	}

	self.scanPixelsShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Bin/ScanPixels.template.glsl",
		pipelineRuntime:getDefaultQualityPreset(),
		{ variables = variables }
	)

	self.scanBlocksShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Bin/ScanBlocks.template.glsl",
		pipelineRuntime:getDefaultQualityPreset(),
		{ variables = variables }
	)

	self.applyOffsetsShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Bin/ApplyOffsets.template.glsl",
		pipelineRuntime:getDefaultQualityPreset(),
		{ variables = variables }
	)

	self.resolveShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/Visibility/Resolve.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.scatterShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/Visibility/Scatter.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.prepareShadeShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/Opaque/Shade/PrepareIndirect.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.prepareLightShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/Opaque/Light/PrepareIndirect.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)
end

function PipelineRenderer:getWorld()
	return self.world
end

function PipelineRenderer:update()
	self.world:flush()
end

--- @private
--- @param shader love.Shader
--- @param qualityPreset string
function PipelineRenderer:_bindWorldUniforms(shader, qualityPreset)
	local texture = self.world:getPipeline(TexturePipeline)
	texture:bind(shader, qualityPreset)

	local material = self.world:getPipeline(MaterialPipeline)
	material:bind(shader, qualityPreset)

	local model = self.world:getPipeline(ModelPipeline)
	model:bind(shader, qualityPreset)

	local object = self.world:getPipeline(ObjectPipeline)
	object:bind(shader, qualityPreset)

	local animation = self.world:getPipeline(AnimationPipeline)
	animation:bind(shader, qualityPreset)
end

--- @private
--- @param shader love.Shader
--- @param scene RatScratch.Pipeline.Scene
--- @param qualityPreset string
function PipelineRenderer:_bindSceneUniforms(shader, scene, qualityPreset)
	local draw = scene:getPipeline(DrawPipeline)
	draw:bind(shader, qualityPreset)

	local light = scene:getPipeline(LightPipeline)
	light:bind(shader, qualityPreset)

	local reflection = scene:getPipeline(ReflectionProbePipeline)
	reflection:bind(shader, qualityPreset)

	scene:bind(shader, qualityPreset)
end

do
	local _screenSize = { 0, 0 }

	--- @private
	--- @param shader love.Shader
	--- @param width integer
	--- @param height integer
	function PipelineRenderer._sendScreenSize(shader, width, height)
		local screenSize = _screenSize
		screenSize[1], screenSize[2] = width, height
		shader:send("rat_ScreenSize", screenSize)
	end
end

--- @private
--- @param result RatScratch.Pipeline.HiZResult
function PipelineRenderer:_prepareCubeMapHiZ(result)
	if not self.prepareCubeMapHiZShader:getIsReady() then
		return
	end

	local prepareShader = self.prepareCubeMapHiZShader:get()

	local depthRenderBuffer = result:getSourceRenderBuffer()

	local hiZRenderBuffer = result:getDestinationRenderBuffer()
	hiZRenderBuffer:resize(
		depthRenderBuffer:getWidth(),
		depthRenderBuffer:getHeight(),
		depthRenderBuffer:getLayers()
	)

	result:getCamerasBuffer():bind(prepareShader)

	if prepareShader:hasUniform("rat_LayersBuffer") then
		prepareShader:send(
			"rat_LayersBuffer",
			result:getCamerasBuffer():getActiveCameraBuffer():getBuffer()
		)
	end

	if prepareShader:hasUniform("rat_DepthTexture") then
		prepareShader:send(
			"rat_DepthTexture",
			depthRenderBuffer:getDepthCanvasMipmap(1)
		)
	end

	love.graphics.push("all")
	do
		love.graphics.setBlendState("add", "one", "zero")
		love.graphics.setDepthMode()

		hiZRenderBuffer:bind()
		love.graphics.clear(0, 0, 0, 0)

		love.graphics.setShader(prepareShader)
		PostProcess.drawInstanced(
			result:getCamerasBuffer():getActiveCameraCount()
		)
	end
	love.graphics.pop()
end

--- @private
--- @param result RatScratch.Pipeline.HiZResult
function PipelineRenderer:_generateHiZ(result)
	if not self.generateHiZShader:getIsReady() then
		return
	end

	local generateShader = self.generateHiZShader:get()
	local localX, localY, localZ = generateShader:getLocalThreadgroupSize()

	result:getCamerasBuffer():bind(generateShader)
	if generateShader:hasUniform("rat_LayersBuffer") then
		generateShader:send(
			"rat_LayersBuffer",
			result:getCamerasBuffer():getActiveCameraBuffer():getBuffer()
		)
	end

	local hiZRenderBuffer = result:getDestinationRenderBuffer()
	for i = 2, hiZRenderBuffer:getMipmapCount() do
		local source = hiZRenderBuffer:getCanvasMipmap(1, i - 1)
		local destination = hiZRenderBuffer:getCanvasMipmap(1, i)

		if generateShader:hasUniform("rat_Source") then
			generateShader:send("rat_Source", source)
		end

		if generateShader:hasUniform("rat_Destination") then
			generateShader:send("rat_Destination", destination)
		end

		love.graphics.dispatchThreadgroups(
			generateShader,
			math.max(math.ceil(destination:getWidth() / localX), 1),
			math.max(math.ceil(destination:getHeight() / localY), 1),
			math.max(
				math.ceil(
					result:getCamerasBuffer():getActiveCameraCount() / localZ
				),
				1
			)
		)
	end
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.HiZResult
function PipelineRenderer:computeCubeMapHiZ(qualityPreset, result)
	self:_prepareCubeMapHiZ(result)
	self:_generateHiZ(result)
end

--- @param qualityPreset string
--- @param scene RatScratch.Pipeline.Scene
--- @param result RatScratch.Pipeline.CullResult
function PipelineRenderer:cull(qualityPreset, scene, result)
	local draw = scene:getPipeline(DrawPipeline)
	local inputDrawsBuffer = draw:getDrawsBuffer()
	local _, inputDrawCount = inputDrawsBuffer:getIndexCount()
	result:reserveDraws(inputDrawCount)

	if not self.cullShader:getIsReady() then
		return
	end

	local cullShader = self.cullShader:get()

	self:_bindWorldUniforms(cullShader, qualityPreset)
	self:_bindSceneUniforms(cullShader, scene, qualityPreset)

	result:getIndirectDrawBuffer():setArrayData(self.indirectDrawBufferData)

	local cameraCount = result:getCamerasBuffer():getActiveCameraCount()

	if cullShader:hasUniform("rat_DrawsBuffer") then
		cullShader:send("rat_DrawsBuffer", inputDrawsBuffer:getBuffer())
	end

	if cullShader:hasUniform("rat_OutputDrawsBuffer") then
		cullShader:send("rat_OutputDrawsBuffer", result:getDrawsBuffer())
	end

	if cullShader:hasUniform("rat_IndirectDrawsBuffer") then
		cullShader:send(
			"rat_IndirectDrawsBuffer",
			result:getIndirectDrawBuffer()
		)
	end

	if cullShader:hasUniform("rat_DrawCount") then
		cullShader:send("rat_DrawCount", inputDrawCount)
	end

	result:getCamerasBuffer():bind(cullShader)

	local localX, localY = cullShader:getLocalThreadgroupSize()
	love.graphics.dispatchThreadgroups(
		cullShader,
		math.max(math.ceil(inputDrawCount / localX), 1),
		math.max(math.ceil(cameraCount / localY), 1)
	)
end

--- @private
--- @param result RatScratch.Pipeline.FilteredCullResult
function PipelineRenderer:_prepareFilter(result)
	if not self.prepareFilterCullShader:getIsReady() then
		return
	end

	if not self.filterCullShader:getIsReady() then
		return
	end

	local shader = self.prepareFilterCullShader:get()
	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send(
			"rat_IndirectDrawsBuffer",
			result:getInputIndirectDrawBuffer()
		)
	end

	if shader:hasUniform("rat_IndirectDispatchesBuffer") then
		shader:send(
			"rat_IndirectDispatchesBuffer",
			result:getIndirectDispatchBuffer()
		)
	end

	local localX = self.filterCullShader:get():getLocalThreadgroupSize()
	if shader:hasUniform("rat_LocalThreadgroupSizeX") then
		shader:send("rat_LocalThreadgroupSizeX", localX)
	end

	love.graphics.dispatchThreadgroups(shader, 1, 1, 1)
end

--- @private
--- @param qualityPreset string
--- @param scene RatScratch.Pipeline.Scene
--- @param result RatScratch.Pipeline.FilteredCullResult
function PipelineRenderer:_filter(qualityPreset, scene, result)
	if not self.filterCullShader:getIsReady() then
		return
	end

	local shader = self.filterCullShader:get()
	self:_bindWorldUniforms(shader, qualityPreset)
	self:_bindSceneUniforms(shader, scene, qualityPreset)

	for i = 1, FilteredCullResult.MAX_PASS_BUFFER_COUNT do
		result
			:getMultiIndirectDrawBuffer()
			:setArrayData(self.indirectDrawBufferData, 1, i, 1)
	end

	if shader:hasUniform("rat_InputDrawsBuffer") then
		shader:send("rat_InputDrawsBuffer", result:getInputDrawBuffer())
	end

	if shader:hasUniform("rat_InputIndirectDrawsBuffer") then
		shader:send(
			"rat_InputIndirectDrawsBuffer",
			result:getInputIndirectDrawBuffer()
		)
	end

	if shader:hasUniform("rat_OutputIndirectDrawsBuffer") then
		shader:send(
			"rat_OutputIndirectDrawsBuffer",
			result:getMultiIndirectDrawBuffer()
		)
	end

	if shader:hasUniform("rat_OutputOpaqueDrawsBuffer") then
		shader:send(
			"rat_OutputOpaqueDrawsBuffer",
			result:getOutputDrawBuffer(
				FilteredCullResult.OPAQUE_PASS_INDIRECT_BUFFER_INDEX
			)
		)
	end

	if shader:hasUniform("rat_OutputBlendDrawsBuffer") then
		shader:send(
			"rat_OutputBlendDrawsBuffer",
			result:getOutputDrawBuffer(
				FilteredCullResult.BLEND_PASS_INDIRECT_BUFFER_INDEX
			)
		)
	end

	if shader:hasUniform("rat_OutputMaskDrawsBuffer") then
		shader:send(
			"rat_OutputMaskDrawsBuffer",
			result:getOutputDrawBuffer(
				FilteredCullResult.MASK_PASS_INDIRECT_BUFFER_INDEX
			)
		)
	end

	love.graphics.dispatchIndirect(shader, result:getIndirectDispatchBuffer())
end

--- @param qualityPreset string
--- @param scene RatScratch.Pipeline.Scene
--- @param result RatScratch.Pipeline.FilteredCullResult
function PipelineRenderer:filter(qualityPreset, scene, result)
	result:reserveDraws()

	self:_prepareFilter(result)
	self:_filter(qualityPreset, scene, result)

	local stride = IndirectDraw.INDIRECT_DRAW_FORMAT_INSTANCE:getStride()
	local source = result:getMultiIndirectDrawBuffer()

	for i = 1, FilteredCullResult.MAX_PASS_BUFFER_COUNT do
		local sourceOffset = (i - 1) * stride
		local destination = result:getIndirectDrawBuffer(i)

		love.graphics.copyBuffer(source, destination, sourceOffset, 0, stride)
	end
end

PipelineRenderer.SORT_SIGN_FORWARD = 1
PipelineRenderer.SORT_SIGN_DEFERRED = -1

--- @private
--- @param result RatScratch.Pipeline.SortedCullResult
function PipelineRenderer:_prepareSortIndirect(result)
	if not self.prepareDepthSortIndirectShader:getIsReady() then
		return
	end

	if not self.prepareDepthSortShader:getIsReady() then
		return
	end

	if not self.finishDepthSortShader:getIsReady() then
		return
	end

	local localX1 = self.prepareDepthSortShader:get():getLocalThreadgroupSize()
	local localX2 = self.finishDepthSortShader:get():getLocalThreadgroupSize()

	assert(
		localX1 == localX2,
		"'@Pipeline/SortDraws/PrepareSort.compute.glsl' (local size x = %d) and '@Pipeline/SortDraws/FinishSort.compute.glsl' (local size x = %d) local size mis-match",
		localX1,
		localX2
	)

	local shader = self.prepareDepthSortIndirectShader:get()
	local minLocalX = math.min(localX1, localX2)

	if shader:hasUniform("rat_LocalThreadgroupSizeX") then
		shader:send("rat_LocalThreadgroupSizeX", minLocalX)
	end

	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send("rat_IndirectDrawsBuffer", result:getIndirectDrawBuffer())
	end

	if shader:hasUniform("rat_IndirectDispatchesBuffer") then
		shader:send(
			"rat_IndirectDispatchesBuffer",
			result:getIndirectDispatchBuffer()
		)
	end

	love.graphics.dispatchThreadgroups(shader, 1)
end

--- @private
--- @param qualityPreset string
--- @param scene RatScratch.Pipeline.Scene
--- @param result RatScratch.Pipeline.SortedCullResult
function PipelineRenderer:_prepareSort(qualityPreset, scene, result)
	if not self.prepareDepthSortShader:getIsReady() then
		return
	end

	local shader = self.prepareDepthSortShader:get()
	self:_bindWorldUniforms(shader, qualityPreset)
	self:_bindSceneUniforms(shader, scene, qualityPreset)

	if shader:hasUniform("rat_DepthSign") then
		shader:send("rat_DepthSign", result:getSign())
	end

	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send("rat_IndirectDrawsBuffer", result:getIndirectDrawBuffer())
	end

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", result:getDrawsBuffer())
	end

	if shader:hasUniform("rat_SortedClusterElementsBuffer") then
		shader:send("rat_SortedClusterElementsBuffer", result:getSortBuffer())
	end

	love.graphics.dispatchIndirect(shader, result:getIndirectDispatchBuffer())
end

--- @private
--- @param result RatScratch.Pipeline.SortedCullResult
function PipelineRenderer:_sort(result)
	if not self.depthSortDrawsShader:getIsReady() then
		return
	end

	local shader = self.depthSortDrawsShader:get()

	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send("rat_IndirectDrawsBuffer", result:getIndirectDrawBuffer())
	end

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", result:getDrawsBuffer())
	end

	if shader:hasUniform("rat_SortedClusterElementsBuffer") then
		shader:send("rat_SortedClusterElementsBuffer", result:getSortBuffer())
	end

	if shader:hasUniform("rat_SortedClusterElementsScratchBuffer") then
		shader:send(
			"rat_SortedClusterElementsScratchBuffer",
			result:getSortScratchBuffer()
		)
	end

	love.graphics.dispatchThreadgroups(shader, 1)
end

--- @private
--- @param result RatScratch.Pipeline.SortedCullResult
function PipelineRenderer:_finishSort(result)
	if not self.finishDepthSortShader:getIsReady() then
		return
	end

	local shader = self.finishDepthSortShader:get()

	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send("rat_IndirectDrawsBuffer", result:getIndirectDrawBuffer())
	end

	if shader:hasUniform("rat_InputDrawsBuffer") then
		shader:send("rat_InputDrawsBuffer", result:getDrawsBuffer())
	end

	if shader:hasUniform("rat_OutputDrawsBuffer") then
		shader:send("rat_OutputDrawsBuffer", result:getOtherDrawsBuffer())
	end

	if shader:hasUniform("rat_SortedClusterElementsBuffer") then
		shader:send("rat_SortedClusterElementsBuffer", result:getSortBuffer())
	end

	love.graphics.dispatchIndirect(shader, result:getIndirectDispatchBuffer())

	result:swapDrawBuffers()
end

--- @param qualityPreset string
--- @param scene RatScratch.Pipeline.Scene
--- @param result RatScratch.Pipeline.SortedCullResult
function PipelineRenderer:sort(qualityPreset, scene, result)
	result:reserveDraws()
	result:copyDraws()

	self:_prepareSortIndirect(result)
	self:_prepareSort(qualityPreset, scene, result)
	self:_sort(result)
	self:_finishSort(result)
end

--- @param qualityPreset string
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @param visibilityRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @return boolean
function PipelineRenderer:resolve(
	qualityPreset,
	sortedCullResult,
	visibilityRenderBuffer,
	result
)
	assert(
		Object.isDerived(OpaqueBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.OpaqueBinResult"
	)

	if not self.resolveShader:getIsReady() then
		return false
	end

	assert(
		result:getIsReady(),
		"opaque bin result must be resized before resolving"
	)

	assert(result:getGBuffer() ~= nil, "opaque bin result has no g-buffer")

	local shader = self.resolveShader:get()

	assert(
		sortedCullResult:getDrawsBuffer() ~= nil,
		"sorted cull result has no draws buffer; run the sort pass before resolving"
	)

	self:_bindWorldUniforms(shader, qualityPreset)

	local pointer = result:getGBufferMaterialBuiltinPointer()

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", sortedCullResult:getDrawsBuffer())
	end

	if shader:hasUniform("rat_Visibility") then
		shader:send("rat_Visibility", visibilityRenderBuffer:getCanvas(1))
	end

	if shader:hasUniform("rat_GBufferBuiltin") then
		shader:send(
			"rat_GBufferBuiltin",
			pointer.renderBuffer:getCanvas(pointer.canvas)
		)
	end

	if shader:hasUniform("rat_MaterialPixelCountsBuffer") then
		shader:send(
			"rat_MaterialPixelCountsBuffer",
			result:getMaterialPixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_LightModelInstancePixelCountsBuffer") then
		shader:send(
			"rat_LightModelInstancePixelCountsBuffer",
			result:getLightModelInstancePixelCountsBuffer()
		)
	end

	local width = result:getWidth()
	local height = result:getHeight()
	local cameraCount = result:getCameraCount()

	PipelineRenderer._sendScreenSize(shader, width, height)

	if shader:hasUniform("rat_CameraCount") then
		shader:send("rat_CameraCount", cameraCount)
	end

	local localX, localY = shader:getLocalThreadgroupSize()

	love.graphics.dispatchThreadgroups(
		shader,
		math.max(math.ceil(width / localX), 1),
		math.max(math.ceil(height / localY), 1),
		math.max(cameraCount, 1)
	)

	return true
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @param scanChain RatScratch.Pipeline.ScanChain
--- @return boolean
function PipelineRenderer:scan(qualityPreset, result, scanChain)
	assert(
		Object.isDerived(OpaqueBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.OpaqueBinResult"
	)
	assert(
		scanChain:getQualityPreset() == qualityPreset,
		"scan chain quality preset '%s' does not match scan quality preset '%s'",
		scanChain:getQualityPreset(),
		qualityPreset
	)

	if
		not scanChain:getIsReady()
		or not self.scanPixelsShader:getIsReady()
		or not self.scanBlocksShader:getIsReady()
		or not self.applyOffsetsShader:getIsReady()
	then
		return false
	end

	assert(
		result:getIsReady(),
		"opaque bin result must be resized before scanning"
	)

	assert(result:getGBuffer() ~= nil, "opaque bin result has no g-buffer")

	scanChain:dispatchCountScan(
		result:getMaterialPixelCountsBuffer(),
		result:getMaterialCount()
	)
	scanChain:dispatchCountScan(
		result:getLightModelInstancePixelCountsBuffer(),
		result:getLightModelInstanceCount()
	)
	self:_binOpaqueOverflowBases(qualityPreset, result)

	return true
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @return boolean
function PipelineRenderer:scatter(qualityPreset, result)
	assert(
		Object.isDerived(OpaqueBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.OpaqueBinResult"
	)

	if not self.scatterShader:getIsReady() then
		return false
	end

	assert(
		result:getIsReady(),
		"opaque bin result must be resized before scattering"
	)

	assert(result:getGBuffer() ~= nil, "opaque bin result has no g-buffer")

	local shader = self.scatterShader:get()

	self:_bindWorldUniforms(shader, qualityPreset)

	local pointer = result:getGBufferMaterialBuiltinPointer()

	if shader:hasUniform("rat_GBufferBuiltin") then
		shader:send(
			"rat_GBufferBuiltin",
			pointer.renderBuffer:getCanvas(pointer.canvas)
		)
	end

	if shader:hasUniform("rat_MaterialPixelCountsBuffer") then
		shader:send(
			"rat_MaterialPixelCountsBuffer",
			result:getMaterialPixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_LightModelInstancePixelCountsBuffer") then
		shader:send(
			"rat_LightModelInstancePixelCountsBuffer",
			result:getLightModelInstancePixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_MaterialPixelIndicesBuffer") then
		shader:send(
			"rat_MaterialPixelIndicesBuffer",
			result:getPixelIndicesBuffer()
		)
	end

	if shader:hasUniform("rat_LightModelPixelIndicesBuffer") then
		shader:send(
			"rat_LightModelPixelIndicesBuffer",
			result:getLightModelInstancePixelIndicesBuffer()
		)
	end

	if shader:hasUniform("rat_MaterialOverflowCapacity") then
		shader:send(
			"rat_MaterialOverflowCapacity",
			result:getOverflowCapacity()
		)
	end

	local width = result:getWidth()
	local height = result:getHeight()
	local cameraCount = result:getCameraCount()

	PipelineRenderer._sendScreenSize(shader, width, height)

	if shader:hasUniform("rat_CameraCount") then
		shader:send("rat_CameraCount", cameraCount)
	end

	local localX, localY = shader:getLocalThreadgroupSize()

	love.graphics.dispatchThreadgroups(
		shader,
		math.max(math.ceil(width / localX), 1),
		math.max(math.ceil(height / localY), 1),
		math.max(cameraCount, 1)
	)

	return true
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @return boolean
function PipelineRenderer:prepareShadeIndirect(qualityPreset, result)
	if not self.prepareShadeShader:getIsReady() then
		return false
	end

	local materialPipeline = self.world:getPipeline(MaterialPipeline)

	local threadgroupSizeX

	for materialIndex = 1, result:getMaterialCount() do
		local shaderResource = materialPipeline:getComputeShader(
			qualityPreset,
			"shade",
			materialIndex
		)

		if not (shaderResource and shaderResource:getIsReady()) then
			return false
		end

		if not threadgroupSizeX then
			threadgroupSizeX = shaderResource:get():getLocalThreadgroupSize()
		end
	end

	local shader = self.prepareShadeShader:get()

	if shader:hasUniform("rat_MaterialPixelCountsBuffer") then
		shader:send(
			"rat_MaterialPixelCountsBuffer",
			result:getMaterialPixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_IndirectDispatchesBuffer") then
		shader:send(
			"rat_IndirectDispatchesBuffer",
			result:getMaterialIndirectDispatchBuffer()
		)
	end

	if shader:hasUniform("rat_LocalThreadgroupSizeX") then
		shader:send("rat_LocalThreadgroupSizeX", threadgroupSizeX)
	end

	love.graphics.dispatchThreadgroups(shader, result:getMaterialCount(), 1, 1)

	return true
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @return boolean
function PipelineRenderer:prepareLightIndirect(qualityPreset, result)
	if not self.prepareLightShader:getIsReady() then
		return false
	end

	local materialPipeline = self.world:getPipeline(MaterialPipeline)

	local threadgroupSize

	for lightModelInstanceIndex = 1, result:getLightModelInstanceCount() do
		local shaderResource = materialPipeline:getComputeShader(
			qualityPreset,
			"light",
			lightModelInstanceIndex
		)

		if not (shaderResource and shaderResource:getIsReady()) then
			return false
		end

		if not threadgroupSize then
			local localX, localY =
				shaderResource:get():getLocalThreadgroupSize()
			threadgroupSize = localX * localY
		end
	end

	local shader = self.prepareLightShader:get()

	if shader:hasUniform("rat_LightModelInstancePixelCountsBuffer") then
		shader:send(
			"rat_LightModelInstancePixelCountsBuffer",
			result:getLightModelInstancePixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_IndirectDispatchesBuffer") then
		shader:send(
			"rat_IndirectDispatchesBuffer",
			result:getLightModelInstanceIndirectDispatchBuffer()
		)
	end

	if shader:hasUniform("rat_LocalThreadgroupSizeX") then
		shader:send("rat_LocalThreadgroupSizeX", threadgroupSize)
	end

	love.graphics.dispatchThreadgroups(
		shader,
		result:getLightModelInstanceCount(),
		1,
		1
	)

	return true
end

--- @private
--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult
function PipelineRenderer:_binOpaqueOverflowBases(qualityPreset, result)
	local width = result:getWidth()
	local height = result:getHeight()
	local cameraCount = result:getCameraCount()
	local pixelCount = width * height * cameraCount
	local blockCount = math.ceil(pixelCount / OpaqueBinResult.SCAN_BLOCK_SIZE)

	local scanPixelsShader = self.scanPixelsShader:get()
	self:_bindWorldUniforms(scanPixelsShader, qualityPreset)

	local pointer = result:getGBufferMaterialBuiltinPointer()

	if scanPixelsShader:hasUniform("rat_GBufferBuiltin") then
		scanPixelsShader:send(
			"rat_GBufferBuiltin",
			pointer.renderBuffer:getCanvas(pointer.canvas)
		)
	end

	if scanPixelsShader:hasUniform("rat_PrefixSumScratchBuffer") then
		scanPixelsShader:send(
			"rat_PrefixSumScratchBuffer",
			result:getPrefixSumScratchBuffer()
		)
	end

	if scanPixelsShader:hasUniform("rat_PrefixSumBlockSumsBuffer") then
		scanPixelsShader:send(
			"rat_PrefixSumBlockSumsBuffer",
			result:getPrefixSumBlockSumsBuffer()
		)
	end

	PipelineRenderer._sendScreenSize(scanPixelsShader, width, height)

	if scanPixelsShader:hasUniform("rat_CameraCount") then
		scanPixelsShader:send("rat_CameraCount", cameraCount)
	end

	love.graphics.dispatchThreadgroups(scanPixelsShader, blockCount, 1, 1)

	local scanBlocksShader = self.scanBlocksShader:get()

	if scanBlocksShader:hasUniform("rat_PrefixSumBlockSumsBuffer") then
		scanBlocksShader:send(
			"rat_PrefixSumBlockSumsBuffer",
			result:getPrefixSumBlockSumsBuffer()
		)
	end

	if scanBlocksShader:hasUniform("rat_BlockCount") then
		scanBlocksShader:send("rat_BlockCount", blockCount)
	end

	love.graphics.dispatchThreadgroups(scanBlocksShader, 1, 1, 1)

	local applyOffsetsShader = self.applyOffsetsShader:get()
	self:_bindWorldUniforms(applyOffsetsShader, qualityPreset)

	if applyOffsetsShader:hasUniform("rat_GBufferBuiltin") then
		applyOffsetsShader:send(
			"rat_GBufferBuiltin",
			pointer.renderBuffer:getCanvas(pointer.canvas)
		)
	end

	if applyOffsetsShader:hasUniform("rat_PrefixSumScratchBuffer") then
		applyOffsetsShader:send(
			"rat_PrefixSumScratchBuffer",
			result:getPrefixSumScratchBuffer()
		)
	end

	if applyOffsetsShader:hasUniform("rat_PrefixSumBlockSumsBuffer") then
		applyOffsetsShader:send(
			"rat_PrefixSumBlockSumsBuffer",
			result:getPrefixSumBlockSumsBuffer()
		)
	end

	PipelineRenderer._sendScreenSize(applyOffsetsShader, width, height)

	if applyOffsetsShader:hasUniform("rat_CameraCount") then
		applyOffsetsShader:send("rat_CameraCount", cameraCount)
	end

	if applyOffsetsShader:hasUniform("rat_PixelCount") then
		applyOffsetsShader:send("rat_PixelCount", pixelCount)
	end

	if applyOffsetsShader:hasUniform("rat_MaterialOverflowCapacity") then
		applyOffsetsShader:send(
			"rat_MaterialOverflowCapacity",
			result:getOverflowCapacity()
		)
	end

	love.graphics.dispatchThreadgroups(applyOffsetsShader, blockCount, 1, 1)
end

--- @param shader love.Shader
--- @param renderPass RatScratch.Pipeline.RenderPass
--- @param qualityPreset? string
function PipelineRenderer:bind(shader, renderPass, qualityPreset)
	qualityPreset = qualityPreset or renderPass:getQualityPreset()

	self:_bindWorldUniforms(shader, qualityPreset)
	self:_bindSceneUniforms(shader, renderPass:getScene(), qualityPreset)
end

--- @param rendererPass RatScratch.Pipeline.RenderPass
function PipelineRenderer:draw(rendererPass)
	rendererPass:start()
	rendererPass:draw(self)
	rendererPass:stop()
end

return PipelineRenderer
