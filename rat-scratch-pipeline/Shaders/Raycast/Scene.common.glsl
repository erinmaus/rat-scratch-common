#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"

#include "./Tags/StaticMesh.common.glsl"

#define ratRaycastImplTestLeaf ratRaycastImplTestBLASInstance
#define ratRaycastImplWalk ratRaycastImplTLAS

#embed "@Pipeline/Raycast/RaycastImpl.common.glsl"

#undef ratRaycastImplWalk
#undef ratRaycastImplTestLeaf

void ratRaycastScene(RatScratchPipelineScene scene, vec3 origin, vec3 direction, out RatScratchPipelineRaycast result)
{
	ratRaycastImplTLAS(scene.tlasIndex, scene.tlasObjectIndicesIndex, scene.tlasInstanceIndexOffset, 0, origin,
					   direction, result);
}

void ratRaycastImplTestBLASInstance(uint parentIndex, uint blasInstanceIndex, vec3 origin, vec3 direction,
									out RatScratchPipelineRaycast result)
{
	RatScratchPipelineBLASInstance blasInstance = rat_BLASInstances[blasInstanceIndex];
	vec4 transformedOrigin = vec4(origin, 1.0) * blasInstance.transform;
	vec4 transformedDirection = vec4(direction, 0.0) * blasInstance.transform;

	switch (blasInstance.tag)
	{
	case RAT_SCRATCH_PIPELINE_BLAS_STATIC_MESH:
		ratRaycastStaticMesh(blasInstance.indexOffset, transformedOrigin.xyz, transformedDirection.xyz, result);
		break;
	}
}
