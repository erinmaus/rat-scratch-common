layout(local_size_x = 8, local_size_y = 8) in;

#include "@/Math/Sobel.common.glsl"
#include "@/Math/Vector.common.glsl"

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
			values[x][y] = float(imageLoad(rat_InputTexture, clamp(currentPosition + ivec2(x - 1, y - 1), ivec2(0),
																   inputSize.xy - ivec2(1)))
									 .x) /
						   255.0;
		}
	}

	vec2 direction;
	ratSobel(values, direction);

	direction = safeNormalize(direction);
	direction += vec2(1.0);
	direction /= vec2(2.0);

	imageStore(
		rat_OutputTexture, currentPosition,
		uvec4(uint(direction.x * 255), uint(direction.y * 255), 0, imageLoad(rat_InputTexture, currentPosition).a));
	// imageStore(rat_OutputTexture, currentPosition, uvec4(uint(values[1][1] * 255), 0, 0, 255));
	// imageStore(rat_OutputTexture, currentPosition, imageLoad(rat_InputTexture, currentPosition));
}
