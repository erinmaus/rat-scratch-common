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

uint ratMaterialGetParentShader(uint materialDefinition, uint shaderSource)
{
	if (shaderSource == RAT_SCRATCH_SHADER_SOURCE_MASK)
	{
		return rat_MaterialDefinitions[materialDefinition].maskMaterialDefinitionIndex;
	}

	if (shaderSource == RAT_SCRATCH_SHADER_SOURCE_BLEND)
	{
		return rat_MaterialDefinitions[materialDefinition].blendMaterialDefinitionIndex;
	}

	return materialDefinition;
}
