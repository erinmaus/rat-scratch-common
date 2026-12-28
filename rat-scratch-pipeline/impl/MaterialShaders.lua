local assert = require("rat-scratch-common").Debug.assert
local Object = require("rat-scratch-common").Object
local Table = require("rat-scratch-common").Table
local Text = require("rat-scratch-common").Text
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local ShaderFragmentResourceType =
	require("rat-scratch-pipeline.ShaderFragmentResourceType")
local ResourceEvent = require("rat-scratch-resource").ResourceEvent
local Resource = require("rat-scratch-resource").Resource
local Pack = require("rat-scratch-graphics").Pack
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PixelFormat = require("rat-scratch-graphics").PixelFormat
local PipelineConfig = require("rat-scratch-pipeline.PipelineConfig")
local PipelineMaterialShaderSource =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterialShaderSource")

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertyShaderVariableChannel {
---   attachment: string,
---   component: integer,
---   propertyComponent: integer,
---   propertyRow: integer,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertyShaderVariable {
---   name: string,
---   type: string,
---   packedType: string,
---   matrix: boolean,
---   transformTo?: string,
---   transformFrom?: string,
---   unpackedComponents: integer,
---   packedComponents: integer,
---   packedHeight: integer,
---   packedScalarType: string,
---   storeTransform?: string,
---   loadTransform?: string,
---   packedGroupType?: string,
---   packedGroupComponents?: integer,
---   scalar?: boolean,
---   channels?: RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertyShaderVariableChannel[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertiesShaderVariables {
---   reservedComponents: integer,
---   packed: { name: string, type: string, transformTo: string }[],
---   stores: {
---     name: string,
---     scalarType: string,
---     componentCount: integer,
---     channels: table<integer, { value: string, component: integer, row: integer }>,
---   }[],
---   loads: RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertyShaderVariable[],
---   overflow: RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertyShaderVariable[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.ShadePropertiesShaderVariables {
---   material: RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariables,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.TechniquePropertiesShaderVariables {
---   material: RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariables,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialsShaderVariables {
---   materials: {
---     name: string,
---     parent: string,
---     source: { vertex?: string, fragment?: string },
---   }[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialLightModelShaderVariablesEntry {
---   properties: table<string, boolean>,
---   defaults: table<string, number | number[]>,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialLightModelShaderVariables {
---   material: RatScratch.Pipeline.impl.MaterialShaders.MaterialLightModelShaderVariablesEntry,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.GBufferAttachmentShaderVariables {
---   name: string,
---   format: string,
---   imageType: string,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputFieldShaderVariables {
---   name: string,
---   shaderType: string,
---   gradient: boolean,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputShaderVariables {
---   name: string,
---   fields: RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputFieldShaderVariables[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables {
---   role: RatScratch.Pipeline.PipelineDefinitionVertexBufferRole,
---   output: string,
---   source: string,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables {
---   name: string,
---   parent: string?,
---   source: string?,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.LightMaterialShaderVariables {
---   name: string,
---   properties: table<string, boolean>,
---   defaults: table<string, number | number[]>,
---   path: { properties: string, evaluate: string },
---   ancestors: {
---     light: {
---       apply: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---       resolve: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---     },
---   },
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariablesField {
---   name: string,
---   type: string,
---   scalarType: string,
---   scalar: boolean,
---   values: string[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariables {
---   name: string,
---   fields: RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariablesField[],
---   properties: RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertiesShaderVariables,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.ShadeShaderVariables {
---   material: {
---     name: string,
---     vertex: {
---       outputs: RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables[],
---     },
---     ancestors: {
---       shade: {
---         apply: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---       },
---     },
---   },
---   path: { properties: string, schema: string },
---   attachments: RatScratch.Pipeline.impl.MaterialShaders.GBufferAttachmentShaderVariables[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.LightShaderVariables {
---   material: RatScratch.Pipeline.impl.MaterialShaders.LightMaterialShaderVariables,
---   path: { schema: string },
---   attachments: RatScratch.Pipeline.impl.MaterialShaders.GBufferAttachmentShaderVariables[],
---   outputFormat: string,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.ShadeLightShaderVariables {
---   material: {
---     name: string,
---     vertex: {
---       outputs: RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables[],
---     },
---     properties: table<string, boolean>,
---     defaults: table<string, number | number[]>,
---     path: { properties: string, evaluate: string },
---     ancestors: {
---       shade: {
---         apply: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---       },
---       light: {
---         apply: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---         resolve: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---       },
---     },
---   },
---   path: { properties: string, schema: string },
---   outputFormat: string,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputFieldShaderVariables {
---   name: string,
---   shaderType: string,
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputShaderVariables {
---   name: string,
---   fields: RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputFieldShaderVariables[],
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.TechniqueShaderVariables {
---   technique: { name: string, suffix: string },
---   material: {
---     name: string,
---     vertex: {
---       outputs: RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables[],
---     },
---     ancestors: table<string, {
---       apply: RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[],
---     }>,
---   },
---   path: { properties: string, schema: string, vertex: string },
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.OpaqueShaderVariables {
---   material: {
---     vertex: {
---       outputs: RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputShaderVariables[],
---       builders: RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables[],
---     },
---   },
---   path: { vertex: string },
--- }

--- @alias RatScratch.Pipeline.impl.MaterialShaders.Technique {
---   name: string,
---   suffix: string,
---   vertexVariantKind: string,
---   vertexPath: string,
---   getShaderSource: fun(shader: RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource): string,
---   isParent: fun(materialRegistry: RatScratch.Pipeline.impl.MaterialRegistry, material: RatScratch.Pipeline.Graphics3D.PipelineMaterial): boolean,
---   virtualBucket: string,
---   propertiesRoot: string,
---   fragmentPaths: table<string, string>,
--- }

--- @class RatScratch.Pipeline.impl.MaterialShaders : RatScratch.Common.BaseObject
--- @field private pipelineRuntime RatScratch.Pipeline.PipelineRuntime
--- @field private pipelineConfig RatScratch.Pipeline.PipelineConfig
--- @field private propertySchemas RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry
--- @field private materialRegistry RatScratch.Pipeline.impl.MaterialRegistry
--- @field private lightModelRegistry RatScratch.Pipeline.impl.LightModelRegistry
--- @field private shaders RatScratch.Pipeline.MaterialPipeline.Shaders
--- @field private virtualShaders table<string, table<RatScratch.Pipeline.MaterialPipeline.ShaderPass, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>>
--- @field private computeShaders RatScratch.Pipeline.MaterialPipeline.ComputeShaders
--- @field private baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @field private isVirtualShadersDirty boolean
--- @field private isMaterialsDirty boolean
--- @overload fun(pipelineRuntime: RatScratch.Pipeline.PipelineRuntime, pipelineConfig: RatScratch.Pipeline.PipelineConfig, propertySchemas: RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry, materialRegistry: RatScratch.Pipeline.impl.MaterialRegistry, lightModelRegistry: RatScratch.Pipeline.impl.LightModelRegistry): RatScratch.Pipeline.impl.MaterialShaders
local MaterialShaders = Object()

MaterialShaders.APPLY_LIGHTS_VIRTUAL_PATH =
	"generated:/Pipeline/Path/Opaque/Light/ApplyLights.common.glsl"

MaterialShaders.VERTEX_FULL_VIRTUAL_PATH =
	"generated:/Pipeline/Vertex/Vertex.vert.glsl"

MaterialShaders.VERTEX_VARIANT_KIND_OPAQUE = "Opaque"

MaterialShaders.VERTEX_VARIANT_KIND_MASK = "Mask"

MaterialShaders.VERTEX_VARIANT_KIND_BLEND = "Blend"

MaterialShaders.VERTEX_VARIANT_KIND_SHADE = "Shade"

MaterialShaders.VERTEX_OPAQUE_ATTRIBUTES = {
	"position",
	"boneIndex",
	"boneWeight",
}

MaterialShaders.FORWARD_PATHS_BY_TECHNIQUE = {
	opaque = "@Pipeline/Base/Forward/Technique/Opaque.frag.glsl",
	blend = "@Pipeline/Base/Forward/Technique/Blend.frag.glsl",
	mask = "@Pipeline/Base/Forward/Technique/Mask.frag.glsl",
}

MaterialShaders.DEPTH_PATHS_BY_TECHNIQUE = {
	opaque = "@Pipeline/Base/Depth/Technique/Opaque.frag.glsl",
	mask = "@Pipeline/Base/Depth/Technique/Mask.frag.glsl",
}

MaterialShaders.OPAQUE_VERTEX_PATH =
	"@Pipeline/Base/Depth/Opaque/Vertex.vert.glsl"

MaterialShaders.VISIBILITY_OPAQUE_PATHS = {
	fragment = "@Pipeline/Base/Visibility/Opaque/Fragment.frag.glsl",
	vertex = MaterialShaders.OPAQUE_VERTEX_PATH,
}

MaterialShaders.SHADOW_OPAQUE_PATHS = {
	fragment = "@Pipeline/Base/Shadow/Opaque/Fragment.frag.glsl",
	vertex = MaterialShaders.OPAQUE_VERTEX_PATH,
}

MaterialShaders.TECHNIQUE_VERTEX_PATH =
	"@Pipeline/Base/Depth/Technique/Vertex.vert.glsl"

MaterialShaders.VISIBILITY_MASK_FRAGMENT_PATH =
	"@Pipeline/Base/Visibility/Mask/Fragment.frag.glsl"

MaterialShaders.SHADOW_MASK_FRAGMENT_PATH =
	"@Pipeline/Base/Shadow/Mask/Fragment.frag.glsl"

MaterialShaders.VISIBILITY_BLEND_FRAGMENT_PATH =
	"@Pipeline/Base/Visibility/Blend/Fragment.frag.glsl"

MaterialShaders.TECHNIQUE_MASK = {
	name = "mask",
	suffix = "Mask",
	vertexVariantKind = MaterialShaders.VERTEX_VARIANT_KIND_MASK,
	vertexPath = MaterialShaders.TECHNIQUE_VERTEX_PATH,
	getShaderSource = PipelineMaterialShaderSource.getMaskShaderSource,
	isParent = function(materialRegistry, material)
		return materialRegistry:getIsMaskParent(material)
	end,
	virtualBucket = "mask",
	propertiesRoot = "Path/Mask",
	fragmentPaths = {
		visibility = MaterialShaders.VISIBILITY_MASK_FRAGMENT_PATH,
		shadow = MaterialShaders.SHADOW_MASK_FRAGMENT_PATH,
	},
}

MaterialShaders.TECHNIQUE_BLEND = {
	name = "blend",
	suffix = "Blend",
	vertexVariantKind = MaterialShaders.VERTEX_VARIANT_KIND_BLEND,
	vertexPath = MaterialShaders.TECHNIQUE_VERTEX_PATH,
	getShaderSource = PipelineMaterialShaderSource.getBlendShaderSource,
	isParent = function(materialRegistry, material)
		return materialRegistry:getIsBlendParent(material)
	end,
	virtualBucket = "blend",
	propertiesRoot = "Path/Blend",
	fragmentPaths = {
		visibility = MaterialShaders.VISIBILITY_BLEND_FRAGMENT_PATH,
	},
}

MaterialShaders.TECHNIQUES = {
	MaterialShaders.TECHNIQUE_MASK,
	MaterialShaders.TECHNIQUE_BLEND,
}

MaterialShaders.DUMMY_SHADER_RESOURCE = Resource(-1)

--- @param pipelineRuntime RatScratch.Pipeline.PipelineRuntime
--- @param pipelineConfig RatScratch.Pipeline.PipelineConfig
--- @param propertySchemas RatScratch.Pipeline.Buffer.PropertyBufferSchemaRegistry
--- @param materialRegistry RatScratch.Pipeline.impl.MaterialRegistry
--- @param lightModelRegistry RatScratch.Pipeline.impl.LightModelRegistry
function MaterialShaders:new(
	pipelineRuntime,
	pipelineConfig,
	propertySchemas,
	materialRegistry,
	lightModelRegistry
)
	self.pipelineRuntime = pipelineRuntime
	self.pipelineConfig = pipelineConfig
	self.propertySchemas = propertySchemas
	self.materialRegistry = materialRegistry
	self.lightModelRegistry = lightModelRegistry

	self.shaders = {}
	self.computeShaders = {}
	self.isVirtualShadersDirty = true
	self.isMaterialsDirty = false
end

function MaterialShaders:markVirtualShadersDirty()
	self.isVirtualShadersDirty = true
end

function MaterialShaders:markMaterialsDirty()
	self.isMaterialsDirty = true
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return { name: string, fields: RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariablesField[] }
function MaterialShaders:_generateMaterialFieldValues(material, lightModel)
	local lightModelProperties = self.pipelineConfig:getLightModelProperties()
	local properties = self.materialRegistry:getProperties(material)
	local fields = {}

	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)

		if
			properties[propertyName] and lightModel:hasProperty(propertyName)
		then
			local unpackedFormat =
				lightModelProperties:getPropertyUnpackedFormat(propertyName)
			local componentCount =
				BufferFormat.getFormatComponentCount(unpackedFormat)

			local values = {}
			for componentIndex = 1, componentCount do
				values[componentIndex] = lightModelProperties:getPropertyValueComponent(
					propertyName,
					componentIndex
				) or 0
			end

			table.insert(fields, {
				name = propertyName,
				type = BufferFormat.getFormatShaderType(unpackedFormat),
				scalarType = BufferFormat.getFormatShaderType(
					BufferFormat.getFormatScalar(unpackedFormat)
				),
				scalar = componentCount == 1,
				values = values,
			})
		end
	end

	return {
		name = material:getName(),
		fields = fields,
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.impl.MaterialShaders.MaterialFieldShaderVariables
function MaterialShaders:_generateMaterialFieldShaderVariables(
	material,
	lightModel
)
	local materialFieldValues =
		self:_generateMaterialFieldValues(material, lightModel)
	materialFieldValues.properties =
		self:_generateMaterialPropertiesShaderVariables(material)
	return materialFieldValues
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.MaterialPropertiesShaderVariables
function MaterialShaders:_generateMaterialPropertiesShaderVariables(material)
	local lightModelProperties = self.pipelineConfig:getLightModelProperties()
	local properties = self.materialRegistry:getProperties(material)

	local packed = {}
	local stores = {}
	for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
		local attachmentName =
			lightModelProperties:getAttachmentName(attachmentIndex)
		local attachmentFormat =
			lightModelProperties:getAttachmentFormat(attachmentIndex)
		local componentCount =
			PixelFormat.getFormatComponentCount(attachmentFormat)
		local channels = {}
		local materialChannelCount = 0

		for channelIndex = 1, lightModelProperties:getAttachmentChannelCount(attachmentIndex) do
			local propertyName =
				lightModelProperties:getAttachmentChannelProperty(
					attachmentIndex,
					channelIndex
				)

			if
				not propertyName:match("^builtin::")
				and properties[propertyName]
			then
				local transform =
					lightModelProperties:getPropertyTransformTo(propertyName)

				channels[lightModelProperties:getAttachmentChannelComponent(
					attachmentIndex,
					channelIndex
				)] =
					{
						value = transform and (propertyName .. "Packed")
							or ("fragmentOutput." .. propertyName),
						component = lightModelProperties:getAttachmentChannelPropertyComponent(
							attachmentIndex,
							channelIndex
						),
						row = lightModelProperties:getAttachmentChannelPropertyRow(
							attachmentIndex,
							channelIndex
						),
					}

				materialChannelCount = materialChannelCount + 1
			end
		end

		if materialChannelCount > 0 then
			table.insert(stores, {
				name = attachmentName,
				scalarType = PixelFormat.getFormatScalarType(attachmentFormat),
				componentCount = componentCount,
				channels = channels,
			})
		end
	end

	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)

		if
			properties[propertyName]
			and lightModelProperties:getPropertyStorage(propertyName)
				== "gbuffer"
		then
			local transform =
				lightModelProperties:getPropertyTransformTo(propertyName)

			if transform then
				table.insert(packed, {
					name = propertyName,
					type = BufferFormat.getFormatShaderType(
						lightModelProperties:getPropertyPackedFormat(
							propertyName
						)
					),
					transformTo = transform,
				})
			end
		end
	end

	local loads = {}
	local overflow = {}
	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)

		if properties[propertyName] then
			local unpackedFormat =
				lightModelProperties:getPropertyUnpackedFormat(propertyName)
			local packedFormat =
				lightModelProperties:getPropertyPackedFormat(propertyName)
			local unpackedComponentCount =
				BufferFormat.getFormatComponentCount(unpackedFormat)
			local packedComponentCount =
				lightModelProperties:getOverflowComponentCount(propertyName)
			local packedWidth, packedHeight =
				BufferFormat.getFormatDimensions(packedFormat)

			local property = {
				name = propertyName,
				type = BufferFormat.getFormatShaderType(unpackedFormat),
				packedType = BufferFormat.getFormatShaderType(packedFormat),
				matrix = BufferFormat.isFormatMatrix(unpackedFormat),
				transformTo = lightModelProperties:getPropertyTransformTo(
					propertyName
				),
				transformFrom = lightModelProperties:getPropertyTransformFrom(
					propertyName
				),
				unpackedComponents = unpackedComponentCount,
				packedComponents = packedComponentCount,
				packedHeight = packedHeight,
				packedScalarType = BufferFormat.getFormatScalar(packedFormat),
			}

			if
				lightModelProperties:getPropertyStorage(propertyName)
				== "overflow"
			then
				property.storeTransform = property.transformTo
					or BufferFormat.getFormatMarshalTransform(
						unpackedFormat,
						packedFormat
					)
				property.loadTransform = property.transformFrom
					or BufferFormat.getFormatMarshalTransform(
						packedFormat,
						unpackedFormat
					)
				property.packedGroupType = property.transformTo
						and BufferFormat.getFormatShaderType(
							Pack.getOutputFormat(property.transformTo)
						)
					or property.packedType
				property.packedGroupComponents = property.transformTo
						and Pack.getOutputComponentCount(property.transformTo)
					or packedWidth * packedHeight

				table.insert(overflow, property)
			else
				local channels = {}
				for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
					for channelIndex = 1, lightModelProperties:getAttachmentChannelCount(
						attachmentIndex
					) do
						if
							lightModelProperties:getAttachmentChannelProperty(
								attachmentIndex,
								channelIndex
							) == propertyName
						then
							table.insert(channels, {
								attachment = lightModelProperties:getAttachmentName(
									attachmentIndex
								),
								component = lightModelProperties:getAttachmentChannelComponent(
									attachmentIndex,
									channelIndex
								),
								propertyComponent = lightModelProperties:getAttachmentChannelPropertyComponent(
									attachmentIndex,
									channelIndex
								),
								propertyRow = lightModelProperties:getAttachmentChannelPropertyRow(
									attachmentIndex,
									channelIndex
								),
							})
						end
					end
				end

				table.sort(channels, function(a, b)
					if a.propertyComponent ~= b.propertyComponent then
						return a.propertyComponent < b.propertyComponent
					end

					return a.propertyRow < b.propertyRow
				end)

				property.scalar = unpackedComponentCount == 1
				property.channels = channels

				table.insert(loads, property)
			end
		end
	end

	return {
		reservedComponents = self.materialRegistry:getReservedComponents(
			material
		),
		packed = packed,
		stores = stores,
		loads = loads,
		overflow = overflow,
	}
end

--- @private
--- @param materialName string
--- @param lightModelName string
--- @return string
function MaterialShaders._getMaterialLightModelVirtualPath(
	materialName,
	lightModelName
)
	return ("generated:/Pipeline/MaterialLightModel/%s/%s.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return string[]
function MaterialShaders:_getVertexVariantAttributes(material)
	local shader = self.pipelineConfig:getShader()

	local outputs = { ["position"] = true }
	for vertexOutputIndex = 1, material:getVertexOutputCount() do
		local output = material:getVertexOutput(vertexOutputIndex)
		outputs[output] = true
	end

	local attributes = { ["position"] = true }
	for output in pairs(outputs) do
		for _, role in ipairs(PipelineConfig.VERTEX_BUFFER_ROLES) do
			local attributeCount = shader:getBuildAttributeCount(role, output)
			for attributeIndex = 1, attributeCount do
				local attribute =
					shader:getBuildAttribute(role, output, attributeIndex)
				if attribute then
					attributes[attribute] = true
				end
			end
		end
	end

	local result = {}
	for attribute in pairs(attributes) do
		table.insert(result, attribute)
	end
	Table.sort(result, 1, #result, Text.compare)

	return result
end

--- @private
--- @param kind string
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial?
--- @return string
function MaterialShaders:_getVertexVariantPath(kind, material)
	if material then
		return ("generated:/Pipeline/Vertex/%s/%s/Vertex.vert.glsl"):format(
			kind,
			material:getName()
		)
	end

	return ("generated:/Pipeline/Vertex/%s/Vertex.vert.glsl"):format(kind)
end

--- @private
--- @param kind string
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial?
--- @return string
function MaterialShaders:_getVertexVariantIncludePath(kind, material)
	if material then
		return ("@Generated/Pipeline/Vertex/%s/%s/Vertex.vert.glsl"):format(
			kind,
			material:getName()
		)
	end

	return ("@Generated/Pipeline/Vertex/%s/Vertex.vert.glsl"):format(kind)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.MaterialLightModelShaderVariablesEntry
function MaterialShaders:_generateMaterialLightModelShaderVariables(material)
	local lightModelProperties = self.pipelineConfig:getLightModelProperties()

	local materialProperties = self.materialRegistry:getProperties(material)

	local defaults = {}
	for propertyIndex = 1, lightModelProperties:getPropertyCount() do
		local propertyName = lightModelProperties:getPropertyName(propertyIndex)
		local unpackedFormat =
			lightModelProperties:getPropertyUnpackedFormat(propertyName)
		local componentCount =
			BufferFormat.getFormatComponentCount(unpackedFormat)

		local values = {}
		for componentIndex = 1, componentCount do
			values[componentIndex] = lightModelProperties:getPropertyValueComponent(
				propertyName,
				componentIndex
			) or 0
		end

		defaults[propertyName] = componentCount == 1 and values[1] or values
	end

	return {
		properties = materialProperties,
		defaults = defaults,
	}
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialShaders:_generateMaterialLightModelShaderConfig(
	baseConfig,
	material
)
	return self:_generateShaderConfig(baseConfig, {
		variables = {
			material = self:_generateMaterialLightModelShaderVariables(
				material
			),
		},
		dependencies = true,
	})
end

--- @private
--- @param lightModelName string
--- @param materialName string
--- @return string
function MaterialShaders._getShadePropertiesVirtualPath(
	lightModelName,
	materialName
)
	return ("generated:/Pipeline/Path/Opaque/Shade/%s/%s/Properties.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @param lightModelName string
--- @param materialName string
--- @return string
function MaterialShaders._getShadePropertiesIncludePath(
	lightModelName,
	materialName
)
	return ("@Generated/Pipeline/Path/Opaque/Shade/%s/%s/Properties.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @param materialName string
--- @param lightModelName string
--- @return string
function MaterialShaders._getMaterialLightModelIncludePath(
	materialName,
	lightModelName
)
	return ("@Generated/Pipeline/MaterialLightModel/%s/%s.common.glsl"):format(
		lightModelName,
		materialName
	)
end

--- @private
--- @return RatScratch.Pipeline.impl.MaterialShaders.GBufferAttachmentShaderVariables[]
function MaterialShaders:_generateGBufferAttachmentShaderVariables()
	local lightModelProperties = self.pipelineConfig:getLightModelProperties()

	local attachments = {}

	for attachmentIndex = 1, lightModelProperties:getAttachmentCount() do
		local format = lightModelProperties:getAttachmentFormat(attachmentIndex)

		table.insert(attachments, {
			name = lightModelProperties:getAttachmentName(attachmentIndex),
			format = format,
			imageType = PixelFormat.getFormatImageType(format),
		})
	end

	return attachments
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputShaderVariables[]
function MaterialShaders:_generateShadeVertexOutputsShaderVariables(material)
	local vertexOutputs = {}
	local hasPositionOutput = false

	local vertexOutputCount = material:getVertexOutputCount()
	for vertexOutputIndex = 1, vertexOutputCount do
		local output, gradients = material:getVertexOutput(vertexOutputIndex)
		if output == "position" then
			hasPositionOutput = true
		end

		table.insert(vertexOutputs, {
			name = output,
			fields = self:_generateShadeVertexOutputFieldsShaderVariables(
				output,
				gradients
			),
		})
	end

	if not hasPositionOutput then
		table.insert(vertexOutputs, 1, {
			name = "position",
			fields = self:_generateShadeVertexOutputFieldsShaderVariables(
				"position",
				false
			),
		})
	end

	return vertexOutputs
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputShaderVariables[]
function MaterialShaders:_generateTechniqueVertexOutputsShaderVariables(
	material
)
	local vertexOutputs = {}
	local hasPositionOutput = false

	local vertexOutputCount = material:getVertexOutputCount()
	for vertexOutputIndex = 1, vertexOutputCount do
		local output = material:getVertexOutput(vertexOutputIndex)
		if output == "position" then
			hasPositionOutput = true
		end

		table.insert(vertexOutputs, {
			name = output,
			fields = self:_generateTechniqueVertexOutputFieldsShaderVariables(
				output
			),
		})
	end

	if not hasPositionOutput then
		table.insert(vertexOutputs, 1, {
			name = "position",
			fields = self:_generateTechniqueVertexOutputFieldsShaderVariables(
				"position"
			),
		})
	end

	return vertexOutputs
end

--- @private
--- @param output string
--- @return RatScratch.Pipeline.impl.MaterialShaders.TechniqueVertexOutputFieldShaderVariables[]
function MaterialShaders:_generateTechniqueVertexOutputFieldsShaderVariables(
	output
)
	local fields = {}

	local shader = self.pipelineConfig:getShader()
	local fieldCount = shader:getOutputFieldCount(output)
	for fieldIndex = 1, fieldCount do
		local name, shaderType = shader:getOutputField(output, fieldIndex)

		table.insert(fields, {
			name = name,
			shaderType = shaderType,
		})
	end

	return fields
end

--- @private
--- @param output string
--- @param gradients boolean
--- @return RatScratch.Pipeline.impl.MaterialShaders.ShadeVertexOutputFieldShaderVariables[]
function MaterialShaders:_generateShadeVertexOutputFieldsShaderVariables(
	output,
	gradients
)
	local fields = {}

	local shader = self.pipelineConfig:getShader()
	local fieldCount = shader:getOutputFieldCount(output)
	for fieldIndex = 1, fieldCount do
		local name, shaderType, gradient =
			shader:getOutputField(output, fieldIndex)

		table.insert(fields, {
			name = name,
			shaderType = shaderType,
			gradient = gradient or gradients,
		})
	end

	return fields
end

--- @private
--- @param outputs table<string, boolean>
--- @return RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables[]
function MaterialShaders:_generateBuildFunctionsShaderVariables(outputs)
	local buildFunctions = {}

	local shader = self.pipelineConfig:getShader()
	for outputIndex = 1, shader:getOutputCount() do
		local output = shader:getOutput(outputIndex)
		if outputs[output] then
			for _, role in ipairs(PipelineConfig.VERTEX_BUFFER_ROLES) do
				local source = shader:getBuildFunction(role, output)

				if source then
					table.insert(buildFunctions, {
						role = role,
						output = output,
						source = source,
					})
				end
			end
		end
	end

	return buildFunctions
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.VertexBuildFunctionShaderVariables[]
function MaterialShaders:_generateMaterialBuildFunctionsShaderVariables(
	material
)
	local outputs = { ["position"] = true }

	local vertexOutputCount = material:getVertexOutputCount()
	for vertexOutputIndex = 1, vertexOutputCount do
		local output = material:getVertexOutput(vertexOutputIndex)
		outputs[output] = true
	end

	return self:_generateBuildFunctionsShaderVariables(outputs)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param getSource fun(shader: RatScratch.Pipeline.Graphics3D.PipelineMaterialShaderSource): string
--- @return RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[]
function MaterialShaders:_generateAncestors(material, getSource)
	local parents = {}

	local currentMaterial = material
	while currentMaterial do
		table.insert(parents, currentMaterial)
		currentMaterial =
			self.materialRegistry:getByName(currentMaterial:getParentName())
	end

	local ancestors = {}
	local parent

	for index = #parents, 1, -1 do
		local parentMaterial = parents[index]

		--- @type string?
		local source = getSource(parentMaterial:getShader())
		if source == "" then
			source = nil
		end

		if source or parentMaterial == material then
			table.insert(ancestors, {
				name = parentMaterial:getName(),
				parent = parent,
				source = source,
			})

			parent = parentMaterial:getName()
		end
	end

	return ancestors
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[]
function MaterialShaders:_generateShadeAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getShadeShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @return RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[]
function MaterialShaders:_generateTechniqueAncestors(material, technique)
	return self:_generateAncestors(material, technique.getShaderSource)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[]
function MaterialShaders:_generateLightAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getLightShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.AncestorEntryShaderVariables[]
function MaterialShaders:_generateLightResolveAncestors(material)
	return self:_generateAncestors(
		material,
		PipelineMaterialShaderSource.getResolveShaderSource
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel? RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.impl.MaterialShaders.ShadeShaderVariables
function MaterialShaders:_generateShadeShaderVariables(material, lightModel)
	lightModel = lightModel
		or self.lightModelRegistry:getLightModelForMaterial(material)

	assert(
		lightModel,
		"material %s has no registered light model",
		material:getName()
	)

	return {
		material = {
			name = material:getName(),
			vertex = {
				outputs = self:_generateShadeVertexOutputsShaderVariables(
					material
				),
				builders = self:_generateMaterialBuildFunctionsShaderVariables(
					material
				),
			},
			ancestors = {
				shade = {
					apply = self:_generateShadeAncestors(material),
				},
			},
		},
		path = {
			properties = MaterialShaders._getShadePropertiesIncludePath(
				lightModel:getName(),
				material:getName()
			),
			schema = self.propertySchemas:getSchemaIncludePath(
				material:getName()
			),
		},
		attachments = self:_generateGBufferAttachmentShaderVariables(),
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @return RatScratch.Pipeline.impl.MaterialShaders.TechniqueShaderVariables
function MaterialShaders:_generateTechniqueShaderVariables(material, technique)
	local materialName = material:getName()

	return {
		technique = {
			name = technique.name,
			suffix = technique.suffix,
		},
		material = {
			name = materialName,
			vertex = {
				outputs = self:_generateTechniqueVertexOutputsShaderVariables(
					material
				),
				builders = self:_generateMaterialBuildFunctionsShaderVariables(
					material
				),
			},
			ancestors = {
				[technique.name] = {
					apply = self:_generateTechniqueAncestors(
						material,
						technique
					),
				},
			},
		},
		path = {
			properties = MaterialShaders._getTechniquePropertiesIncludePath(
				technique,
				materialName
			),
			schema = self.propertySchemas:getSchemaIncludePath(materialName),
			vertex = self:_getVertexVariantIncludePath(
				technique.vertexVariantKind,
				material
			),
		},
	}
end

--- @private
--- @return RatScratch.Pipeline.impl.MaterialShaders.OpaqueShaderVariables
function MaterialShaders:_generateOpaqueShaderVariables()
	local positionOutput = "position"
	return {
		material = {
			vertex = {
				outputs = {
					{
						name = positionOutput,
						fields = self:_generateTechniqueVertexOutputFieldsShaderVariables(
							positionOutput
						),
					},
				},
				builders = self:_generateBuildFunctionsShaderVariables({
					[positionOutput] = true,
				}),
			},
		},
		path = {
			vertex = self:_getVertexVariantIncludePath(
				MaterialShaders.VERTEX_VARIANT_KIND_OPAQUE
			),
		},
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.impl.MaterialShaders.LightMaterialShaderVariables
function MaterialShaders:_generateLightMaterialShaderVariables(
	material,
	lightModel
)
	local materialVariables =
		self:_generateMaterialLightModelShaderVariables(material)

	return {
		name = material:getName(),
		properties = materialVariables.properties,
		defaults = materialVariables.defaults,
		path = {
			properties = MaterialShaders._getShadePropertiesIncludePath(
				lightModel:getName(),
				material:getName()
			),
			evaluate = MaterialShaders._getMaterialLightModelIncludePath(
				material:getName(),
				lightModel:getName()
			),
		},
		ancestors = {
			light = {
				apply = self:_generateLightAncestors(material),
				resolve = self:_generateLightResolveAncestors(material),
			},
		},
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.impl.MaterialShaders.ShadeLightShaderVariables
function MaterialShaders:_generateShadeLightShaderVariables(
	material,
	lightModel
)
	local shade = self:_generateShadeShaderVariables(material, lightModel)
	local light =
		self:_generateLightMaterialShaderVariables(material, lightModel)

	return {
		material = {
			name = material:getName(),
			vertex = shade.material.vertex,
			properties = light.properties,
			defaults = light.defaults,
			path = light.path,
			ancestors = {
				shade = shade.material.ancestors.shade,
				light = light.ancestors.light,
			},
		},
		path = shade.path,
		outputFormat = self.pipelineConfig
			:getLightModelProperties()
			:getLightOutputFormat(),
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.impl.MaterialShaders.LightShaderVariables
function MaterialShaders:_generateLightShaderVariables(material, lightModel)
	local instanceIndex =
		self.lightModelRegistry:getLightModelInstanceIndex(material, lightModel)

	assert(
		instanceIndex,
		"material %s has no light model instance for light model %s",
		material:getName(),
		lightModel:getName()
	)

	return {
		material = self:_generateLightMaterialShaderVariables(
			material,
			lightModel
		),
		path = {
			schema = self.propertySchemas:getSchemaIncludePath(
				material:getName()
			),
		},
		attachments = self:_generateGBufferAttachmentShaderVariables(),
		outputFormat = self.pipelineConfig
			:getLightModelProperties()
			:getLightOutputFormat(),
	}
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialShaders:_rebuildMaterialLightModelShaders(baseConfig)
	local result = {}
	for index = 1, self.lightModelRegistry:getMaterialLightModelCount() do
		local material, lightModel =
			self.lightModelRegistry:getMaterialLightModel(index)
		result[MaterialShaders._getMaterialLightModelVirtualPath(
			material:getName(),
			lightModel:getName()
		)] =
			self:_rebuildMaterialTemplateShader(
				lightModel:getTemplateSource("raster"),
				self:_generateMaterialLightModelShaderConfig(
					baseConfig,
					material
				)
			)
	end

	return result
end

--- @private
--- @return RatScratch.Pipeline.impl.MaterialShaders.MaterialsShaderVariables
function MaterialShaders:_generateMaterialsShaderVariables()
	local materials = {}

	--- @type RatScratch.Pipeline.Graphics3D.PipelineMaterial[]
	local sortedMaterials = {}
	for index = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(index)
		self.materialRegistry:verifyParents(material)
		table.insert(sortedMaterials, material)
	end

	--- @type table<RatScratch.Pipeline.Graphics3D.PipelineMaterial, integer>
	local depthByMaterial = {}
	for _, material in ipairs(sortedMaterials) do
		depthByMaterial[material] = self.materialRegistry:getDepth(material)
	end

	Table.sort(sortedMaterials, 1, #sortedMaterials, function(a, b)
		if a == b then
			return 0
		end

		local aDepth = depthByMaterial[a]
		local bDepth = depthByMaterial[b]
		if aDepth < bDepth then
			return -1
		elseif aDepth > bDepth then
			return 1
		end

		return 0
	end)

	for _, material in ipairs(sortedMaterials) do
		local shader = material:getShader()
		local parentMaterial = self.materialRegistry:getParent(material)

		local materialInfo = {
			name = material:getName(),
			parent = parentMaterial and parentMaterial:getName() or "None",
			source = {
				vertex = shader:hasVertexShader()
						and shader:getVertexShaderSource()
					or nil,

				fragment = shader:hasFragmentShader()
						and shader:getFragmentShaderSource()
					or nil,
			},
		}

		table.insert(materials, materialInfo)
	end

	return { materials = materials }
end

--- @private
--- @param path string
--- @param config RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialShaders:_rebuildMaterialTemplateShader(path, config)
	local resource = ResourceLoader.load(
		ShaderFragmentResourceType,
		{ filename = path, options = config }
	)
	if
		not resource:listening(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
	then
		resource:listen(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
		resource:listen(
			ResourceEvent.FREE,
			self._onMaterialTemplateShaderFree,
			self
		)
	end

	return resource
end

--- @private
--- @param event RatScratch.Resource.ResourceEvent
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialShaders:_onMaterialTemplateShaderModify(event, resource)
	self:markMaterialsDirty()
end

--- @private
--- @param event RatScratch.Resource.ResourceEvent
--- @param resource RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialShaders:_onMaterialTemplateShaderFree(event, resource)
	resource:silence(
		ResourceEvent.MODIFY,
		self._onMaterialTemplateShaderModify,
		self
	)
	resource:silence(
		ResourceEvent.FREE,
		self._onMaterialTemplateShaderFree,
		self
	)
end

--- @private
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialShaders:_getSchemaVirtualPaths()
	if self.propertySchemas:getIsPending() then
		return nil
	end

	local virtualPaths = {}

	if not self.propertySchemas:mergeVirtualPaths(virtualPaths) then
		return nil
	end

	return virtualPaths
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @return RatScratch.Pipeline.impl.MaterialShaders.ShadePropertiesShaderVariables
function MaterialShaders:_generateShadePropertiesShaderVariables(
	material,
	lightModel
)
	return {
		material = self:_generateMaterialFieldShaderVariables(
			material,
			lightModel
		),
	}
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @return RatScratch.Pipeline.impl.MaterialShaders.TechniquePropertiesShaderVariables
function MaterialShaders:_generateTechniquePropertiesShaderVariables(material)
	local lightModel =
		self.lightModelRegistry:getLightModelForMaterial(material)

	assert(
		lightModel,
		"material %s has no registered light model",
		material:getName()
	)

	local materialFieldVariables =
		self:_generateMaterialFieldValues(material, lightModel)

	materialFieldVariables.properties = {
		reservedComponents = 0,
		packed = {},
		stores = {},
		loads = {},
		overflow = {},
	}

	return { material = materialFieldVariables }
end

--- @private
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @param materialName string
--- @return string
function MaterialShaders._getTechniquePropertiesVirtualPath(
	technique,
	materialName
)
	return ("generated:/Pipeline/%s/%s/Properties.common.glsl"):format(
		technique.propertiesRoot,
		materialName
	)
end

--- @private
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @param materialName string
--- @return string
function MaterialShaders._getTechniquePropertiesIncludePath(
	technique,
	materialName
)
	return ("@Generated/Pipeline/%s/%s/Properties.common.glsl"):format(
		technique.propertiesRoot,
		materialName
	)
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param variables? table
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialShaders:_generateRasterShaderConfig(
	baseConfig,
	virtualPaths,
	variables
)
	return self:_generateShaderConfig(baseConfig, {
		virtualPaths = virtualPaths,
		variables = variables,
	})
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param variables table
--- @param schemaVirtualPaths? table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialShaders:_getMaterialTemplateShaderConfig(
	baseConfig,
	variables,
	schemaVirtualPaths
)
	return self:_generateShaderConfig(baseConfig, {
		virtualPaths = schemaVirtualPaths,
		variables = variables,
		dependencies = true,
	})
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param fields {
---   virtualPaths?: table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>,
---   variables?: table,
---   dependencies?: boolean,
--- }
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialShaders:_generateShaderConfig(baseConfig, fields)
	return {
		rootPath = baseConfig.rootPath,
		rootPaths = baseConfig.rootPaths,
		virtualPaths = fields.virtualPaths,
		variables = fields.variables,
		dependencies = fields.dependencies,
	}
end

--- @private
--- @param attributes string[]
--- @return RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>
function MaterialShaders:_loadVertexVariantShader(attributes)
	local resource = self.pipelineConfig:loadVertexShader(attributes)
	if
		not resource:listening(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
	then
		resource:listen(
			ResourceEvent.MODIFY,
			self._onMaterialTemplateShaderModify,
			self
		)
		resource:listen(
			ResourceEvent.FREE,
			self._onMaterialTemplateShaderFree,
			self
		)
	end

	return resource
end

--- @private
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>, table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialShaders:_rebuildVertexVariantShaders()
	local visibilityShaders = {}
	local shadeShaders = {}

	visibilityShaders[self:_getVertexVariantPath(
		MaterialShaders.VERTEX_VARIANT_KIND_OPAQUE
	)] =
		self:_loadVertexVariantShader(MaterialShaders.VERTEX_OPAQUE_ATTRIBUTES)

	for _, technique in ipairs(MaterialShaders.TECHNIQUES) do
		for index = 1, self.materialRegistry:getCount() do
			local material = self.materialRegistry:getByIndex(index)
			if technique.isParent(self.materialRegistry, material) then
				visibilityShaders[self:_getVertexVariantPath(
					technique.vertexVariantKind,
					material
				)] =
					self:_loadVertexVariantShader(
						self:_getVertexVariantAttributes(material)
					)
			end
		end
	end

	for index = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(index)
		shadeShaders[self:_getVertexVariantPath(
			MaterialShaders.VERTEX_VARIANT_KIND_SHADE,
			material
		)] =
			self:_loadVertexVariantShader(
				self:_getVertexVariantAttributes(material)
			)
	end

	return visibilityShaders, shadeShaders
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialShaders:_rebuildShadeTemplateShaders(baseConfig)
	local result = {}

	for materialLightModelIndex = 1, self.lightModelRegistry:getMaterialLightModelCount() do
		local material, lightModel =
			self.lightModelRegistry:getMaterialLightModel(
				materialLightModelIndex
			)

		result[MaterialShaders._getShadePropertiesVirtualPath(
			lightModel:getName(),
			material:getName()
		)] =
			self:_rebuildMaterialTemplateShader(
				"@Pipeline/Base/MaterialProperties/MaterialProperties.template.glsl",
				self:_getMaterialTemplateShaderConfig(
					baseConfig,
					self:_generateShadePropertiesShaderVariables(
						material,
						lightModel
					)
				)
			)
	end

	return result
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
function MaterialShaders:_rebuildTechniqueTemplateShaders(baseConfig, technique)
	local result = {}

	for materialIndex = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(materialIndex)
		if technique.isParent(self.materialRegistry, material) then
			result[MaterialShaders._getTechniquePropertiesVirtualPath(
				technique,
				material:getName()
			)] =
				self:_rebuildMaterialTemplateShader(
					"@Pipeline/Base/MaterialProperties/MaterialProperties.template.glsl",
					self:_getMaterialTemplateShaderConfig(
						baseConfig,
						self:_generateTechniquePropertiesShaderVariables(
							material
						)
					)
				)
		end
	end

	return result
end

--- @private
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param variables table
--- @param schemaVirtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @return table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>?
function MaterialShaders:_rebuildMaterialTemplateShadersPass(
	baseConfig,
	variables,
	schemaVirtualPaths
)
	local config = self:_getMaterialTemplateShaderConfig(
		baseConfig,
		variables,
		schemaVirtualPaths
	)

	local result = {
		["generated:/Pipeline/Material/Fragment.common.glsl"] = self:_rebuildMaterialTemplateShader(
			"@Pipeline/Base/Material/Fragment.template.glsl",
			config
		),
		["generated:/Pipeline/Material/Vertex.vert.glsl"] = self:_rebuildMaterialTemplateShader(
			"@Pipeline/Base/Material/Vertex.template.glsl",
			config
		),
		[MaterialShaders.APPLY_LIGHTS_VIRTUAL_PATH] = self:_rebuildMaterialTemplateShader(
			"@Pipeline/Base/Light/ApplyLights.template.glsl",
			config
		),
	}

	local success = self.propertySchemas:mergeVirtualShaders(result)
	success = success and self.pipelineConfig:mergeVirtualShaders(result)

	if not success then
		return nil
	end

	return result
end

--- @private
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param ... table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return boolean
function MaterialShaders:_mergeVirtualPaths(virtualPaths, ...)
	for sourceIndex = 1, select("#", ...) do
		local shaderFragmentResources = select(sourceIndex, ...)

		for _, shaderFragmentResource in pairs(shaderFragmentResources) do
			if not shaderFragmentResource:getIsReady() then
				return false
			end
		end
	end

	for sourceIndex = 1, select("#", ...) do
		local shaderFragmentResources = select(sourceIndex, ...)

		for filename, shaderFragmentResource in pairs(shaderFragmentResources) do
			virtualPaths[filename] = {
				source = shaderFragmentResource:get().source,
				dependencies = ResourceLoader.getDependencies(
					shaderFragmentResource:getID()
				) or {},
			}
		end
	end

	return true
end

--- @private
--- @param ... table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
function MaterialShaders:_getShaderVirtualPaths(...)
	local virtualPaths = {}

	assert(
		self:_mergeVirtualPaths(virtualPaths, ...),
		"virtual shader pool is not ready"
	)

	return virtualPaths
end

--- @private
--- @param requested table<string, boolean>
--- @param virtualPathOverrides? table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @param ... table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialShaders:_resolveScopedVirtualPaths(
	requested,
	virtualPathOverrides,
	...
)
	local virtualPaths = {}

	for requestedPath in pairs(requested) do
		local shaderFragmentResource = virtualPathOverrides
			and virtualPathOverrides[requestedPath]

		if shaderFragmentResource == nil then
			for sourceIndex = 1, select("#", ...) do
				local bucketResource = select(sourceIndex, ...)[requestedPath]

				if bucketResource ~= nil then
					shaderFragmentResource = bucketResource
					break
				end
			end
		end

		if
			shaderFragmentResource == nil
			or not shaderFragmentResource:getIsReady()
		then
			return nil
		end

		virtualPaths[requestedPath] = {
			source = shaderFragmentResource:get().source,
			dependencies = ResourceLoader.getDependencies(
				shaderFragmentResource:getID()
			) or {},
		}
	end

	return virtualPaths
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param lightModel RatScratch.Pipeline.LightModel
--- @param extraVirtualPaths table<string, boolean>
--- @param virtualPathOverrides? table<string, RatScratch.Resource.Resource<RatScratch.Pipeline.ShaderFragment>>
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialShaders:_getComputeVirtualPaths(
	material,
	lightModel,
	extraVirtualPaths,
	virtualPathOverrides
)
	local lightModelName = lightModel:getName()
	local materialName = material:getName()

	local schemaVirtualShaders =
		self.propertySchemas:getSchemaVirtualShaders(materialName)

	local requested = {}
	for virtualPath in pairs(schemaVirtualShaders) do
		requested[virtualPath] = true
	end
	requested[MaterialShaders._getShadePropertiesVirtualPath(
		lightModelName,
		materialName
	)] =
		true
	for extraVirtualPath in pairs(extraVirtualPaths) do
		requested[extraVirtualPath] = true
	end
	if virtualPathOverrides then
		for virtualPath in pairs(virtualPathOverrides) do
			requested[virtualPath] = true
		end
	end

	return self:_resolveScopedVirtualPaths(
		requested,
		virtualPathOverrides,
		schemaVirtualShaders,
		self.virtualShaders.deferred,
		self.virtualShaders.shade
	)
end

--- @private
--- @param material RatScratch.Pipeline.Graphics3D.PipelineMaterial
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @return table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>?
function MaterialShaders:_getTechniqueVirtualPaths(material, technique)
	local materialName = material:getName()
	local schemaVirtualShaders =
		self.propertySchemas:getSchemaVirtualShaders(materialName)

	local requested = {}
	for virtualPath in pairs(schemaVirtualShaders) do
		requested[virtualPath] = true
	end
	requested[MaterialShaders._getTechniquePropertiesVirtualPath(
		technique,
		materialName
	)] =
		true
	requested[self:_getVertexVariantPath(technique.vertexVariantKind, material)] =
		true

	return self:_resolveScopedVirtualPaths(
		requested,
		nil,
		schemaVirtualShaders,
		self.virtualShaders[technique.virtualBucket]
	)
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
function MaterialShaders:_rebuildDeferredShaders(
	qualityPreset,
	baseConfig,
	virtualPaths
)
	local config = self:_generateRasterShaderConfig(baseConfig, virtualPaths)

	return {
		draw = self.pipelineRuntime:loadShader(
			"@Pipeline/Base/Deferred/Fragment.frag.glsl",
			"@Pipeline/Base/Vertex/Vertex.vert.glsl",
			qualityPreset,
			config
		),
		light = self.pipelineRuntime:loadShader(
			"@Pipeline/Base/Deferred/Light.frag.glsl",
			"@Pipeline/Base/Deferred/Light.vert.glsl",
			qualityPreset,
			config
		),
	}
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
function MaterialShaders:_rebuildForwardShaders(
	qualityPreset,
	baseConfig,
	virtualPaths,
	technique
)
	local config = self:_generateRasterShaderConfig(baseConfig, virtualPaths)

	return {
		draw = self.pipelineRuntime:loadShader(
			MaterialShaders.FORWARD_PATHS_BY_TECHNIQUE[technique],
			"@Pipeline/Base/Vertex/Vertex.vert.glsl",
			qualityPreset,
			config
		),
	}
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param virtualPaths table<string, RatScratch.Graphics.ShaderPreprocessOptionsVirtualPathWithDependencies>
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
function MaterialShaders:_rebuildDepthShaders(
	qualityPreset,
	baseConfig,
	virtualPaths,
	technique
)
	local config = self:_generateRasterShaderConfig(baseConfig, virtualPaths)

	return {
		draw = self.pipelineRuntime:loadShader(
			MaterialShaders.DEPTH_PATHS_BY_TECHNIQUE[technique],
			"@Pipeline/Base/Vertex/Vertex.vert.glsl",
			qualityPreset,
			config
		),
	}
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialShaders:_rebuildVisibilityOpaqueShader(
	qualityPreset,
	baseConfig
)
	local variantPath =
		self:_getVertexVariantPath(MaterialShaders.VERTEX_VARIANT_KIND_OPAQUE)
	local virtualPaths = self:_resolveScopedVirtualPaths(
		{ [variantPath] = true },
		nil,
		self.virtualShaders.visibility
	)

	assert(
		virtualPaths,
		"virtual shader pool is not ready for opaque visibility"
	)

	local config = self:_generateRasterShaderConfig(
		baseConfig,
		virtualPaths,
		self:_generateOpaqueShaderVariables()
	)

	return self.pipelineRuntime:loadShader(
		MaterialShaders.VISIBILITY_OPAQUE_PATHS.fragment,
		MaterialShaders.VISIBILITY_OPAQUE_PATHS.vertex,
		qualityPreset,
		config
	)
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialShaders:_rebuildShadowOpaqueShader(qualityPreset, baseConfig)
	local variantPath =
		self:_getVertexVariantPath(MaterialShaders.VERTEX_VARIANT_KIND_OPAQUE)
	local virtualPaths = self:_resolveScopedVirtualPaths(
		{ [variantPath] = true },
		nil,
		self.virtualShaders.shadow
	)

	assert(virtualPaths, "virtual shader pool is not ready for opaque shadow")

	local config = self:_generateRasterShaderConfig(
		baseConfig,
		virtualPaths,
		self:_generateOpaqueShaderVariables()
	)

	return self.pipelineRuntime:loadShader(
		MaterialShaders.SHADOW_OPAQUE_PATHS.fragment,
		MaterialShaders.SHADOW_OPAQUE_PATHS.vertex,
		qualityPreset,
		config
	)
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @param technique RatScratch.Pipeline.impl.MaterialShaders.Technique
--- @param fragmentPath string
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialShaders:_rebuildTechniqueShaders(
	qualityPreset,
	baseConfig,
	technique,
	fragmentPath
)
	local result = {}

	for materialIndex = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(materialIndex)
		if technique.isParent(self.materialRegistry, material) then
			local virtualPaths =
				self:_getTechniqueVirtualPaths(material, technique)
			assert(
				virtualPaths,
				"virtual shader pool is not ready for %s material %s",
				technique.name,
				material:getName()
			)

			local config = self:_getMaterialTemplateShaderConfig(
				baseConfig,
				self:_generateTechniqueShaderVariables(material, technique),
				virtualPaths
			)

			result[materialIndex] = self.pipelineRuntime:loadShader(
				fragmentPath,
				technique.vertexPath,
				qualityPreset,
				config
			)
		end
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialShaders:_rebuildShadeShaders(qualityPreset, baseConfig)
	local result = {}

	for materialIndex = 1, self.materialRegistry:getCount() do
		local material = self.materialRegistry:getByIndex(materialIndex)
		local variables = self:_generateShadeShaderVariables(material)
		local shadeVariantPath = self:_getVertexVariantPath(
			MaterialShaders.VERTEX_VARIANT_KIND_SHADE,
			material
		)
		local shadeVariantResource = self.virtualShaders.shade[shadeVariantPath]
		assert(
			shadeVariantResource,
			"shade vertex variant is not ready for material %s",
			material:getName()
		)
		local lightModel =
			self.lightModelRegistry:getLightModelForMaterial(material)

		assert(
			lightModel,
			"material %s has no registered light model",
			material:getName()
		)

		local virtualPaths = self:_getComputeVirtualPaths(
			material,
			lightModel,
			{},
			{
				[MaterialShaders.VERTEX_FULL_VIRTUAL_PATH] = shadeVariantResource,
			}
		)

		assert(
			virtualPaths,
			"virtual shader pool is not ready for material %s",
			material:getName()
		)

		result[materialIndex] = self.pipelineRuntime:loadComputeShader(
			"@Pipeline/Base/Opaque/Shade.compute.glsl",
			qualityPreset,
			self:_generateShaderConfig(baseConfig, {
				virtualPaths = virtualPaths,
				variables = variables,
			})
		)
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialShaders:_rebuildLightShaders(qualityPreset, baseConfig)
	local result = {}

	for lightModelInstanceIndex = 1, self.lightModelRegistry:getLightModelInstanceCount() do
		local lightModelInstance =
			self.lightModelRegistry:getLightModelInstanceByIndex(
				lightModelInstanceIndex
			)
		local material = lightModelInstance:getMaterial()
		local lightModel = lightModelInstance:getLightModel()

		local variables =
			self:_generateLightShaderVariables(material, lightModel)
		local virtualPaths =
			self:_getComputeVirtualPaths(material, lightModel, {
				[MaterialShaders._getMaterialLightModelVirtualPath(
					material:getName(),
					lightModel:getName()
				)] = true,
			})

		assert(
			virtualPaths,
			"virtual shader pool is not ready for light model %s",
			lightModel:getName()
		)

		result[lightModelInstanceIndex] =
			self.pipelineRuntime:loadComputeShader(
				"@Pipeline/Base/Opaque/Light.compute.glsl",
				qualityPreset,
				self:_generateShaderConfig(baseConfig, {
					virtualPaths = virtualPaths,
					variables = variables,
				})
			)
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
--- @return table<integer, RatScratch.Resource.Resource<love.Shader>>
function MaterialShaders:_rebuildShadeLightShaders(qualityPreset, baseConfig)
	local result = {}

	for materialLightModelIndex = 1, self.lightModelRegistry:getMaterialLightModelCount() do
		local material, lightModel =
			self.lightModelRegistry:getMaterialLightModel(
				materialLightModelIndex
			)

		local variables =
			self:_generateShadeLightShaderVariables(material, lightModel)
		local shadeVariantResource =
			self.virtualShaders.shade[self:_getVertexVariantPath(
				MaterialShaders.VERTEX_VARIANT_KIND_SHADE,
				material
			)]
		assert(
			shadeVariantResource,
			"shade vertex variant is not ready for material %s",
			material:getName()
		)
		local virtualPaths = self:_getComputeVirtualPaths(
			material,
			lightModel,
			{
				[MaterialShaders._getMaterialLightModelVirtualPath(
					material:getName(),
					lightModel:getName()
				)] = true,
			},
			{
				[MaterialShaders.VERTEX_FULL_VIRTUAL_PATH] = shadeVariantResource,
			}
		)

		assert(
			virtualPaths,
			"virtual shader pool is not ready for material %s",
			material:getName()
		)

		result[materialLightModelIndex] =
			self.pipelineRuntime:loadComputeShader(
				"@Pipeline/Base/Translucent/ShadeLight.compute.glsl",
				qualityPreset,
				self:_generateShaderConfig(baseConfig, {
					virtualPaths = virtualPaths,
					variables = variables,
				})
			)
	end

	return result
end

--- @private
--- @param qualityPreset string
--- @param baseConfig RatScratch.Graphics.ShaderPreprocessOptions
function MaterialShaders:_rebuildShaders(qualityPreset, baseConfig)
	local deferredVirtualPaths =
		self:_getShaderVirtualPaths(self.virtualShaders.deferred)
	local forwardVirtualPaths =
		self:_getShaderVirtualPaths(self.virtualShaders.forward)
	local depthVirtualPaths =
		self:_getShaderVirtualPaths(self.virtualShaders.depth)

	self.shaders[qualityPreset] = {
		deferred = {
			opaque = self:_rebuildDeferredShaders(
				qualityPreset,
				baseConfig,
				deferredVirtualPaths
			),
		},
		forward = {
			opaque = self:_rebuildForwardShaders(
				qualityPreset,
				baseConfig,
				forwardVirtualPaths,
				"opaque"
			),
			blend = self:_rebuildForwardShaders(
				qualityPreset,
				baseConfig,
				forwardVirtualPaths,
				"blend"
			),
			mask = self:_rebuildForwardShaders(
				qualityPreset,
				baseConfig,
				forwardVirtualPaths,
				"mask"
			),
		},
		depth = {
			opaque = self:_rebuildDepthShaders(
				qualityPreset,
				baseConfig,
				depthVirtualPaths,
				"opaque"
			),
			mask = self:_rebuildDepthShaders(
				qualityPreset,
				baseConfig,
				depthVirtualPaths,
				"mask"
			),
		},
		shadow = {
			opaque = {
				draw = self:_rebuildShadowOpaqueShader(
					qualityPreset,
					baseConfig
				),
			},
			mask = self:_rebuildTechniqueShaders(
				qualityPreset,
				baseConfig,
				MaterialShaders.TECHNIQUE_MASK,
				MaterialShaders.TECHNIQUE_MASK.fragmentPaths.shadow
			),
		},
		visibility = {
			opaque = {
				draw = self:_rebuildVisibilityOpaqueShader(
					qualityPreset,
					baseConfig
				),
			},
			mask = self:_rebuildTechniqueShaders(
				qualityPreset,
				baseConfig,
				MaterialShaders.TECHNIQUE_MASK,
				MaterialShaders.TECHNIQUE_MASK.fragmentPaths.visibility
			),
			blend = self:_rebuildTechniqueShaders(
				qualityPreset,
				baseConfig,
				MaterialShaders.TECHNIQUE_BLEND,
				MaterialShaders.TECHNIQUE_BLEND.fragmentPaths.visibility
			),
		},
	}

	self.computeShaders[qualityPreset] = {
		shade = self:_rebuildShadeShaders(qualityPreset, baseConfig),
		light = self:_rebuildLightShaders(qualityPreset, baseConfig),
		shadeLight = self:_rebuildShadeLightShaders(qualityPreset, baseConfig),
	}

	self:_validateShaderCompatibility(qualityPreset, "shade")
	self:_validateShaderCompatibility(qualityPreset, "light")
	self:_validateShaderCompatibility(qualityPreset, "shadeLight")
end

--- @private
--- @param qualityPreset string
--- @param stage string
function MaterialShaders:_validateShaderCompatibility(qualityPreset, stage)
	local threadgroupSize
	local count
	if stage == "shade" then
		count = self.materialRegistry:getCount()
	elseif stage == "shadeLight" then
		count = self.lightModelRegistry:getMaterialLightModelCount()
	else
		count = self.lightModelRegistry:getLightModelInstanceCount()
	end

	for index = 1, count do
		local shaderResource =
			self:getComputeShader(qualityPreset, stage, index)

		if shaderResource and shaderResource:getIsReady() then
			local localX, localY =
				shaderResource:get():getLocalThreadgroupSize()
			local size = stage == "light" and localX * localY or localX

			if not threadgroupSize then
				threadgroupSize = size
			else
				assert(
					threadgroupSize == size,
					"%s shader %d has local threadgroup size %d but an earlier shader used %d",
					stage,
					index,
					size,
					threadgroupSize
				)
			end
		end
	end
end

--- @private
--- @return RatScratch.Graphics.ShaderPreprocessOptions
function MaterialShaders:_getShaderPreprocessorBaseConfig()
	self.baseConfig = self.baseConfig or PipelineConfig.getDefaultShaderRoots()

	return self.baseConfig
end

--- @private
--- @return boolean, boolean
function MaterialShaders:_buildVirtualShaders()
	local isRelocated = self.propertySchemas:update()

	local schemaVirtualPaths = self:_getSchemaVirtualPaths()
	if schemaVirtualPaths == nil then
		return false, isRelocated
	end

	local variables = self:_generateMaterialsShaderVariables()
	local baseConfig = self:_getShaderPreprocessorBaseConfig()

	local materialShaders = self:_rebuildMaterialTemplateShadersPass(
		baseConfig,
		variables,
		schemaVirtualPaths
	)
	local shadeShaders = self:_rebuildShadeTemplateShaders(baseConfig)
	local techniqueTemplateShaders = {}
	for _, technique in ipairs(MaterialShaders.TECHNIQUES) do
		techniqueTemplateShaders[technique.virtualBucket] =
			self:_rebuildTechniqueTemplateShaders(baseConfig, technique)
	end

	if materialShaders == nil or shadeShaders == nil then
		return false, isRelocated
	end

	local visibilityVertexVariants, shadeVertexVariants =
		self:_rebuildVertexVariantShaders()

	local deferredShaders = Table.cloneHash(materialShaders)
	local forwardShaders = Table.cloneHash(materialShaders)
	local depthShaders = Table.cloneHash(materialShaders)
	local visibilityShaders = Table.cloneHash(materialShaders)
	local shadowShaders = Table.cloneHash(materialShaders)
	local techniqueShaders = {}
	for _, technique in ipairs(MaterialShaders.TECHNIQUES) do
		techniqueShaders[technique.virtualBucket] = {}
	end
	visibilityShaders[MaterialShaders.APPLY_LIGHTS_VIRTUAL_PATH] = nil
	shadowShaders[MaterialShaders.APPLY_LIGHTS_VIRTUAL_PATH] = nil
	for filename, shaderFragmentResource in pairs(visibilityVertexVariants) do
		visibilityShaders[filename] = shaderFragmentResource
		shadowShaders[filename] = shaderFragmentResource
		for _, bucket in pairs(techniqueShaders) do
			bucket[filename] = shaderFragmentResource
		end
	end
	for _, technique in ipairs(MaterialShaders.TECHNIQUES) do
		for filename, shaderFragmentResource in
			pairs(techniqueTemplateShaders[technique.virtualBucket])
		do
			techniqueShaders[technique.virtualBucket][filename] =
				shaderFragmentResource
		end
	end
	for filename, shaderFragmentResource in pairs(shadeVertexVariants) do
		shadeShaders[filename] = shaderFragmentResource
	end

	local evaluateShaders = self:_rebuildMaterialLightModelShaders(baseConfig)
	for filename, shaderFragmentResource in pairs(evaluateShaders) do
		deferredShaders[filename] = shaderFragmentResource
	end

	self.virtualShaders = {
		deferred = deferredShaders,
		forward = forwardShaders,
		depth = depthShaders,
		visibility = visibilityShaders,
		shadow = shadowShaders,
		mask = techniqueShaders.mask,
		blend = techniqueShaders.blend,
		shade = shadeShaders,
	}

	return true, isRelocated
end

--- @private
function MaterialShaders:_rebuildMaterialShaders()
	local baseConfig = self:_getShaderPreprocessorBaseConfig()

	for i = 1, self.pipelineRuntime:getQualityPresetCount() do
		self:_rebuildShaders(
			self.pipelineRuntime:getQualityPreset(i),
			baseConfig
		)
	end
end

--- @private
--- @return boolean
function MaterialShaders:_getIsVirtualShaderPoolReady()
	if self.virtualShaders == nil then
		return false
	end

	for _, shaderFragmentResources in pairs(self.virtualShaders) do
		for _, shaderFragmentResource in pairs(shaderFragmentResources) do
			if not shaderFragmentResource:getIsReady() then
				return false
			end
		end
	end

	return true
end

--- @param qualityPreset string
--- @param stage RatScratch.Pipeline.MaterialPipeline.ShaderStage
--- @param shaderIndex integer
--- @return RatScratch.Resource.Resource<love.Shader>?
function MaterialShaders:getComputeShader(qualityPreset, stage, shaderIndex)
	local shaders = self.computeShaders[qualityPreset]

	return shaders and shaders[stage] and shaders[stage][shaderIndex] or nil
end

--- @param qualityPreset string
--- @param pass RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- @return boolean
function MaterialShaders:getIsPending(qualityPreset, pass, technique)
	if self.isMaterialsDirty or self.isVirtualShadersDirty then
		return true
	end

	local passShaders = self.shaders[qualityPreset]
		and self.shaders[qualityPreset][pass]
	local techniqueShaders = passShaders and passShaders[technique]
	if not techniqueShaders then
		return true
	end

	for _, resource in pairs(techniqueShaders) do
		if not resource:getIsReady() then
			return true
		end
	end

	return false
end

--- @param qualityPreset string
--- @param pass RatScratch.Pipeline.MaterialPipeline.ShaderPass
--- @param technique RatScratch.Pipeline.MaterialPipeline.ShaderTechnique
--- @param slot RatScratch.Pipeline.MaterialPipeline.ShaderSlot
--- @return RatScratch.Resource.Resource<love.Shader>
function MaterialShaders:getShader(qualityPreset, pass, technique, slot)
	return (
		self.shaders[qualityPreset]
		and self.shaders[qualityPreset][pass]
		and self.shaders[qualityPreset][pass][technique]
		and self.shaders[qualityPreset][pass][technique][slot]
	) or MaterialShaders.DUMMY_SHADER_RESOURCE
end

--- @return boolean
function MaterialShaders:flush()
	local isRelocated = false
	if self.isVirtualShadersDirty then
		local isBuilt
		isBuilt, isRelocated = self:_buildVirtualShaders()
		if isBuilt then
			self.isVirtualShadersDirty = false
		end
	end

	if
		self.isMaterialsDirty
		and not self.isVirtualShadersDirty
		and self:_getIsVirtualShaderPoolReady()
	then
		self:_rebuildMaterialShaders()
		self.isMaterialsDirty = false
	end

	return isRelocated
end

return MaterialShaders
