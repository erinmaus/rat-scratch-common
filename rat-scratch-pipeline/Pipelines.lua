local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local Pipeline = require("rat-scratch-pipeline.impl.Pipeline")

--- @class RatScratch.Pipeline.Pipelines : RatScratch.Common.BaseObject
--- @field private pipelineRuntime RatScratch.Pipeline.PipelineRuntime
--- @field private pipelines table<RatScratch.Pipeline.impl.Pipeline, RatScratch.Pipeline.impl.Pipeline>
--- @field private isConstructing boolean
--- @overload fun(pipelineRuntime: RatScratch.Pipeline.PipelineRuntime): RatScratch.Pipeline.Pipelines
local Pipelines = Object()

--- @param pipelineRuntime RatScratch.Pipeline.PipelineRuntime
function Pipelines:new(pipelineRuntime)
	self.pipelineRuntime = pipelineRuntime
	self.pipelines = {}
	self.isConstructing = false
end

--- @return RatScratch.Pipeline.PipelineRuntime
function Pipelines:getPipelineRuntime()
	return self.pipelineRuntime
end

--- @return RatScratch.Pipeline.PipelineConfig
function Pipelines:getPipelineConfig()
	return self.pipelineRuntime:getConfig()
end

--- @generic T : RatScratch.Pipeline.impl.Pipeline
--- @param pipelineType T | RatScratch.Pipeline.impl.Pipeline | unknown
--- @return T
function Pipelines:get(pipelineType)
	assert(
		Object.isType(pipelineType) and Object.isDerived(Pipeline, pipelineType),
		"pipeline type argument '%s' is not derived from RatScratch.Pipeline.impl.Pipeline or is not RatScratch.Common.BaseObject-type",
		Object.isType(pipelineType) and pipelineType._DEBUG.shortName or "???"
	)

	assert(
		not self.isConstructing,
		"cannot call Pipelines:get() while constructing pipeline '%s'",
		Object.isType(pipelineType) and pipelineType._DEBUG.shortName or "???"
	)

	local pipeline = self.pipelines[pipelineType]
	if not pipeline then
		self.isConstructing = true

		local success, constructedPipeline =
			xpcall(pipelineType, debug.traceback, self)
		self.isConstructing = false

		if not success then
			error(constructedPipeline, 0)
		end

		pipeline = constructedPipeline

		self.pipelines[pipelineType] = pipeline

		pipeline:attach()
	end

	return pipeline
end

--- @generic T : RatScratch.Pipeline.impl.Pipeline
--- @param pipelineType T | unknown
--- @return boolean
function Pipelines:has(pipelineType)
	return self.pipelines[pipelineType] ~= nil
end

return Pipelines
