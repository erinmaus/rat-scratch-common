local Object = require("rat-scratch-common").Object
local Event = require("rat-scratch-common").Event
local EventScope = require("rat-scratch-common").EventScope

--- @generic T
--- @class RatScratch.Pipeline.Buffer.PropertySchemaEvent<T> : RatScratch.Common.Event
--- @field private name string?
--- @overload fun(scope: RatScratch.Common.EventScope): RatScratch.Pipeline.Buffer.PropertySchemaEvent
local PropertySchemaEvent = Object(Event)

PropertySchemaEvent.MODIFY = EventScope.create()
PropertySchemaEvent.FREE = EventScope.create()

function PropertySchemaEvent:new(scope)
	Event.new(self, scope)
end

--- @return string?
function PropertySchemaEvent:getName()
	return self.name
end

--- @param name string
--- @return RatScratch.Pipeline.Buffer.PropertySchemaEvent
function PropertySchemaEvent.fromModify(name)
	local result = Event.get(PropertySchemaEvent, PropertySchemaEvent.MODIFY)
	result.name = name

	return result
end

--- @return RatScratch.Pipeline.Buffer.PropertySchemaEvent
function PropertySchemaEvent.fromFree()
	return Event.get(PropertySchemaEvent, PropertySchemaEvent.FREE)
end

return PropertySchemaEvent
