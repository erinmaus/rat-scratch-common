local Object = require("rat-scratch-common").Object
local LightClusterResult = require("rat-scratch-pipeline.LightClusterResult")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderComputeStage = require("rat-scratch-pipeline.RenderComputeStage")
local ShadowRenderPass = require("rat-scratch-pipeline.ShadowRenderPass")
local SortedCullResult = require("rat-scratch-pipeline.SortedCullResult")
local TranslucentBinResult =
	require("rat-scratch-pipeline.TranslucentBinResult")
local TranslucentVisibilityRenderPass =
	require("rat-scratch-pipeline.TranslucentVisibilityRenderPass")

--- @class RatScratch.Pipeline.TranslucentShadeLightRenderComputeStage : RatScratch.Pipeline.RenderComputeStage
--- @overload fun(renderPass: RatScratch.Pipeline.RenderPass): RatScratch.Pipeline.TranslucentShadeLightRenderComputeStage
local TranslucentShadeLightRenderComputeStage = Object(RenderComputeStage)

TranslucentShadeLightRenderComputeStage.CULL_RESULT_ROLE = "role_cull_result"

TranslucentShadeLightRenderComputeStage.BIN_RESULT_ROLE = "role_bin_result"

TranslucentShadeLightRenderComputeStage.VISIBILITY_RENDER_PASS_ROLE =
	"role_visibility_render_pass"

TranslucentShadeLightRenderComputeStage.COLOR_RENDER_BUFFER_ROLE =
	"role_color_render_buffer"

TranslucentShadeLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE =
	"role_light_cluster_result"

TranslucentShadeLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE =
	"role_shadow_render_pass"

--- @protected
TranslucentShadeLightRenderComputeStage.ROLES = {
	[TranslucentShadeLightRenderComputeStage.CULL_RESULT_ROLE] = {
		type = SortedCullResult,
		required = true,
	},
	[TranslucentShadeLightRenderComputeStage.BIN_RESULT_ROLE] = {
		type = TranslucentBinResult,
		required = true,
	},
	[TranslucentShadeLightRenderComputeStage.VISIBILITY_RENDER_PASS_ROLE] = {
		type = TranslucentVisibilityRenderPass,
		required = true,
	},
	[TranslucentShadeLightRenderComputeStage.COLOR_RENDER_BUFFER_ROLE] = {
		type = RenderBuffer,
		required = true,
	},
	[TranslucentShadeLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE] = {
		type = LightClusterResult,
		required = true,
	},
	[TranslucentShadeLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE] = {
		type = ShadowRenderPass,
	},
}

--- @protected
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function TranslucentShadeLightRenderComputeStage:validateResource(
	role,
	resource
)
	if
		role == TranslucentShadeLightRenderComputeStage.COLOR_RENDER_BUFFER_ROLE
	then
		--- @cast resource RatScratch.Pipeline.RenderBuffer

		RenderComputeStage.validateSingleAttachmentFormat(
			resource,
			self:getRenderPass()
				:getPipelineConfig()
				:getLightModelProperties()
				:getLightOutputFormat(),
			"translucent color render buffer"
		)
	end
end

--- @param qualityPreset string
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @return boolean
function TranslucentShadeLightRenderComputeStage:dispatch(
	qualityPreset,
	pipelineRenderer
)
	self:validate()

	--- @type RatScratch.Pipeline.SortedCullResult
	local cullResult =
		self:get(TranslucentShadeLightRenderComputeStage.CULL_RESULT_ROLE)

	--- @type RatScratch.Pipeline.TranslucentBinResult
	local binResult =
		self:get(TranslucentShadeLightRenderComputeStage.BIN_RESULT_ROLE)

	--- @type RatScratch.Pipeline.TranslucentVisibilityRenderPass
	local visibilityRenderPass = self:get(
		TranslucentShadeLightRenderComputeStage.VISIBILITY_RENDER_PASS_ROLE
	)

	--- @type RatScratch.Pipeline.RenderBuffer
	local colorRenderBuffer = self:get(
		TranslucentShadeLightRenderComputeStage.COLOR_RENDER_BUFFER_ROLE
	)

	--- @type RatScratch.Pipeline.LightClusterResult
	local lightClusterResult = self:get(
		TranslucentShadeLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE
	)

	local shadowRenderPass

	if
		self:has(
			TranslucentShadeLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE
		)
	then
		shadowRenderPass = self:get(
			TranslucentShadeLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE
		)
	end

	local materialPipeline =
		self:getRenderPass():getWorld():getPipeline(MaterialPipeline)

	local pairCount = binResult:getMaterialLightModelCount()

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

	local width = visibilityRenderPass:getWidth()
	local height = visibilityRenderPass:getHeight()
	local cameraCount = binResult:getCameraCount()

	for shaderIndex = 1, pairCount do
		local shader = materialPipeline
			:getComputeShader(qualityPreset, "shadeLight", shaderIndex)
			:get()

		pipelineRenderer:bind(shader, self:getRenderPass(), qualityPreset)

		if shader:hasUniform("rat_DrawsBuffer") then
			shader:send("rat_DrawsBuffer", cullResult:getDrawsBuffer())
		end

		if shader:hasUniform("rat_MaterialLightModelFragmentCountsBuffer") then
			shader:send(
				"rat_MaterialLightModelFragmentCountsBuffer",
				binResult:getMaterialLightModelPixelCountsBuffer()
			)
		end

		if shader:hasUniform("rat_MaterialLightModelFragmentIndicesBuffer") then
			shader:send(
				"rat_MaterialLightModelFragmentIndicesBuffer",
				binResult:getMaterialLightModelIndicesBuffer()
			)
		end

		if shader:hasUniform("rat_TranslucentFragmentsBuffer") then
			shader:send(
				"rat_TranslucentFragmentsBuffer",
				visibilityRenderPass:getFragmentBuffer()
			)
		end

		if shader:hasUniform("rat_TranslucentColor") then
			shader:send("rat_TranslucentColor", colorRenderBuffer:getCanvas(1))
		end

		if shader:hasUniform("rat_LightCountIndicesBuffer") then
			shader:send(
				"rat_LightCountIndicesBuffer",
				lightClusterResult:getLightIndicesBuffer()
			)
		end

		RenderComputeStage.sendScreenSize(shader, width, height)

		if shader:hasUniform("rat_CameraCount") then
			shader:send("rat_CameraCount", cameraCount)
		end

		if shader:hasUniform("rat_MaterialLightModelIndex") then
			shader:send("rat_MaterialLightModelIndex", shaderIndex - 1)
		end

		if shadowRenderPass then
			shadowRenderPass:bind(shader)
		end

		love.graphics.dispatchIndirect(
			shader,
			binResult:getMaterialLightModelIndirectDispatchBuffer(),
			shaderIndex
		)
	end

	return true
end

return TranslucentShadeLightRenderComputeStage
