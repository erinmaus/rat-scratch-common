local jit = require("jit")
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

--- @class RatScratch.Pipeline.Buffer.PipelineMultiBuffer : RatScratch.Common.BaseObject
--- @overload fun(formats: RatScratch.Graphics.Graphics3D.MeshFormatAttribute[][], flags: table, count?: integer): RatScratch.Pipeline.Buffer.PipelineMultiBuffer
--- @field private bufferCount integer
--- @field private flags table
--- @field private formats RatScratch.Graphics.Graphics3D.BufferFormat[]
--- @field private data RatScratch.Pipeline.Buffer.PipelineBufferData[]
--- @field private buffers love.graphics.GraphicsBuffer[]
--- @field private context RatScratch.Pipeline.Buffer.PipelineBufferContext
--- @field private dirtyContext RatScratch.Pipeline.Buffer.PipelineBufferDirtyContext
--- @field private isBufferDirty boolean
local PipelineMultiBuffer = Object()

--- @param formats RatScratch.Graphics.Graphics3D.MeshFormatAttribute[][]
--- @param flags table
--- @param count integer
function PipelineMultiBuffer:new(formats, flags, count)
	self.flags = flags

	self.bufferCount = #formats

	self.context = PipelineBufferContext(count)
	self.context:listen(PipelineBufferContextEvent.RESIZE, self._resize, self)
	self.context:listen(PipelineBufferContextEvent.COMPACT, self._compact, self)

	self.formats = {}
	self.buffers = {}
	self.data = {}
	for _, format in ipairs(formats) do
		local formatInstance = BufferFormat.get(format)

		table.insert(self.formats, formatInstance)
		table.insert(
			self.data,
			PipelineBufferData(formatInstance, self.context:getReservedCount())
		)

		table.insert(
			self.buffers,
			self:_newBuffer(formatInstance, self.context:getReservedCount())
		)
	end

	self.isBufferDirty = false
	self.dirtyContext = PipelineBufferDirtyContext()
end

function PipelineMultiBuffer:getBufferCount(index)
	return self.bufferCount
end

function PipelineMultiBuffer:getData(index)
	return self.data[index]
end

function PipelineMultiBuffer:getFormat(index)
	return self.formats[index]
end

function PipelineMultiBuffer:getBuffer(index)
	self:_ensureBuffers()
	return self.buffers[index]
end

--- @private
function PipelineMultiBuffer:_ensureBuffers()
	if not self.isBufferDirty and #self.buffers == self.bufferCount then
		return
	end

	for i = 1, self.bufferCount do
		self.buffers[i] =
			self:_newBuffer(self.formats[i], self.context:getReservedCount())
	end
	self.isBufferDirty = false

	local count = self:getCount()
	if count > 0 then
		local index, spanCount = self:getIndexCount()
		self.dirtyContext:dirty(index, spanCount)
	end
end

function PipelineMultiBuffer:getIsDirty()
	return self.isBufferDirty or self.dirtyContext:getIsDirty()
end

function PipelineMultiBuffer:getCount()
	return self.context:getCount()
end

do
	local _cachedScalarFormat = { { location = 0, name = "value" } }

	--- @private
	--- @param formatInstance RatScratch.Graphics.Graphics3D.BufferFormat
	--- @param count integer
	--- @param flags table
	function PipelineMultiBuffer:_newBuffer(formatInstance, count)
		if formatInstance:getIsPacked() then
			local scalarType =
				formatInstance:getScalarType(formatInstance:getAttribute(1))
			_cachedScalarFormat[1].format = scalarType
			return love.graphics.newBuffer(
				_cachedScalarFormat,
				count * formatInstance:getComponentCount(),
				self.flags
			)
		end

		return love.graphics.newBuffer(
			formatInstance:getFormat(),
			count,
			self.flags
		)
	end
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
--- @return RatScratch.Pipeline.Buffer.PipelinePointer<T>
function PipelineMultiBuffer:newPointer(instance)
	return self.context:newPointer(instance)
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PipelineBufferContextEvent
function PipelineMultiBuffer:_resize(event)
	local newCount = event:getNewCount()

	for i = 1, self.bufferCount do
		self.data[i]:resize(newCount)
	end

	self.isBufferDirty = true
end

function PipelineMultiBuffer:compact()
	return self.context:compact()
end

--- @private
--- @param event RatScratch.Pipeline.Buffer.PipelineBufferContextEvent
function PipelineMultiBuffer:_compact(event)
	if event:getOldIndex() == event:getNewIndex() then
		return
	end

	for i = 1, #self.data do
		self.data[i]:compact(
			event:getOldIndex(),
			event:getNewIndex(),
			event:getCount()
		)
	end

	self.dirtyContext:dirty(event:getNewIndex(), event:getCount())
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
--- @return boolean
function PipelineMultiBuffer:has(instance)
	return self.context:has(instance)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
--- @param count integer
function PipelineMultiBuffer:registerOrResize(instance, count)
	self.context:registerOrResize(instance, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
--- @param count integer
function PipelineMultiBuffer:register(instance, count)
	local i, c = self.context:register(instance, count)

	for j = 1, self.bufferCount do
		self.data[j]:initialize(i, c)
	end

	self.dirtyContext:dirty(i, c)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
--- @param newCount integer
function PipelineMultiBuffer:resize(instance, newCount)
	local oldIndex, oldCount = self.context:getIndexCount(instance)
	local index, count = self.context:resize(instance, newCount)

	if index ~= oldIndex then
		for j = 1, self.bufferCount do
			self.data[j]:initialize(index, count)
		end

		self.dirtyContext:dirty(index, count)
	elseif newCount > oldCount then
		for j = 1, self.bufferCount do
			self.data[j]:initialize(index + oldCount, count - oldCount)
		end

		self.dirtyContext:dirty(index + oldCount, count - oldCount)
	end
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
function PipelineMultiBuffer:unregister(instance)
	self.context:unregister(instance)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param instance T
--- @return integer, integer
--- @overload fun(): integer, integer
function PipelineMultiBuffer:getIndexCount(instance)
	return self.context:getIndexCount(instance)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param buffer integer
--- @param instance T
--- @param index integer
--- @param count integer
--- @param ... number
function PipelineMultiBuffer:set(buffer, instance, index, count, ...)
	local i = self:getIndexCount(instance)

	local k = i + index - 1
	self.data[buffer]:set(k, count, ...)
	self.dirtyContext:dirty(k, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param buffer integer
--- @param instance T
--- @param table number[]
--- @param index? integer
--- @param count? integer
--- @param tableIndex? integer
function PipelineMultiBuffer:copyTable(
	buffer,
	instance,
	table,
	index,
	count,
	tableIndex
)
	local i, maxCount = self.context:getIndexCount(instance)

	index = math.min(index or 1, maxCount)
	count = count
		or math.floor((#table / self.formats[buffer]:getComponentCount()))
	count = Common.clamp(count, 0, maxCount - index + 1)
	tableIndex = tableIndex or 1

	self.data[buffer]:copyFromTable(i + index - 1, count, table, tableIndex)

	self.dirtyContext:dirty(i + index - 1, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param buffer integer
--- @param instance T
--- @param data love.Data
--- @param index? integer
--- @param count? integer
--- @param offset? integer
function PipelineMultiBuffer:copyData(
	buffer,
	instance,
	data,
	index,
	count,
	offset
)
	local i, maxCount = self.context:getIndexCount(instance)

	index = math.min(index or 1, maxCount)
	count = count
		or math.floor(data:getSize() / self.formats[buffer]:getStride())
	count = Common.clamp(count, 0, maxCount - index + 1)
	offset = offset or 0

	self.data[buffer]:copyFromData(i + index - 1, count, data, offset)

	self.dirtyContext:dirty(i + index - 1, count)
end

--- @generic T
--- @param self RatScratch.Pipeline.Buffer.PipelineMultiBuffer<T>
--- @param buffer integer
--- @param instance T
--- @param index? integer
--- @param count? integer
function PipelineMultiBuffer:clear(buffer, instance, index, count)
	index = index or 1
	local _, maxCount = self.context:getIndexCount(instance)

	index = Common.clamp(index, 1, maxCount)
	count = Common.clamp(count or 1, 0, maxCount - index + 1)

	self.data[buffer]:initialize(index, count)
end

function PipelineMultiBuffer:flush()
	self:_ensureBuffers()

	local count = self.dirtyContext:getDirtyRangeCount()
	for j = 1, count do
		local i, c = self.dirtyContext:getDirtyRangeIndexCount(j)
		if c > 0 then
			for k = 1, self.bufferCount do
				local ni = i
				local nc = c
				local format = self.formats[k]
				if format:getIsPacked() then
					ni = (i - 1) * format:getComponentCount() + 1
					nc = nc * format:getComponentCount()
				end

				self.data[k]:toBuffer(self.buffers[k], ni, nc)
			end
		end
	end

	self.dirtyContext:clear()
end

return PipelineMultiBuffer
