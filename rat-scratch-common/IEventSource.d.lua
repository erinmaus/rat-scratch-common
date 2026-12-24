--- @meta

--- @generic T : RatScratch.Common.BaseObject
--- @class RatScratch.Common.IEventSource<T>
local IEventSource = {}

--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @param scope RatScratch.Common.EventScope
--- @param callback RatScratch.Common.EventSourceCallback
--- @param otherSelf? T
--- @return integer
function IEventSource:listen(scope, callback, otherSelf)
	-- Nothing.
end

--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @param scope RatScratch.Common.EventScope
--- @param callback RatScratch.Common.EventSourceCallback
--- @param otherSelf T
function IEventSource:silence(scope, callback, otherSelf)
	-- Nothing.
end

--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @param id integer
function IEventSource:silence(id)
	-- Nothing.
end

--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @param scope RatScratch.Common.EventScope
--- @param callback RatScratch.Common.EventSourceCallback
--- @param otherSelf T
--- @return boolean
function IEventSource:listening(scope, callback, otherSelf)
	-- Nothing.
end

--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @param id integer
--- @return boolean
function IEventSource:listening(id)
	-- Nothing.
end

--- @protected
--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @return RatScratch.Common.EventSource<T>
function IEventSource:getEventSource()
	-- Nothing.
end
