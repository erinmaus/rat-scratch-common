local Text = {}

--- @private
--- @param value string
--- @return string
function Text._camelCaseToSnakeCase(value)
	-- examples:
	-- 'IndexCount' -> 'INDEX_COUNT'
	-- 'XYZFoo' -> 'XYZ_FOO'
	-- 'IORValue' -> 'IOR_VALUE'

	local characters = {}
	for index = 1, #value do
		local character = value:sub(index, index)
		if index > 1 then
			local previousCharacter = value:sub(index - 1, index - 1)
			local nextCharacter = value:sub(index + 1, index + 1)

			local isUppercase = character:match("%u") ~= nil
			local isPreviousLowercaseOrDigit = previousCharacter:match("%l")
					~= nil
				or previousCharacter:match("%d") ~= nil
			local isPreviousUppercase = previousCharacter:match("%u") ~= nil
			local isNextLowercase = nextCharacter ~= ""
				and nextCharacter:match("%l") ~= nil

			if
				isUppercase
				and (
					isPreviousLowercaseOrDigit
					or (isPreviousUppercase and isNextLowercase)
				)
			then
				table.insert(characters, "_")
			end
		end
		table.insert(characters, character)
	end

	return table.concat(characters)
end

function Text.camelCaseToUpperSnakeCase(value)
	return Text._camelCaseToSnakeCase(value):upper()
end

function Text.camelCaseToLowerSnakeCase(value)
	return Text._camelCaseToSnakeCase(value):lower()
end

return Text
