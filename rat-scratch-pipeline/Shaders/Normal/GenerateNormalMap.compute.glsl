layout(local_size_x = 8, local_size_y = 8) in;

#include "@/Math/Sobel.common.glsl"
#include "@/Math/Vector.common.glsl"
#include "@Pipeline/Common/Normal.common.glsl"

layout(rgba8ui) uniform readonly uimage2D rat_InputTexture;
layout(rgba8ui) uniform writeonly uimage2D rat_OutputTexture;

void computemain()
{
	ivec2 inputSize = imageSize(rat_InputTexture);
	ivec2 outputSize = imageSize(rat_OutputTexture);
	ivec2 currentPosition = ivec2(gl_GlobalInvocationID.xy);

	if (currentPosition.x >= inputSize.x || currentPosition.y >= inputSize.y || currentPosition.x >= outputSize.x ||
		currentPosition.y >= outputSize.y)
	{
		return;
	}

	mat3 values;
	for (int x = 0; x < 3; ++x)
	{
		for (int y = 0; y < 3; ++y)
		{
			float inputValue = 0.0;
			for (int i = 0; i <= 1; ++i)
			{
				for (int j = 0; j <= 1; ++j)
				{
					ivec2 inputPosition = currentPosition + ivec2(x + i - 1, y + j - 1);
					ivec2 clampedInputPosition = clamp(inputPosition, ivec2(0), inputSize.xy - ivec2(1));
					uint value = imageLoad(rat_InputTexture, clampedInputPosition).x;

					inputValue += value / 255.0;
				}
			}

			values[x][y] = inputValue / 4.0;
		}
	}

	vec2 directionXY;
	ratSobel(values, directionXY);
	directionXY = normalize(directionXY);

	vec3 direction = vec3(directionXY, 1.0);
	direction = ratNormalToTexture(normalize(direction));

	uvec3 rgb = uvec3(direction.xyz * vec3(255.0));
	uint a = imageLoad(rat_InputTexture, currentPosition).a;
	uvec4 resultValue = uvec4(rgb, a);

	imageStore(rat_OutputTexture, currentPosition, resultValue);
}
