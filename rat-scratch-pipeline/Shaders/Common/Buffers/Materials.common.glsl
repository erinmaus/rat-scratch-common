#include "@Pipeline/Common/Types/Materials.common.glsl"

restrict readonly buffer rat_MaterialInstancesBuffer
{
	RatScratchPipelineMaterialInstance rat_MaterialInstances[];
};

restrict readonly buffer rat_MaterialDefinitionsBuffer
{
	RatScratchPipelineMaterialDefinition rat_MaterialDefinitions[];
};
