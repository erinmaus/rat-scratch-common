local PipelineRuntime = require("rat-scratch-pipeline").PipelineRuntime
local PipelineRenderer = require("rat-scratch-pipeline").PipelineRenderer
local ResourceLoader = require("rat-scratch-resource").ResourceLoader
local ResourceEvent = require("rat-scratch-resource").ResourceEvent
local Scene = require("rat-scratch-pipeline").Scene
local AmbientLight = require("rat-scratch-pipeline").AmbientLight
local DirectionalLight = require("rat-scratch-pipeline").DirectionalLight
local PointLight = require("rat-scratch-pipeline").PointLight
local SpotLight = require("rat-scratch-pipeline").SpotLight
local LightPipeline = require("rat-scratch-pipeline").LightPipeline
local MaterialPipeline = require("rat-scratch-pipeline.MaterialPipeline")
local PipelineMaterial =
	require("rat-scratch-pipeline.Graphics3D.PipelineMaterial")
local PipelineModelMeshPointer =
	require("rat-scratch-pipeline.Resources.PipelineModelMeshPointer")
local PipelineSceneResourceType =
	require("rat-scratch-pipeline").Resources.PipelineSceneResourceType
local PipelineScenePointer =
	require("rat-scratch-pipeline").Resources.PipelineScenePointer
local FilteredCullResult = require("rat-scratch-pipeline").FilteredCullResult
local SortedCullResult = require("rat-scratch-pipeline").SortedCullResult
local ForwardRendererPass = require("rat-scratch-pipeline").ForwardRendererPass
local VisibilityRenderPass =
	require("rat-scratch-pipeline").VisibilityRenderPass
local OpaqueRenderPass = require("rat-scratch-pipeline").OpaqueRenderPass
local AnimationPipeline = require("rat-scratch-pipeline").AnimationPipeline
local Camera = require("rat-scratch-pipeline").Camera
local ArcballCameraView = require("rat-scratch-pipeline").ArcballCameraView
local PerspectiveFOVCameraProjection =
	require("rat-scratch-pipeline").PerspectiveFOVCameraProjection
local RenderBuffer = require("rat-scratch-pipeline").RenderBuffer
local PipelineConfig = require("rat-scratch-pipeline").PipelineConfig
local GLTF = require("rat-scratch-gltf")
local ExtendedScene = require("rat-scratch-pipeline-tools").Model.ExtendedScene
local GammaColor = require("rat-scratch-graphics").GammaColor
local Vector3 = require("rat-scratch-math").Vector3
local Quaternion = require("rat-scratch-math").Quaternion
local Transform = require("rat-scratch-math").Transform
local environment = require("samples.common.environment")
local etlua = require("lib.etlua")

local demo = {}

local MODE_FORWARD = "forward"
local MODE_VISIBILITY = "visibility"

local MODE_ALIASES = {
	old = MODE_FORWARD,
	new = MODE_VISIBILITY,
}

local MODE_KEYS = {
	"forward",
	"visibility",
	"old",
	"new",
}

local CUBE_SOURCE_FILENAME = "samples/assets/gltf/room_cube.glb"
local CUBE_PIPELINE_FILENAME = "stress_room_cube_pipeline.glb"
local CUBE_TRIANGLE_COUNT = 128

local DEFAULT_MATERIAL_COUNT = 8
local DEFAULT_CUBES_PER_LAYER = 256
local DEFAULT_CUBE_PIXELS = 32
local DEFAULT_DEPTH_LAYERS = 4
local DEFAULT_DEPTH_SPACING = 1.25
local DEFAULT_MATERIAL_ITERATIONS = 512
local DEFAULT_TEXTURE_COUNT = 64
local DEFAULT_LIGHT_COUNT = 100
local DEFAULT_SEED = 1

local SHADER_VERSION = "v5"
local SHADER_DIRECTORY = "material_stress_" .. SHADER_VERSION
local SHADER_SAMPLES_PER_ITERATION = 4
local SHADER_TEMPLATE_DIRECTORY = "samples/assets/shaders/MaterialStress"
local SHADE_TEMPLATE_FILENAME = "MaterialStress.shade.template.glsl"
local FRAGMENT_TEMPLATE_FILENAME = "MaterialStress.frag.template.glsl"

local CAMERA_FOV = math.rad(45)
local CAMERA_DISTANCE = 8
local VIEW_FILL = 0.9
local CUBE_SCALE_MIN = 0.8
local CUBE_SCALE_MAX = 1.2
local CUBE_XY_WIGGLE = 0.15
local CUBE_Z_WIGGLE = 0.25

local TEXTURE_SIZE = 256
local TEXTURE_SEED = 424242

local AMBIENT_COLOR = GammaColor(1, 1, 1, 1)
local AMBIENT_STRENGTH = 0.15
local DIRECTIONAL_COLOR = GammaColor(1, 0.95, 0.85, 1)

local LIGHT_COLOR_MIN = 0.6
local LIGHT_COLOR_MAX = 1
local LIGHT_ATTENUATION_MIN = 8
local LIGHT_ATTENUATION_MAX = 24
local LIGHT_ORBIT_CENTER_SPREAD = 0.5
local LIGHT_ORBIT_RADIUS_MIN = 1
local LIGHT_ORBIT_RADIUS_MAX = 4
local LIGHT_ORBIT_SPEED_MIN = 0.2
local LIGHT_ORBIT_SPEED_MAX = 1
local LIGHT_DIRECTION_TILT_MIN = 0.2
local LIGHT_DIRECTION_TILT_MAX = 0.8
local LIGHT_DIRECTION_SPEED_MIN = 0.3
local LIGHT_DIRECTION_SPEED_MAX = 1.5
local LIGHT_CUTOFF_MIN = 0.25
local LIGHT_CUTOFF_MAX = 0.75

local STRESS_MATERIAL_PROPERTIES = {
	"albedo",
	"normal",
	"metal",
	"roughness",
	"occlusion",
	"emissive",
	"fluorescence",
}

local SWIZZLES = {
	"rgba",
	"rgab",
	"rbga",
	"rbag",
	"ragb",
	"rabg",
	"grba",
	"grab",
	"gbra",
	"gbar",
	"garb",
	"gabr",
	"brga",
	"brag",
	"bgra",
	"bgar",
	"barg",
	"bagr",
	"argb",
	"agrb",
	"arbg",
	"abrg",
	"agbr",
	"abgr",
}

local function readConfig()
	local modeKey =
		environment.getKey("STRESS_MODE", MODE_VISIBILITY, MODE_KEYS)
	local config = {
		materialCount = environment.getInteger(
			"STRESS_MATERIALS",
			DEFAULT_MATERIAL_COUNT,
			1
		),
		cubesPerLayer = environment.getInteger(
			"STRESS_CUBES",
			DEFAULT_CUBES_PER_LAYER,
			1
		),
		cubePixels = environment.getInteger(
			"STRESS_CUBE_PIXELS",
			DEFAULT_CUBE_PIXELS,
			1
		),
		depthLayers = environment.getInteger(
			"STRESS_DEPTH_LAYERS",
			DEFAULT_DEPTH_LAYERS,
			1
		),
		depthSpacing = environment.getNumber(
			"STRESS_DEPTH_SPACING",
			DEFAULT_DEPTH_SPACING,
			0.01
		),
		materialIterations = environment.getInteger(
			"STRESS_MATERIAL_ITERATIONS",
			DEFAULT_MATERIAL_ITERATIONS,
			1
		),
		textureCount = environment.getInteger(
			"STRESS_TEXTURES",
			DEFAULT_TEXTURE_COUNT,
			1
		),
		lights = environment.getInteger(
			"STRESS_LIGHTS",
			DEFAULT_LIGHT_COUNT,
			0
		),
		seed = environment.getInteger("STRESS_SEED", DEFAULT_SEED, -2147483648),
		mode = MODE_ALIASES[modeKey] or modeKey,
	}

	local viewportWidth, viewportHeight = love.graphics.getDimensions()
	local aspect = viewportWidth / viewportHeight
	config.columns = math.ceil(math.sqrt(config.cubesPerLayer * aspect))
	config.rows = math.ceil(config.cubesPerLayer / config.columns)
	config.totalCubes = config.cubesPerLayer * config.depthLayers

	return config
end

local function makeCubePipelineGLB()
	local pipelineConfig = PipelineConfig.loadDefault()
	local parser = GLTF.loadFromFilesystem(CUBE_SOURCE_FILENAME)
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
	GLTF.saveGLB(CUBE_PIPELINE_FILENAME, builder:build(CUBE_SOURCE_FILENAME))
end

local function ensureCubePipelineGLB()
	if not love.filesystem.getInfo(CUBE_PIPELINE_FILENAME) then
		makeCubePipelineGLB()
	end
end

local function hashUnit(index, salt)
	local value = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return value - math.floor(value)
end

local function buildShaderRecipe(index)
	local recipe = {
		matrices = {},
		offsets = {},
		steps = {},
		swizzles = {},
		weights = {},
	}

	local weightSum = 0
	for sampleIndex = 1, SHADER_SAMPLES_PER_ITERATION do
		local matrix = {}
		for componentIndex = 1, 4 do
			local salt = sampleIndex * 10 + componentIndex
			matrix[componentIndex] = (hashUnit(index, salt) * 2 - 1)
				* (0.7 + hashUnit(index, salt + 0.5) * 0.6)
		end
		recipe.matrices[sampleIndex] = matrix
		recipe.offsets[sampleIndex] = {
			hashUnit(index, 50 + sampleIndex),
			hashUnit(index, 60 + sampleIndex),
		}
		recipe.steps[sampleIndex] = {
			(hashUnit(index, 80 + sampleIndex) * 2 - 1) * 0.6,
			(hashUnit(index, 90 + sampleIndex) * 2 - 1) * 0.6,
		}
		recipe.swizzles[sampleIndex] =
			SWIZZLES[((index - 1) * 7 + (sampleIndex - 1) * 5) % #SWIZZLES + 1]
		recipe.weights[sampleIndex] = 0.2
			+ hashUnit(index, 70 + sampleIndex) * 0.6
		weightSum = weightSum + recipe.weights[sampleIndex]
	end

	for sampleIndex = 1, SHADER_SAMPLES_PER_ITERATION do
		recipe.weights[sampleIndex] = recipe.weights[sampleIndex] / weightSum
	end

	recipe.tint = {
		0.35 + hashUnit(index, 91) * 0.65,
		0.35 + hashUnit(index, 92) * 0.65,
		0.35 + hashUnit(index, 93) * 0.65,
	}
	recipe.roughness = 0.25 + hashUnit(index, 94) * 0.55
	recipe.metal = hashUnit(index, 95) * 0.3

	return recipe
end

local function formatNumber(value)
	return ("%.6f"):format(value)
end

local function formatMat2(matrix)
	return ("mat2(%s, %s, %s, %s)"):format(
		formatNumber(matrix[1]),
		formatNumber(matrix[2]),
		formatNumber(matrix[3]),
		formatNumber(matrix[4])
	)
end

local function loadShaderTemplate(path)
	local source = assert(
		love.filesystem.read(path),
		"failed to read shader template " .. path
	)
	local template, errorMessage = etlua.compile(source)
	assert(template, errorMessage)

	return template
end

local function renderShaderTemplate(template, variables)
	local succeeded, source = pcall(template, variables)
	assert(succeeded, source)

	return source
end

local function writeShaderFile(path, source)
	assert(
		love.filesystem.write(path, source),
		"failed to write shader " .. path
	)
end

local function registerStressMaterials(world, materialCount, materialIterations)
	local materialPipeline = world:getPipeline(MaterialPipeline)
	local materials = {}

	local shadeTemplate = loadShaderTemplate(
		("%s/%s"):format(SHADER_TEMPLATE_DIRECTORY, SHADE_TEMPLATE_FILENAME)
	)
	local fragmentTemplate = loadShaderTemplate(
		("%s/%s"):format(SHADER_TEMPLATE_DIRECTORY, FRAGMENT_TEMPLATE_FILENAME)
	)

	love.filesystem.createDirectory(SHADER_DIRECTORY)

	for index = 1, materialCount do
		local materialName = "MaterialStress" .. index
		local shadePath = ("%s/%s.shade.glsl"):format(
			SHADER_DIRECTORY,
			materialName
		)
		local fragmentPath = ("%s/%s.frag.glsl"):format(
			SHADER_DIRECTORY,
			materialName
		)
		local recipe = buildShaderRecipe(index)
		local variables = {
			materialName = materialName,
			recipe = recipe,
			formatNumber = formatNumber,
			formatMat2 = formatMat2,
		}

		writeShaderFile(
			shadePath,
			renderShaderTemplate(shadeTemplate, variables)
		)
		writeShaderFile(
			fragmentPath,
			renderShaderTemplate(fragmentTemplate, variables)
		)
		shadePath = "/" .. shadePath
		fragmentPath = "/" .. fragmentPath

		local material = PipelineMaterial.fromDefinition({
			name = materialName,
			passes = { "forward", "deferred" },
			features = {},
			properties = STRESS_MATERIAL_PROPERTIES,
			vertexOutputs = { "position", "normal", "textureCoordinate" },
			shader = {
				shade = shadePath,
				fragment = fragmentPath,
			},
			uniforms = {
				{
					name = "stressTexture",
					format = "texture",
				},
				{
					name = "stressIterations",
					format = "float",
					value = { materialIterations },
				},
			},
		})

		materialPipeline:addMaterial(material)
		materials[index] = material
	end

	return materials
end

local function makeStressTexture(seed)
	local imageData = love.image.newImageData(TEXTURE_SIZE, TEXTURE_SIZE)
	local generator = love.math.newRandomGenerator(seed)

	for y = 0, TEXTURE_SIZE - 1 do
		for x = 0, TEXTURE_SIZE - 1 do
			imageData:setPixel(
				x,
				y,
				generator:random(),
				generator:random(),
				generator:random(),
				1
			)
		end
	end

	return imageData
end

local function findCubeModel(scene)
	for modelIndex = 1, scene:getModelCount() do
		local model = scene:getModel(modelIndex)
		for meshIndex = 1, model:getMeshCount() do
			local mesh = model:getMesh(meshIndex)
			if mesh:getIndexCount() == CUBE_TRIANGLE_COUNT * 3 then
				return modelIndex, meshIndex
			end
		end
	end
end

local function spawnCubes(sceneResource)
	if demo.cubesSpawned then
		return
	end

	local scene = sceneResource:get()
	local cubeModelIndex, cubeMeshIndex = findCubeModel(scene)
	assert(cubeModelIndex, "room_cube has no 128-triangle cube model")

	demo.cubesSpawned = true
	demo.cubeModelIndex = cubeModelIndex
	demo.cubeMeshIndex = cubeMeshIndex
	demo.objects = {}

	local config = demo.config
	local layout = demo.layout
	local materialPipeline = demo.world:getPipeline(MaterialPipeline)
	local generator = love.math.newRandomGenerator(config.seed)
	local textureGenerator = love.math.newRandomGenerator(config.seed)
	local cubeOrdinal = 0

	for layerIndex = 1, config.depthLayers do
		local layerZ = -(layerIndex - 1) * layout.layerSpacing
		for cubeIndex = 1, config.cubesPerLayer do
			local columnIndex = (cubeIndex - 1) % config.columns
			local rowIndex = math.floor((cubeIndex - 1) / config.columns)
			local rowCubeCount = math.min(
				config.columns,
				config.cubesPerLayer - rowIndex * config.columns
			)
			local position = Vector3(
				(columnIndex - (rowCubeCount - 1) * 0.5) * layout.gridSpacingX
					+ (generator:random() * 2 - 1)
						* layout.gridSpacingX
						* CUBE_XY_WIGGLE,
				((config.rows - 1) * 0.5 - rowIndex) * layout.gridSpacingY
					+ (generator:random() * 2 - 1)
						* layout.gridSpacingY
						* CUBE_XY_WIGGLE,
				layerZ
					+ (generator:random() * 2 - 1)
						* layout.layerSpacing
						* CUBE_Z_WIGGLE
			)
			local rotation = Quaternion.fromAxisAngle(
				Vector3.UNIT_X,
				generator:random() * math.pi * 2
			)
				:product(
					Quaternion.fromAxisAngle(
						Vector3.UNIT_Y,
						generator:random() * math.pi * 2
					)
				)
				:product(
					Quaternion.fromAxisAngle(
						Vector3.UNIT_Z,
						generator:random() * math.pi * 2
					)
				)
			local scale = layout.cubeEdge
				* 0.5
				* (
					CUBE_SCALE_MIN
					+ generator:random() * (CUBE_SCALE_MAX - CUBE_SCALE_MIN)
				)

			cubeOrdinal = cubeOrdinal + 1
			local materialIndex = (cubeOrdinal - 1) % config.materialCount + 1

			local object = demo.world:newStaticObject()
			object:move(demo.scene)
			object:setTransform(
				Transform.compose(
					position,
					rotation,
					Vector3(scale, scale, scale)
				)
			)

			local modelResource = PipelineScenePointer.newModelPointer(
				sceneResource,
				cubeModelIndex
			)
			local meshResource = PipelineModelMeshPointer.newModelMeshPointer(
				modelResource,
				cubeMeshIndex
			)
			object:attachModel(modelResource)
			object:setModelMeshMaterial(
				meshResource,
				materialPipeline:newMaterialInstance(
					demo.materials[materialIndex]
				)
			)
			local stressTextureIndex = math.floor(
				textureGenerator:random() * config.textureCount
			) + 1
			object:setModelMeshMaterialUniformByArguments(
				meshResource,
				"stressTexture",
				demo.stressTextures[stressTextureIndex]
			)

			demo.objects[cubeOrdinal] = object
		end
	end

	demo.spawnedCubeCount = cubeOrdinal
end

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
--- @param config table
--- @param layout table
--- @return table[]
local function spawnStressLights(scene, config, layout)
	local lights = {}
	if config.lights == 0 then
		return lights
	end

	local generator = love.math.newRandomGenerator(config.seed + 1)
	local cubeEdge = layout.cubeEdge
	local gridWidth = config.columns * layout.gridSpacingX
	local gridHeight = config.rows * layout.gridSpacingY
	local layerDepth = config.depthLayers * layout.layerSpacing
	local centerZ = -(config.depthLayers - 1) * layout.layerSpacing * 0.5

	for index = 1, config.lights do
		local state = {
			center = Vector3(
				(generator:random() * 2 - 1)
					* gridWidth
					* LIGHT_ORBIT_CENTER_SPREAD,
				(generator:random() * 2 - 1)
					* gridHeight
					* LIGHT_ORBIT_CENTER_SPREAD,
				centerZ
					+ (generator:random() * 2 - 1)
						* layerDepth
						* LIGHT_ORBIT_CENTER_SPREAD
			),
			axis = randomUnitVector(generator, Vector3()),
			orbitOffset = randomUnitVector(generator, Vector3()):scale(
				cubeEdge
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
			cubeEdge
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

function demo.load()
	demo.config = readConfig()
	demo.mode = demo.config.mode
	demo.spawnedCubeCount = 0
	demo.warmupFrames = 2

	local viewportWidth, viewportHeight = love.graphics.getDimensions()
	local tanHalfFOV = math.tan(CAMERA_FOV * 0.5)
	local cubeEdge = demo.config.cubePixels
		* 2
		* CAMERA_DISTANCE
		* tanHalfFOV
		/ viewportHeight
	local worldPerPixel = cubeEdge / demo.config.cubePixels
	demo.layout = {
		cubeEdge = cubeEdge,
		gridSpacingX = viewportWidth
			* VIEW_FILL
			* worldPerPixel
			/ demo.config.columns,
		gridSpacingY = viewportHeight
			* VIEW_FILL
			* worldPerPixel
			/ demo.config.rows,
		layerSpacing = cubeEdge * demo.config.depthSpacing,
	}

	ensureCubePipelineGLB()

	ResourceLoader.toggleDebug(false)

	local runtime = PipelineRuntime.loadDefault()
	local renderer = PipelineRenderer(runtime)
	local world = renderer:getWorld()
	local scene = Scene(world)

	world:getPipeline(AnimationPipeline):loadDefaultShaders()
	demo.materials = registerStressMaterials(
		world,
		demo.config.materialCount,
		demo.config.materialIterations
	)
	demo.stressTextures = {}
	for textureIndex = 1, demo.config.textureCount do
		demo.stressTextures[textureIndex] =
			makeStressTexture(TEXTURE_SEED + textureIndex - 1)
	end

	local ambientLight = scene:newLight(AmbientLight)
	ambientLight:setAmbience(AMBIENT_STRENGTH)
	ambientLight:setColor(AMBIENT_COLOR)

	local directionalLight = scene:newLight(DirectionalLight)
	directionalLight:setColor(DIRECTIONAL_COLOR)
	directionalLight:setDirection(Vector3(0, -1, 0))

	demo.projection = PerspectiveFOVCameraProjection()
	demo.projection:setSize(viewportWidth, viewportHeight)
	demo.projection:setFOV(CAMERA_FOV)

	demo.view = ArcballCameraView()
	demo.view:setTranslation(Vector3(0, 0, CAMERA_DISTANCE))
	local camera = Camera(demo.projection, demo.view)

	scene:setCamera(camera)
	scene:getPipeline(LightPipeline):loadDefaultShaders()

	demo.runtime = runtime
	demo.renderer = renderer
	demo.world = world
	demo.scene = scene
	demo.camera = camera
	demo.directionalLight = directionalLight
	demo.lights = spawnStressLights(scene, demo.config, demo.layout)

	local sceneResource =
		ResourceLoader.load(PipelineSceneResourceType, CUBE_PIPELINE_FILENAME)
	sceneResource:listen(ResourceEvent.MODIFY, function(_, resource)
		spawnCubes(resource)
	end)
	if sceneResource:getIsReady() then
		spawnCubes(sceneResource)
	end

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

	demo.forwardRenderPass = ForwardRendererPass()
	demo.forwardRenderPass:setIsOpaque(true)
	demo.forwardRenderPass:setCullResult(demo.opaqueSortedCullResult)
	demo.forwardRenderPass:attach(
		runtime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.visibilityRenderPass = VisibilityRenderPass()
	demo.visibilityRenderPass:setOpaqueResult(demo.opaqueSortedCullResult)
	demo.visibilityRenderPass:setMaskResult(demo.maskSortedCullResult)
	demo.visibilityRenderPass:attach(
		runtime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.opaqueRenderPass = OpaqueRenderPass()
	demo.opaqueRenderPass:addDependency(demo.visibilityRenderPass)
	demo.opaqueRenderPass:setCullResult(demo.opaqueSortedCullResult)
	demo.opaqueRenderPass:attach(
		runtime:getDefaultQualityPreset(),
		world,
		scene
	)

	demo.outputRenderBuffer = RenderBuffer({
		"srgba8",
	})
	demo.outputRenderBuffer:resize(viewportWidth, viewportHeight, 1)

	local config = demo.config
	print(
		("material stress: %d materials, %d iterations, %d textures, %d lights, %d cubes/layer x %d layers = %d cubes, %d px cubes, spacing %.2f, seed %d"):format(
			config.materialCount,
			config.materialIterations,
			config.textureCount,
			config.lights,
			config.cubesPerLayer,
			config.depthLayers,
			config.totalCubes,
			config.cubePixels,
			config.depthSpacing,
			config.seed
		)
	)
end

function demo.keypressed(key)
	if key == "tab" then
		if demo.mode == MODE_FORWARD then
			demo.mode = MODE_VISIBILITY
		else
			demo.mode = MODE_FORWARD
		end
	end
end

function demo.update()
	local time = love.timer.getTime()
	if demo.directionalLight then
		demo.directionalLight:setDirection(
			Vector3(math.cos(time), -4, math.sin(time))
		)
	end
	if demo.lights then
		for index = 1, #demo.lights do
			updateOrbitLight(demo.lights[index], time)
		end
	end

	ResourceLoader.update()

	if demo.renderer then
		demo.renderer:update()
		demo.scene:update()
		demo.scene:flush()
	end
end

local function drawForwardPath()
	demo.renderer:draw(demo.forwardRenderPass)
	love.graphics.setDepthMode()
	love.graphics.setCanvas()
	love.graphics.clear(0, 0, 0, 1)
	love.graphics.drawLayer(
		demo.forwardRenderPass:getRenderBuffer():getCanvas(1),
		1
	)
end

local function drawVisibilityPath()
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

function demo.draw()
	local mode = demo.mode
	if demo.warmupFrames > 0 and demo.spawnedCubeCount > 0 then
		mode = demo.warmupFrames == 2 and MODE_VISIBILITY or MODE_FORWARD
		demo.warmupFrames = demo.warmupFrames - 1
	end

	love.graphics.push("all")
	love.graphics.setDepthMode("lequal", true)

	local qualityPreset = demo.runtime:getDefaultQualityPreset()
	demo.renderer:cull(qualityPreset, demo.scene, demo.cullResult)
	demo.renderer:filter(qualityPreset, demo.scene, demo.filteredCullResult)
	demo.renderer:sort(qualityPreset, demo.scene, demo.opaqueSortedCullResult)
	demo.renderer:sort(qualityPreset, demo.scene, demo.maskSortedCullResult)

	if mode == MODE_FORWARD then
		drawForwardPath()
	else
		drawVisibilityPath()
	end

	love.graphics.pop()

	local stats = love.graphics.getStats()
	local config = demo.config
	love.graphics.print(
		("mode = %s (Tab toggles)\nmaterials = %d, iterations = %d, textures = %d, lights = %d, cubes = %d, cubes/layer = %d, layers = %d\ndepth spacing = %.2f cube widths, cube pixels = %d, seed = %d\ndraw calls = %d, frame time = %.3f ms (%d FPS)"):format(
			mode == MODE_FORWARD and "uber-shader" or "visibility-buffer",
			config.materialCount,
			config.materialIterations,
			config.textureCount,
			config.lights,
			demo.spawnedCubeCount,
			config.cubesPerLayer,
			config.depthLayers,
			config.depthSpacing,
			config.cubePixels,
			config.seed,
			stats.drawcalls,
			love.timer.getAverageDelta() * 1000,
			love.timer.getFPS()
		),
		8,
		8
	)
end

return demo
