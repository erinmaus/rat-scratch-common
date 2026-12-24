local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert

--- @class RatScratch.Pipeline.MeshletFormat : RatScratch.Common.BaseObject
--- @overload fun(format: RatScratch.Pipeline.PipelineDefinitionMeshletFormat): RatScratch.Pipeline.MeshletFormat
--- @field private triangleCount integer
local MeshletFormat = Object()

MeshletFormat.MIN_TRIANGLE_COUNT = 32
MeshletFormat.TRIANGLE_INDEX_BIT_COUNT = 8
MeshletFormat.MAX_TRIANGLE_COUNT = 2 ^ MeshletFormat.TRIANGLE_INDEX_BIT_COUNT
	- 1

--- @param format RatScratch.Pipeline.PipelineDefinitionMeshletFormat
function MeshletFormat:new(format)
	assert(
		format.triangleCount >= MeshletFormat.MIN_TRIANGLE_COUNT
			and format.triangleCount <= MeshletFormat.MAX_TRIANGLE_COUNT,
		"triangle count must be between [%d, %d] inclusive, got %s",
		MeshletFormat.MIN_TRIANGLE_COUNT,
		MeshletFormat.MAX_TRIANGLE_COUNT,
		format.triangleCount
	)

	self.triangleCount = format.triangleCount
end

--- @return integer
function MeshletFormat:getTriangleCount()
	return self.triangleCount
end

return MeshletFormat
