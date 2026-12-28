#include "@Pipeline/Common/Camera.common.glsl"

vec2 ratPackShadowDepth(float viewPositionZ, uint cameraIndex)
{
	float zNear = ratGetCameraZNear(cameraIndex);
	float zFar = ratGetCameraZFar(cameraIndex);
	float z = (viewPositionZ - zNear) / (zFar - zNear);
	return vec2(z, z * z);
}
