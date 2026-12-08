#include "@/Math/Common.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"

#include "@Generated/Pipeline/Vertex/Vertex.vert.glsl"

#define ratRaycastImplTestLeaf ratRaycastImplTestStaticMeshTriangle
#define ratRaycastImplWalk ratRaycastImplStaticMesh

#embed "@Pipeline/Raycast/RaycastImpl.common.glsl"

#undef ratRaycastImplWalk
#undef ratRaycastImplTestLeaf

void ratRaycastImplTestStaticMeshTriangleGetVertexPositions(uint meshInstanceIndex, uint triangleIndex, out vec3 a,
															out vec3 b, out vec3 c)
{
	RatScratchPipelineMeshInstance meshInstance = rat_MeshInstances[meshInstanceIndex];
	RatScratchPipelineMesh mesh = rat_Meshes[meshInstance.meshIndex];

	uint i = rat_Indices[mesh.indexOffset + triangleIndex * 3] + mesh.staticBaseVertexOffset;
	uint j = rat_Indices[mesh.indexOffset + triangleIndex * 3 + 1] + mesh.staticBaseVertexOffset;
	uint k = rat_Indices[mesh.indexOffset + triangleIndex * 3 + 2] + mesh.staticBaseVertexOffset;

	RatScratchPipelineVertex v1, v2, v3;
	ratGetVertexPosition(v1, i);
	ratGetVertexPosition(v2, j);
	ratGetVertexPosition(v3, k);

	a = v1.position;
	b = v2.position;
	c = v3.position;
}

void ratRaycastImplTestStaticMeshTriangle(uint meshInstanceIndex, uint triangleIndex, vec3 origin, vec3 direction,
										  out RatScratchPipelineRaycast result)
{
	vec3 a, b, c;
	ratRaycastImplTestStaticMeshTriangleGetVertexPositions(meshInstanceIndex, triangleIndex, a, b, c);

	float hitT, side;
	vec3 barycentricCoordinates;
	if (!intersectRayTriangle(origin, direction, a, b, c, hitT, side, barycentricCoordinates) || side < 0)
	{
		return;
	}

	result.hit = true;
	result.t = hitT;
	result.childObjectIndex = triangleIndex;
	result.barycentricCoordinates = barycentricCoordinates;
}

void ratRaycastStaticMesh(uint meshInstanceIndex, vec3 origin, vec3 direction, out RatScratchPipelineRaycast result)
{
	RatScratchPipelineMeshInstance meshInstance = rat_MeshInstances[meshInstanceIndex];
	RatScratchPipelineMesh mesh = rat_Meshes[meshInstance.meshIndex];

	ratRaycastImplStaticMesh(mesh.blasIndex, mesh.blasIndicesIndex, 0, meshInstanceIndex, origin, direction, result);
}
