local Object = require("rat-scratch-common").Object
local RenderBuffer = require("rat-scratch-pipeline.RenderBuffer")

--- @class RatScratch.Pipeline.GBufferConfig : RatScratch.Common.BaseObject
--- @field private config RatScratch.Pipeline.PipelineConfig
--- @overload fun(config: RatScratch.Pipeline.PipelineConfig): RatScratch.Pipeline.GBufferConfig
local GBufferConfig = Object()

--- @param config RatScratch.Pipeline.PipelineConfig
function GBufferConfig:new(config)
	self.config = config
end

--- @param width integer
--- @param height integer
--- @param layers integer
--- @return RatScratch.Pipeline.RenderBuffer
--- @overload fun(self: RatScratch.Pipeline.GBufferConfig)
function GBufferConfig:createRenderBuffer(width, height, layers)
	local lightModelProperties = self.config:getLightModelProperties()

	local format = {}
	for i = 1, lightModelProperties:getAttachmentCount() do
		format[i] = lightModelProperties:getAttachmentFormat(i)
	end

	local renderBuffer = RenderBuffer(format)
	if width and height and layers then
		renderBuffer:resize(width, height, layers)
	end

	return renderBuffer
end

return GBufferConfig
