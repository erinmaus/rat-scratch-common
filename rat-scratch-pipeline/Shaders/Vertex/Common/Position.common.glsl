void ratBuildVertexOutputPosition(in vec4 localPosition, in vec4 worldPosition, in RatScratchPipelineCamera camera,
								  inout RatScratchPipelineVertexOutput result)
{
	vec4 viewPosition = camera.viewTransform * worldPosition;
	vec4 position = camera.projectionTransform * viewPosition;

	result.localPosition = localPosition.xyz;
	result.worldPosition = worldPosition.xyz;
	result.viewPosition = viewPosition.xyz;
	result.position = position;
	result.screenPosition =
		vec3(ratScreenSpaceToWindowSpace(ratClipSpaceToScreenSpace(position.xy, position.w), rat_ScreenSize),
			 ratClipSpaceToScreenSpace(position.z, position.w));
}
