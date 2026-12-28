local Object = require("rat-scratch-common").Object
local CameraEvent = require("rat-scratch-pipeline.CameraEvent")
local EventSource = require("rat-scratch-common.EventSource")

--- @alias RatScratch.Pipeline.CameraProjectionType "orthographic" | "perspective"

--- @class RatScratch.Pipeline.CameraProjection : RatScratch.Common.BaseObject, RatScratch.Common.IEventSource<RatScratch.Pipeline.CameraProjection>
--- @overload fun(): RatScratch.Pipeline.CameraProjection
local CameraProjection = Object()

function CameraProjection:new()
	-- Nothing.
end

--- @protected
function CameraProjection:dirty()
	self:getEventSource():process(CameraEvent.fromUpdate())
end

EventSource.mixin(CameraProjection)

--- @param transform? love.Transform
--- @return love.Transform
function CameraProjection:getProjection(transform)
	return self:ABSTRACT()
end

--- @return RatScratch.Pipeline.CameraProjectionType
function CameraProjection:getProjectionType()
	return self:ABSTRACT()
end

return CameraProjection
