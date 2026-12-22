local bit = require("bit")
local Vector3 = require("rat-scratch-math").Vector3
local Common = require("rat-scratch-math").Common
local assert = require("rat-scratch-common").Debug.assert

local Pack = {}

--- @param x number
--- @param y number
--- @param z number
--- @param w number
--- @return integer
function Pack.packUnorm4x8(x, y, z, w)
	x = Common.round(Common.clamp(x, 0, 1) * 255)
	y = Common.round(Common.clamp(y, 0, 1) * 255)
	z = Common.round(Common.clamp(z, 0, 1) * 255)
	w = Common.round(Common.clamp(w, 0, 1) * 255)

	local result =
		bit.bor(x, bit.lshift(y, 8), bit.lshift(z, 16), bit.lshift(w, 24))
	if result < 0 then
		result = 0xFFFFFFFF - (math.abs(result) - 1)
	end

	return result
end

--- @param value integer
--- @return number, number, number, number
function Pack.unpackUnorm4x8(value)
	local x = bit.band(value, 0xFF) / 255
	local y = bit.band(bit.rshift(value, 8), 0xFF) / 255
	local z = bit.band(bit.rshift(value, 16), 0xFF) / 255
	local w = bit.band(bit.rshift(value, 24), 0xFF) / 255

	return x, y, z, w
end

do
	local ONE = Vector3(1)
	local TWO = Vector3(2)
	local normal = Vector3()
	local result = Vector3()
	local EPSILON = Vector3(Common.EPSILON)
	local step = Vector3()

	--- @param x number
	--- @param y number
	--- @param z number
	--- @return number, number, number
	function Pack.clampNormal(x, y, z)
		local n = normal:from(x, y, z)
		local r = result

		n:add(ONE, r):divide(TWO, r)
		r:product(r:step(EPSILON, step), r)

		r:product(TWO, r):subtract(ONE, r)
		r:normalize(r)

		return r:get()
	end
end

do
	local scaledNormal = Vector3()
	function Pack.encodeNormal(x, y, z)
		local n = scaledNormal
			:from(x, y, z)
			:scale(1 / (math.abs(x) + math.abs(y) + math.abs(z)))

		local nx, ny = n.x, n.y
		if n.z < 0 then
			local sx, sy = Common.sign(nx), Common.sign(ny)
			nx, ny = (1 - math.abs(ny)) * sx, (1 - math.abs(nx)) * sy
		end

		nx = nx * 0.5 + 0.5
		ny = ny * 0.5 + 0.5

		return nx, ny
	end
end

do
	local packedNormal = Vector3()
	function Pack.decodeNormal(x, y)
		local fx = x * 2 - 1
		local fy = y * 2 - 1

		local n = packedNormal:from(fx, fy, 1 - math.abs(fx) - math.abs(fy))

		local t = Common.saturate(-n.z)

		local tx, ty = t, t
		if fx >= 0 then
			tx = -t
		end

		if fy >= 0 then
			ty = -t
		end

		n.x = n.x + tx
		n.y = n.y + ty

		return n:normalize(n):get()
	end
end

--- @param x number
--- @param y number
--- @param z number
--- @return number, number
function Pack.packNormal2(x, y, z)
	return Pack.encodeNormal(Pack.clampNormal(x, y, z))
end

--- @param x number
--- @param y number
--- @return number, number, number
function Pack.unpackNormal2(x, y)
	return Pack.decodeNormal(x, y)
end

--- @param x number
--- @param y number
--- @param z number
--- @param w number
--- @return number, number, number
function Pack.packTangent3(x, y, z, w)
	local x, y = Pack.encodeNormal(Pack.clampNormal(x, y, z))
	return x, y, w
end

--- @param x number
--- @param y number
--- @param z number
--- @return number, number, number, number
function Pack.unpackTangent3(x, y, z)
	local tx, ty, tz = Pack.decodeNormal(x, y)
	return tx, ty, tz, z
end

--- @param x integer
--- @param y integer
--- @param z integer
--- @param w integer
--- @return integer, integer
function Pack.packBoneIndices2(x, y, z, w)
	local bx = bit.bor(bit.band(x, 0xFFFF), bit.lshift(bit.band(y, 0xFFFF), 16))
	local by = bit.bor(bit.band(z, 0xFFFF), bit.lshift(bit.band(w, 0xFFFF), 16))

	return bx, by
end

--- @param x integer
--- @param y integer
--- @return integer, integer, integer, integer
function Pack.unpackBoneIndices2(x, y)
	local bx = bit.band(x, 0xFFFF)
	local by = bit.band(bit.lshift(x, 16), 16)
	local bz = bit.band(y, 0xFFFF)
	local bw = bit.band(bit.lshift(y, 16), 16)

	return bx, by, bz, bw
end

--- @param x number
--- @param y number
--- @param z number
--- @return integer
function Pack.packHalfNormal2(x, y, z)
	assert(false, "not-yet-implemented")
end

--- @param value integer
--- @return number, number, number
function Pack.unpackHalfNormal2(value)
	assert(false, "not-yet-implemented")
end

--- @param x number
--- @param y number
--- @return integer
function Pack.packHalf2x16(x, y)
	assert(false, "not-yet-implemented")
end

--- @param value integer
--- @return number, number
function Pack.unpackHalf2x16(value)
	assert(false, "not-yet-implemented")
end

--- @param x number
--- @param y number
--- @param z number
--- @return integer, integer
function Pack.packHDRColor(x, y, z)
	assert(false, "not-yet-implemented")
end

--- @param x integer
--- @param y integer
--- @return number, number, number
function Pack.unpackHDRColor(x, y)
	assert(false, "not-yet-implemented")
end

--- @private
Pack._TRANSFORM_INPUT_COMPONENT_COUNT = {
	[Pack.packUnorm4x8] = 4,
	[Pack.unpackUnorm4x8] = 1,
	[Pack.packNormal2] = 3,
	[Pack.unpackNormal2] = 2,
	[Pack.packHalfNormal2] = 3,
	[Pack.unpackHalfNormal2] = 1,
	[Pack.packHalf2x16] = 2,
	[Pack.unpackHalf2x16] = 1,
	[Pack.packHDRColor] = 3,
	[Pack.unpackHDRColor] = 2,
	[Pack.packTangent3] = 4,
	[Pack.unpackTangent3] = 3,
	[Pack.packBoneIndices2] = 4,
	[Pack.unpackBoneIndices2] = 2,
}

--- @private
Pack._TRANSFORM_OUTPUT_COMPONENT_COUNT = {
	[Pack.packUnorm4x8] = 1,
	[Pack.unpackUnorm4x8] = 4,
	[Pack.packNormal2] = 2,
	[Pack.unpackNormal2] = 3,
	[Pack.packHalfNormal2] = 1,
	[Pack.unpackHalfNormal2] = 3,
	[Pack.packHalf2x16] = 1,
	[Pack.unpackHalf2x16] = 2,
	[Pack.packHDRColor] = 2,
	[Pack.unpackHDRColor] = 3,
	[Pack.packTangent3] = 3,
	[Pack.unpackTangent3] = 4,
	[Pack.packBoneIndices2] = 2,
	[Pack.unpackBoneIndices2] = 4,
}

--- @param transform (string | fun())
--- @return integer
function Pack.getInputComponentCount(transform)
	transform = Pack[transform] or transform

	local count = Pack._TRANSFORM_INPUT_COMPONENT_COUNT[transform]
	assert(count, "unknown pack transform '%s'", tostring(transform))

	return count
end

--- @param transform (string | fun())
--- @return integer
function Pack.getOutputComponentCount(transform)
	transform = Pack[transform] or transform

	local count = Pack._TRANSFORM_OUTPUT_COMPONENT_COUNT[transform]
	assert(count, "unknown pack transform '%s'", tostring(transform))

	return count
end

--- @private
Pack._TRANSFORM_OUTPUT_FORMATS = {
	[Pack.packUnorm4x8] = "uint32",
	[Pack.unpackUnorm4x8] = "floatvec4",
	[Pack.packNormal2] = "floatvec2",
	[Pack.unpackNormal2] = "floatvec3",
	[Pack.packHalfNormal2] = "uint32",
	[Pack.unpackHalfNormal2] = "floatvec3",
	[Pack.packHalf2x16] = "uint32",
	[Pack.unpackHalf2x16] = "floatvec2",
	[Pack.packHDRColor] = "uint32vec2",
	[Pack.unpackHDRColor] = "floatvec3",
	[Pack.packTangent3] = "floatvec3",
	[Pack.unpackTangent3] = "floatvec4",
	[Pack.packBoneIndices2] = "uint32vec2",
	[Pack.unpackBoneIndices2] = "uint32vec4",
}

--- @param transform (string | fun())
--- @return string
function Pack.getOutputFormat(transform)
	transform = Pack[transform] or transform

	local outputFormat = Pack._TRANSFORM_OUTPUT_FORMATS[transform]
	assert(outputFormat, "unknown pack transform '%s'", tostring(transform))

	return outputFormat
end

return Pack
