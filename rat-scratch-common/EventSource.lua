local assert = require("rat-scratch-common.Debug").assert
local Event = require("rat-scratch-common.Event")
local Object = require("rat-scratch-common.Object")
local TablePool = require("rat-scratch-common.TablePool")

local EVENT_SOURCES = setmetatable({}, { __mode = "k" })
local EVENT_SOURCE_OWNERS = setmetatable({}, { __mode = "kv" })
local EVENT_SOURCE_IMPLEMENTORS = {}
local UPDATE_POOL = TablePool()

--- @alias RatScratch.Common.EventSourceCallback fun(event: RatScratch.Common.Event) | fun<S>(event: RatScratch.Common.Event, eventSource: S) | fun<T, S>(self: T, event: RatScratch.Common.Event) | fun<T, S>(self: T, event: RatScratch.Common.Event, eventSource: S)

--- @alias RatScratch.Common.impl.EventSourceCallbackMeta {
---   callback: RatScratch.Common.EventSourceCallback,
---   id: integer,
---   scope: RatScratch.Common.EventScope,
---   weakSelf: { self: any },
---   method: boolean,
--- }

--- @alias RatScratch.Common.impl.EventSourceUpdate {
---   method: "listen" | "silence",
---   meta: RatScratch.Common.impl.EventSourceCallbackMeta,
--- }

--- @alias RatScratch.Common.impl.EventSourceCallbacks table<RatScratch.Common.EventScope, RatScratch.Common.impl.EventSourceCallbackMeta[]>

--- @generic T : RatScratch.Common.BaseObject
--- @class RatScratch.Common.EventSource<T> : RatScratch.Common.BaseObject
--- @overload fun<T>(): RatScratch.Common.EventSource<T>
--- @field private currentID integer
--- @field private depth integer
--- @field private listeners RatScratch.Common.impl.EventSourceCallbacks
--- @field private idToMeta table<integer, RatScratch.Common.impl.EventSourceCallbackMeta>
--- @field private queue RatScratch.Common.impl.EventSourceUpdate[]
--- @field private listenerInstances table<RatScratch.Common.BaseObject, userdata[]>
--- @field private proxiesByID table<integer, userdata>
local EventSource = Object()

--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.EventSource<T>
function EventSource:new()
	self.currentID = 0
	self.depth = 0
	self.listeners = {}
	self.idToMeta = {}
	self.queue = {}
	self.listenerInstances = setmetatable({}, { __mode = "k" })
	self.proxiesByID = setmetatable({}, { __mode = "v" })
end

--- @private
--- @param method "listen" | "silence"
--- @param meta RatScratch.Common.impl.EventSourceCallbackMeta
function EventSource:_enqueue(method, meta)
	local update = UPDATE_POOL:pop()
	update.method = method
	update.meta = meta
	table.insert(self.queue, update)
end

--- @private
function EventSource:_flush()
	local queue = self.queue
	local count = #queue
	if count == 0 then
		return
	end

	for i = 1, count do
		local update = queue[i]
		local meta = update.meta
		local callbacks = self.listeners[meta.scope]

		if update.method == "listen" then
			if not callbacks then
				callbacks = {}
				self.listeners[meta.scope] = callbacks
			end
			table.insert(callbacks, 1, meta)
		elseif callbacks then
			for j = #callbacks, 1, -1 do
				if callbacks[j] == meta then
					table.remove(callbacks, j)
					break
				end
			end
		end

		UPDATE_POOL:free(update)
	end

	for i = 1, count do
		queue[i] = nil
	end
end

--- @private
--- @param scope RatScratch.Common.EventScope
--- @param callback RatScratch.Common.EventSourceCallback
--- @param otherSelf any
--- @return RatScratch.Common.impl.EventSourceCallbackMeta?
function EventSource:_findMeta(scope, callback, otherSelf)
	local callbacks = self.listeners[scope]
	if callbacks then
		for i = #callbacks, 1, -1 do
			local meta = callbacks[i]
			if
				self.idToMeta[meta.id] ~= nil
				and meta.callback == callback
				and meta.weakSelf.self == otherSelf
			then
				return meta
			end
		end
	end

	local queue = self.queue
	for i = #queue, 1, -1 do
		local update = queue[i]
		local meta = update.meta
		if
			update.method == "listen"
			and meta.scope == scope
			and self.idToMeta[meta.id] ~= nil
			and meta.callback == callback
			and meta.weakSelf.self == otherSelf
		then
			return meta
		end
	end
end

--- @private
--- @param meta RatScratch.Common.impl.EventSourceCallbackMeta
function EventSource:_silenceMeta(meta)
	local id = meta.id
	self.idToMeta[id] = nil

	local proxy = self.proxiesByID[id]
	if proxy then
		local metatable = getmetatable(proxy)
		metatable.eventSource = nil
		metatable.id = nil
		self.proxiesByID[id] = nil
	end

	if self.depth > 0 then
		self:_enqueue("silence", meta)
		return
	end

	local callbacks = self.listeners[meta.scope]
	if callbacks then
		for i = #callbacks, 1, -1 do
			if callbacks[i] == meta then
				table.remove(callbacks, i)
				break
			end
		end
	end
end

--- @private
--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.EventSource<T>
--- @param event RatScratch.Common.Event
--- @param callbacks RatScratch.Common.impl.EventSourceCallbackMeta[]
--- @param source RatScratch.Common.BaseObject | RatScratch.Common.EventSource<T>
function EventSource._dispatch(self, event, callbacks, source)
	for i = #callbacks, 1, -1 do
		local meta = callbacks[i]
		if self.idToMeta[meta.id] ~= nil then
			if meta.method then
				local otherSelf = meta.weakSelf.self
				if otherSelf ~= nil then
					meta.callback(otherSelf, event, source)
				end
			else
				meta.callback(event, source)
			end
		end
	end
end

--- @param event RatScratch.Common.Event
function EventSource:process(event)
	if self.depth == 0 then
		self:_flush()
	end

	self.depth = self.depth + 1

	local callbacks = self.listeners[event:getScope()]
	local success, result = true, nil
	if callbacks then
		local source = EVENT_SOURCE_OWNERS[self] or self
		success, result = xpcall(
			EventSource._dispatch,
			debug.traceback,
			self,
			event,
			callbacks,
			source
		)
	end

	self.depth = self.depth - 1
	if self.depth == 0 then
		self:_flush()
	end

	Event.free(event)
	if not success then
		error(result, 0)
	end
end

local function _gc(self)
	local m = getmetatable(self)
	local source = m.eventSource and m.eventSource[1]
	if source and m.id and source.idToMeta[m.id] then
		source:silence(m.id)
	end
end

--- @generic T
--- @param scope RatScratch.Common.EventScope
--- @param callback RatScratch.Common.EventSourceCallback
--- @param otherSelf? T
--- @return integer
function EventSource:listen(scope, callback, otherSelf)
	self.currentID = self.currentID + 1
	local id = self.currentID

	local meta = {
		id = id,
		scope = scope,
		callback = callback,
		weakSelf = setmetatable({ self = otherSelf or nil }, { __mode = "v" }),
		method = otherSelf ~= nil,
	}
	self.idToMeta[id] = meta

	if otherSelf then
		local instances = self.listenerInstances[otherSelf]
		if not instances then
			instances = {}
			self.listenerInstances[otherSelf] = instances
		end

		local proxy = newproxy(true)
		do
			local m = getmetatable(proxy)
			m.__gc = _gc
			m.id = id
			m.eventSource = setmetatable({ self }, { __mode = "v" })
		end

		table.insert(instances, proxy)
		self.proxiesByID[id] = proxy
	end

	if self.depth > 0 then
		self:_enqueue("listen", meta)
		return id
	end

	local callbacks = self.listeners[scope]
	if not callbacks then
		callbacks = {}
		self.listeners[scope] = callbacks
	end

	table.insert(callbacks, 1, meta)

	return id
end

--- @generic T
--- @overload fun<T>(self: RatScratch.Common.EventSource<T>, scope: RatScratch.Common.EventScope, callback: RatScratch.Common.EventSourceCallback, otherSelf: T)
--- @overload fun<T>(self: RatScratch.Common.EventSource<T>, id: integer)
function EventSource:silence(a, b, c)
	local meta
	if a and b and c then
		meta = self:_findMeta(a, b, c)
		if not meta then
			return
		end
	else
		meta = self.idToMeta[a]
		assert(meta, "no callback found with ID %d", a)
	end

	self:_silenceMeta(meta)
end

--- @generic T
--- @overload fun<T>(self: RatScratch.Common.EventSource<T>, scope: RatScratch.Common.EventScope, callback: RatScratch.Common.EventSourceCallback, otherSelf: T)
--- @overload fun<T>(self: RatScratch.Common.EventSource<T>, id: integer)
--- @return boolean
function EventSource:listening(a, b, c)
	if a and b and c then
		return self:_findMeta(a, b, c) ~= nil
	end

	return self.idToMeta[a] ~= nil
end

--- @generic T : RatScratch.Common.BaseObject
--- @class RatScratch.Common.IEventSource<T>
local IEventSource = {}

--- @private
--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @return RatScratch.Common.EventSource<T>
function IEventSource._getEventSource(self)
	local eventSource = EVENT_SOURCES[self]
	if not eventSource then
		eventSource = EventSource()
		EVENT_SOURCES[self] = eventSource
		EVENT_SOURCE_OWNERS[eventSource] = self
	end

	return eventSource
end

--- @private
--- @generic T : RatScratch.Common.BaseObject
--- @param self RatScratch.Common.IEventSource<T>
--- @param scope RatScratch.Common.EventScope
--- @param callback RatScratch.Common.EventSourceCallback
--- @param otherSelf? T
--- @return integer
function IEventSource._listen(self, scope, callback, otherSelf)
	return self:getEventSource():listen(scope, callback, otherSelf)
end

--- @private
--- @generic T : RatScratch.Common.BaseObject
--- @overload fun<T>(self: RatScratch.Common.IEventSource<T>, scope: RatScratch.Common.EventScope, callback: RatScratch.Common.EventSourceCallback, otherSelf: T)
--- @overload fun<T>(self: RatScratch.Common.IEventSource<T>, id: integer)
function IEventSource._silence(self, ...)
	self:getEventSource():silence(...)
end

--- @private
--- @generic T : RatScratch.Common.BaseObject
--- @overload fun<T>(self: RatScratch.Common.IEventSource<T>, scope: RatScratch.Common.EventScope, callback: RatScratch.Common.EventSourceCallback, otherSelf: T): boolean
--- @overload fun<T>(self: RatScratch.Common.IEventSource<T>, id: integer): boolean
function IEventSource._listening(self, ...)
	return self:getEventSource():listening(...)
end

--- @generic T : RatScratch.Common.BaseObject
--- @param BaseObject T | unknown
function EventSource.mixin(BaseObject)
	assert(Object.isType(BaseObject), "BaseObject must be an Object type")

	local shortName = BaseObject._DEBUG.shortName
	assert(
		not EVENT_SOURCE_IMPLEMENTORS[BaseObject],
		"type %s already has EventSource mixed in",
		shortName
	)
	assert(
		rawget(BaseObject, "listen") == nil
			and rawget(BaseObject, "silence") == nil
			and rawget(BaseObject, "listening") == nil
			and rawget(BaseObject, "getEventSource") == nil,
		"type %s already defines an event source method",
		shortName
	)

	EVENT_SOURCE_IMPLEMENTORS[BaseObject] = true
	BaseObject.listen = IEventSource._listen
	BaseObject.silence = IEventSource._silence
	BaseObject.listening = IEventSource._listening
	BaseObject.getEventSource = IEventSource._getEventSource
end

return EventSource
