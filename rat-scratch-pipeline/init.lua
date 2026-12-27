return {
	AmbientLight = require("rat-scratch-pipeline.AmbientLight"),
	AnimationPipeline = require("rat-scratch-pipeline.AnimationPipeline"),
	ArcballCameraView = require("rat-scratch-pipeline.ArcballCameraView"),
	Buffer = require("rat-scratch-pipeline.Buffer"),
	Camera = require("rat-scratch-pipeline.Camera"),
	CameraBuffer = require("rat-scratch-pipeline.CameraBuffer"),
	CameraEvent = require("rat-scratch-pipeline.CameraEvent"),
	CameraFrame = require("rat-scratch-pipeline.CameraFrame"),
	CameraProjection = require("rat-scratch-pipeline.CameraProjection"),
	CameraView = require("rat-scratch-pipeline.CameraView"),
	CullResult = require("rat-scratch-pipeline.CullResult"),
	DepthRendererPass = require("rat-scratch-pipeline.DepthRendererPass"),
	DirectionalLight = require("rat-scratch-pipeline.DirectionalLight"),
	Draw = require("rat-scratch-pipeline.Draw"),
	DrawPipeline = require("rat-scratch-pipeline.DrawPipeline"),
	FilteredCullResult = require("rat-scratch-pipeline.FilteredCullResult"),
	ForwardRendererPass = require("rat-scratch-pipeline.ForwardRendererPass"),
	GLTF = require("rat-scratch-pipeline.GLTF"),
	HiZResult = require("rat-scratch-pipeline.HiZResult"),
	GBufferConfig = require("rat-scratch-pipeline.GBufferConfig"),
	Graphics3D = require("rat-scratch-pipeline.Graphics3D"),
	IndexBufferInfo = require("rat-scratch-pipeline.IndexBufferInfo"),
	IndirectDraw = require("rat-scratch-pipeline.IndirectDraw"),
	Light = require("rat-scratch-pipeline.Light"),
	LightClusterResult = require("rat-scratch-pipeline.LightClusterResult"),
	LightEvent = require("rat-scratch-pipeline.LightEvent"),
	LightModel = require("rat-scratch-pipeline.LightModel"),
	LightModelInstance = require("rat-scratch-pipeline.LightModelInstance"),
	LightModelProperties = require("rat-scratch-pipeline.LightModelProperties"),
	LightPipeline = require("rat-scratch-pipeline.LightPipeline"),
	MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline"),
	MeshletFormat = require("rat-scratch-pipeline.MeshletFormat"),
	ModelInstancesHandle = require("rat-scratch-pipeline.ModelInstancesHandle"),
	ModelPipeline = require("rat-scratch-pipeline.ModelPipeline"),
	ObjectHandle = require("rat-scratch-pipeline.ObjectHandle"),
	ObjectHandleAnimatorProvider = require(
		"rat-scratch-pipeline.ObjectHandleAnimatorProvider"
	),
	ObjectHandleEvent = require("rat-scratch-pipeline.ObjectHandleEvent"),
	ObjectPipeline = require("rat-scratch-pipeline.ObjectPipeline"),
	OITForwardRendererPass = require(
		"rat-scratch-pipeline.OITForwardRendererPass"
	),
	OpaqueBinResult = require("rat-scratch-pipeline.OpaqueBinResult"),
	OpaqueLightRenderComputeStage = require(
		"rat-scratch-pipeline.OpaqueLightRenderComputeStage"
	),
	OpaqueRenderPass = require("rat-scratch-pipeline.OpaqueRenderPass"),
	OpaqueShadeRenderComputeStage = require(
		"rat-scratch-pipeline.OpaqueShadeRenderComputeStage"
	),
	PerspectiveFOVCameraProjection = require(
		"rat-scratch-pipeline.PerspectiveFOVCameraProjection"
	),
	Pipelines = require("rat-scratch-pipeline.Pipelines"),
	PipelineConfig = require("rat-scratch-pipeline.PipelineConfig"),
	PipelineMeshShaderConfig = require(
		"rat-scratch-pipeline.PipelineMeshShaderConfig"
	),
	PipelineRuntime = require("rat-scratch-pipeline.PipelineRuntime"),
	PipelineRenderer = require("rat-scratch-pipeline.PipelineRenderer"),
	PipelineProperty = require("rat-scratch-pipeline.PipelineProperty"),
	PipelineSetting = require("rat-scratch-pipeline.PipelineSetting"),
	PipelineSettingPreset = require(
		"rat-scratch-pipeline.PipelineSettingPreset"
	),
	PointLight = require("rat-scratch-pipeline.PointLight"),
	PostProcess = require("rat-scratch-pipeline.PostProcess"),
	RaycastWorld = require("rat-scratch-pipeline.RaycastWorld"),
	ReflectionProbe = require("rat-scratch-pipeline.ReflectionProbe"),
	ReflectionProbeClusterResult = require(
		"rat-scratch-pipeline.ReflectionProbeClusterResult"
	),
	ReflectionProbeEvent = require("rat-scratch-pipeline.ReflectionProbeEvent"),
	ReflectionProbePipeline = require(
		"rat-scratch-pipeline.ReflectionProbePipeline"
	),
	ReflectionRenderPass = require("rat-scratch-pipeline.ReflectionRenderPass"),
	RenderBuffer = require("rat-scratch-pipeline.RenderBuffer"),
	RenderComputeStage = require("rat-scratch-pipeline.RenderComputeStage"),
	RenderPass = require("rat-scratch-pipeline.RenderPass"),
	Resources = require("rat-scratch-pipeline.Resources"),
	ScanChain = require("rat-scratch-pipeline.ScanChain"),
	Scene = require("rat-scratch-pipeline.Scene"),
	ShadowRenderPass = require("rat-scratch-pipeline.ShadowRenderPass"),
	SortedCullResult = require("rat-scratch-pipeline.SortedCullResult"),
	SpotLight = require("rat-scratch-pipeline.SpotLight"),
	TexturePipeline = require("rat-scratch-pipeline.TexturePipeline"),
	TranslucentBinResult = require("rat-scratch-pipeline.TranslucentBinResult"),
	TranslucentResolveRenderPass = require(
		"rat-scratch-pipeline.TranslucentResolveRenderPass"
	),
	TranslucentShadeLightRenderComputeStage = require(
		"rat-scratch-pipeline.TranslucentShadeLightRenderComputeStage"
	),
	TranslucentShadeLightRenderPass = require(
		"rat-scratch-pipeline.TranslucentShadeLightRenderPass"
	),
	TranslucentVisibilityRenderPass = require(
		"rat-scratch-pipeline.TranslucentVisibilityRenderPass"
	),
	VertexBufferInfo = require("rat-scratch-pipeline.VertexBufferInfo"),
	VisibilityRenderPass = require("rat-scratch-pipeline.VisibilityRenderPass"),
	World = require("rat-scratch-pipeline.World"),
}
