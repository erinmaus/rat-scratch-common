#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Types/Materials.common.glsl"

restrict readonly buffer rat_MaterialInstancesBuffer
{
	RatScratchPipelineMaterialInstance rat_MaterialInstances[];
};

restrict readonly buffer rat_MaterialDefinitionsBuffer
{
	RatScratchPipelineMaterialDefinition rat_MaterialDefinitions[];
};

uint ratGetMaterialPropertyUniformsBase(in RatScratchPipelineDraw draw)
{
	return rat_MaterialInstances[rat_MeshInstances[draw.meshInstanceIndex].materialInstanceIndex].propertyIndexCount.x;
}
