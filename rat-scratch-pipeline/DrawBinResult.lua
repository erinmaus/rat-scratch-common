local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local IndirectDraw = require("rat-scratch-pipeline.IndirectDraw")

--- @class RatScratch.Pipeline.DrawBinResult : RatScratch.Common.BaseObject
--- @field private commandsBuffer love.GraphicsBuffer
--- @field private commands number[]
--- @field private materialCount integer
--- @field private triangleCount integer
--- @overload fun(): RatScratch.Pipeline.DrawBinResult
local DrawBinResult = Object()

--- @param materialCount integer
--- @param triangleCount integer
function DrawBinResult:reserve(materialCount, triangleCount)
	assert(
		materialCount >= 1,
		"material count must be >= 1, got %d",
		materialCount
	)
	assert(
		triangleCount >= 0,
		"triangle count must be >= 0, got %d",
		triangleCount
	)

	if
		self.commandsBuffer
		and self.materialCount == materialCount
		and self.triangleCount == triangleCount
	then
		return
	end

	self.materialCount = materialCount
	self.triangleCount = triangleCount

	if
		not self.commandsBuffer
		or self.commandsBuffer:getElementCount() < materialCount
	then
		self.commandsBuffer = love.graphics.newBuffer(
			IndirectDraw.INDIRECT_DRAW_FORMAT,
			materialCount,
			{ shaderstorage = true, indirectarguments = true }
		)
	end

	local commandComponentCount =
		IndirectDraw.INDIRECT_DRAW_FORMAT_INSTANCE:getComponentCount()
	local vertexCount = triangleCount * 3

	self.commands = {}

	for index = 1, materialCount do
		local offset = (index - 1) * commandComponentCount

		BufferFormat.setValue(
			IndirectDraw.INDIRECT_DRAW_FORMAT,
			self.commands,
			"vertexCount",
			offset,
			vertexCount
		)
		BufferFormat.setValue(
			IndirectDraw.INDIRECT_DRAW_FORMAT,
			self.commands,
			"instanceCount",
			offset,
			0
		)
		BufferFormat.setValue(
			IndirectDraw.INDIRECT_DRAW_FORMAT,
			self.commands,
			"firstVertex",
			offset,
			0
		)
		BufferFormat.setValue(
			IndirectDraw.INDIRECT_DRAW_FORMAT,
			self.commands,
			"firstInstance",
			offset,
			0
		)
	end

	self.commandsBuffer:setArrayData(self.commands)
end

function DrawBinResult:clear()
	self.commandsBuffer:setArrayData(self.commands)
end

--- @return love.GraphicsBuffer
function DrawBinResult:getCommandsBuffer()
	return self.commandsBuffer
end

--- @return integer
function DrawBinResult:getMaterialCount()
	return self.materialCount
end

return DrawBinResult
