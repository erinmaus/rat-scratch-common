local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local LightClusterResult = require("rat-scratch-pipeline.LightClusterResult")
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local OpaqueBinResult = require("rat-scratch-pipeline.OpaqueBinResult")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderComputeStage = require("rat-scratch-pipeline.RenderComputeStage")
local ShadowRenderPass = require("rat-scratch-pipeline.ShadowRenderPass")

--- @class RatScratch.Pipeline.OpaqueLightRenderComputeStage : RatScratch.Pipeline.RenderComputeStage
--- @overload fun(renderPass: RatScratch.Pipeline.RenderPass): RatScratch.Pipeline.OpaqueLightRenderComputeStage
local OpaqueLightRenderComputeStage = Object(RenderComputeStage)

OpaqueLightRenderComputeStage.BIN_RESULT_ROLE = "role_bin_result"

OpaqueLightRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE =
	"role_visibility_render_buffer"

OpaqueLightRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE =
	"role_gbuffer_render_buffer"

OpaqueLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE =
	"role_light_cluster_result"

OpaqueLightRenderComputeStage.LIGHT_RENDER_BUFFER_ROLE =
	"role_light_render_buffer"

OpaqueLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE =
	"role_shadow_render_pass"

--- @protected
OpaqueLightRenderComputeStage.ROLES = {
	[OpaqueLightRenderComputeStage.BIN_RESULT_ROLE] = {
		type = OpaqueBinResult,
		required = true,
	},
	[OpaqueLightRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE] = {
		type = RenderBuffer,
		required = true,
	},
	[OpaqueLightRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE] = {
		type = RenderBuffer,
		required = true,
	},
	[OpaqueLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE] = {
		type = LightClusterResult,
		required = true,
	},
	[OpaqueLightRenderComputeStage.LIGHT_RENDER_BUFFER_ROLE] = {
		type = RenderBuffer,
		required = true,
	},
	[OpaqueLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE] = {
		type = ShadowRenderPass,
	},
}

--- @protected
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function OpaqueLightRenderComputeStage:validateResource(role, resource)
	if role == OpaqueLightRenderComputeStage.LIGHT_RENDER_BUFFER_ROLE then
		return self:_validateLightRenderBufferResource(role, resource)
	elseif
		role == OpaqueLightRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE
	then
		return self:_validateVisibilityRenderBufferResource(role, resource)
	end
end

--- @private
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function OpaqueLightRenderComputeStage:_validateLightRenderBufferResource(
	role,
	resource
)
	--- @cast resource RatScratch.Pipeline.RenderBuffer

	local lightOutputFormat = self:getRenderPass()
		:getPipelineConfig()
		:getLightModelProperties()
		:getLightOutputFormat()

	assert(
		resource:getFormatCount() == 1,
		"light output render buffer must have exactly one attachment, has %d",
		resource:getFormatCount()
	)

	assert(
		resource:getFormat(1) == lightOutputFormat,
		"light output render buffer format must be '%s', got '%s'",
		lightOutputFormat,
		resource:getFormat(1)
	)
end

--- @private
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function OpaqueLightRenderComputeStage:_validateVisibilityRenderBufferResource(
	role,
	resource
)
	--- @cast resource RatScratch.Pipeline.RenderBuffer

	assert(
		resource:getFormatCount() == 1,
		"visibility render buffer must have exactly one color attachment, has %d",
		resource:getFormatCount()
	)

	assert(
		resource:hasDepthStencilAttachment(),
		"visibility render buffer has no depth attachment for the light stage"
	)
end

--- @param qualityPreset string
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @return boolean
function OpaqueLightRenderComputeStage:dispatch(qualityPreset, pipelineRenderer)
	self:validate()

	--- @type RatScratch.Pipeline.OpaqueBinResult
	local binResult = self:get(OpaqueLightRenderComputeStage.BIN_RESULT_ROLE)

	--- @type RatScratch.Pipeline.RenderBuffer
	local visibilityRenderBuffer =
		self:get(OpaqueLightRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE)

	--- @type RatScratch.Pipeline.RenderBuffer
	local gbufferRenderBuffer =
		self:get(OpaqueLightRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE)

	--- @type RatScratch.Pipeline.LightClusterResult
	local lightClusterResult =
		self:get(OpaqueLightRenderComputeStage.LIGHT_CLUSTER_RESULT_ROLE)

	--- @type RatScratch.Pipeline.RenderBuffer
	local lightRenderBuffer =
		self:get(OpaqueLightRenderComputeStage.LIGHT_RENDER_BUFFER_ROLE)

	local shadowRenderPass

	if self:has(OpaqueLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE) then
		shadowRenderPass =
			self:get(OpaqueLightRenderComputeStage.SHADOW_RENDER_PASS_ROLE)
	end

	local materialPipeline =
		self:getRenderPass():getWorld():getPipeline(MaterialPipeline)

	for lightModelInstanceIndex = 1, binResult:getLightModelInstanceCount() do
		local shaderResource = materialPipeline:getComputeShader(
			qualityPreset,
			"light",
			lightModelInstanceIndex
		)

		if not (shaderResource and shaderResource:getIsReady()) then
			return false
		end
	end

	local lightModelProperties =
		self:getRenderPass():getPipelineConfig():getLightModelProperties()

	local width = binResult:getWidth()
	local height = binResult:getHeight()
	local cameraCount = binResult:getCameraCount()

	for lightModelInstanceIndex = 1, binResult:getLightModelInstanceCount() do
		local shader = materialPipeline
			:getComputeShader(qualityPreset, "light", lightModelInstanceIndex)
			:get()

		pipelineRenderer:bind(shader, self:getRenderPass(), qualityPreset)

		for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
			local uniformName =
				lightModelProperties:getAttachmentUniformName(attachmentIndex)

			if shader:hasUniform(uniformName) then
				shader:send(
					uniformName,
					gbufferRenderBuffer:getCanvas(attachmentIndex)
				)
			end
		end

		if shader:hasUniform("rat_LightOutput") then
			shader:send("rat_LightOutput", lightRenderBuffer:getCanvas(1))
		end

		if shader:hasUniform("rat_DepthTexture") then
			shader:send(
				"rat_DepthTexture",
				visibilityRenderBuffer:getDepthCanvas()
			)
		end

		if shader:hasUniform("rat_LightModelPixelIndicesBuffer") then
			shader:send(
				"rat_LightModelPixelIndicesBuffer",
				binResult:getLightModelInstancePixelIndicesBuffer()
			)
		end

		if shader:hasUniform("rat_LightModelInstancePixelCountsBuffer") then
			shader:send(
				"rat_LightModelInstancePixelCountsBuffer",
				binResult:getLightModelInstancePixelCountsBuffer()
			)
		end

		if shader:hasUniform("rat_MaterialPropertyOverflowDataBuffer") then
			shader:send(
				"rat_MaterialPropertyOverflowDataBuffer",
				binResult:getPropertiesBuffer()
			)
		end

		if shader:hasUniform("rat_MaterialOverflowCapacity") then
			shader:send(
				"rat_MaterialOverflowCapacity",
				binResult:getPropertiesBuffer():getElementCount()
			)
		end

		if shader:hasUniform("rat_LightCountIndicesBuffer") then
			shader:send(
				"rat_LightCountIndicesBuffer",
				lightClusterResult:getLightIndicesBuffer()
			)
		end

		if shadowRenderPass then
			shadowRenderPass:bind(shader)
		end

		RenderComputeStage._sendScreenSize(shader, width, height)

		if shader:hasUniform("rat_CameraCount") then
			shader:send("rat_CameraCount", cameraCount)
		end

		if shader:hasUniform("rat_LightModelInstanceIndex") then
			shader:send(
				"rat_LightModelInstanceIndex",
				lightModelInstanceIndex - 1
			)
		end

		love.graphics.dispatchIndirect(
			shader,
			binResult:getLightModelInstanceIndirectDispatchBuffer(),
			lightModelInstanceIndex
		)
	end

	return true
end

return OpaqueLightRenderComputeStage
