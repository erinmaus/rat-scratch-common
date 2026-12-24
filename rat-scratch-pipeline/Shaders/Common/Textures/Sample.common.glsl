#include "@Pipeline/Common/Sentinel.common.glsl"
#include "@Pipeline/Common/Buffers/Textures.common.glsl"
#include "@Pipeline/Common/Types/Textures.common.glsl"

#ifdef COMPUTE

vec4 ratDirectSampleTextureGrad(sampler2DArray atlasTexture, uint textureIndex, vec2 textureCoordinate,
								vec2 textureCoordinatesGradientX, vec2 textureCoordinatesGradientY)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return vec4(1.0);
	}

	RatScratchPipelineTexture textureAtlasInfo = rat_Textures[textureIndex];
	vec2 wrappedTextureCoordinate = textureCoordinate - floor(textureCoordinate);
	vec2 atlasTextureCoordinate = wrappedTextureCoordinate * textureAtlasInfo.size + textureAtlasInfo.position;
	vec2 atlasGradientX = textureCoordinatesGradientX * textureAtlasInfo.size;
	vec2 atlasGradientY = textureCoordinatesGradientY * textureAtlasInfo.size;

	return textureGrad(atlasTexture, vec3(atlasTextureCoordinate, textureAtlasInfo.layer), atlasGradientX,
					   atlasGradientY);
}

vec4 ratDirectSampleTextureLod(sampler2DArray atlasTexture, uint textureIndex, vec2 textureCoordinate, float lod)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return vec4(1.0);
	}

	RatScratchPipelineTexture textureAtlasInfo = rat_Textures[textureIndex];
	vec2 wrappedTextureCoordinate = textureCoordinate - floor(textureCoordinate);
	vec2 atlasTextureCoordinate = wrappedTextureCoordinate * textureAtlasInfo.size + textureAtlasInfo.position;

	return textureLod(atlasTexture, vec3(atlasTextureCoordinate, textureAtlasInfo.layer), lod);
}

#else

vec4 ratDirectSampleTexture(sampler2DArray atlasTexture, uint textureIndex, vec2 textureCoordinate)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return vec4(1.0);
	}

	RatScratchPipelineTexture textureAtlasInfo = rat_Textures[textureIndex];
	vec2 wrappedTextureCoordinate = textureCoordinate - floor(textureCoordinate);
	vec2 atlasTextureCoordinate = wrappedTextureCoordinate * textureAtlasInfo.size + textureAtlasInfo.position;

	return texture(atlasTexture, vec3(atlasTextureCoordinate, textureAtlasInfo.layer));
}

vec4 ratSampleTexture(uint textureIndex, vec2 textureCoordinate)
{
	return ratDirectSampleTexture(rat_PipelineGammaCorrectTextureAtlasView, textureIndex, textureCoordinate);
}

vec4 ratSampleLinearTexture(uint textureIndex, vec2 textureCoordinate)
{
	return ratDirectSampleTexture(rat_PipelineLinearTextureAtlasView, textureIndex, textureCoordinate);
}

vec3 ratSampleNormalTexture(uint textureIndex, vec2 textureCoordinate)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return vec3(0.0, 0.0, 1.0);
	}

	vec4 textureSample = ratSampleLinearTexture(textureIndex, textureCoordinate);
	return textureSample.xyz * vec3(2.0) - vec3(1.0);
}

float ratSampleOcclusionTexture(uint textureIndex, vec2 textureCoordinate)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return 1.0;
	}

	return ratSampleLinearTexture(textureIndex, textureCoordinate).r;
}

#endif

#ifdef COMPUTE

vec4 ratSampleTexture(uint textureIndex, vec2 textureCoordinate, vec2 textureCoordinatesGradientX,
					  vec2 textureCoordinatesGradientY)
{
	return ratDirectSampleTextureGrad(rat_PipelineGammaCorrectTextureAtlasView, textureIndex, textureCoordinate,
									  textureCoordinatesGradientX, textureCoordinatesGradientY);
}

vec4 ratSampleLinearTexture(uint textureIndex, vec2 textureCoordinate, vec2 textureCoordinatesGradientX,
							vec2 textureCoordinatesGradientY)
{
	return ratDirectSampleTextureGrad(rat_PipelineLinearTextureAtlasView, textureIndex, textureCoordinate,
									  textureCoordinatesGradientX, textureCoordinatesGradientY);
}

vec3 ratSampleNormalTexture(uint textureIndex, vec2 textureCoordinate, vec2 textureCoordinatesGradientX,
							vec2 textureCoordinatesGradientY)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return vec3(0.0, 0.0, 1.0);
	}

	vec4 textureSample = ratSampleLinearTexture(textureIndex, textureCoordinate, textureCoordinatesGradientX,
												textureCoordinatesGradientY);
	return textureSample.xyz * vec3(2.0) - vec3(1.0);
}

float ratSampleOcclusionTexture(uint textureIndex, vec2 textureCoordinate, vec2 textureCoordinatesGradientX,
								vec2 textureCoordinatesGradientY)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return 1.0;
	}

	return ratSampleLinearTexture(textureIndex, textureCoordinate, textureCoordinatesGradientX,
								  textureCoordinatesGradientY)
		.r;
}

vec4 ratSampleTextureLod(uint textureIndex, vec2 textureCoordinate, float lod)
{
	return ratDirectSampleTextureLod(rat_PipelineGammaCorrectTextureAtlasView, textureIndex, textureCoordinate, lod);
}

vec4 ratSampleLinearTextureLod(uint textureIndex, vec2 textureCoordinate, float lod)
{
	return ratDirectSampleTextureLod(rat_PipelineLinearTextureAtlasView, textureIndex, textureCoordinate, lod);
}

vec3 ratSampleNormalTextureLod(uint textureIndex, vec2 textureCoordinate, float lod)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return vec3(0.0, 0.0, 1.0);
	}

	vec4 textureSample = ratSampleLinearTextureLod(textureIndex, textureCoordinate, lod);
	return textureSample.xyz * vec3(2.0) - vec3(1.0);
}

float ratSampleOcclusionTextureLod(uint textureIndex, vec2 textureCoordinate, float lod)
{
	if (textureIndex == RAT_SCRATCH_PIPELINE_SENTINEL)
	{
		return 1.0;
	}

	return ratSampleLinearTextureLod(textureIndex, textureCoordinate, lod).r;
}

#endif
