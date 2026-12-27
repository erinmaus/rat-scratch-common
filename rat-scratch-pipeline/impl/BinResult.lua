local Object = require("rat-scratch-common").Object

--- @alias RatScratch.Pipeline.impl.BinResult.ScanChainVariables {
---   chunkWidth: integer,
---   tailWidth: integer,
--- }

--- @class RatScratch.Pipeline.impl.BinResult : RatScratch.Common.BaseObject
--- @field private width? integer
--- @field private height? integer
--- @field private cameraCount? integer
local BinResult = Object()

BinResult.PIXEL_COUNTS_FORMAT = {
	{ location = 0, name = "currentCount", format = "uint32" },
	{ location = 1, name = "offset", format = "uint32" },
}

BinResult.PIXEL_INDEX_FORMAT = {
	{ location = 0, name = "index", format = "uint32" },
}

BinResult.DEFAULT_SCAN_CHAIN_VARIABLES = {
	chunkWidth = 4096,
	tailWidth = 64,
}

--- @return integer
function BinResult:getWidth()
	return self.width
end

--- @return integer
function BinResult:getHeight()
	return self.height
end

--- @return integer
function BinResult:getCameraCount()
	return self.cameraCount
end

return BinResult
