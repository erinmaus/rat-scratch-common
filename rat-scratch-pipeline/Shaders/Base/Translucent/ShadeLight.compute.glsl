#pragma language glsl4

layout(local_size_x = 64, local_size_y = 1, local_size_z = 1) in;

#define RAT_SCRATCH_FRAGMENT_SKIP_VARYINGS
#define RAT_SCRATCH_PIPELINE_SKIP_MATERIAL_PROPERTIES_IO

#include "@/Math/Common.common.glsl"
#include "@/Math/Barycentric.common.glsl"
#include "@Pipeline/Common/Pack.common.glsl"
#include "@Pipeline/Common/Index.common.glsl"
#include "@Pipeline/Common/Sentinel.common.glsl"
#include "@Pipeline/Common/Visibility.common.glsl"
#include "@Pipeline/Common/Types/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "@Pipeline/Common/Buffers/Materials.common.glsl"
#include "@Pipeline/Common/Camera.common.glsl"
#include "@Pipeline/Common/Lights.common.glsl"
#include "@Pipeline/Bin/Types.common.glsl"
#include "@Generated/Pipeline/Config.common.glsl"
#include "./Types.common.glsl"

#include "@Generated/Pipeline/Vertex/Vertex.vert.glsl"
#include "@Pipeline/Base/Compute/Properties.template.glsl"

restrict readonly buffer rat_DrawsBuffer
{
	RatScratchPipelineDraw rat_Draws[];
};

restrict readonly buffer rat_ObjectInstanceBoneTransformsBuffer
{
	mat4 rat_ObjectInstanceBoneTransforms[];
};

restrict readonly buffer rat_TranslucentFragmentsBuffer
{
	RatScratchPipelineTranslucentFragment rat_TranslucentFragments[];
};

restrict readonly buffer rat_MaterialLightModelFragmentCountsBuffer
{
	RatScratchPipelinePixelCounts rat_MaterialLightModelFragmentCounts[];
};

restrict readonly buffer rat_MaterialLightModelFragmentIndicesBuffer
{
	uint rat_MaterialLightModelFragmentIndices[];
};

uniform uint rat_CameraCount;
uniform uint rat_MaterialLightModelIndex;

#include "./ShadeLight/Attachments.template.glsl"
#include "@Pipeline/Base/Compute/Light/Apply.common.glsl"
#include "@Pipeline/Base/Compute/Shade/Sample.common.glsl"

void computemain()
{
	uint entryIndex = gl_GlobalInvocationID.x;

	RatScratchPipelinePixelCounts counts = rat_MaterialLightModelFragmentCounts[rat_MaterialLightModelIndex];
	if (entryIndex >= counts.currentCount)
	{
		return;
	}

	uint fragmentIndex = rat_MaterialLightModelFragmentIndices[counts.offset + entryIndex];

	uvec4 dimensions = uvec4(RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT, rat_ScreenSize.x, rat_ScreenSize.y,
							 rat_CameraCount);
	uvec4 coordinate = indexToCoordinate(fragmentIndex, dimensions);
	ivec3 pixel = ivec3(int(coordinate.y), int(coordinate.z), int(coordinate.w));

	RatScratchPipelineTranslucentFragment fragment = rat_TranslucentFragments[fragmentIndex];
	RatScratchPipelineDraw draw = rat_Draws[ratUnpackVisibilityDrawIndex(fragment.drawTriangleIndex)];
	RatScratchPipelineCamera camera = rat_Cameras[pixel.z];
	uint triangleIndex = ratUnpackVisibilityTriangleIndex(fragment.drawTriangleIndex);

	int layer = int(coordinate.w * RAT_SCRATCH_PIPELINE_CONFIG_TRANSLUCENT_SAMPLE_COUNT + coordinate.x);

	RatScratchPipelineMaterialProperties properties;
	if (!ratShadeImplSampleFragment(pixel, draw, camera, triangleIndex, properties))
	{
		imageStore(rat_TranslucentColor, ivec3(pixel.xy, layer), vec4(0.0));
		return;
	}

	RatScratchPipelineResolvedFragment resolved = ratLightImplApplyLights(pixel, fragment.depth, properties);
	imageStore(rat_TranslucentColor, ivec3(pixel.xy, layer), resolved.color);
}
