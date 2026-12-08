#include "@Pipeline/Common/Pack.common.glsl"

restrict readonly buffer rat_IndicesBuffer
{
	uint rat_Indices[];
};

#embed "./StructVertex.template.glsl"
#embed "./Buffer.template.glsl"
#embed "./GetVertexAttribute.template.glsl"
#embed "./GetVertex.template.glsl"
