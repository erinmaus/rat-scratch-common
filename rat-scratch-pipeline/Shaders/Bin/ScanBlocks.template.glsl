#pragma language glsl4

layout(local_size_x = <%- scanBlockSize %>, local_size_y = 1, local_size_z = 1) in;

#include "./Buffers.common.glsl"

uniform uint rat_BlockCount;

shared uint rat_BlockScan[<%- scanBlockSize %>];
shared uint rat_RunningOffset;

void computemain()
{
	uint localIndex = gl_LocalInvocationID.x;

	if (localIndex == 0u)
	{
		rat_RunningOffset = 0u;
	}

	barrier();

	uint chunkCount = (rat_BlockCount + <%- scanBlockSize %>u - 1u) / <%- scanBlockSize %>u;
	for (uint chunk = 0u; chunk < chunkCount; ++chunk)
	{
		uint index = chunk * <%- scanBlockSize %>u + localIndex;
		uint own = (index < rat_BlockCount) ? rat_PrefixSumBlockSums[index] : 0u;

		rat_BlockScan[localIndex] = own;

		barrier();

		for (uint offset = 1u; offset < <%- scanBlockSize %>u; offset <<= 1)
		{
			uint addend = (localIndex >= offset)
				? rat_BlockScan[localIndex - offset]
				: 0u;

			barrier();

			rat_BlockScan[localIndex] += addend;

			barrier();
		}

		if (index < rat_BlockCount)
		{
			rat_PrefixSumBlockSums[index] =
				rat_RunningOffset + (rat_BlockScan[localIndex] - own);
		}

		barrier();

		if (localIndex == 0u)
		{
			rat_RunningOffset += rat_BlockScan[<%- scanBlockSize - 1 %>u];
		}

		barrier();
	}
}
