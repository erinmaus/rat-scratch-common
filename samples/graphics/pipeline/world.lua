local PipelineRuntime = require("rat-scratch-pipeline").PipelineRuntime
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local ResourceEvent = require("rat-scratch-resource").ResourceEvent
local Scene = require("rat-scratch-pipeline").Scene
local PipelineRenderer = require("rat-scratch-pipeline").PipelineRenderer
local AmbientLight = require("rat-scratch-pipeline").AmbientLight
local DirectionalLight = require("rat-scratch-pipeline").DirectionalLight
local PointLight = require("rat-scratch-pipeline").PointLight
local SpotLight = require("rat-scratch-pipeline").SpotLight
local LightPipeline = require("rat-scratch-pipeline").LightPipeline
local GLTF = require("rat-scratch-gltf")
local ExtendedScene = require("rat-scratch-pipeline-tools").Model.ExtendedScene
local PipelineConfig = require("rat-scratch-pipeline").PipelineConfig
local GammaColor = require("rat-scratch-graphics").GammaColor
local Camera = require("rat-scratch-pipeline").Camera
local ArcballCameraView = require("rat-scratch-pipeline").ArcballCameraView
local PerspectiveFOVCameraProjection =
	require("rat-scratch-pipeline").PerspectiveFOVCameraProjection
local ShadowRenderPass = require("rat-scratch-pipeline").ShadowRenderPass
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local IndirectDraw = require("rat-scratch-pipeline").IndirectDraw
local RenderBuffer = require("rat-scratch-pipeline").RenderBuffer
local VisibilityRenderPass =
	require("rat-scratch-pipeline.VisibilityRenderPass")
local OpaqueRenderPass = require("rat-scratch-pipeline").OpaqueRenderPass
local ForwardRendererPass = require("rat-scratch-pipeline").ForwardRendererPass
local FilteredCullResult = require("rat-scratch-pipeline").FilteredCullResult
local SortedCullResult = require("rat-scratch-pipeline").SortedCullResult
local PipelineSceneResourceType =
	require("rat-scratch-pipeline").Resources.PipelineSceneResourceType
local PipelineScenePointer =
	require("rat-scratch-pipeline").Resources.PipelineScenePointer
local AnimationPipeline = require("rat-scratch-pipeline").AnimationPipeline
local Vector3 = require("rat-scratch-math").Vector3
local Quaternion = require("rat-scratch-math").Quaternion

local demo = {}

local SOURCE_FILENAME = "samples/assets/gltf/sponza.gltf"
local PIPELINE_FILENAME = "shoe_pipeline.glb"
local FALLBACK_FILENAME = "shoe_pipeline.gltf"

local MODE_FORWARD = "forward"
local MODE_VISIBILITY = "visibility"

local LIGHT_COUNT = 100
local LIGHT_COLOR_MIN = 0.6
local LIGHT_COLOR_MAX = 1
local LIGHT_ATTENUATION_MIN = 0.1
local LIGHT_ATTENUATION_MAX = 0.5
local LIGHT_ORBIT_RADIUS_MIN = 0.05
local LIGHT_ORBIT_RADIUS_MAX = 0.2
local LIGHT_ORBIT_SPEED_MIN = 0.2
local LIGHT_ORBIT_SPEED_MAX = 1
local LIGHT_DIRECTION_TILT_MIN = 0.2
local LIGHT_DIRECTION_TILT_MAX = 0.8
local LIGHT_DIRECTION_SPEED_MIN = 0.3
local LIGHT_DIRECTION_SPEED_MAX = 1.5
local LIGHT_CUTOFF_MIN = 0.25
local LIGHT_CUTOFF_MAX = 0.75

--- @param generator love.RandomGenerator
--- @param result RatScratch.Math.Vector3
--- @return RatScratch.Math.Vector3
local function randomUnitVector(generator, result)
	local z = generator:random() * 2 - 1
	local angle = generator:random() * math.pi * 2
	local radius = math.sqrt(1 - z * z)

	return result:from(radius * math.cos(angle), radius * math.sin(angle), z)
end

--- @param generator love.RandomGenerator
--- @param minimum number
--- @param maximum number
--- @return number
local function randomSignedRange(generator, minimum, maximum)
	local value = minimum + generator:random() * (maximum - minimum)
	if generator:random() < 0.5 then
		value = -value
	end

	return value
end

local lightRotation = Quaternion()
local lightOffset = Vector3()
local lightPosition = Vector3()
local lightDirection = Vector3()

--- @param state table
--- @param time number
local function updateOrbitLight(state, time)
	local angle = state.phase + state.speed * time
	Quaternion.fromAxisAngle(state.axis, angle, lightRotation)
	lightRotation:transformVector(state.orbitOffset, lightOffset)
	state.light:setPosition(lightOffset:add(state.center, lightPosition))

	if state.directionAxis then
		local directionAngle = state.directionPhase
			+ state.directionSpeed * time
		Quaternion.fromAxisAngle(
			state.directionAxis,
			directionAngle,
			lightRotation
		)
		lightRotation:transformVector(state.directionStart, lightDirection)
		state.light:setDirection(lightDirection)
	end
end

--- @param scene RatScratch.Pipeline.Scene
--- @return table[]
local function spawnOrbitLights(scene)
	local lights = {}
	local generator = love.math.newRandomGenerator()
	local minBounds, maxBounds = scene:getBounds()
	local width = maxBounds.x - minBounds.x
	local height = maxBounds.y - minBounds.y
	local depth = maxBounds.z - minBounds.z
	local halfY = height * 0.5
	local orbitRadiusScale = math.max(height, 1)

	for index = 1, LIGHT_COUNT do
		local state = {
			center = Vector3(
				minBounds.x + generator:random() * width,
				minBounds.y + generator:random() * halfY,
				minBounds.z + generator:random() * depth
			),
			axis = randomUnitVector(generator, Vector3()),
			orbitOffset = randomUnitVector(generator, Vector3()):scale(
				orbitRadiusScale
					* (
						LIGHT_ORBIT_RADIUS_MIN
						+ generator:random()
							* (LIGHT_ORBIT_RADIUS_MAX - LIGHT_ORBIT_RADIUS_MIN)
					)
			),
			phase = generator:random() * math.pi * 2,
			speed = randomSignedRange(
				generator,
				LIGHT_ORBIT_SPEED_MIN,
				LIGHT_ORBIT_SPEED_MAX
			),
		}

		local light
		if index % 2 == 0 then
			light = scene:newLight(SpotLight)
			light:setCutoff(
				LIGHT_CUTOFF_MIN
					+ generator:random()
						* (LIGHT_CUTOFF_MAX - LIGHT_CUTOFF_MIN)
			)

			local directionAxis = randomUnitVector(generator, Vector3())
			local reference = math.abs(directionAxis.x) < 0.9 and Vector3.UNIT_X
				or Vector3.UNIT_Y
			local perpendicular =
				directionAxis:cross(reference, Vector3()):normalize()
			local tilt = LIGHT_DIRECTION_TILT_MIN
				+ generator:random()
					* (LIGHT_DIRECTION_TILT_MAX - LIGHT_DIRECTION_TILT_MIN)
			local tiltCosine = math.cos(tilt)
			local tiltSine = math.sin(tilt)

			state.directionAxis = directionAxis
			state.directionStart = Vector3(
				directionAxis.x * tiltCosine + perpendicular.x * tiltSine,
				directionAxis.y * tiltCosine + perpendicular.y * tiltSine,
				directionAxis.z * tiltCosine + perpendicular.z * tiltSine
			)
			state.directionPhase = generator:random() * math.pi * 2
			state.directionSpeed = randomSignedRange(
				generator,
				LIGHT_DIRECTION_SPEED_MIN,
				LIGHT_DIRECTION_SPEED_MAX
			)
		else
			light = scene:newLight(PointLight)
		end

		light:setColor(
			GammaColor(
				LIGHT_COLOR_MIN
					+ generator:random()
						* (LIGHT_COLOR_MAX - LIGHT_COLOR_MIN),
				LIGHT_COLOR_MIN
					+ generator:random()
						* (LIGHT_COLOR_MAX - LIGHT_COLOR_MIN),
				LIGHT_COLOR_MIN
					+ generator:random()
						* (LIGHT_COLOR_MAX - LIGHT_COLOR_MIN),
				1
			)
		)
		light:setAttenuation(
			orbitRadiusScale
				* (
					LIGHT_ATTENUATION_MIN
					+ generator:random()
						* (LIGHT_ATTENUATION_MAX - LIGHT_ATTENUATION_MIN)
				)
		)
		state.light = light
		updateOrbitLight(state, 0)
		lights[index] = state
	end

	return lights
end

local function makeGLB()
	local pipelineConfig = PipelineConfig.loadDefault()

	local parser = GLTF.loadFromFilesystem(SOURCE_FILENAME)
	local scene = parser:loadScene(1, {
		attributes = {
			static = {
				output = GLTF.Attributes.makeStaticStandard(),
			},
		},
	})

	local extendedScene = ExtendedScene(scene, pipelineConfig)

	local builder = GLTF.Builder()
	extendedScene:serialize(builder)

	local parser = builder:build("sponza.gltf")
	local succeeded, result = pcall(GLTF.saveGLB, PIPELINE_FILENAME, parser)
	if not succeeded then
		print(result)

		succeeded, result = pcall(
			GLTF.saveGLTF,
			FALLBACK_FILENAME,
			"shoe_pipeline%d.bin",
			parser
		)
		assert(succeeded, result)

		return FALLBACK_FILENAME
	end

	return PIPELINE_FILENAME
end

function demo.load()
	local force = os.getenv("REBUILD") ~= nil
	if force then
		love.filesystem.remove(PIPELINE_FILENAME)
		love.filesystem.remove(FALLBACK_FILENAME)

		makeGLB()
	end

	local filename = PIPELINE_FILENAME
	if not love.filesystem.getInfo(filename) then
		if love.filesystem.getInfo(FALLBACK_FILENAME) then
			filename = FALLBACK_FILENAME
		else
			filename = makeGLB()
		end
	end

	ResourceLoader.toggleDebug(false)

	local pipelineRuntime = PipelineRuntime.loadDefault()
	local renderer = PipelineRenderer(pipelineRuntime)
	local world = renderer:getWorld()
	local scene = Scene(world)
	local object = world:newStaticObject()
	object:move(scene)

	local sceneResource =
		ResourceLoader.load(PipelineSceneResourceType, filename)

	local lightsSpawned = false
	local function applyScene(resource)
		--- @type RatScratch.Pipeline.Graphics3D.PipelineScene
		local pipelineScene = resource:get()

		for i = 1, pipelineScene:getModelCount() do
			object:attachModel(
				PipelineScenePointer.newModelPointer(sceneResource, i)
			)
		end

		if not lightsSpawned then
			lightsSpawned = true
			demo.lights = spawnOrbitLights(scene)
		end
	end

	sceneResource:listen(ResourceEvent.MODIFY, function(_, resource)
		applyScene(resource)
	end)
	if sceneResource:getIsReady() then
		applyScene(sceneResource)
	end

	world:getPipeline(AnimationPipeline):loadDefaultShaders()

	local ambientLight = scene:newLight(AmbientLight)
	ambientLight:setAmbience(0.5)
	ambientLight:setColor(GammaColor(0.85098, 0.713725, 0.556863, 1))

	local directionalLight = scene:newLight(DirectionalLight)
	directionalLight:setColor(GammaColor(0.85098, 0.326, 0.556863, 1))

	demo.projection = PerspectiveFOVCameraProjection()
	demo.projection:setSize(love.graphics.getDimensions())
	demo.projection:setFOV(math.rad(65.3))

	demo.view = ArcballCameraView()
	demo.view:setTranslation(Vector3(0, 4, 0))
	demo.view:setRotation(
		Quaternion.fromAxisAngle(Vector3.UNIT_X, -math.pi / 4)
	)

	local camera = Camera(demo.projection, demo.view)
	demo.camera = camera

	scene:setCamera(camera)
	scene:getPipeline(LightPipeline):loadDefaultShaders()

	demo.runtime = pipelineRuntime
	demo.renderer = renderer
	demo.world = world
	demo.scene = scene
	demo.directionalLight = directionalLight
	demo.mode = MODE_VISIBILITY

	local shadowCullResult = scene:getPipeline(LightPipeline):newCullResult()
	demo.shadowRenderPass = ShadowRenderPass()
	demo.shadowRenderPass:setCullResult(shadowCullResult)
	demo.shadowFilteredCullResult = FilteredCullResult(shadowCullResult)
	demo.shadowOpaqueSortedCullResult = SortedCullResult(
		demo.shadowFilteredCullResult,
		FilteredCullResult.OPAQUE_PASS_INDIRECT_BUFFER_INDEX,
		SortedCullResult.SORT_SIGN_OPAQUE
	)
	demo.shadowMaskSortedCullResult = SortedCullResult(
		demo.shadowFilteredCullResult,
		FilteredCullResult.MASK_PASS_INDIRECT_BUFFER_INDEX,
		SortedCullResult.SORT_SIGN_MASK,
		SortedCullResult.SORT_MODE_MATERIAL_DEPTH
	)
	demo.shadowRenderPass:setOpaqueResult(demo.shadowOpaqueSortedCullResult)
	demo.shadowRenderPass:setMaskResult(demo.shadowMaskSortedCullResult)
	demo.shadowRenderPass:attach(
		pipelineRuntime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.cullResult = scene:newCullResult()
	demo.filteredCullResult = FilteredCullResult(demo.cullResult)
	demo.opaqueSortedCullResult = SortedCullResult(
		demo.filteredCullResult,
		FilteredCullResult.OPAQUE_PASS_INDIRECT_BUFFER_INDEX,
		SortedCullResult.SORT_SIGN_OPAQUE,
		SortedCullResult.SORT_MODE_MATERIAL_DEPTH
	)
	demo.maskSortedCullResult = SortedCullResult(
		demo.filteredCullResult,
		FilteredCullResult.MASK_PASS_INDIRECT_BUFFER_INDEX,
		SortedCullResult.SORT_SIGN_MASK,
		SortedCullResult.SORT_MODE_MATERIAL_DEPTH
	)

	demo.visibilityRenderPass = VisibilityRenderPass()
	demo.visibilityRenderPass:setOpaqueResult(demo.opaqueSortedCullResult)
	demo.visibilityRenderPass:setMaskResult(demo.maskSortedCullResult)
	demo.visibilityRenderPass:attach(
		pipelineRuntime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.opaqueRenderPass = OpaqueRenderPass()
	demo.opaqueRenderPass:addDependency(demo.visibilityRenderPass)
	demo.opaqueRenderPass:addDependency(demo.shadowRenderPass)
	demo.opaqueRenderPass:setCullResult(demo.opaqueSortedCullResult)
	demo.opaqueRenderPass:attach(
		pipelineRuntime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.forwardRenderPass = ForwardRendererPass()
	demo.forwardRenderPass:setIsOpaque(true)
	demo.forwardRenderPass:addDependency(demo.shadowRenderPass)
	demo.forwardRenderPass:setCullResult(demo.opaqueSortedCullResult)
	demo.forwardRenderPass:attach(
		pipelineRuntime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.outputRenderBuffer = RenderBuffer({
		"srgba8",
	})
	demo.outputRenderBuffer:resize(
		love.graphics.getWidth(),
		love.graphics.getHeight(),
		1
	)

	demo.instancedDraws = { 0, 0, total = 0 }
end

demo.isKeyboard = false
demo.isMouse = false
demo.isPanning = false
demo.isRotating = false
demo.isElevating = false

function demo.keypressed(key)
	if key == "tab" then
		if demo.mode == MODE_FORWARD then
			demo.mode = MODE_VISIBILITY
		else
			demo.mode = MODE_FORWARD
		end
		return
	end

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
	local time = love.timer.getTime()

	demo.directionalLight:setDirection(
		Vector3(math.cos(time), -4, math.sin(time))
	)

	if demo.lights then
		for index = 1, #demo.lights do
			updateOrbitLight(demo.lights[index], time)
		end
	end

	ResourceLoader.update()
	demo.renderer:update()
	demo.scene:update()
	demo.scene:flush()

	if not demo.readbacks then
		demo.readbacks = {
			love.graphics.readbackBufferAsync(
				demo.filteredCullResult:getIndirectDrawBuffer(
					FilteredCullResult.OPAQUE_PASS_INDIRECT_BUFFER_INDEX
				)
			),
			love.graphics.readbackBufferAsync(
				demo.shadowRenderPass:getCullResult():getIndirectDrawBuffer()
			),
		}
	else
		local allDone = true
		for _, readback in ipairs(demo.readbacks) do
			if not readback:isComplete() then
				allDone = false
				break
			end
		end

		if allDone then
			demo.instancedDraws = {}
			local buffer = {}
			local count = 0

			for i, readback in ipairs(demo.readbacks) do
				BufferFormat.copyFromByteDataToFlatTable(
					IndirectDraw.INDIRECT_DRAW_FORMAT,
					0,
					1,
					1,
					readback:getBufferData(),
					buffer
				)

				local _, offset =
					IndirectDraw.INDIRECT_DRAW_FORMAT_INSTANCE:getCountOffset(
						"instanceCount"
					)

				local value = buffer[offset]
				demo.instancedDraws[i] = value
				count = count + value
			end

			demo.readbacks = nil
			demo.instancedDraws.total = count
		end
	end
end

local function prettyNumber(value)
	local _, _, minus, int, fraction =
		tostring(value):find("([-]?)(%d+)([.]?%d*)")
	int = int:reverse():gsub("(%d%d%d)", "%1,")

	return minus .. int:reverse():gsub("^,", "") .. fraction
end

function demo.draw()
	local qualityPreset = demo.runtime:getDefaultQualityPreset()

	love.graphics.push("all")
	love.graphics.setDepthMode("lequal", true)

	demo.renderer:cull(
		qualityPreset,
		demo.scene,
		demo.shadowRenderPass:getCullResult()
	)
	demo.renderer:filter(
		qualityPreset,
		demo.scene,
		demo.shadowFilteredCullResult
	)
	demo.renderer:sort(
		qualityPreset,
		demo.scene,
		demo.shadowOpaqueSortedCullResult
	)
	demo.renderer:sort(
		qualityPreset,
		demo.scene,
		demo.shadowMaskSortedCullResult
	)
	demo.renderer:draw(demo.shadowRenderPass)

	demo.renderer:cull(qualityPreset, demo.scene, demo.cullResult)
	demo.renderer:filter(qualityPreset, demo.scene, demo.filteredCullResult)
	demo.renderer:sort(qualityPreset, demo.scene, demo.opaqueSortedCullResult)
	demo.renderer:sort(qualityPreset, demo.scene, demo.maskSortedCullResult)

	if demo.mode == MODE_FORWARD then
		demo.renderer:draw(demo.forwardRenderPass)
		love.graphics.setDepthMode()
		love.graphics.setCanvas()
		love.graphics.clear(0, 0, 0, 1)
		love.graphics.drawLayer(
			demo.forwardRenderPass:getRenderBuffer():getCanvas(1),
			1
		)
	else
		demo.renderer:draw(demo.visibilityRenderPass)
		demo.renderer:draw(demo.opaqueRenderPass)

		love.graphics.setDepthMode()
		love.graphics.setCanvas({
			{ demo.outputRenderBuffer:getCanvas(1), layer = 1 },
		})
		love.graphics.clear(0, 0, 0, 0)
		love.graphics.drawLayer(
			demo.opaqueRenderPass:getLightRenderBuffer():getCanvas(1),
			1
		)

		love.graphics.setCanvas()
		love.graphics.clear(0, 0, 0, 1)
		love.graphics.drawLayer(demo.outputRenderBuffer:getCanvas(1), 1)
	end

	love.graphics.pop()

	local stats = love.graphics.getStats()
	local dpiScale = love.graphics.getDPIScale()
	local triangleCount =
		demo.runtime:getConfig():getMeshletFormat():getTriangleCount()
	love.graphics.print(
		("mode = %s (Tab toggles)\ndraw calls = %d (%s [%s triangles] scene, %s [%s triangles] lights, %s [%s triangles] total)\ncanvas switches = %d\nframe time = %f ms (%d FPS)\nscreen size = %d x %d"):format(
			demo.mode == MODE_FORWARD and "uber-shader" or "visibility-buffer",
			prettyNumber(stats.drawcalls),
			prettyNumber(demo.instancedDraws[1]),
			prettyNumber(demo.instancedDraws[1] * triangleCount),
			prettyNumber(demo.instancedDraws[2]),
			prettyNumber(demo.instancedDraws[2] * triangleCount),
			prettyNumber(demo.instancedDraws.total),
			prettyNumber(demo.instancedDraws.total * triangleCount),
			stats.canvasswitches,
			love.timer.getAverageDelta() * 1000,
			love.timer.getFPS(),
			love.graphics.getWidth() * dpiScale,
			love.graphics.getHeight() * dpiScale
		),
		8,
		8
	)
end

return demo
