float ratNormalToTexture(float value)
{
	return value * 0.5 + 0.5;
}

vec2 ratNormalToTexture(vec2 value)
{
	return value * vec2(0.5) + vec2(0.5);
}

vec3 ratNormalToTexture(vec3 value)
{
	return value * vec3(0.5) + vec3(0.5);
}

vec4 ratNormalToTexture(vec4 value)
{
	return vec4(ratNormalToTexture(value.xyz), value.a);
	;
}

float ratTextureToNormal(float value)
{
	return value * 2.0 + 1.0;
}

vec2 ratTextureToNormal(vec2 value)
{
	return value * vec2(2.0) + vec2(1.0);
}

vec3 ratTextureToNormal(vec3 value)
{
	return value * vec3(2.0) + vec3(1.0);
}

vec4 ratTextureToNormal(vec4 value)
{
	return vec4(ratTextureToNormal(value.xyz), value.a);
}
