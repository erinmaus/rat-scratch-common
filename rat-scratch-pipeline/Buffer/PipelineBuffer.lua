local jit = require("jit")
local assert = require("rat-scratch-common").Debug.assert
local Object = require("rat-scratch-common").Object
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local Common = require("rat-scratch-math").Common
local PipelineBufferContext =
	require("rat-scratch-pipeline.Buffer.PipelineBufferContext")
local PipelineBufferContextEvent =
	require("rat-scratch-pipeline.Buffer.PipelineBufferContextEvent")
local PipelineBufferDirtyContext =
	require("rat-scratch-pipeline.Buffer.PipelineBufferDirtyContext")

local PipelineBufferData = jit.status()
		and require("rat-scratch-pipeline.Buffer.PipelineBufferByteData")
	or require("rat-scratch-pipeline.Buffer.PipelineBufferTableData")

--- @class RatScratch.Pipeline.Buffer.PipelineBuffer : RatScratch.Common.BaseObject
--- @overload fun(format: RatScratch.Graphics.Graphics3D.MeshFormatAttribute[], flags: table, count?: integer): RatScratch.Pipeline.Buffer.PipelineBuffer
--- @field private context RatScratch.Pipeline.Buffer.PipelineBufferContext
--- @field private dirtyContext RatScratch.Pipeline.Buffer.PipelineBufferDirtyContext
--- @field private data RatScratch.Pipeline.Buffer.PipelineBufferData
--- @field private isBufferDirty boolean
local PipelineBuffer = Object()

--- @param format RatScratch.Graphics.Graphics3D.MeshFormatAttribute[]
--- @param flags table
--- @param count integer
function PipelineBuffer:new(format, flags, count)
	self.format = BufferFormat(format)
	self.flags = flags

	self.context = PipelineBufferContext(count)
	self.context:listen(PipelineBufferContextEvent.RESIZE, self._resize, self)
	self.context:listen(PipelineBufferContextEvent.COMPACT, self._compact, self)

	self.data = PipelineBufferData(format, self.context:getReservedCount())

	self.buffer = love.graphics.newBuffer(
		self.format:getFormat(),
		self.context:getReservedCount(),
		self.flags
	)
	self.isBufferDirty = false
	self.dirtyContext = PipelineBufferDirtyContext()
end

function PipelineBuffer:getBuffer()
	self:_ensureBuffer()
	return self.buffer
end

--- @private
function PipelineBuffer:_ensureBuffer()
	if not self.isBufferDirty and self.buffer then
		return
	end

	self.buffer = love.graphics.newBuffer(
		self.format:getFormat(),
		self.context:getReservedCount(),
		self.flags
	)
	self.isBufferDirty = false

	local count = self:getCount()
	if count > 0 then
		local index, spanCount = self:getIndexCount()
		self.dirtyContext:dirty(index, spanCount)
	end
end

function PipelineBuffer:getIsDirty()
	return self.isBufferDirty or self.dirtyContext:getIsDirty()
end

function PipelineBuffer:getCount()
	return self.context:getCount()
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @return RatScratch.Pipeline.Buffer.PipelinePointer<T>
function PipelineBuffer:newPointer(instance)
	return self.context:newPointer(instance)
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PipelineBufferContextEvent
function PipelineBuffer:_resize(event)
	self.data:resize(event:getNewCount())
	self.isBufferDirty = true
end

function PipelineBuffer:compact()
	return self.context:compact()
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PipelineBufferContextEvent
function PipelineBuffer:_compact(event)
	if event:getOldIndex() == event:getNewIndex() then
		return
	end

	self.data:compact(
		event:getOldIndex(),
		event:getNewIndex(),
		event:getCount()
	)

	self.dirtyContext:dirty(event:getNewIndex(), event:getCount())
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @return boolean
function PipelineBuffer:has(instance)
	return self.context:has(instance)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param count integer
function PipelineBuffer:registerOrResize(instance, count)
	self.context:registerOrResize(instance, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param count integer
function PipelineBuffer:register(instance, count)
	local i, c = self.context:register(instance, count)

	self.data:initialize(i, c)
	self.dirtyContext:dirty(i, c)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param newCount integer
function PipelineBuffer:resize(instance, newCount)
	local oldIndex, oldCount = self.context:getIndexCount(instance)
	local index, count = self.context:resize(instance, newCount)

	if index ~= oldIndex then
		self.data:initialize(index, count)
		self.dirtyContext:dirty(index, count)
	elseif newCount > oldCount then
		self.data:initialize(index + oldCount, count - oldCount)
		self.dirtyContext:dirty(index + oldCount, count - oldCount)
	end
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
function PipelineBuffer:unregister(instance)
	self.context:unregister(instance)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param table number[]
--- @param index? integer
--- @param count? integer
--- @param tableIndex? integer
function PipelineBuffer:copyTable(instance, table, index, count, tableIndex)
	local i, maxCount = self.context:getIndexCount(instance)

	index = math.min(index or 1, maxCount)
	count = count or math.floor((#table / self.format:getComponentCount()))
	count = Common.clamp(count, 0, maxCount - index + 1)
	tableIndex = tableIndex or 1

	self.data:copyFromTable(i + index - 1, count, table, tableIndex)
	self.dirtyContext:dirty(i + index - 1, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param data love.Data
--- @param index? integer
--- @param count? integer
--- @param offset? integer
function PipelineBuffer:copyData(instance, data, index, count, offset)
	local i, maxCount = self.context:getIndexCount(instance)

	index = math.min(index or 1, maxCount)
	count = count or math.floor(data:getSize() / self.format:getStride())
	count = Common.clamp(count, 0, maxCount - index + 1)
	offset = offset or 0

	self.data:copyFromData(i + index - 1, count, data, offset)
	self.dirtyContext:dirty(i + index - 1, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param index? integer
--- @param count? integer
function PipelineBuffer:clear(instance, index, count)
	index = index or 1
	local _, maxCount = self.context:getIndexCount(instance)

	index = Common.clamp(index, 1, maxCount)
	count = Common.clamp(count or 1, 0, maxCount - index + 1)

	self.data:initialize(index, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @return integer, integer
--- @overload fun(): integer, integer
function PipelineBuffer:getIndexCount(instance)
	return self.context:getIndexCount(instance)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineBuffer<T>
--- @param instance T
--- @param index integer
--- @param count integer
--- @param ... number
function PipelineBuffer:set(instance, index, count, ...)
	local i = self:getIndexCount(instance)

	local k = i + index - 1
	self.data:set(k, count, ...)
	self.dirtyContext:dirty(k, count)
end

function PipelineBuffer:flush()
	self:_ensureBuffer()

	local count = self.dirtyContext:getDirtyRangeCount()
	for j = 1, count do
		local i, c = self.dirtyContext:getDirtyRangeIndexCount(j)
		if c > 0 then
			self.data:toBuffer(self.buffer, i, c)
		end
	end

	self.dirtyContext:clear()
end

return PipelineBuffer
