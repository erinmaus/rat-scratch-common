const uint RAT_SCRATCH_PIPELINE_ALPHA_MODE_OPAQUE = 0;
const uint RAT_SCRATCH_PIPELINE_ALPHA_MODE_BLEND = 1;
const uint RAT_SCRATCH_PIPELINE_ALPHA_MODE_MASK = 2;

const uint RAT_SCRATCH_SHADER_SOURCE_SELF = 0u;
const uint RAT_SCRATCH_SHADER_SOURCE_MASK = 1u;
const uint RAT_SCRATCH_SHADER_SOURCE_BLEND = 2u;

struct RatScratchPipelineMaterialInstance
{
	uint materialDefinitionIndex;
	uint alphaMode;
	uvec2 propertyIndexCount;
	uint lightModelInstanceIndex;
	uint materialLightModelIndex;
};

struct RatScratchPipelineMaterialDefinition
{
	uint lightModelIndex;
	uint reservedComponents;
	uint maskMaterialDefinitionIndex;
	uint blendMaterialDefinitionIndex;
};
