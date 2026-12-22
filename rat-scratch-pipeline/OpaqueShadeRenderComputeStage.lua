local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local OpaqueBinResult = require("rat-scratch-pipeline.OpaqueBinResult")
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")
local RenderComputeStage = require("rat-scratch-pipeline.RenderComputeStage")
local SortedCullResult = require("rat-scratch-pipeline.SortedCullResult")

--- @class RatScratch.Pipeline.OpaqueShadeRenderComputeStage : RatScratch.Pipeline.RenderComputeStage
--- @overload fun(renderPass: RatScratch.Pipeline.RenderPass): RatScratch.Pipeline.OpaqueShadeRenderComputeStage
local OpaqueShadeRenderComputeStage = Object(RenderComputeStage)

OpaqueShadeRenderComputeStage.CULL_RESULT_ROLE = "role_cull_result"

OpaqueShadeRenderComputeStage.BIN_RESULT_ROLE = "role_bin_result"

OpaqueShadeRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE =
	"role_visibility_render_buffer"

OpaqueShadeRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE =
	"role_gbuffer_render_buffer"

--- @protected
OpaqueShadeRenderComputeStage.ROLES = {
	[OpaqueShadeRenderComputeStage.CULL_RESULT_ROLE] = {
		type = SortedCullResult,
		required = true,
	},
	[OpaqueShadeRenderComputeStage.BIN_RESULT_ROLE] = {
		type = OpaqueBinResult,
		required = true,
	},
	[OpaqueShadeRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE] = {
		type = RenderBuffer,
		required = true,
	},
	[OpaqueShadeRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE] = {
		type = RenderBuffer,
		required = true,
	},
}

--- @protected
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function OpaqueShadeRenderComputeStage:validateResource(role, resource)
	if role == OpaqueShadeRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE then
		return self:_validateGBufferResource(role, resource)
	end
end

--- @private
--- @generic R : RatScratch.Common.BaseObject
--- @param role string
--- @param resource R
function OpaqueShadeRenderComputeStage:_validateGBufferResource(role, resource)
	--- @cast resource RatScratch.Pipeline.RenderBuffer

	local lightModelProperties =
		self:getRenderPass():getPipelineConfig():getLightModelProperties()
	local attachmentCount = lightModelProperties:getAttachmentCount()

	assert(
		resource:getFormatCount() == attachmentCount,
		"g-buffer render buffer has %d attachments but the light model declares %d",
		resource:getFormatCount(),
		attachmentCount
	)
end

--- @param qualityPreset string
--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @return boolean
function OpaqueShadeRenderComputeStage:dispatch(qualityPreset, pipelineRenderer)
	self:validate()

	--- @type RatScratch.Pipeline.OpaqueBinResult
	local binResult = self:get(OpaqueShadeRenderComputeStage.BIN_RESULT_ROLE)

	--- @type RatScratch.Pipeline.SortedCullResult
	local sortedCullResult =
		self:get(OpaqueShadeRenderComputeStage.CULL_RESULT_ROLE)

	--- @type RatScratch.Pipeline.RenderBuffer
	local visibilityRenderBuffer =
		self:get(OpaqueShadeRenderComputeStage.VISIBILITY_RENDER_BUFFER_ROLE)

	--- @type RatScratch.Pipeline.RenderBuffer
	local gbufferRenderBuffer =
		self:get(OpaqueShadeRenderComputeStage.GBUFFER_RENDER_BUFFER_ROLE)

	local materialPipeline =
		self:getRenderPass():getWorld():getPipeline(MaterialPipeline)

	for materialIndex = 1, binResult:getMaterialCount() do
		local shaderResource = materialPipeline:getComputeShader(
			qualityPreset,
			"shade",
			materialIndex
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

	for materialIndex = 1, binResult:getMaterialCount() do
		local shader = materialPipeline
			:getComputeShader(qualityPreset, "shade", materialIndex)
			:get()

		pipelineRenderer:bind(shader, self:getRenderPass(), qualityPreset)

		if shader:hasUniform("rat_DrawsBuffer") then
			shader:send("rat_DrawsBuffer", sortedCullResult:getDrawsBuffer())
		end

		if shader:hasUniform("rat_Visibility") then
			shader:send("rat_Visibility", visibilityRenderBuffer:getCanvas(1))
		end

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

		if shader:hasUniform("rat_MaterialPixelIndicesBuffer") then
			shader:send(
				"rat_MaterialPixelIndicesBuffer",
				binResult:getPixelIndicesBuffer()
			)
		end

		if shader:hasUniform("rat_MaterialPixelCountsBuffer") then
			shader:send(
				"rat_MaterialPixelCountsBuffer",
				binResult:getMaterialPixelCountsBuffer()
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
				binResult:getOverflowCapacity()
			)
		end

		RenderComputeStage._sendScreenSize(shader, width, height)

		if shader:hasUniform("rat_CameraCount") then
			shader:send("rat_CameraCount", cameraCount)
		end

		if shader:hasUniform("rat_MaterialIndex") then
			shader:send("rat_MaterialIndex", materialIndex - 1)
		end

		love.graphics.dispatchIndirect(
			shader,
			binResult:getMaterialIndirectDispatchBuffer(),
			materialIndex
		)
	end

	return true
end

return OpaqueShadeRenderComputeStage
