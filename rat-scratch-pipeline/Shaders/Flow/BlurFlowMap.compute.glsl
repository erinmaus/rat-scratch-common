#extension GL_EXT_shader_image_load_formatted : enable

layout(local_size_x = 8, local_size_y = 8) in;

#include "@Pipeline/Common/Gaussian.common.glsl"

uniform sampler2D rat_InputTexture;
layout(rgba8ui) uniform writeonly uimage2D rat_OutputTexture;

uniform ivec2 rat_BlurDirection;
uniform uint rat_KernelSize;

void computemain()
{
	ivec2 inputSize = textureSize(rat_InputTexture, 0);
	ivec2 outputSize = imageSize(rat_OutputTexture);
	ivec2 currentPosition = ivec2(gl_GlobalInvocationID.xy);

	if (currentPosition.x >= inputSize.x || currentPosition.y >= inputSize.y || currentPosition.x >= outputSize.x ||
		currentPosition.y >= outputSize.y)
	{
		return;
	}

	vec4 result = vec4(1.0, 0.0, 0.0, 1.0);
	switch (rat_KernelSize)
	{
	case 3:
		result = ratGaussian3(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 5:
		result = ratGaussian5(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 7:
		result = ratGaussian7(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 9:
		result = ratGaussian9(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 11:
		result = ratGaussian11(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 13:
		result = ratGaussian13(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 15:
		result = ratGaussian15(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 17:
		result = ratGaussian17(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 19:
		result = ratGaussian19(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	case 21:
		result = ratGaussian21(rat_InputTexture, rat_BlurDirection, currentPosition, 0);
		break;
	}

	float alpha = texelFetch(rat_InputTexture, currentPosition, 0).a;

	imageStore(rat_OutputTexture, currentPosition, uvec4(result.xyz * vec3(255.0), alpha * 255.0));
}
