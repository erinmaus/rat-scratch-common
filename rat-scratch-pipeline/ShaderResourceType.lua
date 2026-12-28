local Object = require("rat-scratch-common").Object
local Path = require("rat-scratch-common").Path
local ResourceType = require("rat-scratch-resource").ResourceType
local ShaderPreprocessor = require("rat-scratch-graphics").ShaderPreprocessor
local ShaderResourceTypeCommon =
	require("rat-scratch-pipeline.impl.ShaderResourceTypeCommon")

--- @class RatScratch.Pipeline.ShaderResourceType.ResourceArguments
--- @field public vertexFilename? string
--- @field public pixelFilename? string
--- @field public computeFilename? string
--- @field public options? RatScratch.Graphics.ShaderPreprocessOptions
local ShaderResourceTypeResourceArguments = {}

--- @class RatScratch.Pipeline.ShaderResourceType.Data
--- @field public compute? string
--- @field public pixel? string
--- @field public vertex? string
local ShaderResourceTypeData = {}

--- @param args RatScratch.Pipeline.ShaderResourceType.ResourceArguments
--- @return RatScratch.Pipeline.ShaderResourceType.ResourceArguments
local function _getResourceArguments(args)
	if type(args) == "string" then
		return {
			pixelFilename = args,
			options = ShaderResourceTypeCommon.mergePreprocessOptions(),
		}
	end

	return {
		pixelFilename = args.pixelFilename,
		vertexFilename = args.vertexFilename,
		computeFilename = args.computeFilename,
		options = ShaderResourceTypeCommon.mergePreprocessOptions(args.options),
	}
end

--- @class RatScratch.Pipeline.ShaderResourceType : RatScratch.Resource.ResourceType<love.Shader, RatScratch.Pipeline.ShaderResourceType.Data>
--- @overload fun(): RatScratch.Resource.ResourceType<love.Shader, RatScratch.Pipeline.ShaderResourceType.Data>
local ShaderResourceType = Object(ResourceType)

--- comment
--- @param args RatScratch.Pipeline.ShaderResourceType.ResourceArguments | string
--- @param parentPath string
--- @return string ...
function ShaderResourceType:resolvePath(args, parentPath)
	local rootPath, rootPaths = ShaderResourceTypeCommon.getResolveRoots(args)

	if type(args) == "string" then
		return Path.resolve(parentPath or "", args, rootPath, rootPaths)
	elseif args.computeFilename then
		return Path.resolve(
			parentPath or "",
			args.computeFilename,
			rootPath,
			rootPaths
		)
	elseif args.pixelFilename and args.vertexFilename then
		return Path.resolve(
			parentPath or "",
			args.pixelFilename,
			rootPath,
			rootPaths
		),
			Path.resolve(
				parentPath or "",
				args.vertexFilename,
				rootPath,
				rootPaths
			)
	elseif args.pixelFilename or args.vertexFilename then
		return Path.resolve(
			parentPath or "",
			args.pixelFilename or args.vertexFilename,
			rootPath,
			rootPaths
		)
	end
end

--- @return boolean
function ShaderResourceType:hasDefault()
	return false
end

local SOURCES = {
	{ inputKey = "computeFilename", sourceKey = "compute" },
	{ inputKey = "pixelFilename", sourceKey = "pixel" },
	{ inputKey = "vertexFilename", sourceKey = "vertex" },
}

--- @param filename table
function ShaderResourceType:loadDataFromFile(filename)
	local args = _getResourceArguments(filename)

	assert(
		not args.computeFilename
			or not (args.vertexFilename or args.pixelFilename),
		"shader mis-match; compute cannot have vertex/pixel stages"
	)
	assert(
		args.pixelFilename or args.vertexFilename or args.computeFilename,
		"must have one filename"
	)

	local result = {}
	local workingDependencies = {}
	for _, sourceInfo in ipairs(SOURCES) do
		local shaderSource
		if args[sourceInfo.inputKey] then
			local s, o = ShaderPreprocessor.preprocess(
				args[sourceInfo.inputKey],
				args.options
			)
			local r = ShaderPreprocessor.validateResult(s, o, true)
			if r then
				error(r)
			end

			shaderSource = s

			if o then
				for _, d in ipairs(o.dependencies) do
					workingDependencies[d] = true
				end
			end
		end

		if shaderSource then
			result[sourceInfo.sourceKey] = shaderSource
		end
	end

	local dependencies = {}
	for d in pairs(workingDependencies) do
		table.insert(dependencies, d)
	end
	table.sort(dependencies)

	return result, dependencies
end

--- @param resource RatScratch.Resource.Resource<love.Shader>
--- @param data RatScratch.Pipeline.ShaderResourceType.Data
function ShaderResourceType:updateFromData(resource, data)
	local success, result
	if data.compute then
		success, result = pcall(love.graphics.newComputeShader, data.compute)
	else
		success, result = pcall(
			love.graphics.newShader,
			data.pixel,
			data.vertex,
			{ write = true }
		)
	end

	if not success then
		error(
			ShaderPreprocessor.resolveErrorMessage(
				result,
				data.pixel,
				data.vertex,
				data.compute
			)
		)
	end

	resource:set(result)
	return resource
end

return ShaderResourceType
