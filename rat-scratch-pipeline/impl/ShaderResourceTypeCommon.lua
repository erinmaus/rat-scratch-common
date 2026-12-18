local PATH = ...
local RatScratchModule = require("lib.rat-scratch-module")

local ShaderResourceTypeCommon = {}

local REQUIRED_OPTIONS = {
	warnings = true,
	errors = true,
	safe = true,
	dependencies = true,
}

--- @param options? RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function ShaderResourceTypeCommon.mergePreprocessOptions(options)
	local result = {}

	if options then
		for k, v in pairs(options) do
			result[k] = v
		end
	end

	for k, v in pairs(REQUIRED_OPTIONS) do
		if not result[k] then
			result[k] = v
		end
	end

	if not result.rootPath then
		result.rootPath = ("%s/Shaders"):format(
			RatScratchModule.getSelfPath("rat-scratch-graphics")
		)
	end

	if not result.rootPaths or not result.rootPaths["Pipeline"] then
		result.rootPaths = result.rootPaths or {}
		result.rootPaths["Pipeline"] = ("%s/Shaders"):format(
			("%s/"):format(RatScratchModule.getSelfPath(PATH))
		)
	end

	return result
end

--- @param args string | table
--- @return string?, table<string, string>?
function ShaderResourceTypeCommon.getResolveRoots(args)
	if type(args) ~= "table" or not args.options then
		return nil, nil
	end

	return args.options.rootPath, args.options.rootPaths
end

return ShaderResourceTypeCommon
