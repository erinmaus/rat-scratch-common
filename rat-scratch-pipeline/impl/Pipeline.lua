local Object = require("rat-scratch-common").Object

--- @class RatScratch.Pipeline.impl.Pipeline : RatScratch.Common.BaseObject
--- @field private pipelines RatScratch.Pipeline.Pipelines
--- @overload fun(pipelines: RatScratch.Pipeline.Pipelines): RatScratch.Pipeline.impl.Pipeline
local Pipeline = Object()

--- @param pipelines RatScratch.Pipeline.Pipelines
function Pipeline:new(pipelines)
	self.pipelines = pipelines
end

--- @return RatScratch.Pipeline.Pipelines
function Pipeline:getPipelines()
	return self.pipelines
end

--- @return RatScratch.Pipeline.PipelineRuntime
function Pipeline:getPipelineRuntime()
	return self.pipelines:getPipelineRuntime()
end

--- @return RatScratch.Pipeline.PipelineConfig
function Pipeline:getPipelineConfig()
	return self.pipelines:getPipelineConfig()
end

function Pipeline:attach()
	-- Nothing.
end

--- @param shader love.Shader
--- @param qualityPreset string
function Pipeline:bind(shader, qualityPreset)
	-- Nothing.
end

function Pipeline:flush()
	-- Nothing.
end

function Pipeline:update()
	-- Nothing.
end

return Pipeline
