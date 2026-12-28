local assert = require("rat-scratch-common").Debug.assert
local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local PipelineBuffer = require("rat-scratch-pipeline.Buffer.PipelineBuffer")
local Atlas = require("rat-scratch-graphics").Atlas.Atlas
local Pipeline = require("rat-scratch-pipeline.impl.Pipeline")
local ImageDataAtlasHandle =
	require("rat-scratch-graphics").Atlas.ImageDataAtlasHandle
local Color = require("rat-scratch-graphics").Color
local LinearColor = require("rat-scratch-graphics").LinearColor
local GammaColor = require("rat-scratch-graphics").GammaColor

--- @alias RatScratch.Pipeline.TexturePipeline.StandardPBRTextureName
--- | "albedo"
--- | "normal"
--- | "metalRoughness"
--- | "occlusion"
--- | "emissive"
--- | "fluorescence"

--- @alias RatScratch.Pipeline.TexturePipeline.StandardPBRTextureInfo {
---   color: RatScratch.Graphics.GammaColor | RatScratch.Graphics.LinearColor,
---   width: integer,
---   height: integer,
--- }

--- @class RatScratch.Pipeline.TexturePipeline : RatScratch.Pipeline.impl.Pipeline
--- @field private atlas RatScratch.Graphics.Atlas
--- @field private textures table<love.ImageData, RatScratch.Graphics.Atlas.ImageDataAtlasHandle>
--- @field private indexToTexture table<integer, love.ImageData>
--- @field private dirtyTextures table<love.ImageData, true>
--- @field private texturesBuffer RatScratch.Pipeline.Buffer.PipelineBuffer<love.ImageData>
--- @field private srgbAtlasTextureView? love.Texture
--- @field private defaultImageData table<RatScratch.Pipeline.TexturePipeline.StandardPBRTextureName, love.ImageData>
--- @overload fun(pipelines: RatScratch.Pipeline.Pipelines): RatScratch.Pipeline.TexturePipeline
local TexturePipeline = Object(Pipeline)

TexturePipeline.TEXTURE_FORMAT = {
	{ location = 0, name = "size", format = "floatvec2" },
	{ location = 1, name = "position", format = "floatvec2" },
	{ location = 2, name = "layer", format = "float" },
}

TexturePipeline.MAX_TEXTURE_SIZE = 8192
TexturePipeline.DEFAULT_TEXTURE_LAYERS = 8
TexturePipeline.DEFAULT_TEXTURES_COUNT = 128
TexturePipeline.MISSING_TEXTURE_INDEX = 0xFFFFFFFF

TexturePipeline.DEFAULT_ALBEDO_COLOR = GammaColor(1)
TexturePipeline.DEFAULT_NORMAL_COLOR = LinearColor(0.5, 0.5, 1)
TexturePipeline.DEFAULT_METAL_ROUGHNESS_COLOR = LinearColor(1)
TexturePipeline.DEFAULT_OCCLUSION_COLOR = LinearColor(1)
TexturePipeline.DEFAULT_EMISSIVE_COLOR = GammaColor(0)
TexturePipeline.DEFAULT_FLUORESCENCE_COLOR = GammaColor(0)
TexturePipeline.DEFAULT_TEXTURE_WIDTH = 256
TexturePipeline.DEFAULT_TEXTURE_HEIGHT = 256

--- @type table<RatScratch.Pipeline.TexturePipeline.StandardPBRTextureName, RatScratch.Pipeline.TexturePipeline.StandardPBRTextureInfo>
TexturePipeline.DEFAULT_PBR_TEXTURE_INFO = {
	albedo = {
		color = TexturePipeline.DEFAULT_ALBEDO_COLOR,
		width = TexturePipeline.DEFAULT_TEXTURE_WIDTH,
		height = TexturePipeline.DEFAULT_TEXTURE_HEIGHT,
	},

	normal = {
		color = TexturePipeline.DEFAULT_NORMAL_COLOR,
		width = TexturePipeline.DEFAULT_TEXTURE_WIDTH,
		height = TexturePipeline.DEFAULT_TEXTURE_HEIGHT,
	},

	metalRoughness = {
		color = TexturePipeline.DEFAULT_METAL_ROUGHNESS_COLOR,
		width = TexturePipeline.DEFAULT_TEXTURE_WIDTH,
		height = TexturePipeline.DEFAULT_TEXTURE_HEIGHT,
	},

	occlusion = {
		color = TexturePipeline.DEFAULT_OCCLUSION_COLOR,
		width = TexturePipeline.DEFAULT_TEXTURE_WIDTH,
		height = TexturePipeline.DEFAULT_TEXTURE_HEIGHT,
	},

	emissive = {
		color = TexturePipeline.DEFAULT_EMISSIVE_COLOR,
		width = TexturePipeline.DEFAULT_TEXTURE_WIDTH,
		height = TexturePipeline.DEFAULT_TEXTURE_HEIGHT,
	},

	fluorescence = {
		color = TexturePipeline.DEFAULT_FLUORESCENCE_COLOR,
		width = TexturePipeline.DEFAULT_TEXTURE_WIDTH,
		height = TexturePipeline.DEFAULT_TEXTURE_HEIGHT,
	},
}

--- @param pipelines RatScratch.Pipeline.Pipelines
function TexturePipeline:new(pipelines)
	Pipeline.new(self, pipelines)

	local limits = love.graphics.getSystemLimits()
	local textureSize =
		math.min(limits.texturesize, TexturePipeline.MAX_TEXTURE_SIZE)
	self.atlas = Atlas(
		textureSize,
		textureSize,
		TexturePipeline.DEFAULT_TEXTURE_LAYERS,
		limits.texturelayers
	)

	self.textures = {}
	self.indexToTexture = {}
	self.dirtyTextures = {}
	self.texturesBuffer = PipelineBuffer(
		TexturePipeline.TEXTURE_FORMAT,
		{ shaderstorage = true },
		TexturePipeline.DEFAULT_TEXTURES_COUNT
	)

	self.defaultImageData = {}
	for name, textureInfo in pairs(TexturePipeline.DEFAULT_PBR_TEXTURE_INFO) do
		self.defaultImageData[name] = TexturePipeline._newImageData(
			textureInfo.width,
			textureInfo.height,
			textureInfo.color
		)
	end

	self:addTexture(self.defaultImageData.albedo, 16)
	self:addTexture(self.defaultImageData.normal, 16)
	self:addTexture(self.defaultImageData.metalRoughness, 16)
	self:addTexture(self.defaultImageData.occlusion, 16)
	self:addTexture(self.defaultImageData.emissive, 16)
	self:addTexture(self.defaultImageData.fluorescence, 16)
end

--- @param texture love.ImageData | integer
--- @return integer
function TexturePipeline:getTextureIndex(texture)
	texture = self.indexToTexture[texture] or texture

	if not self.textures[texture] then
		return TexturePipeline.MISSING_TEXTURE_INDEX
	end

	local index = self.texturesBuffer:getIndexCount(texture)
	return index
end

--- @param index integer?
--- @return love.ImageData?
function TexturePipeline:getTextureByIndex(index)
	if index == nil or index == TexturePipeline.MISSING_TEXTURE_INDEX then
		return nil
	end

	return self.indexToTexture[index]
end

--- @param texture love.ImageData
--- @return boolean
function TexturePipeline:hasTexture(texture)
	return self.textures[texture] ~= nil
end

--- @param texture love.ImageData
--- @param padding? integer
function TexturePipeline:addTexture(texture, padding)
	assert(
		not self.textures[texture],
		"texture already exists in texture pipeline"
	)

	local handle = ImageDataAtlasHandle(texture, padding)
	local success = self.atlas:add(handle)
	assert(success, "texture could not be added to atlas")

	self.textures[texture] = handle
	self.texturesBuffer:register(texture, 1)

	local index = self.texturesBuffer:getIndexCount(texture)
	self.indexToTexture[index] = texture

	self.dirtyTextures[texture] = true
end

--- @param texture love.ImageData
function TexturePipeline:removeTexture(texture)
	assert(self.textures[texture], "texture not in texture pipeline")

	local index = self.texturesBuffer:getIndexCount(texture)
	self.indexToTexture[index] = nil
	self.dirtyTextures[texture] = nil

	self.texturesBuffer:unregister(texture)

	local handle = self.textures[texture]
	self.atlas:remove(handle)

	self.textures[texture] = nil
end

--- @param name RatScratch.Pipeline.TexturePipeline.StandardPBRTextureName
--- @return love.ImageData
function TexturePipeline:getDefaultPBRTexture(name)
	return self.defaultImageData[name]
end

--- @return RatScratch.Pipeline.Buffer.PipelineBuffer<love.ImageData>
function TexturePipeline:getTexturesBuffer()
	return self.texturesBuffer
end

function TexturePipeline:hasAtlasTexture()
	return self.atlas:hasTexture()
end

--- @return love.Texture
function TexturePipeline:getSrgbAtlasView()
	return self.srgbAtlasTextureView
end

--- @return love.Texture
function TexturePipeline:getLinearAtlasView()
	return self.atlas:getTexture()
end

--- @param shader love.Shader
--- @param qualityPreset string
function TexturePipeline:bind(shader, qualityPreset)
	if shader:hasUniform("rat_TexturesBuffer") then
		shader:send("rat_TexturesBuffer", self.texturesBuffer:getBuffer())
	end

	local isTextureReady = self:hasAtlasTexture()

	if
		isTextureReady
		and shader:hasUniform("rat_PipelineGammaCorrectTextureAtlasView")
	then
		shader:send(
			"rat_PipelineGammaCorrectTextureAtlasView",
			self:getSrgbAtlasView()
		)
	end

	if
		isTextureReady
		and shader:hasUniform("rat_PipelineLinearTextureAtlasView")
	then
		shader:send(
			"rat_PipelineLinearTextureAtlasView",
			self:getLinearAtlasView()
		)
	end
end

function TexturePipeline:repack()
	self.atlas:repack()

	for texture in pairs(self.textures) do
		self:_flushTexture(texture)
	end

	self.texturesBuffer:flush()
	Table.clear(self.dirtyTextures)
	self:_rebuildSRGBTextureView()
end

function TexturePipeline:flush()
	if next(self.dirtyTextures) then
		self:_flushTextures()
		self.texturesBuffer:flush()
	end
end

do
	local _linear = LinearColor()
	--- @private
	--- @param w integer
	--- @param h integer
	--- @param color RatScratch.Graphics.GammaColor | RatScratch.Graphics.LinearColor
	--- @return love.ImageData
	function TexturePipeline._newImageData(w, h, color)
		local linear = Color.asLinear(color, _linear)
		local r, g, b, a = linear:get()

		local imageData = love.image.newImageData(w, h)
		imageData:mapPixel(function()
			return r, g, b, a
		end)

		return imageData
	end
end

--- @private
--- @param texture love.ImageData
function TexturePipeline:_flushTexture(texture)
	local left, right, top, bottom, layer =
		self.atlas:getTextureCoordinates(self.textures[texture])

	self.texturesBuffer:set(
		texture,
		1,
		1,
		right - left,
		bottom - top,
		left,
		top,
		layer - 1
	)
end

do
	local srgbView = {
		format = "srgba8",
		readable = true,
	}

	--- @private
	function TexturePipeline:_rebuildSRGBTextureView()
		if self.srgbAtlasTextureView then
			self.srgbAtlasTextureView:release()
			self.srgbAtlasTextureView = nil
		end

		if self.atlas:hasTexture() then
			self.srgbAtlasTextureView =
				love.graphics.newTextureView(self.atlas:getTexture(), srgbView)
		end
	end

	--- @private
	function TexturePipeline:_flushTextures()
		for texture in pairs(self.dirtyTextures) do
			self:_flushTexture(texture)
			self.dirtyTextures[texture] = nil
		end

		self:_rebuildSRGBTextureView()
	end
end

return TexturePipeline
