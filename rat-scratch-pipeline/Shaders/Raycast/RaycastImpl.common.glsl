#include "@/Math/Common.common.glsl"
#include "@/Math/Ray.common.glsl"
#include "@Pipeline/Common/Buffers/Draw.common.glsl"
#include "./Types.common.glsl"

void ratRaycastImplTestLeaf(uint parentIndex, uint instanceIndex, vec3 origin, vec3 direction,
							out RatScratchPipelineRaycast result);

void ratRaycastImplWalk(uint nodeIndexOffset, uint bvhObjectIndicesIndexOffset, uint bvhInstanceIndexOffset,
						uint parentIndex, vec3 origin, vec3 direction, out RatScratchPipelineRaycast result)
{
	RatScratchPipelineRaycast pendingResult;
	ratResetRaycastResult(pendingResult);

	RatScratchPipelineBVHNode currentNode;
	RatScratchPipelineBVHNode leftNode;
	RatScratchPipelineBVHNode rightNode;

	uint nodeIndex = 1;
	uint trail = 1 << findMSB(nodeIndex);
	do
	{
		uint p = findLSB(trail + 1);

		ratMarshalBVHNode(rat_BVHNodes[nodeIndex + nodeIndexOffset], currentNode);
		if (currentNode.isLeaf)
		{
			uint bvhInstanceIndex = rat_BVHNodeObjectIndices[bvhObjectIndicesIndexOffset + currentNode.offsetCount.x] +
									bvhInstanceIndexOffset;

			RatScratchPipelineRaycast leafResult;
			ratRaycastImplTestLeaf(parentIndex, bvhInstanceIndex, origin, direction, leafResult);

			if (leafResult.hit && leafResult.t < pendingResult.t)
			{
				pendingResult.hit = true;
				pendingResult.t = leafResult.t;
				pendingResult.objectIndex = bvhInstanceIndex;
				pendingResult.childObjectIndex = leafResult.childObjectIndex;
				pendingResult.barycentricCoordinates = leafResult.barycentricCoordinates;
			}

			trail = (trail >> p) + 1;
			nodeIndex = (nodeIndex >> p) ^ 1;
		}
		else
		{
			nodeIndex = nodeIndex << 1;

			ratMarshalBVHNode(rat_BVHNodes[nodeIndex + nodeIndexOffset], leftNode);
			ratMarshalBVHNode(rat_BVHNodes[nodeIndex + nodeIndexOffset + 1], rightNode);

			float leftHitT, rightHitT;
			bool leftHitSuccess = intersectRayAABB(leftNode.minBounds, leftNode.maxBounds, origin, direction, leftHitT);
			bool rightHitSuccess =
				intersectRayAABB(rightNode.minBounds, rightNode.maxBounds, origin, direction, rightHitT);

			uint hits = 0;
			if (leftHitSuccess && leftHitT < pendingResult.t)
			{
				++hits;
			}

			if (rightHitSuccess && rightHitT < pendingResult.t)
			{
				++hits;

				if (hits == 1 || rightHitT < leftHitT)
				{
					++nodeIndex;
				}
			}

			if (hits > 0)
			{
				trail = (trail << 1) | (hits & 0x1);
			}
			else
			{
				trail = (trail >> p) + 1;
				nodeIndex = (nodeIndex >> (p + 1)) ^ 1;
			}
		}
	} while (trail > 1);

	if (pendingResult.hit)
	{
		result = pendingResult;
	}
	else
	{
		ratResetRaycastResult(result);
	}
}
