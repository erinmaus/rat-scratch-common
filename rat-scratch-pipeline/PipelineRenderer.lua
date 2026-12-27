local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Common = require("rat-scratch-math").Common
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
local SortedCullResult = require("rat-scratch-pipeline.SortedCullResult")
local TranslucentBinResult =
	require("rat-scratch-pipeline.TranslucentBinResult")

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

	self.multiSortHistogramShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/MultiSortHistogram.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.multiSortScatterShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/MultiSortScatter.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.finishDepthSortShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/SortDraws/FinishSort.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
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

	self.drawBinCountShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/DrawBin/Count.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.drawBinPrepareIndirectShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/DrawBin/PrepareIndirect.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.translucentCountShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/Translucent/Count.compute.glsl",
		pipelineRuntime:getDefaultQualityPreset()
	)

	self.translucentScatterShader = pipelineRuntime:loadComputeShader(
		"@Pipeline/Base/Translucent/Scatter.compute.glsl",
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

	if cullShader:hasUniform("rat_LODErrorThresholdScale") then
		cullShader:send(
			"rat_LODErrorThresholdScale",
			result:getLODErrorThresholdScale()
		)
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
PipelineRenderer.SORT_KEY_BIT_COUNT = 32

--- @private
--- @param materialCount integer must be >= 1
--- @return integer
function PipelineRenderer._getMaterialBitCount(materialCount)
	if materialCount > 2 ^ (PipelineRenderer.SORT_KEY_BIT_COUNT - 1) then
		return PipelineRenderer.SORT_KEY_BIT_COUNT
	end

	return Common.countMSB(Common.nextPowerOfTwo(materialCount)) - 1
end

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

	if shader:hasUniform("rat_MultiSortDispatchesBuffer") then
		shader:send(
			"rat_MultiSortDispatchesBuffer",
			result:getMultiSortDispatchBuffer()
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
	result:getCamerasBuffer():bind(shader)

	if shader:hasUniform("rat_DepthSign") then
		shader:send("rat_DepthSign", result:getSign())
	end

	local materialBits = 0
	if result:getSortMode() == SortedCullResult.SORT_MODE_MATERIAL_DEPTH then
		materialBits = PipelineRenderer._getMaterialBitCount(
			self.world:getPipeline(MaterialPipeline):getMaterialCount()
		)
	end

	if shader:hasUniform("rat_MaterialBits") then
		shader:send("rat_MaterialBits", materialBits)
	end

	if shader:hasUniform("rat_ShaderSource") then
		shader:send("rat_ShaderSource", result:getShaderSource())
	end

	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send("rat_IndirectDrawsBuffer", result:getIndirectDrawBuffer())
	end

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", result:getSourceDrawsBuffer())
	end

	if shader:hasUniform("rat_SortedClusterElementsBuffer") then
		shader:send("rat_SortedClusterElementsBuffer", result:getSortBuffer())
	end

	love.graphics.dispatchIndirect(shader, result:getIndirectDispatchBuffer())
end

--- @private
--- @param shader love.Shader
--- @param result RatScratch.Pipeline.SortedCullResult
function PipelineRenderer:_bindMultiSortShader(shader, result)
	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send("rat_IndirectDrawsBuffer", result:getIndirectDrawBuffer())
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

	if shader:hasUniform("rat_MultiSortHistogramsBuffer") then
		shader:send(
			"rat_MultiSortHistogramsBuffer",
			result:getMultiSortHistogramsBuffer()
		)
	end
end

--- @private
--- @param result RatScratch.Pipeline.SortedCullResult
--- @return boolean
function PipelineRenderer:_sortMulti(result)
	if not self.prepareDepthSortIndirectShader:getIsReady() then
		return false
	end

	if not self.prepareDepthSortShader:getIsReady() then
		return false
	end

	if not self.finishDepthSortShader:getIsReady() then
		return false
	end

	if not self.multiSortHistogramShader:getIsReady() then
		return false
	end

	if not self.multiSortScatterShader:getIsReady() then
		return false
	end

	local histogramShader = self.multiSortHistogramShader:get()
	local scatterShader = self.multiSortScatterShader:get()
	local dispatchBuffer = result:getMultiSortDispatchBuffer()

	self:_bindMultiSortShader(histogramShader, result)
	self:_bindMultiSortShader(scatterShader, result)

	for iteration = 0, SortedCullResult.MULTI_SORT_ITERATIONS - 1 do
		if histogramShader:hasUniform("rat_RadixIteration") then
			histogramShader:send("rat_RadixIteration", iteration)
		end

		if scatterShader:hasUniform("rat_RadixIteration") then
			scatterShader:send("rat_RadixIteration", iteration)
		end

		love.graphics.dispatchIndirect(histogramShader, dispatchBuffer)
		love.graphics.dispatchIndirect(scatterShader, dispatchBuffer)
	end

	return true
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
		shader:send("rat_DrawsBuffer", result:getSourceDrawsBuffer())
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
		shader:send("rat_InputDrawsBuffer", result:getSourceDrawsBuffer())
	end

	if shader:hasUniform("rat_OutputDrawsBuffer") then
		shader:send("rat_OutputDrawsBuffer", result:getScratchDrawsBuffer())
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

	self:_prepareSortIndirect(result)
	self:_prepareSort(qualityPreset, scene, result)

	if not self:_sortMulti(result) then
		self:_sort(result)
	end

	self:_finishSort(result)
end

--- @param qualityPreset string
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @param visibilityRenderBuffer RatScratch.Pipeline.RenderBuffer
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @return boolean
function PipelineRenderer:resolveOpaque(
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
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @param result RatScratch.Pipeline.TranslucentBinResult
--- @return boolean
function PipelineRenderer:resolveTranslucent(
	qualityPreset,
	sortedCullResult,
	result
)
	assert(
		Object.isDerived(TranslucentBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.TranslucentBinResult"
	)

	if not self.translucentCountShader:getIsReady() then
		return false
	end

	assert(
		result:getIsReady(),
		"translucent bin result must be resized and bound before counting"
	)
	assert(
		sortedCullResult:getDrawsBuffer() ~= nil,
		"sorted cull result has no draws buffer; run the sort pass before resolving"
	)

	local camerasBuffer = sortedCullResult:getCamerasBuffer()

	if camerasBuffer:getActiveCameraBuffer():getCount() == 0 then
		return true
	end

	local shader = self.translucentCountShader:get()
	self:_bindWorldUniforms(shader, qualityPreset)

	local activeCameraCount = camerasBuffer:getActiveCameraCount()

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", sortedCullResult:getDrawsBuffer())
	end

	if shader:hasUniform("rat_TranslucentFragmentsBuffer") then
		shader:send(
			"rat_TranslucentFragmentsBuffer",
			result:getFragmentBuffer()
		)
	end

	if shader:hasUniform("rat_TranslucentFragmentCount") then
		shader:send(
			"rat_TranslucentFragmentCount",
			result:getFragmentCountRenderBuffer():getCanvas(1)
		)
	end

	if shader:hasUniform("rat_MaterialLightModelFragmentCountsBuffer") then
		shader:send(
			"rat_MaterialLightModelFragmentCountsBuffer",
			result:getMaterialLightModelPixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_LayersBuffer") then
		shader:send(
			"rat_LayersBuffer",
			camerasBuffer:getActiveCameraBuffer():getBuffer()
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
		math.max(activeCameraCount, 1)
	)

	return true
end

--- @private
--- @param result RatScratch.Pipeline.TranslucentBinResult
--- @param scanChain RatScratch.Pipeline.ScanChain
--- @return boolean
function PipelineRenderer:_scanTranslucent(result, scanChain)
	assert(
		result:getIsReady(),
		"translucent bin result must be resized and bound before scanning"
	)

	scanChain:dispatchCountScan(
		result:getMaterialLightModelPixelCountsBuffer(),
		result:getMaterialLightModelCount()
	)

	return true
end

--- @private
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @param scanChain RatScratch.Pipeline.ScanChain
--- @return boolean
function PipelineRenderer:_scanOpaque(result, scanChain)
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

	return true
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult | RatScratch.Pipeline.TranslucentBinResult
--- @param scanChain RatScratch.Pipeline.ScanChain
--- @return boolean
function PipelineRenderer:scan(qualityPreset, result, scanChain)
	local isTranslucent =
		Object.isDerived(TranslucentBinResult, Object.getType(result))
	assert(
		isTranslucent
			or Object.isDerived(OpaqueBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.OpaqueBinResult or RatScratch.Pipeline.TranslucentBinResult"
	)
	assert(
		scanChain:getQualityPreset() == qualityPreset,
		"scan chain quality preset '%s' does not match scan quality preset '%s'",
		scanChain:getQualityPreset(),
		qualityPreset
	)

	if not scanChain:getIsReady() then
		return false
	end

	if isTranslucent then
		--- @cast result RatScratch.Pipeline.TranslucentBinResult

		return self:_scanTranslucent(result, scanChain)
	end

	--- @cast result RatScratch.Pipeline.OpaqueBinResult

	return self:_scanOpaque(result, scanChain)
end

--- @private
--- @param qualityPreset string
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @param result RatScratch.Pipeline.TranslucentBinResult
--- @return boolean
function PipelineRenderer:_scatterTranslucent(
	qualityPreset,
	sortedCullResult,
	result
)
	if not self.translucentScatterShader:getIsReady() then
		return false
	end

	assert(
		result:getIsReady(),
		"translucent bin result must be resized and bound before scattering"
	)
	assert(
		sortedCullResult:getDrawsBuffer() ~= nil,
		"sorted cull result has no draws buffer; run the sort pass before scattering"
	)

	local camerasBuffer = sortedCullResult:getCamerasBuffer()

	if camerasBuffer:getActiveCameraBuffer():getCount() == 0 then
		return true
	end

	local shader = self.translucentScatterShader:get()
	self:_bindWorldUniforms(shader, qualityPreset)

	local activeCameraCount = camerasBuffer:getActiveCameraCount()

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", sortedCullResult:getDrawsBuffer())
	end

	if shader:hasUniform("rat_TranslucentFragmentsBuffer") then
		shader:send(
			"rat_TranslucentFragmentsBuffer",
			result:getFragmentBuffer()
		)
	end

	if shader:hasUniform("rat_TranslucentFragmentCount") then
		shader:send(
			"rat_TranslucentFragmentCount",
			result:getFragmentCountRenderBuffer():getCanvas(1)
		)
	end

	if shader:hasUniform("rat_MaterialLightModelFragmentCountsBuffer") then
		shader:send(
			"rat_MaterialLightModelFragmentCountsBuffer",
			result:getMaterialLightModelPixelCountsBuffer()
		)
	end

	if shader:hasUniform("rat_MaterialLightModelFragmentIndicesBuffer") then
		shader:send(
			"rat_MaterialLightModelFragmentIndicesBuffer",
			result:getMaterialLightModelIndicesBuffer()
		)
	end

	if shader:hasUniform("rat_LayersBuffer") then
		shader:send(
			"rat_LayersBuffer",
			camerasBuffer:getActiveCameraBuffer():getBuffer()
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
		math.max(activeCameraCount, 1)
	)

	return true
end

--- @private
--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult
--- @return boolean
function PipelineRenderer:_scatterOpaque(qualityPreset, result)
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

	if shader:hasUniform("rat_MaterialOverflowCounterBuffer") then
		shader:send(
			"rat_MaterialOverflowCounterBuffer",
			result:getOverflowCounterBuffer()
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
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @param result RatScratch.Pipeline.OpaqueBinResult | RatScratch.Pipeline.TranslucentBinResult
--- @return boolean
function PipelineRenderer:scatter(qualityPreset, sortedCullResult, result)
	local isTranslucent =
		Object.isDerived(TranslucentBinResult, Object.getType(result))
	assert(
		isTranslucent
			or Object.isDerived(OpaqueBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.OpaqueBinResult or RatScratch.Pipeline.TranslucentBinResult"
	)

	if isTranslucent then
		--- @cast result RatScratch.Pipeline.TranslucentBinResult

		return self:_scatterTranslucent(qualityPreset, sortedCullResult, result)
	end

	--- @cast result RatScratch.Pipeline.OpaqueBinResult

	return self:_scatterOpaque(qualityPreset, result)
end

--- @param qualityPreset string
--- @param result RatScratch.Pipeline.OpaqueBinResult | RatScratch.Pipeline.TranslucentBinResult
--- @return boolean
function PipelineRenderer:prepareShadeIndirect(qualityPreset, result)
	local isTranslucent =
		Object.isDerived(TranslucentBinResult, Object.getType(result))
	assert(
		isTranslucent
			or Object.isDerived(OpaqueBinResult, Object.getType(result)),
		"result must be a RatScratch.Pipeline.OpaqueBinResult or RatScratch.Pipeline.TranslucentBinResult"
	)

	if not self.prepareShadeShader:getIsReady() then
		return false
	end

	local stage, count, countsBuffer, indirectDispatchBuffer

	if isTranslucent then
		--- @cast result RatScratch.Pipeline.TranslucentBinResult

		stage = "shadeLight"
		count = result:getMaterialLightModelCount()
		countsBuffer = result:getMaterialLightModelPixelCountsBuffer()
		indirectDispatchBuffer =
			result:getMaterialLightModelIndirectDispatchBuffer()
	else
		--- @cast result RatScratch.Pipeline.OpaqueBinResult

		stage = "shade"
		count = result:getMaterialCount()
		countsBuffer = result:getMaterialPixelCountsBuffer()
		indirectDispatchBuffer = result:getMaterialIndirectDispatchBuffer()
	end

	local materialPipeline = self.world:getPipeline(MaterialPipeline)

	local threadgroupSizeX

	for index = 1, count do
		local shaderResource =
			materialPipeline:getComputeShader(qualityPreset, stage, index)

		if not (shaderResource and shaderResource:getIsReady()) then
			return false
		end

		if not threadgroupSizeX then
			threadgroupSizeX = shaderResource:get():getLocalThreadgroupSize()
		end
	end

	local shader = self.prepareShadeShader:get()

	if shader:hasUniform("rat_PixelCountsBuffer") then
		shader:send("rat_PixelCountsBuffer", countsBuffer)
	end

	if shader:hasUniform("rat_IndirectDispatchesBuffer") then
		shader:send("rat_IndirectDispatchesBuffer", indirectDispatchBuffer)
	end

	if shader:hasUniform("rat_LocalThreadgroupSizeX") then
		shader:send("rat_LocalThreadgroupSizeX", threadgroupSizeX)
	end

	love.graphics.dispatchThreadgroups(shader, count, 1, 1)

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

--- @param qualityPreset string
--- @param binResult RatScratch.Pipeline.DrawBinResult
--- @param drawResult RatScratch.Pipeline.SortedCullResult
--- @return boolean
function PipelineRenderer:countDrawBin(qualityPreset, binResult, drawResult)
	if not self.drawBinCountShader:getIsReady() then
		return false
	end

	if not self.prepareDepthSortShader:getIsReady() then
		return false
	end

	if not self.finishDepthSortShader:getIsReady() then
		return false
	end

	local shader = self.drawBinCountShader:get()
	local countLocalX = shader:getLocalThreadgroupSize()
	local prepareSortLocalX =
		self.prepareDepthSortShader:get():getLocalThreadgroupSize()
	local finishSortLocalX =
		self.finishDepthSortShader:get():getLocalThreadgroupSize()
	local minSortLocalX = math.min(prepareSortLocalX, finishSortLocalX)

	assert(
		countLocalX <= minSortLocalX,
		"'@Pipeline/Base/DrawBin/Count.compute.glsl' (local size x = %d) exceeds sort dispatch local size x = %d",
		countLocalX,
		minSortLocalX
	)

	self:_bindWorldUniforms(shader, qualityPreset)

	if shader:hasUniform("rat_ShaderSource") then
		shader:send("rat_ShaderSource", drawResult:getShaderSource())
	end

	if shader:hasUniform("rat_DrawsBuffer") then
		shader:send("rat_DrawsBuffer", drawResult:getDrawsBuffer())
	end

	if shader:hasUniform("rat_IndirectDrawsBuffer") then
		shader:send(
			"rat_IndirectDrawsBuffer",
			drawResult:getIndirectDrawBuffer()
		)
	end

	if shader:hasUniform("rat_OutputIndirectDrawsBuffer") then
		shader:send(
			"rat_OutputIndirectDrawsBuffer",
			binResult:getCommandsBuffer()
		)
	end

	love.graphics.dispatchIndirect(
		shader,
		drawResult:getIndirectDispatchBuffer()
	)

	return true
end

--- @param binResult RatScratch.Pipeline.DrawBinResult
--- @return boolean
function PipelineRenderer:prepareDrawBinIndirect(binResult)
	if not self.drawBinPrepareIndirectShader:getIsReady() then
		return false
	end

	local shader = self.drawBinPrepareIndirectShader:get()

	if shader:hasUniform("rat_OutputIndirectDrawsBuffer") then
		shader:send(
			"rat_OutputIndirectDrawsBuffer",
			binResult:getCommandsBuffer()
		)
	end

	if shader:hasUniform("rat_DrawBinMaterialCount") then
		shader:send("rat_DrawBinMaterialCount", binResult:getMaterialCount())
	end

	love.graphics.dispatchThreadgroups(shader, 1)

	return true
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
