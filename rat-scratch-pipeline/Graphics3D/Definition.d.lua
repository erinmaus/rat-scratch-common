--- @meta

--- @class RatScratch.Pipeline.Graphics3D.PipelineSceneDefinition
--- @field public models? RatScratch.Pipeline.Graphics3D.PipelineModelDefinition[]
--- @field public skeletons? RatScratch.Graphics.Graphics3D.SkeletonDefinition[]
--- @field public animations? RatScratch.Pipeline.Graphics3D.PipelineSceneAnimationDefinition[]
local PipelineSceneDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineSceneAnimationDefinition
--- @field public skeleton RatScratch.Graphics.Graphics3D.SkeletonDefinition
--- @field public animations RatScratch.Graphics.Graphics3D.AnimationDefinition[]
local PipelineSceneSkeletonDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineModelDefinition
--- @field public name string
--- @field public meshes RatScratch.Pipeline.Graphics3D.PipelineMeshDefinition[]
--- @field public transform? love.Transform
--- @field public skeleton? RatScratch.Graphics.Graphics3D.SkeletonDefinition
local PipelineModelDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineMeshDefinition
--- @field public vertexCount integer
--- @field public indexCount integer
--- @field public vertices table<string, love.Data>
--- @field public indices love.Data
--- @field public meshletIndices love.Data
--- @field public lod RatScratch.Pipeline.Graphics3D.PipelineLODDefinition[]
--- @field public material RatScratch.Graphics.Graphics3D.MaterialDefinition
--- @field public blas RatScratch.Pipeline.Graphics3D.PipelineBLASDefinition
local PipelineMeshDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineBLASDefinition
--- @field public nodes love.Data
--- @field public indices love.Data
--- @field public minBounds RatScratch.Math.Vector3
--- @field public maxBounds RatScratch.Math.Vector3
local PipelineBLASDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineLODDefinition
--- @field public clusters love.Data
--- @field public groups love.Data
--- @field public nodes love.Data
--- @field public rootNodeCount integer
local PipelineLODDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinition : RatScratch.Pipeline.Buffer.PropertyBufferSchemaDefinition
--- @field public passes RatScratch.Pipeline.Graphics3D.PipelineMaterial.Pass[]
--- @field public features RatScratch.Pipeline.Graphics3D.PipelineMaterial.Feature[]
--- @field public shader? RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionShaderSource
--- @field public uniforms RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionUniform[]
--- @field public properties string[]
--- @field public vertexOutputs? RatScratch.Pipeline.Graphics3D.MaterialVertexOutputDefinition[]
local PipelineMaterialDefinition = {}

--- @class RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionShaderSource
--- @field public vertex? string
--- @field public fragment? string
--- @field public light? string
--- @field public shade? string
--- @field public resolve? string
--- @field public mask? string
--- @field public blend? string
local PipelineMaterialDefinitionShaderSource = {}

--- @alias RatScratch.Pipeline.Graphics3D.MaterialVertexOutputDefinition string | { output: string, gradients?: boolean }

--- @class RatScratch.Pipeline.Graphics3D.MaterialVertexOutput
--- @field public output string
--- @field public gradients boolean
local MaterialVertexOutput = {}

--- @alias RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionUniformFormat RatScratch.Graphics.Graphics3D.BufferAttributeFormat | "texture"

--- @class RatScratch.Pipeline.Graphics3D.PipelineMaterialDefinitionUniform : RatScratch.Pipeline.Buffer.PropertyBufferSchemaDefinitionUniform
local PipelineMaterialDefinitionUniform = {}
