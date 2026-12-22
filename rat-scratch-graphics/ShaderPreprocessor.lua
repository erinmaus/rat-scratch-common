local Debug = require("rat-scratch-common").Debug
local Path = require("rat-scratch-common").Path
local BufferFormat = require("rat-scratch-graphics.Graphics3D.BufferFormat")
local Pack = require("rat-scratch-graphics.Pack")
local PixelFormat = require("rat-scratch-graphics.PixelFormat")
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
---   map?: boolean,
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
	map = true,
}

--- @alias RatScratch.Graphics.ShaderPreprocessResult {
---   warnings?: string[],
---   errors?: string[],
---   dependencies?: string[],
--- }

--- @alias RatScratch.Graphics.impl.ShaderHoistedOption {
---   value: string,
---   filename: string,
---   currentLineNumber: number,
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

local ShaderPreprocessor = {}

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param parent? RatScratch.Graphics.impl.ShaderProcessFile
--- @param filename string
--- @return RatScratch.Graphics.impl.ShaderProcessFile?
function ShaderPreprocessor._beginVisit(state, parent, filename)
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

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param currentFile RatScratch.Graphics.impl.ShaderProcessFile
--- @param dependencies? string[]
function ShaderPreprocessor._endVisit(state, currentFile, dependencies)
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

local MARKER_PREFIX = "//rat:"
local MARKER_PATTERN = " ?//rat:(.+):(%d+)$"
local MARKER_TOKEN_PATTERN = " ?//rat:([%w_%-%.@/:]-):(%d+)"
local LINE_DIRECTIVE_PATTERN = "^#line%s+%d+"

local TRANSFORMED_LINE_PATTERN = "^Line (%d+): "
local RAW_NUMBER_PAREN_PATTERN = "0%((%d+)%)"
local RAW_NUMBER_COLUMN_PATTERN = "0:(%d+)%((%d+)%)"
local RAW_NUMBER_COLON_PATTERN = "0:(%d+):"
local STAGE_COMPILE_PATTERN = "Cannot compile (%a+) shader"
local STAGE_VALIDATE_PATTERN = "Error validating (%a+) shader"
local STAGE_PARSE_PATTERN = "Error parsing (%a+) shader"
local REFERENCE_PATTERN = "%([^%s:%)]*[^%s:%)%d][^%s:%)]*:%d+%)"

--- @private
--- @param text string
--- @return string
function ShaderPreprocessor._mangleMarkerPrefix(text)
	return (text:gsub(MARKER_PREFIX, "// rat:"))
end

--- @private
--- @param text string
--- @return string
function ShaderPreprocessor._stripPossibleSourceMapComments(text)
	if not text:find(MARKER_PREFIX, 1, true) then
		return text
	end

	local pieces = {}
	local position = 1

	while position <= #text do
		local tokenStart, tokenEnd = text:find(MARKER_TOKEN_PATTERN, position)

		if not tokenStart then
			break
		end

		if text:find("[^ \t]", tokenEnd + 1) then
			table.insert(pieces, text:sub(position, tokenStart - 1))
		else
			table.insert(pieces, text:sub(position, tokenEnd))
		end

		position = tokenEnd + 1
	end

	if position <= #text then
		table.insert(pieces, text:sub(position))
	end

	return table.concat(pieces)
end

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param text string
--- @param filename string
--- @param lineNumber number
--- @return string
function ShaderPreprocessor._annotate(state, text, filename, lineNumber)
	if not state.options.map then
		return text
	end

	if text == "" then
		return text
	end

	text = ShaderPreprocessor._stripPossibleSourceMapComments(text)

	if text:match(MARKER_PATTERN) then
		return text
	end

	return ("%s %s%s:%d"):format(
		ShaderPreprocessor._mangleMarkerPrefix(text),
		MARKER_PREFIX,
		filename,
		lineNumber
	)
end

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param currentFile RatScratch.Graphics.impl.ShaderProcessFile
--- @return string, string[]
function ShaderPreprocessor._readContent(state, currentFile)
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

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param content string
--- @param filename string
--- @return string
function ShaderPreprocessor._wrapIncludeContent(state, content, filename)
	local includeGuardIdentifier =
		filename:gsub("[^%w_]", "_"):gsub("(__+)", "_")
	local defineGuardBegin = ("#ifndef rat_include_%s\n#define rat_include_%s 1\n"):format(
		includeGuardIdentifier,
		includeGuardIdentifier
	)
	local defineGuardEnd =
		ShaderPreprocessor._annotate(state, "#endif", filename, 0)

	local annotatedGuardLines = {}
	for guardLine in defineGuardBegin:gmatch("[^\r\n]+") do
		table.insert(
			annotatedGuardLines,
			ShaderPreprocessor._annotate(state, guardLine, filename, 0)
		)
	end

	return ("%s\n%s\n%s\n"):format(
		table.concat(annotatedGuardLines, "\n") .. "\n",
		content,
		defineGuardEnd
	)
end

local DEFAULT_VARIABLES = {
	comma = function(i, count)
		return i == count and "" or ","
	end,

	format = string.format,

	Text = Text,

	BufferFormat = BufferFormat,
	Pack = Pack,
	PixelFormat = PixelFormat,
}

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param parent? RatScratch.Graphics.impl.ShaderProcessFile
--- @param filename string
--- @param variables? table
--- @param embed? boolean
--- @return string
function ShaderPreprocessor._process(state, parent, filename, variables, embed)
	local currentFile = ShaderPreprocessor._beginVisit(state, parent, filename)
	if not currentFile then
		return ShaderPreprocessor._annotate(
			state,
			string.format('// file "%s" is recursively included', filename),
			filename,
			0
		)
	elseif state.include[filename] and not embed then
		ShaderPreprocessor._endVisit(state, currentFile)
		return ShaderPreprocessor._annotate(
			state,
			string.format('// file "%s" is included previously', filename),
			filename,
			0
		)
	end

	local content, dependencies =
		ShaderPreprocessor._readContent(state, currentFile)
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

			ShaderPreprocessor._endVisit(state, currentFile)
			return string.format(
				'// file "%s" is invalid template: %s',
				filename,
				result
			)
		end

		local s, r = pcall(
			template,
			ShaderPreprocessor._wrapVariables(state, currentFile, variables)
		)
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

			ShaderPreprocessor._endVisit(state, currentFile)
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
	local linePosition = 1
	while linePosition <= #content do
		local newlinePosition = content:find("[\r\n]", linePosition)
		local lineEnd = (newlinePosition or #content + 1) - 1
		local line = content:sub(linePosition, lineEnd)
		linePosition = lineEnd + 1

		if newlinePosition then
			if content:sub(newlinePosition, newlinePosition + 1) == "\r\n" then
				linePosition = newlinePosition + 2
			else
				linePosition = newlinePosition + 1
			end
		end

		local trimmedLine = line:gsub(TRIMMED_LINE_PATTERN, "%1")
		currentFile.currentLineNumber = currentFile.currentLineNumber + 1

		local includeFilename = trimmedLine:match(INCLUDE_PATTERN)
		local embedFilename = trimmedLine:match(EMBED_PATTERN)
		local optionName, optionValue = trimmedLine:match(PRAGMA_OPTION_PATTERN)

		if includeFilename or embedFilename then
			local childFilename = includeFilename or embedFilename

			local resolvedPath = Path.resolve(
				filename,
				childFilename,
				state.options.rootPath,
				state.options.rootPaths
			)

			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format("// %s", line),
					currentFile.filename,
					currentFile.currentLineNumber
				)
			)
			local includedContent = ShaderPreprocessor._process(
				state,
				currentFile,
				resolvedPath,
				variables,
				not not embedFilename
			)
			local wrappedIncludeContent = includeFilename
					and ShaderPreprocessor._wrapIncludeContent(
						state,
						includedContent,
						resolvedPath
					)
				or includedContent

			table.insert(lines, wrappedIncludeContent)
			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format('// end "%s"', childFilename),
					currentFile.filename,
					currentFile.currentLineNumber
				)
			)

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
				currentLineNumber = currentFile.currentLineNumber,
			}

			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format("// %s", line),
					currentFile.filename,
					currentFile.currentLineNumber
				)
			)
		elseif trimmedLine:match(LINE_DIRECTIVE_PATTERN) then
			if state.options.warnings then
				table.insert(
					state.result.warnings,
					string.format(
						"%s:%d: ignoring '#line' directive; source map requires physical line numbering",
						filename,
						currentFile.currentLineNumber
					)
				)
			end

			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format("// %s", line),
					currentFile.filename,
					currentFile.currentLineNumber
				)
			)
		else
			if trimmedLine:sub(-1) == "\\" then
				table.insert(lines, trimmedLine)
			else
				table.insert(
					lines,
					ShaderPreprocessor._annotate(
						state,
						trimmedLine,
						currentFile.filename,
						currentFile.currentLineNumber
					)
				)
			end
		end
	end

	if content:match("[\r\n]$") then
		table.insert(lines, "")
	end

	ShaderPreprocessor._endVisit(state, currentFile, dependencies)

	return table.concat(lines, "\n")
end

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param currentFile RatScratch.Graphics.impl.ShaderProcessFile
--- @param variables? table
--- @return table
function ShaderPreprocessor._wrapVariables(state, currentFile, variables)
	variables = variables or {}

	local wrappedVariables = {}
	for key, value in pairs(DEFAULT_VARIABLES) do
		wrappedVariables[key] = value
	end

	--- @param childFilename string
	--- @param childVariables? table
	--- @return string
	function wrappedVariables.include(childFilename, childVariables)
		local resolvedPath = Path.resolve(
			currentFile.filename,
			childFilename,
			state.options.rootPath,
			state.options.rootPaths
		)

		local childRunVariables = variables
		if childVariables then
			childRunVariables = {}
			for key, value in pairs(variables) do
				childRunVariables[key] = value
			end
			for key, value in pairs(childVariables) do
				childRunVariables[key] = value
			end
		end

		local includedContent = ShaderPreprocessor._process(
			state,
			currentFile,
			resolvedPath,
			childRunVariables,
			true
		)

		state.include[resolvedPath] = true

		return includedContent
	end

	--- @param overrides table
	--- @return table
	function wrappedVariables.variables(overrides)
		local mergedVariables = {}
		for key, value in pairs(variables) do
			mergedVariables[key] = value
		end
		for key, value in pairs(overrides) do
			mergedVariables[key] = value
		end

		return mergedVariables
	end

	return setmetatable(wrappedVariables, { __index = variables })
end

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param lines string[]
function ShaderPreprocessor._tryHoistOptions(state, lines)
	local hoistedOptionsOrder = state.hoistedOptions.order
	local hoistedOptionsKeys = state.hoistedOptions.keys

	for _, name in ipairs(hoistedOptionsOrder) do
		local data = hoistedOptionsKeys[name]
		local trimmedValue = data.value:gsub(TRIMMED_LINE_PATTERN, "%1")

		if trimmedValue == "" then
			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format("#define %s", name),
					data.filename,
					data.currentLineNumber
				)
			)
		elseif trimmedValue:match(FUNCTION_OPTION_VALUE_PATTERN) then
			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format("#define %s%s", name, trimmedValue),
					data.filename,
					data.currentLineNumber
				)
			)
		else
			table.insert(
				lines,
				ShaderPreprocessor._annotate(
					state,
					string.format("#define %s %s", name, trimmedValue),
					data.filename,
					data.currentLineNumber
				)
			)
		end
	end
end

--- @private
--- @param state RatScratch.Graphics.impl.ShaderProcessState
--- @param content string
--- @param lines string[]
function ShaderPreprocessor._tryHoistLanguagePragma(state, content, lines)
	local language = content:match(PRAGMA_LANGUAGE_PATTERN)

	if language then
		language = language:match("^(.-)" .. MARKER_PATTERN) or language
		table.insert(lines, 1, string.format("#pragma language %s", language))
		return (
			content:gsub(
				"()(" .. PRAGMA_LANGUAGE_PATTERN .. ")(\r?\n?)",
				function(position, _, matched, terminator)
					if
						position == 1
						or content
							:sub(position - 1, position - 1)
							:match("[\r\n]")
					then
						return ""
					end

					local markerDisplay, markerLine =
						matched:match(MARKER_PATTERN)
					if markerDisplay then
						return (" //rat:%s:%s%s"):format(
							markerDisplay,
							markerLine,
							terminator
						)
					end

					return terminator
				end
			)
		)
	end

	return content
end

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
	local processedContent = ShaderPreprocessor._process(
		processedState,
		nil,
		absoluteFilename,
		mergedOptions.variables
	)

	local finalOutput = {}
	ShaderPreprocessor._tryHoistOptions(processedState, finalOutput)
	processedContent = ShaderPreprocessor._tryHoistLanguagePragma(
		processedState,
		processedContent,
		finalOutput
	)
	table.insert(finalOutput, processedContent)

	if result and mergedOptions.dependencies then
		for filename in pairs(dependencies) do
			table.insert(result.dependencies, filename)
		end

		table.sort(result.dependencies)
	end

	return table.concat(finalOutput, "\n"), result
end

--- @param target table
--- @param ... table
--- @return table
function ShaderPreprocessor.mergeVirtualShaders(target, ...)
	for sourceIndex = 1, select("#", ...) do
		local source = select(sourceIndex, ...)

		for filename, value in pairs(source) do
			assert(
				target[filename] == nil,
				"virtual shader '%s' already has a conflicting entry",
				filename
			)

			target[filename] = value
		end
	end

	return target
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

--- @private
--- @param source string
--- @return string[]
function ShaderPreprocessor._splitLines(source)
	local lines = {}
	local position = 1

	while position <= #source + 1 do
		local start, finish = source:find("[\r\n]", position)
		if start and source:sub(start, start + 1) == "\r\n" then
			finish = start + 1
		end

		local line

		if start then
			line = source:sub(position, start - 1)
			position = finish + 1
		else
			line = source:sub(position)
			position = #source + 2
		end

		table.insert(lines, line)
	end

	return lines
end

--- @private
--- @param lines string[]
--- @param generatedLineNumber integer
--- @return string?, integer?
function ShaderPreprocessor._findSourceLocation(lines, generatedLineNumber)
	if generatedLineNumber < 1 or generatedLineNumber > #lines then
		return nil, nil
	end

	for index = generatedLineNumber, 1, -1 do
		local filename, lineNumber = lines[index]:match(MARKER_PATTERN)
		if filename then
			return filename, tonumber(lineNumber)
		end
	end

	return nil, nil
end

--- @param source string
--- @param lineNumber integer
--- @return string?, integer?
function ShaderPreprocessor.getSourceLocation(source, lineNumber)
	return ShaderPreprocessor._findSourceLocation(
		ShaderPreprocessor._splitLines(source),
		lineNumber
	)
end

--- @param message string
--- @param pixelSource? string
--- @param vertexSource? string
--- @param computeSource? string
--- @return string
function ShaderPreprocessor.resolveErrorMessage(
	message,
	pixelSource,
	vertexSource,
	computeSource
)
	local stage = message:match(STAGE_COMPILE_PATTERN)
		or message:match(STAGE_VALIDATE_PATTERN)
		or message:match(STAGE_PARSE_PATTERN)

	local source = pixelSource
	if stage == "vertex" then
		source = vertexSource
	elseif stage == "compute" then
		source = computeSource
	end

	source = source or pixelSource or vertexSource or computeSource

	if not source or not source:find(MARKER_PREFIX, 1, true) then
		return message
	end

	local sourceLines = ShaderPreprocessor._splitLines(source)
	local rewrittenLines = {}
	local rewrittenAny = false

	for _, line in ipairs(ShaderPreprocessor._splitLines(message)) do
		local rewritten = line

		if not line:match(REFERENCE_PATTERN) then
			local transformedNumber = line:match(TRANSFORMED_LINE_PATTERN)

			if transformedNumber then
				rewritten = line:gsub(TRANSFORMED_LINE_PATTERN, function(number)
					local filename, lineNumber =
						ShaderPreprocessor._findSourceLocation(
							sourceLines,
							tonumber(number)
						)
					if not filename then
						return nil
					end
					return ("Line %d (%s:%d): "):format(
						tonumber(number),
						filename,
						lineNumber
					)
				end, 1)
			else
				local rawNumber = line:match(RAW_NUMBER_PAREN_PATTERN)
					or line:match(RAW_NUMBER_COLUMN_PATTERN)
					or line:match(RAW_NUMBER_COLON_PATTERN)

				if rawNumber then
					local filename, lineNumber =
						ShaderPreprocessor._findSourceLocation(
							sourceLines,
							tonumber(rawNumber)
						)
					if filename then
						rewritten = line
							.. (" (%s:%d)"):format(filename, lineNumber)
					end
				end
			end
		end

		if rewritten ~= line then
			rewrittenAny = true
		end

		table.insert(rewrittenLines, rewritten)
	end

	if not rewrittenAny then
		return message
	end

	return table.concat(rewrittenLines, "\n")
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
		Debug.assert(
			false,
			"%s\n%s",
			ShaderPreprocessor.resolveErrorMessage(shader, nil, nil, source),
			source
		)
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
		local rewritten = ShaderPreprocessor.resolveErrorMessage(
			result,
			pixelSource,
			vertexSource
		)

		if pixelSource and vertexSource then
			error(
				("could not compile shader: %s\npixel shader source:\n%s\nfragment shader source:\n%s"):format(
					rewritten,
					pixelSource,
					vertexSource
				)
			)
		else
			error(
				("could not compile shader: %s\nshader source:\n%s"):format(
					rewritten,
					pixelSource
				)
			)
		end
	end

	return result
end

return ShaderPreprocessor
