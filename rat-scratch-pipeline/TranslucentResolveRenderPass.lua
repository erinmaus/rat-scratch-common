local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local OpaqueRenderPass = require("rat-scratch-pipeline.OpaqueRenderPass")
local RenderComputeStage = require("rat-scratch-pipeline.RenderComputeStage")
local RenderPass = require("rat-scratch-pipeline.RenderPass")
local TranslucentShadeLightRenderPass =
	require("rat-scratch-pipeline.TranslucentShadeLightRenderPass")
local TranslucentVisibilityRenderPass =
	require("rat-scratch-pipeline.TranslucentVisibilityRenderPass")

--- @class RatScratch.Pipeline.TranslucentResolveRenderPass : RatScratch.Pipeline.RenderPass
--- @field private shaderResource? RatScratch.Resource.Resource<love.Shader>
--- @overload fun(): RatScratch.Pipeline.TranslucentResolveRenderPass
local TranslucentResolveRenderPass = Object(RenderPass)

function TranslucentResolveRenderPass:new()
	RenderPass.new(self)

	self:addDependencyRequirement(OpaqueRenderPass, "hard")
	self:addDependencyRequirement(TranslucentVisibilityRenderPass, "hard")
	self:addDependencyRequirement(TranslucentShadeLightRenderPass, "hard")
end

function TranslucentResolveRenderPass:attached()
	RenderPass.attached(self)

	local opaqueRenderPass = self:getDependency(OpaqueRenderPass)
	local lightOutputFormat = self:getPipelineConfig()
		:getLightModelProperties()
		:getLightOutputFormat()

	RenderComputeStage.validateSingleAttachmentFormat(
		opaqueRenderPass:getLightRenderBuffer(),
		lightOutputFormat,
		"opaque light render buffer"
	)

	self.shaderResource = self:getPipelineRuntime():loadComputeShader(
		"@Pipeline/Base/Translucent/Resolve.compute.glsl",
		self:getQualityPreset(),
		{ variables = { outputFormat = lightOutputFormat } }
	)
end

function TranslucentResolveRenderPass:start()
	RenderPass.start(self)
end

--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
function TranslucentResolveRenderPass:draw(pipelineRenderer)
	if not self.shaderResource or not self.shaderResource:getIsReady() then
		return
	end

	local shadeLightPass = self:getDependency(TranslucentShadeLightRenderPass)
	if not shadeLightPass:getIsReady() then
		return
	end

	local visibilityPass = self:getDependency(TranslucentVisibilityRenderPass)
	local opaquePass = self:getDependency(OpaqueRenderPass)
	local countRenderBuffer = visibilityPass:getFragmentCountRenderBuffer()
	local colorRenderBuffer = shadeLightPass:getColorRenderBuffer()
	local lightRenderBuffer = opaquePass:getLightRenderBuffer()

	assert(
		countRenderBuffer,
		"translucent fragment count render buffer is not created"
	)
	assert(colorRenderBuffer, "translucent color render buffer is not created")
	assert(lightRenderBuffer, "opaque light render buffer is not created")

	local camerasBuffer = visibilityPass:getCullResult():getCamerasBuffer()
	local activeCameraBuffer = camerasBuffer:getActiveCameraBuffer()
	if activeCameraBuffer:getCount() == 0 then
		return
	end

	local shader = self.shaderResource:get()
	local width = visibilityPass:getWidth()
	local height = visibilityPass:getHeight()

	if shader:hasUniform("rat_TranslucentFragmentCount") then
		shader:send(
			"rat_TranslucentFragmentCount",
			countRenderBuffer:getCanvas(1)
		)
	end

	if shader:hasUniform("rat_TranslucentColor") then
		shader:send("rat_TranslucentColor", colorRenderBuffer:getCanvas(1))
	end

	if shader:hasUniform("rat_LightOutput") then
		shader:send("rat_LightOutput", lightRenderBuffer:getCanvas(1))
	end

	if shader:hasUniform("rat_LayersBuffer") then
		shader:send("rat_LayersBuffer", activeCameraBuffer:getBuffer())
	end

	RenderComputeStage.sendScreenSize(shader, width, height)

	local localX, localY = shader:getLocalThreadgroupSize()
	love.graphics.dispatchThreadgroups(
		shader,
		math.max(math.ceil(width / localX), 1),
		math.max(math.ceil(height / localY), 1),
		math.max(camerasBuffer:getActiveCameraCount(), 1)
	)
end

return TranslucentResolveRenderPass
