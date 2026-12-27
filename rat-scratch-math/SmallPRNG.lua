local bit = require("bit")

--- @class RatScratch.Math.SmallPRNG
--- @field public a integer
--- @field public b integer
--- @field public c integer
--- @field public d integer
local SmallPRNG = {}

--- @param seed? integer
function SmallPRNG.new(seed)
	seed = seed or os.time()

	local prng = {
		a = 0xF1EA5EED,
		b = seed,
		c = seed,
		d = seed,
	}

	for _ = 1, 20 do
		SmallPRNG.advance(prng)
	end

	return prng
end

local MAX_INT = 0xFFFFFFFF

local function uint(value)
	value = bit.band(value, MAX_INT)
	if value < 0 then
		value = value + MAX_INT + 1
	end

	return value
end

--- @param prng RatScratch.Math.SmallPRNG
--- @return integer
function SmallPRNG.advance(prng)
	local e = uint(prng.a - bit.rol(prng.b, 27))
	prng.a = uint(bit.bxor(prng.b, bit.rol(prng.c, 17)))
	prng.b = uint(prng.c + prng.d)
	prng.c = uint(prng.d + e)
	prng.d = uint(e + prng.a)

	return prng.d
end

--- @param value integer
--- @param min integer
--- @param max integer
--- @return integer
local function roll(value, min, max)
	-- inclusive roll between max, min
	return value % (max - min + 1) + min
end

--- @param prng RatScratch.Math.SmallPRNG
--- @param a integer
--- @param b integer
--- @return integer
--- @overload fun(prng: RatScratch.Math.SmallPRNG, a: integer): integer
--- @overload fun(prng: RatScratch.Math.SmallPRNG): integer
function SmallPRNG.randomInteger(prng, a, b)
	local value = SmallPRNG.advance(prng)

	if a and b then
		local min = math.min(a, b)
		local max = math.max(a, b)
		value = roll(value, min, max)
	elseif a then
		assert(a >= 1)
		value = roll(value, 1, a)
	end

	return value
end

--- @param prng RatScratch.Math.SmallPRNG
--- @param a number
--- @param b number
--- @return number
--- @overload fun(prng: RatScratch.Math.SmallPRNG, a: number): integer
--- @overload fun(prng: RatScratch.Math.SmallPRNG): integer
function SmallPRNG.randomNumber(prng, a, b)
	local value = SmallPRNG.advance(prng) / (MAX_INT + 1)

	if a and b then
		local min = math.min(a, b)
		local max = math.max(a, b)
		value = (max - min) * value + min
	elseif a then
		value = a * value
	end

	return value
end

return SmallPRNG
