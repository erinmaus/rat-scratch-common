local Text = {}

--- @param left string
--- @param right string
--- @return RatScratch.Common.Search.CompareResult
function Text.compare(left, right)
	if left == right then
		return 0
	end

	return left < right and -1 or 1
end

--- @private
--- @param value string
--- @return string
function Text._camelCaseToSnakeCase(value)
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

--- @param value string
--- @param substring string
--- @return boolean
function Text.startsWith(value, substring)
	if #substring > #value then
		return false
	end

	for index = 1, #substring do
		local valueByte = value:byte(index)
		local substringByte = substring:byte(index)

		if valueByte ~= substringByte then
			return false
		end
	end

	return true
end

return Text
