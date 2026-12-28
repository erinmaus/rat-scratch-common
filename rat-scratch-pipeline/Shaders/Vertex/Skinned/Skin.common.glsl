mat4 ratSkinVertexTransform(in RatScratchPipelineVertex vertex, in RatScratchPipelineDraw draw)
{
	const uint RAT_SCRATCH_MAX_BONES_PER_VERTEX = 4;

	mat4 boneTransform = mat4(0.0);
	for (uint boneSlot = 0; boneSlot < RAT_SCRATCH_MAX_BONES_PER_VERTEX; ++boneSlot)
	{
		uint boneIndex = draw.boneOffsetCount.x + vertex.boneIndex[boneSlot];
		float weight = vertex.boneWeight[boneSlot];

		if (weight > 0.0)
		{
			boneTransform += rat_ObjectInstanceBoneTransforms[boneIndex] * weight;
		}
	}

	return boneTransform;
}
