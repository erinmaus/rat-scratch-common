local PipelineRuntime = require("rat-scratch-pipeline").PipelineRuntime
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local Scene = require("rat-scratch-pipeline").Scene
local PipelineRenderer = require("rat-scratch-pipeline").PipelineRenderer
local AmbientLight = require("rat-scratch-pipeline").AmbientLight
local DirectionalLight = require("rat-scratch-pipeline").DirectionalLight
local Vector3 = require("rat-scratch-math").Vector3
local Quaternion = require("rat-scratch-math").Quaternion
local MathCommon = require("rat-scratch-math").Common
local LightPipeline = require("rat-scratch-pipeline").LightPipeline
local GLTF = require("rat-scratch-gltf")
local ExtendedScene = require("rat-scratch-pipeline-tools").Model.ExtendedScene
local PipelineConfig = require("rat-scratch-pipeline").PipelineConfig
local GammaColor = require("rat-scratch-graphics").GammaColor
local PointLight = require("rat-scratch-pipeline").PointLight
local ResourceEvent = require("rat-scratch-resource").ResourceEvent
local Camera = require("rat-scratch-pipeline").Camera
local ArcballCameraView = require("rat-scratch-pipeline").ArcballCameraView
local ShadowRenderPass = require("rat-scratch-pipeline").ShadowRenderPass
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local IndirectDraw = require("rat-scratch-pipeline").IndirectDraw
local RenderBuffer = require("rat-scratch-pipeline").RenderBuffer
local DepthRendererPass = require("rat-scratch-pipeline").DepthRendererPass
local BLASInstance = require("rat-scratch-graphics").BLASInstance
local BLASInstanceBVH = require("rat-scratch-graphics").BLASInstanceBVH
local AccelerationStructure =
	require("rat-scratch-graphics").AccelerationStructure
local OITForwardRendererPass =
	require("rat-scratch-pipeline").OITForwardRendererPass
local ForwardRendererPass = require("rat-scratch-pipeline").ForwardRendererPass
local Table = require("rat-scratch-common").Table
local MeshBVH = require("rat-scratch-graphics").MeshBVH
local BVH = require("rat-scratch-graphics").BVH
local FilteredCullResult = require("rat-scratch-pipeline").FilteredCullResult
local SortedCullResult = require("rat-scratch-pipeline").SortedCullResult
local ReflectionRenderPass =
	require("rat-scratch-pipeline").ReflectionRenderPass
local ReflectionProbe = require("rat-scratch-pipeline").ReflectionProbe
local ReflectionProbePipeline =
	require("rat-scratch-pipeline.ReflectionProbePipeline")
local PerspectiveFOVCameraProjection =
	require("rat-scratch-pipeline").PerspectiveFOVCameraProjection
local PipelineSceneResourceType =
	require("rat-scratch-pipeline").Resources.PipelineSceneResourceType
local PipelineScenePointer =
	require("rat-scratch-pipeline").Resources.PipelineScenePointer
local AnimationPipeline = require("rat-scratch-pipeline").AnimationPipeline

local demo = {}

local function makeGLB()
	local pipelineConfig = PipelineConfig.loadDefault()

	local parser =
		GLTF.loadFromFilesystem("samples/assets/aesthetic/character.glb")
	local scene = parser:loadScene(1, {
		attributes = {
			static = {
				output = GLTF.Attributes.makeStaticStandard(),
			},
		},
	})

	for _, model in ipairs(scene.models) do
		if model.name == "character" then
			local mesh = model.meshes[1]
			local material = mesh.material

			if material then
				local baseInputTexture =
					love.graphics.newTexture(material.texture.texture, {
						readable = true,
						computewrite = true,
						viewformats = { "rgba8ui" },
					})

				local inputTexture =
					love.graphics.newTextureView(baseInputTexture, {
						format = "rgba8ui",
						readable = true,
					})

				local baseOutputTexture = love.graphics.newTexture(
					inputTexture:getWidth(),
					inputTexture:getHeight(),
					{
						format = "srgba8",
						readable = true,
						computewrite = true,
						viewformats = { "rgba8ui" },
					}
				)

				local outputTexture =
					love.graphics.newTextureView(baseOutputTexture, {
						format = "rgba8ui",
						readable = true,
						computewrite = true,
					})

				local shader = demo.runtime:loadComputeShaderSync(
					"@Pipeline/Flow/GenerateFlowMap.compute.glsl"
				)

				shader:send("rat_InputTexture", inputTexture)
				shader:send("rat_OutputTexture", outputTexture)

				local localSizeX, localSizeY = shader:getLocalThreadgroupSize()
				love.graphics.dispatchThreadgroups(
					shader,
					math.max(math.ceil(inputTexture:getWidth() / localSizeX), 1),
					math.max(
						math.ceil(inputTexture:getHeight() / localSizeY),
						1
					)
				)

				material.texture.texture =
					love.graphics.readbackTexture(baseOutputTexture)
			end
		end
	end

	local extendedScene = ExtendedScene(scene, pipelineConfig)

	local builder = GLTF.Builder()
	extendedScene:serialize(builder)

	local parser = builder:build("character.glb")
	GLTF.saveGLB("character.glb", parser)
end

function demo.load()
	local pipelineRuntime = PipelineRuntime.loadDefault()
	demo.runtime = pipelineRuntime

	--if not love.filesystem.getInfo("character.glb") then
	makeGLB()
	--end

	ResourceLoader.toggleDebug(true)

	local renderer = PipelineRenderer(pipelineRuntime)
	local world = renderer:getWorld()
	local scene = Scene(world)
	local object = world:newStaticObject()
	object:move(scene)

	local sceneResource =
		ResourceLoader.load(PipelineSceneResourceType, "character.glb")
	sceneResource:listen(ResourceEvent.MODIFY, function(event, resource)
		--- @type RatScratch.Pipeline.Graphics3D.PipelineScene
		local scene = resource:get()

		for i = 1, scene:getModelCount() do
			local modelResource =
				PipelineScenePointer.newModelPointer(sceneResource, i)
			local model = modelResource:get()
			if model:getName() == "character" or true then
				object:attachModel(modelResource)
				print("gud")
			end
		end
	end)

	demo.reflectionProbes = {}
	demo.minBounds, demo.maxBounds = Vector3(), Vector3()

	world:getPipeline(AnimationPipeline):loadDefaultShaders()

	local ambientLight = scene:newLight(AmbientLight)
	ambientLight:setAmbience(0.5)
	ambientLight:setColor(GammaColor(1, 1, 1, 1))

	local directionalLight = scene:newLight(DirectionalLight)
	directionalLight:setColor(GammaColor(1, 1, 1, 1))

	demo.directionalLight = directionalLight

	demo.projection = PerspectiveFOVCameraProjection()
	demo.projection:setSize(love.graphics.getDimensions())
	demo.projection:setFOV(math.rad(45))

	demo.view = ArcballCameraView()
	demo.view:setTranslation(Vector3(0, 0, 8))
	demo.view:setRotation(
		Quaternion.fromAxisAngle(Vector3.UNIT_X, -math.pi / 4)
	)

	local camera = Camera(demo.projection, demo.view)
	demo.camera = camera

	scene:setCamera(camera)
	scene:getPipeline(LightPipeline):loadDefaultShaders()
	scene:getPipeline(ReflectionProbePipeline):loadDefaultShaders()

	demo.runtime = pipelineRuntime
	demo.renderer = renderer
	demo.world = world
	demo.scene = scene

	demo.shadowRenderPass = ShadowRenderPass()
	demo.shadowRenderPass:attach(
		demo.runtime:getDefaultQualityPreset(),
		demo.world,
		demo.scene
	)

	demo.renderBuffer = RenderBuffer({
		"srgba8",
	}, "depth32f")
	demo.renderBuffer:resize(
		love.graphics.getWidth(),
		love.graphics.getHeight(),
		1
	)

	demo.forwardCullResult = demo.scene:newCullResult()
	demo.filteredCullResult = FilteredCullResult(demo.forwardCullResult)
	demo.blendSortedCullResult = SortedCullResult(
		demo.filteredCullResult,
		FilteredCullResult.BLEND_PASS_INDIRECT_BUFFER_INDEX,
		SortedCullResult.SORT_SIGN_BLEND
	)
	demo.opaqueSortedCullResult = SortedCullResult(
		demo.filteredCullResult,
		FilteredCullResult.OPAQUE_PASS_INDIRECT_BUFFER_INDEX,
		SortedCullResult.SORT_SIGN_OPAQUE
	)

	local colorPointer = demo.renderBuffer:newCanvasPointer(1)
	local depthPointer = demo.renderBuffer:newDepthCanvasPointer()

	demo.depthRenderPass = DepthRendererPass()
	demo.depthRenderPass:setRenderBufferOverride(colorPointer, depthPointer)
	demo.depthRenderPass:setCullResult(demo.opaqueSortedCullResult)
	demo.depthRenderPass:attach(
		demo.runtime:getDefaultQualityPreset(),
		demo.world,
		demo.scene
	)

	demo.opaqueForwardRenderPass = ForwardRendererPass()
	demo.opaqueForwardRenderPass:setIsOpaque(false)
	demo.opaqueForwardRenderPass:setRenderBufferOverride(
		colorPointer,
		depthPointer
	)
	demo.opaqueForwardRenderPass:addDependency(demo.shadowRenderPass)
	demo.opaqueForwardRenderPass:setCullResult(demo.opaqueSortedCullResult)
	demo.opaqueForwardRenderPass:attach(
		demo.runtime:getDefaultQualityPreset(),
		demo.world,
		demo.scene
	)

	demo.blendForwardRenderPass = OITForwardRendererPass()
	demo.blendForwardRenderPass:setRenderBufferOverride(
		colorPointer,
		depthPointer
	)
	demo.blendForwardRenderPass:addDependency(demo.shadowRenderPass)
	demo.blendForwardRenderPass:setCullResult(demo.blendSortedCullResult)
	demo.blendForwardRenderPass:setRenderBufferOverride(
		colorPointer,
		depthPointer
	)
	demo.blendForwardRenderPass:attach(
		demo.runtime:getDefaultQualityPreset(),
		demo.world,
		demo.scene
	)
end

demo.isKeyboard = false
demo.isMouse = false
demo.isPanning = false
demo.isRotating = false
demo.isElevating = false

function demo.keypressed(key)
	if demo.isMouse or demo.isKeyboard then
		return
	end

	if key == "1" then
		demo.isPanning = true
		demo.isKeyboard = true
	elseif key == "2" then
		demo.isRotating = true
		demo.isKeyboard = true
	elseif key == "3" then
		demo.isElevating = true
		demo.isKeyboard = true
	end
end

function demo.keyreleased(key)
	if key == "1" and demo.isPanning then
		demo.isPanning = false
		demo.isKeyboard = false
	elseif key == "2" and demo.isRotating then
		demo.isRotating = false
		demo.isKeyboard = false
	elseif key == "3" and demo.isElevating then
		demo.isElevating = false
		demo.isKeyboard = false
	end
end

function demo.mousepressed(x, y, button)
	if demo.isMouse or demo.isKeyboard then
		return
	end

	if button == 1 and demo.isPanning then
		demo.isPanning = false
		demo.isMouse = false
	elseif button == 2 and demo.isRotating then
		demo.isRotating = false
		demo.isMouse = false
	elseif button == 3 and demo.isElevating then
		demo.isElevating = false
		demo.isMouse = false
	end
end

function demo.mousemoved(_, _, dx, dy)
	if demo.isPanning then
		local position = demo.camera:getView():getTranslation()
		local newPosition = position:add(Vector3(dx / 64, 0, dy / 64))
		demo.camera:getView():setTranslation(newPosition)
	end

	if demo.isRotating then
		local rotation = demo.camera:getView():getRotation()
		local xRotation =
			Quaternion.fromAxisAngle(Vector3.UNIT_X, dy / 256 * math.pi)
		local yRotation =
			Quaternion.fromAxisAngle(Vector3.UNIT_Y, -dx / 256 * math.pi)
		demo.camera
			:getView()
			:setRotation(yRotation:product(rotation):product(xRotation))
	end

	if demo.isElevating then
		local position = demo.camera:getView():getTranslation()
		local newPosition = position:add(Vector3(0, dy / 64, 0))
		demo.camera:getView():setTranslation(newPosition)
	end
end

function demo.mousereleased(x, y, button)
	if button == 1 then
		demo.isPanning = false
	elseif button == 2 then
		demo.isRotating = false
	elseif button == 3 then
		demo.isElevating = false
	end
end

function demo.update()
	demo.directionalLight:setDirection(
		Vector3(
			math.cos(love.timer.getTime()),
			-4,
			math.sin(love.timer.getTime())
		)
	)

	ResourceLoader.update()
	demo.renderer:update()
	demo.scene:update()
	demo.scene:flush()
end

function demo.draw()
	love.graphics.push("all")
	love.graphics.setDepthMode("lequal", true)

	demo.renderBuffer:bind()
	love.graphics.clear(0, 0, 0, 0)

	demo.renderer:cull(
		demo.runtime:getDefaultQualityPreset(),
		demo.scene,
		demo.shadowRenderPass:getCullResult()
	)
	demo.renderer:draw(demo.shadowRenderPass)

	demo.renderer:draw(demo.depthRenderPass)

	demo.renderer:cull(
		demo.runtime:getDefaultQualityPreset(),
		demo.scene,
		demo.forwardCullResult
	)
	demo.renderer:filter(
		demo.runtime:getDefaultQualityPreset(),
		demo.scene,
		demo.filteredCullResult
	)
	demo.renderer:sort(
		demo.runtime:getDefaultQualityPreset(),
		demo.scene,
		demo.blendSortedCullResult
	)
	demo.renderer:sort(
		demo.runtime:getDefaultQualityPreset(),
		demo.scene,
		demo.opaqueSortedCullResult
	)
	demo.renderer:draw(demo.opaqueForwardRenderPass)
	demo.renderer:draw(demo.blendForwardRenderPass)
	love.graphics.pop()

	love.graphics.drawLayer(demo.renderBuffer:getCanvas(1), 1)
end

return demo
