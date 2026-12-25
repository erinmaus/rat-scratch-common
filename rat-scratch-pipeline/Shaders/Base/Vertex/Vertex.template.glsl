#include "@Pipeline/Common/Pack.common.glsl"

restrict readonly buffer rat_IndicesBuffer
{
	uint rat_Indices[];
};

#include "./StructVertex.template.glsl"
#include "./Buffer.template.glsl"
#include "./GetVertexAttribute.template.glsl"
#include "./GetVertex.template.glsl"
