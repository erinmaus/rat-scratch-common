local Table = require("rat-scratch-common").Table

local environment = {}

--- @param minimum? number
--- @param maximum? number
--- @return string?
local function formatRange(minimum, maximum)
	if minimum and maximum then
		return ("in [%s, %s]"):format(minimum, maximum)
	elseif minimum then
		return (">= %s"):format(minimum)
	elseif maximum then
		return ("<= %s"):format(maximum)
	end

	return nil
end

--- @param name string
--- @param default integer
--- @param minimum? integer
--- @param maximum? integer
--- @return integer
function environment.getInteger(name, default, minimum, maximum)
	local raw = os.getenv(name)
	if not raw or raw == "" then
		return default
	end

	local value = tonumber(raw)
	if not value or value % 1 ~= 0 then
		error(("%s must be an integer, got '%s'"):format(name, raw))
	end

	if (minimum and value < minimum) or (maximum and value > maximum) then
		error(
			("%s must be an integer %s, got '%s'"):format(
				name,
				formatRange(minimum, maximum),
				raw
			)
		)
	end

	return math.floor(value)
end

--- @param name string
--- @param default number
--- @param minimum? number
--- @param maximum? number
--- @return number
function environment.getNumber(name, default, minimum, maximum)
	local raw = os.getenv(name)
	if not raw or raw == "" then
		return default
	end

	local value = tonumber(raw)
	if not value then
		error(("%s must be a number, got '%s'"):format(name, raw))
	end

	if (minimum and value < minimum) or (maximum and value > maximum) then
		error(
			("%s must be a number %s, got '%s'"):format(
				name,
				formatRange(minimum, maximum),
				raw
			)
		)
	end

	return value
end

--- @param name string
--- @param default string
--- @param enum table<string, any> | string[]
--- @return string
function environment.getKey(name, default, enum)
	local raw = os.getenv(name)
	if not raw or raw == "" then
		return default
	end

	local keys
	if enum[1] ~= nil then
		keys = Table.arrayToSet(enum)
	else
		keys = enum
	end

	if not keys[raw] then
		local allowedKeys = {}
		for key in pairs(keys) do
			table.insert(allowedKeys, ("'%s'"):format(key))
		end
		table.sort(allowedKeys)

		error(
			("%s must be one of %s, got '%s'"):format(
				name,
				table.concat(allowedKeys, ", "),
				raw
			)
		)
	end

	return raw
end

return environment
