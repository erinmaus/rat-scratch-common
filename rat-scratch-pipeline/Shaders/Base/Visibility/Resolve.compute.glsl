#pragma language glsl4

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

layout(rg32ui) restrict readonly uniform uimage2DArray rat_Visibility;

layout(rg32ui) restrict writeonly uniform uimage2DArray rat_GBufferBuiltin;

restrict buffer rat_MaterialPixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_MaterialPixelCounts[];
};

restrict buffer rat_LightModelInstancePixelCountsBuffer
{
	RatScratchPipelinePixelCounts rat_LightModelInstancePixelCounts[];
};

uniform uvec2 rat_ScreenSize;
uniform uint rat_CameraCount;

void computemain()
{
	ivec3 pixel = ivec3(gl_GlobalInvocationID.xyz);

	if (pixel.x >= rat_ScreenSize.x || pixel.y >= rat_ScreenSize.y)
	{
		return;
	}

	if (pixel.z >= rat_CameraCount)
	{
		return;
	}

	uvec2 visibility = imageLoad(rat_Visibility, pixel).xy;

	if (visibility.x == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return;
	}

	RatScratchPipelineDraw draw = rat_Draws[visibility.x];
	RatScratchPipelineMeshInstance meshInstance = rat_MeshInstances[draw.meshInstanceIndex];

	uint materialInstanceIndex = meshInstance.materialInstanceIndex;
	uint materialIndex = rat_MaterialInstances[materialInstanceIndex].materialDefinitionIndex;
	uint lightModelInstanceIndex = rat_MaterialInstances[materialInstanceIndex].lightModelInstanceIndex;

	imageStore(rat_GBufferBuiltin, pixel, uvec4(materialInstanceIndex, 0u, 0u, 0u));

	atomicAdd(rat_MaterialPixelCounts[materialIndex].currentCount, 1u);
	if (lightModelInstanceIndex != RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		atomicAdd(rat_LightModelInstancePixelCounts[lightModelInstanceIndex].currentCount, 1u);
	}
}
