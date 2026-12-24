local Object = require("rat-scratch-common").Object
local CameraEvent = require("rat-scratch-pipeline.CameraEvent")
local EventSource = require("rat-scratch-common.EventSource")

--- @class RatScratch.Pipeline.CameraView : RatScratch.Common.BaseObject, RatScratch.Common.IEventSource<RatScratch.Pipeline.CameraView>
--- @overload fun(): RatScratch.Pipeline.CameraView
local CameraView = Object()

function CameraView:new()
	-- Nothing.
end

--- @protected
function CameraView:dirty()
	self:getEventSource():process(CameraEvent.fromUpdate())
end

EventSource.mixin(CameraView)

--- @param transform? love.Transform
--- @return love.Transform
function CameraView:getView(transform)
	return self:ABSTRACT()
end

return CameraView
