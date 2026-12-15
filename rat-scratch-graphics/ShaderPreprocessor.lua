local Debug = require("rat-scratch-common").Debug
local Path = require("rat-scratch-common").Path
local etlua = require("lib.etlua")
local Text = require("rat-scratch-common").Text

--- @alias RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies {
---   source: string,
---   dependencies: string[],
--- }

--- @alias RatScratch.Graphics.ShaderPreprocessOptions {
---   warnings?: boolean,
---   errors?: boolean,
---   safe?: boolean,
---   dependencies?: boolean | string[],
---   rootPath?: string | false,
---   rootPaths?: table<string, string> | false,
---   virtualPaths?: table<string, string | RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies> | false,
---   variables?: table,
--- }

local DEFAULT_OPTIONS = {
	warnings = true,
	errors = true,
	safe = true,
	dependencies = false,
	rootPath = false,
	rootPaths = false,
	virtualPaths = false,
	variables = {},
}

--- @alias RatScratch.Graphics.ShaderPreprocessResult {
---   warnings?: string[],
---   errors?: string[],
---   dependencies?: string[],
--- }

--- @alias RatScratch.Graphics.impl.ShaderHoistedOption {
---   value: string,
---   filename: string,
---   currentLine: number,
--- }

--- @alias RatScratch.Graphics.impl.ShaderHoistedOptions {
---   order: string[],
---   keys: table<string, RatScratch.Graphics.impl.ShaderHoistedOption>,
--- }

--- @alias RatScratch.Graphics.impl.ShaderProcessFile {
---   parent?: RatScratch.Graphics.impl.ShaderProcessFile,
---   filename: string,
---   currentLineNumber: number,
--- }

--- @alias RatScratch.Graphics.impl.ShaderProcessState {
---   options: RatScratch.Graphics.ShaderPreprocessOptions,
---   visited: table<string, boolean>,
---   hoistedOptions: RatScratch.Graphics.impl.ShaderHoistedOptions,
---   result: RatScratch.Graphics.ShaderPreprocessResult,
---   dependencies: table<string, boolean>,
---   include: table<string, boolean>,
--- }

--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param parent? RatScratch.Graphics.impl.ShaderProcessFile
--- @param filename string
--- @return RatScratch.Graphics.impl.ShaderProcessFile?
local function beginVisit(state, parent, filename)
	if state.visited[filename] then
		local errorMessage = string.format(
			"%s:%d: recursive import for `%s`",
			parent and parent.filename or "<root>",
			parent and parent.currentLineNumber or 1,
			filename
		)

		if state.options.safe then
			table.insert(state.result.errors, errorMessage)
			return nil
		else
			error(errorMessage)
		end
	end

	state.visited[filename] = true
	return {
		parent = parent,
		filename = filename,
		currentLineNumber = 0,
	}
end

--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param currentFile RatScratch.Graphics.impl.ShaderProcessFile
--- @param dependencies? string[]
local function endVisit(state, currentFile, dependencies)
	Debug.assert(
		state.visited[currentFile.filename] ~= nil,
		"ending visit, but current file not in visit table"
	)

	if dependencies then
		for _, v in ipairs(dependencies) do
			state.dependencies[v] = true
		end
	end

	state.visited[currentFile.filename] = nil
end

local LINE_PATTERN = "([^\r\n]*)[\r\n]?"
local TRIMMED_LINE_PATTERN = "^%s*(.-)%s*$"
local INCLUDE_PATTERN = '^#include "([^"]+)"'
local EMBED_PATTERN = '^#embed "([^"]+)"'
local PRAGMA_OPTION_PATTERN = "^#pragma option%s+([%w_]+)%s*(.*)"
local FUNCTION_OPTION_VALUE_PATTERN = "%((.-)%)"
local PRAGMA_LANGUAGE_PATTERN = "#pragma language%s+([^\n\r]+)"
local TEMPLATE_FILENAME_PATTERN = "%.template%.glsl$"

--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param currentFile RatScratch.Graphics.impl.ShaderProcessFile
--- @return string, string[]
local function readContent(state, currentFile)
	local content, dependencies
	if state.options.virtualPaths then
		local virtualPathType =
			type(state.options.virtualPaths[currentFile.filename])
		if virtualPathType == "table" then
			local p = state.options.virtualPaths[currentFile.filename]
			content = p.source
			dependencies = p.dependencies
		elseif virtualPathType == "string" then
			content = state.options.virtualPaths[currentFile.filename]
			dependencies = {}
		end
	end

	if not (content and dependencies) then
		content = love.filesystem.read(currentFile.filename)
		dependencies = content and { currentFile.filename } or nil
	end

	--- @cast content string?
	if content and dependencies then
		return content, dependencies
	end

	local errorMessage =
		string.format("%s:0: failed to read file", currentFile.filename)
	if state.options.safe then
		table.insert(state.result.errors, errorMessage)
		return string.format('// file "%s" not found', currentFile.filename),
			{ currentFile.filename }
	else
		error(errorMessage)
	end
end

--- @param content string
--- @param filename string
--- @return string
local function wrapIncludeContent(content, filename)
	local includeGuardIdentifier =
		filename:gsub("[^%w_]", "_"):gsub("(__+)", "_")
	local defineGuardBegin = ("#ifndef rat_include_%s\n#define rat_include_%s 1\n"):format(
		includeGuardIdentifier,
		includeGuardIdentifier
	)
	local defineGuardEnd = "#endif"

	return ("%s\n%s\n%s\n"):format(defineGuardBegin, content, defineGuardEnd)
end

local DEFAULT_VARIABLES = {
	comma = function(i, count)
		return i == count and "" or ","
	end,

	format = string.format,

	Text = Text,
}

local function wrapVariables(variables)
	local wrappedVariables = {}
	for k, v in pairs(DEFAULT_VARIABLES) do
		wrappedVariables[k] = v
	end

	return setmetatable(wrappedVariables, { __index = variables })
end

--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param parent? RatScratch.Graphics.impl.ShaderProcessFile
--- @param filename string
--- @param variables? table<string, table | string | number>
--- @param embed boolean
--- @return string
local function process(state, parent, filename, variables, embed)
	local currentFile = beginVisit(state, parent, filename)
	if not currentFile then
		return string.format('// file "%s" is recursively included', filename)
	elseif state.include[filename] and not embed then
		endVisit(state, currentFile)
		return string.format('// file "%s" is included previously', filename)
	end

	local content, dependencies = readContent(state, currentFile)
	if filename:match(TEMPLATE_FILENAME_PATTERN) then
		local template, result = etlua.compile(content)
		if not template then
			local errorMessage = string.format(
				"%s:%d: could not parse template `%s`: %s",
				filename or "<root>",
				currentFile.currentLineNumber or 1,
				filename,
				result
			)

			if state.options.safe then
				table.insert(state.result.errors, errorMessage)
			else
				error(errorMessage)
			end

			endVisit(state, currentFile)
			return string.format(
				'// file "%s" is invalid template: %s',
				filename,
				result
			)
		end

		local s, r = pcall(template, wrapVariables(variables))
		if not s then
			local errorMessage = string.format(
				"%s:%d: could not process template `%s`: %s",
				filename or "<root>",
				currentFile.currentLineNumber or 1,
				filename,
				r
			)

			if state.options.safe then
				table.insert(state.result.errors, errorMessage)
			else
				error(errorMessage)
			end

			endVisit(state, currentFile)
			return string.format(
				'// file "%s" is invalid template: %s',
				filename,
				result
			)
		else
			content = r
		end
	end

	local lines = {}
	for line in content:gmatch(LINE_PATTERN) do
		local trimmedLine = line:gsub(TRIMMED_LINE_PATTERN, "%1")

		for line in trimmedLine:gmatch(LINE_PATTERN) do
			local trimmedLine = line:gsub(TRIMMED_LINE_PATTERN, "%1")
			currentFile.currentLineNumber = currentFile.currentLineNumber + 1

			local includeFilename = trimmedLine:match(INCLUDE_PATTERN)
			local embedFilename = trimmedLine:match(EMBED_PATTERN)
			local optionName, optionValue =
				trimmedLine:match(PRAGMA_OPTION_PATTERN)

			if includeFilename or embedFilename then
				local childFilename = includeFilename or embedFilename

				local resolvedPath = Path.resolve(
					filename,
					childFilename,
					state.options.rootPath,
					state.options.rootPaths
				)

				table.insert(lines, string.format("// %s", line))
				local includedContent = process(
					state,
					currentFile,
					resolvedPath,
					variables,
					not not embedFilename
				)
				local wrappedIncludeContent = includeFilename
						and wrapIncludeContent(includedContent, resolvedPath)
					or includedContent

				table.insert(lines, wrappedIncludeContent)
				table.insert(lines, string.format('// end "%s"', childFilename))

				state.include[resolvedPath] = true
			elseif optionName and optionValue then
				if state.hoistedOptions.keys[optionName] then
					if state.options.warnings then
						table.insert(
							state.result.warnings,
							string.format(
								"%s:%d: duplicate option '%s'; ignoring",
								filename,
								currentFile.currentLineNumber,
								optionName
							)
						)
					end
				else
					table.insert(state.hoistedOptions.order, optionName)
				end

				state.hoistedOptions.keys[optionName] = {
					value = optionValue,
					filename = filename,
					currentLine = currentFile.currentLineNumber,
				}

				table.insert(lines, string.format("// %s", line))
			else
				table.insert(lines, line)
			end
		end
	end

	endVisit(state, currentFile, dependencies)

	return table.concat(lines, "\n")
end

--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param lines string[]
local function tryHoistOptions(state, lines)
	local hoistedOptionsOrder = state.hoistedOptions.order
	local hoistedOptionsKeys = state.hoistedOptions.keys

	for _, name in ipairs(hoistedOptionsOrder) do
		local data = hoistedOptionsKeys[name]
		local trimmedValue = data.value:gsub(TRIMMED_LINE_PATTERN, "%1")

		if trimmedValue == "" then
			table.insert(lines, string.format("#define %s", name))
		elseif trimmedValue:match(FUNCTION_OPTION_VALUE_PATTERN) then
			table.insert(
				lines,
				string.format("#define %s%s", name, trimmedValue)
			)
		else
			table.insert(
				lines,
				string.format("#define %s %s", name, trimmedValue)
			)
		end
	end
end

--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param content string
--- @param lines string[]
local function tryHoistLanguagePragma(state, content, lines)
	local language = content:match(PRAGMA_LANGUAGE_PATTERN)

	if language then
		table.insert(lines, 1, string.format("#pragma language %s", language))
		return content:gsub(PRAGMA_LANGUAGE_PATTERN, "")
	end

	return content
end

local ShaderPreprocessor = {}

--- @param filename string
--- @param options? RatScratch.Graphics.ShaderPreprocessOptions
--- @return string
--- @return RatScratch.Graphics.ShaderPreprocessResult?
function ShaderPreprocessor.preprocess(filename, options)
	options = options or {}

	--- @type RatScratch.Graphics.ShaderPreprocessOptions
	local mergedOptions = {}
	for optionKey, defaultOptionValue in pairs(DEFAULT_OPTIONS) do
		if options[optionKey] == nil then
			mergedOptions[optionKey] = defaultOptionValue
		else
			mergedOptions[optionKey] = options[optionKey]
		end
	end

	local hasResult = mergedOptions.safe
		or mergedOptions.warnings
		or mergedOptions.dependencies
	local result = hasResult
			and {
				warnings = mergedOptions.warnings and {} or nil,
				errors = mergedOptions.errors and {} or nil,
				dependencies = mergedOptions.dependencies and {} or nil,
			}
		or nil

	local hoistedOptions = { keys = {}, order = {} }
	local visited = {}

	local dependencies = {}
	if type(options.dependencies) == "table" then
		--- @diagnostic disable-next-line: param-type-mismatch
		for _, v in ipairs(options.dependencies) do
			dependencies[v] = true
		end
	end

	local processedState = {
		hoistedOptions = hoistedOptions,
		visited = visited,
		options = mergedOptions,
		result = result,
		dependencies = dependencies,
		include = {},
	}

	local absoluteFilename = Path.resolve(
		"",
		filename,
		mergedOptions.rootPath,
		mergedOptions.rootPaths
	)
	local processedContent =
		process(processedState, nil, absoluteFilename, mergedOptions.variables)

	local finalOutput = {}
	tryHoistOptions(processedState, finalOutput)
	processedContent =
		tryHoistLanguagePragma(processedState, processedContent, finalOutput)
	table.insert(finalOutput, processedContent)

	if result and mergedOptions.dependencies then
		for filename in pairs(dependencies) do
			table.insert(result.dependencies, filename)
		end

		table.sort(result.dependencies)
	end

	return table.concat(finalOutput, "\n"), result
end

--- @param result? RatScratch.Graphics.ShaderPreprocessResult
--- @param shader? string
--- @param strict? boolean
--- @return string?
function ShaderPreprocessor.validateResult(shader, result, strict)
	if strict == nil then
		strict = true
	end

	if not result then
		return nil
	end

	if not (#result.warnings > 0 and strict) and #result.errors == 0 then
		return nil
	end

	local combinedMessage = {}
	if #result.warnings > 0 and strict then
		for _, warning in ipairs(result.warnings) do
			table.insert(combinedMessage, string.format("warning: %s", warning))
		end
	end

	if #result.errors > 0 then
		for _, e in ipairs(result.errors) do
			table.insert(combinedMessage, string.format("error: %s", e))
		end
	end

	if shader and shader ~= "" then
		table.insert(
			combinedMessage,
			string.format("shader source: %s", shader)
		)
	else
		table.insert(combinedMessage, "no shader source")
	end

	return table.concat(combinedMessage, "\n")
end

local function _prependLineNumber(source)
	local line = 0
	return source:gsub("([^\r\n]*)\r?\n?", function(value)
		local lineNumber = value:match("^%s*#line%s+(%d+)")
		line = lineNumber and tonumber(lineNumber) or line

		local result = ("/* line %d */ %s\n"):format(line, value)
		line = (lineNumber and tonumber(lineNumber) or line) + 1
		return result
	end)
end

--- @param filename string
--- @param options? RatScratch.Graphics.ShaderPreprocessOptions
--- @return love.Shader
function ShaderPreprocessor.newComputeShader(filename, options)
	local source, result = ShaderPreprocessor.preprocess(filename, options)
	local message = ShaderPreprocessor.validateResult(source, result)
	if message then
		error(message)
	end

	local success, shader = pcall(love.graphics.newComputeShader, source)
	if not success then
		Debug.assert(false, "%s\n%s", shader, _prependLineNumber(source))
	end

	return shader
end

--- @param pixelFilename string
--- @param vertexFilename? string
--- @param options? RatScratch.Graphics.ShaderPreprocessOptions
--- @return love.Shader
function ShaderPreprocessor.newShader(pixelFilename, vertexFilename, options)
	Debug.assert(
		pixelFilename,
		"expected shader filename or vertex/pixel shader filenames"
	)

	local pixelSource
	do
		local s, r = ShaderPreprocessor.preprocess(pixelFilename, options)
		local m = ShaderPreprocessor.validateResult(s, r)
		if m then
			error(m)
		end

		pixelSource = s
	end

	local vertexSource
	if vertexFilename then
		local s, r = ShaderPreprocessor.preprocess(vertexFilename, options)
		local m = ShaderPreprocessor.validateResult(s, r)
		if m then
			error(m)
		end

		vertexSource = s
	end

	local success, result
	if vertexSource and pixelSource then
		success, result = pcall(
			love.graphics.newShader,
			pixelSource,
			vertexSource,
			{ write = true }
		)
	else
		success, result =
			pcall(love.graphics.newShader, pixelSource, { write = true })
	end

	if not success then
		if pixelSource and vertexSource then
			error(
				("could not compile shader: %s\npixel shader source:\n%s\nfragment shader source:\n%s"):format(
					result,
					pixelSource,
					vertexSource
				)
			)
		else
			error(
				("could not compile shader: %s\nshader source:\n%s"):format(
					result,
					pixelSource
				)
			)
		end
	end

	return result
end

return ShaderPreprocessor
