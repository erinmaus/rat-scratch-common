--- @meta

--- @class RatScratch.Pipeline.PipelineDefinition
--- @field public pipeline RatScratch.Pipeline.PipelineDefinitionConfig
--- @field public mesh RatScratch.Pipeline.PipelineDefinitionMeshConfig
--- @field public shader? RatScratch.Pipeline.PipelineMeshShaderDefinition
--- @field public material? RatScratch.Pipeline.LightModelPropertiesDefinition
local PipelineDefinition = {}

--- @class RatScratch.Pipeline.PipelineDefinitionConfig
--- @field public version string
local PipelineDefinitionConfig = {}

--- @class RatScratch.Pipeline.PipelineDefinitionMeshConfig
--- @field public meshletFormat RatScratch.Pipeline.PipelineDefinitionMeshletFormat
--- @field public vertexBuffers RatScratch.Pipeline.PipelineDefinitionVertexBuffer[]
--- @field public indexBuffer RatScratch.Pipeline.PipelineDefinitionIndexBuffer
local PipelineDefinitionMeshConfig = {}

--- @class RatScratch.Pipeline.PipelineDefinitionMeshletFormat
--- @field public triangleCount integer
local PipelineDefinitionMeshletFormat = {}

--- @alias RatScratch.Pipeline.PipelineDefinitionVertexBufferRole
--- | "static"
--- | "skinned"

--- @class RatScratch.Pipeline.PipelineDefinitionVertexBuffer
--- @field public role RatScratch.Pipeline.PipelineDefinitionVertexBufferRole
--- @field public buffer string
--- @field public format RatScratch.Pipeline.PipelineDefinitionVertexBufferAttribute[]
local PipelineDefinitionVertexBuffer = {}

--- @class RatScratch.Pipeline.PipelineDefinitionVertexBufferAttribute
--- @field public role string
--- @field public name string
--- @field public buffer string
--- @field public inputFormat RatScratch.Graphics.Graphics3D.BufferAttributeFormat
--- @field public vertexFormat RatScratch.Graphics.Graphics3D.BufferAttributeFormat
--- @field public transform? RatScratch.Pipeline.PipelineDefinitionVertexBufferAttributeTransform
local PipelineDefinitionVertexBufferAttribute = {}

--- @class RatScratch.Pipeline.PipelineDefinitionVertexBufferAttributeTransform
--- @field public from string
--- @field public to string
local PipelineDefinitionVertexBufferAttributeTransform = {}

--- @class RatScratch.Pipeline.PipelineDefinitionIndexBuffer
--- @field public name string
--- @field public buffer string
--- @field public format RatScratch.Graphics.Graphics3D.BufferAttributeFormat
local PipelineDefinitionIndexBuffer = {}

--- @class RatScratch.Pipeline.MeshShaderFieldDefinition
--- @field public format RatScratch.Graphics.Graphics3D.BufferAttributeFormat
--- @field public name string
--- @field public gradient? "auto" | "always"
local MeshShaderFieldDefinition = {}

--- @class RatScratch.Pipeline.MeshShaderOutputFieldsDefinition
--- @field public output string
--- @field public format RatScratch.Pipeline.MeshShaderFieldDefinition[]
local MeshShaderOutputFieldsDefinition = {}

--- @class RatScratch.Pipeline.MeshShaderFunctionDefinition
--- @field public role string
--- @field public output string
--- @field public source string
--- @field public attributes string[]
local MeshShaderFunctionDefinition = {}

--- @class RatScratch.Pipeline.PipelineMeshShaderDefinition
--- @field public outputs string[]
--- @field public fields RatScratch.Pipeline.MeshShaderOutputFieldsDefinition[]
--- @field public functions RatScratch.Pipeline.MeshShaderFunctionDefinition[]
local PipelineMeshShaderDefinition = {}

--- @class RatScratch.Pipeline.PipelineRuntimeDefinition
--- @field public runtime RatScratch.Pipeline.PipelineRuntimeConfig
local PipelineRuntime = {}

--- @class RatScratch.Pipeline.PipelineRuntimeConfig
--- @field qualityPresets string[]
--- @field defaultQualityPreset string
--- @field properties RatScratch.Pipeline.PipelineRuntimeConfigProperty[]
--- @field settings RatScratch.Pipeline.PipelineRuntimeConfigSetting[]
local PipelineRuntimeConfig = {}

--- @class RatScratch.Pipeline.PipelineRuntimeConfigProperty
--- @field public key string
--- @field public identifier string
--- @field public format RatScratch.Graphics.Graphics3D.BufferAttributeFormat | "boolean"
--- @field public default (number | integer | boolean)[]
local PipelineRuntimeConfigProperty = {}

--- @class RatScratch.Pipeline.PipelineRuntimeConfigSetting
--- @field public key string
--- @field public properties string[]
--- @field public presets RatScratch.Pipeline.PipelineRuntimeConfigSettingPreset
local PipelineRuntimeConfigSetting = {}

--- @alias RatScratch.Pipeline.PipelineRuntimeConfigSettingPreset table<string, table<string, table<string, (number | integer | boolean)[]>>>

--- @class RatScratch.Pipeline.LightModelDefinition
--- @field public model RatScratch.Pipeline.LightModelDefinitionModel
local LightModelDefinition = {}

--- @class RatScratch.Pipeline.LightModelDefinitionModel
--- @field public name string
--- @field public properties string[]
--- @field public shader RatScratch.Pipeline.LightModelDefinitionShader
local LightModelDefinitionModel = {}

--- @class RatScratch.Pipeline.LightModelDefinitionShader
--- @field public raster string
--- @field public ray? string
local LightModelDefinitionShader = {}

--- @class RatScratch.Pipeline.LightModelPropertiesDefinition
--- @field public properties RatScratch.Pipeline.LightModelPropertiesDefinitionProperty[]
--- @field public gbuffer? RatScratch.Pipeline.LightModelPropertiesDefinitionGBuffer
--- @field public lightOutputFormat RatScratch.Graphics.PixelFormat.Format
local LightModelPropertiesDefinition = {}

--- @class RatScratch.Pipeline.LightModelPropertiesDefinitionProperty
--- @field public property string
--- @field public format? string
--- @field public unpackedFormat? string
--- @field public packedFormat? string
--- @field public transform? RatScratch.Pipeline.LightModelPropertiesDefinitionTransform
--- @field public value number | number[]
local LightModelPropertiesDefinitionProperty = {}

--- @class RatScratch.Pipeline.LightModelPropertiesDefinitionTransform
--- @field public to string
--- @field public from string
local LightModelPropertiesDefinitionTransform = {}

--- @class RatScratch.Pipeline.LightModelPropertiesDefinitionGBuffer
--- @field public depth? RatScratch.Pipeline.LightModelPropertiesDefinitionGBufferDepth
--- @field public color RatScratch.Pipeline.LightModelPropertiesDefinitionAttachment[]
local LightModelPropertiesDefinitionGBuffer = {}

--- @class RatScratch.Pipeline.LightModelPropertiesDefinitionGBufferDepth
--- @field public format love.PixelFormat
local LightModelPropertiesDefinitionGBufferDepth = {}

--- @class RatScratch.Pipeline.LightModelPropertiesDefinitionAttachment
--- @field public name string
--- @field public format RatScratch.Graphics.PixelFormat.Format
--- @field public channels RatScratch.Pipeline.LightModelPropertiesDefinitionChannel[]
local LightModelPropertiesDefinitionAttachment = {}

--- @alias RatScratch.Pipeline.LightModelPropertiesDefinitionChannel [string, integer?, integer?]
