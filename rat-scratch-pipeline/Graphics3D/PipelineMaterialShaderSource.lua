local PATH = ...
local Object = require("rat-scratch-common").Object
local Path = require("rat-scratch-common").Path
local assert = require("rat-scratch-common").Debug.assert
local RatScratchModule = require("lib.rat-scratch-module")

--- @alias RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSourceType "light" | "vertex" | "fragment" | "shade" | "resolve" | "mask" | "blend"

--- @class RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource : RatScratch.Common.BaseObject
--- @field private vertexSource? string
--- @field private fragmentSource? string
--- @field private lightSource? string
--- @field private shadeSource? string
--- @field private resolveSource? string
--- @field private maskSource? string
--- @field private blendSource? string
--- @overload fun(shaders?: table<RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSourceType, string>): RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource
local PipelineMaterialShaderSource = Object()

--- @param shaders? table<RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSourceType, string>
function PipelineMaterialShaderSource:new(shaders)
	self.vertexSource = shaders and shaders.vertex or nil
	self.fragmentSource = shaders and shaders.fragment or nil
	self.lightSource = shaders and shaders.light or nil
	self.shadeSource = shaders and shaders.shade or nil
	self.resolveSource = shaders and shaders.resolve or nil
	self.maskSource = shaders and shaders.mask or nil
	self.blendSource = shaders and shaders.blend or nil
end

function PipelineMaterialShaderSource:hasVertexShader()
	return self.vertexSource ~= nil
end

function PipelineMaterialShaderSource:hasFragmentShader()
	return self.fragmentSource ~= nil
end

function PipelineMaterialShaderSource:hasLightShader()
	return self.lightSource ~= nil
end

function PipelineMaterialShaderSource:hasShadeShader()
	return self.shadeSource ~= nil
end

function PipelineMaterialShaderSource:hasResolveShader()
	return self.resolveSource ~= nil
end

function PipelineMaterialShaderSource:hasMaskShader()
	return self.maskSource ~= nil
end

function PipelineMaterialShaderSource:hasBlendShader()
	return self.blendSource ~= nil
end

function PipelineMaterialShaderSource:getVertexShaderSource()
	return self.vertexSource or ""
end

function PipelineMaterialShaderSource:getFragmentShaderSource()
	return self.fragmentSource or ""
end

function PipelineMaterialShaderSource:getLightShaderSource()
	return self.lightSource or ""
end

function PipelineMaterialShaderSource:getShadeShaderSource()
	return self.shadeSource or ""
end

function PipelineMaterialShaderSource:getResolveShaderSource()
	return self.resolveSource or ""
end

function PipelineMaterialShaderSource:getMaskShaderSource()
	return self.maskSource or ""
end

function PipelineMaterialShaderSource:getBlendShaderSource()
	return self.blendSource or ""
end

--- @private
--- @param sourceType string
--- @param source string?
function PipelineMaterialShaderSource._validateSource(sourceType, source)
	if not source then
		return
	end

	assert(
		source ~= "",
		"material %s shader source must not be empty (omit it for no source)",
		sourceType
	)

	local resolvedSource = Path.resolve(
		"",
		source,
		("%s/Shaders"):format(
			RatScratchModule.getSelfPath("rat-scratch-graphics")
		),
		{
			Pipeline = ("%s/Shaders"):format(
				RatScratchModule.getSelfPath(PATH)
			),
		}
	)

	assert(
		love.filesystem.exists(resolvedSource),
		"material %s shader source '%s' does not exist (resolved '%s')",
		sourceType,
		source,
		resolvedSource
	)
end

--- @param shaderSourceDefinition RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionShaderSource
function PipelineMaterialShaderSource.fromDefinition(shaderSourceDefinition)
	PipelineMaterialShaderSource._validateSource(
		"vertex",
		shaderSourceDefinition.vertex
	)
	PipelineMaterialShaderSource._validateSource(
		"fragment",
		shaderSourceDefinition.fragment
	)
	PipelineMaterialShaderSource._validateSource(
		"light",
		shaderSourceDefinition.light
	)
	PipelineMaterialShaderSource._validateSource(
		"shade",
		shaderSourceDefinition.shade
	)
	PipelineMaterialShaderSource._validateSource(
		"resolve",
		shaderSourceDefinition.resolve
	)
	PipelineMaterialShaderSource._validateSource(
		"mask",
		shaderSourceDefinition.mask
	)
	PipelineMaterialShaderSource._validateSource(
		"blend",
		shaderSourceDefinition.blend
	)

	return PipelineMaterialShaderSource(shaderSourceDefinition)
end

return PipelineMaterialShaderSource
