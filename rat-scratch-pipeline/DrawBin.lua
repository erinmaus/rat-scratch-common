local Object = require("rat-scratch-common").Object
local DrawBinResult = require("rat-scratch-pipeline.DrawBinResult")

--- @class RatScratch.Pipeline.DrawBin : RatScratch.Common.BaseObject
--- @field private result RatScratch.Pipeline.DrawBinResult
--- @overload fun(): RatScratch.Pipeline.DrawBin
local DrawBin = Object()

function DrawBin:new()
	self.result = DrawBinResult()
end

--- @param materialCount integer
--- @param triangleCount integer
function DrawBin:reserve(materialCount, triangleCount)
	self.result:reserve(materialCount, triangleCount)
end

--- @param pipelineRenderer RatScratch.Pipeline.PipelineRenderer
--- @param qualityPreset string
--- @param sortedCullResult RatScratch.Pipeline.SortedCullResult
--- @return boolean
function DrawBin:update(pipelineRenderer, qualityPreset, sortedCullResult)
	self.result:clear()

	if
		not pipelineRenderer:countDrawBin(
			qualityPreset,
			self.result,
			sortedCullResult
		)
	then
		return false
	end

	if not pipelineRenderer:prepareDrawBinIndirect(self.result) then
		return false
	end

	return true
end

--- @return love.GraphicsBuffer
function DrawBin:getCommandsBuffer()
	return self.result:getCommandsBuffer()
end

return DrawBin
