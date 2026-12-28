local Object = require("rat-scratch-common").Object
local assert = require("rat-scratch-common").Debug.assert
local BufferFormat = require("rat-scratch-graphics").Graphics3D.BufferFormat
local PixelFormat = require("rat-scratch-graphics").PixelFormat
local Pack = require("rat-scratch-graphics").Pack

--- @alias RatScratch.Pipeline.LightModelProperties.Storage "gbuffer" | "overflow"

--- @class RatScratch.Pipeline.LightModelProperties.Property
--- @field public name string
--- @field public unpackedFormat string
--- @field public packedFormat string
--- @field public transformTo string?
--- @field public transformFrom string?
--- @field public valueComponents number[]
local Property = {}

--- @class RatScratch.Pipeline.LightModelProperties.Attachment
--- @field public name string
--- @field public format RatScratch.Graphics.PixelFormat.Format
--- @field public uniformName string
--- @field public channelProperties string[]
--- @field public channelComponents integer[]
--- @field public channelPropertyComponents integer[]
--- @field public channelPropertyRows integer[]
local Attachment = {}

--- @class RatScratch.Pipeline.LightModelProperties : RatScratch.Common.BaseObject
--- @field private properties RatScratch.Pipeline.LightModelProperties.Property[]
--- @field private propertyNameToIndex table<string, integer>
--- @field private propertyStorage table<string, RatScratch.Pipeline.LightModelProperties.Storage>
--- @field private attachments RatScratch.Pipeline.LightModelProperties.Attachment[]
--- @field private attachmentNameToIndex table<string, integer>
--- @field private lightOutputFormat RatScratch.Graphics.PixelFormat.Format
--- @overload fun(properties: RatScratch.Pipeline.LightModelProperties.Property[], propertyStorage: table<string, RatScratch.Pipeline.LightModelProperties.Storage>, attachments: RatScratch.Pipeline.LightModelProperties.Attachment[], lightOutputFormat: RatScratch.Graphics.PixelFormat.Format): RatScratch.Pipeline.LightModelProperties
local LightModelProperties = Object()

--- @private
LightModelProperties.BUILTIN_NAMES = {
	materialInstanceIndex = true,
	overflowBaseIndex = true,
}

--- @private
LightModelProperties.BUILTIN_ATTACHMENT_NAME = "Builtin"

--- @param properties RatScratch.Pipeline.LightModelProperties.Property[]
--- @param propertyStorage table<string, RatScratch.Pipeline.LightModelProperties.Storage>
--- @param attachments RatScratch.Pipeline.LightModelProperties.Attachment[]
--- @param lightOutputFormat RatScratch.Graphics.PixelFormat.Format
function LightModelProperties:new(
	properties,
	propertyStorage,
	attachments,
	lightOutputFormat
)
	self.properties = properties
	self.propertyStorage = propertyStorage
	self.attachments = attachments
	self.lightOutputFormat = lightOutputFormat

	self.propertyNameToIndex = {}
	for index, property in ipairs(properties) do
		self.propertyNameToIndex[property.name] = index
	end

	self.attachmentNameToIndex = {}
	for index, attachment in ipairs(attachments) do
		self.attachmentNameToIndex[attachment.name] = index
	end
end

--- @param definition RatScratch.Pipeline.LightModelPropertiesDefinition
--- @return RatScratch.Pipeline.LightModelProperties
function LightModelProperties.fromDefinition(definition)
	local properties = LightModelProperties._validateProperties(definition)
	local attachments, propertyStorage =
		LightModelProperties._validateAttachments(definition, properties)

	local lightOutputFormat = definition.lightOutputFormat
	local lightOutputFormatName = tostring(lightOutputFormat)

	assert(
		PixelFormat.isValidFormat(lightOutputFormat),
		"light model declares unknown light output format '%s'",
		lightOutputFormatName
	)
	local lightOutputComponentCount =
		PixelFormat.getFormatComponentCount(lightOutputFormat)
	assert(
		lightOutputComponentCount == 4,
		"light output format must be 4-component-capable, '%s' has %d components",
		lightOutputFormat,
		lightOutputComponentCount
	)

	return LightModelProperties(
		properties,
		propertyStorage,
		attachments,
		lightOutputFormat
	)
end

--- @private
--- @param definition RatScratch.Pipeline.LightModelPropertiesDefinition
--- @return RatScratch.Pipeline.LightModelProperties.Property[]
function LightModelProperties._validateProperties(definition)
	local properties = {}
	local propertiesByName = {}

	local propertyDefinitions = definition.properties or {}
	for propertyIndex, propertyDefinition in ipairs(propertyDefinitions) do
		assert(
			type(propertyDefinition) == "table",
			"light model property %d must be a table",
			propertyIndex
		)

		local name = propertyDefinition.property
		assert(
			type(name) == "string" and #name > 0,
			"light model property %d must declare a non-empty name",
			propertyIndex
		)
		assert(
			not propertiesByName[name],
			"light model property '%s' is declared more than once",
			name
		)

		local format = propertyDefinition.format
		local unpackedFormat = propertyDefinition.unpackedFormat or format
		local packedFormat = propertyDefinition.packedFormat or format
		assert(
			type(unpackedFormat) == "string" and type(packedFormat) == "string",
			"light model property '%s' must declare a format, or both an unpacked format and a packed format",
			name
		)
		assert(
			BufferFormat.isValidAttributeFormat(unpackedFormat),
			"light model property '%s' has an unknown unpacked format '%s'",
			name,
			unpackedFormat
		)
		assert(
			BufferFormat.isValidAttributeFormat(packedFormat),
			"light model property '%s' has an unknown packed format '%s'",
			name,
			packedFormat
		)

		local unpackedComponentCount =
			BufferFormat.getFormatComponentCount(unpackedFormat)

		local transform = propertyDefinition.transform
		local transformTo, transformFrom
		if transform then
			assert(
				type(transform) == "table"
					and type(transform.to) == "string"
					and #transform.to > 0
					and type(transform.from) == "string"
					and #transform.from > 0,
				"light model property '%s' transform must declare a pack and unpack transform",
				name
			)
			transformTo = transform.to
			transformFrom = transform.from

			local inputComponentCount = Pack.getInputComponentCount(transformTo)
			local outputComponentCount =
				Pack.getOutputComponentCount(transformTo)
			local packedComponentCount =
				BufferFormat.getFormatComponentCount(packedFormat)

			assert(
				unpackedComponentCount % inputComponentCount == 0,
				"light model property '%s' unpacked format '%s' has %d components, which is not a multiple of the %d input components of transform '%s'",
				name,
				unpackedFormat,
				unpackedComponentCount,
				inputComponentCount,
				transformTo
			)
			assert(
				outputComponentCount
						* (unpackedComponentCount / inputComponentCount)
					== packedComponentCount,
				"light model property '%s' transform '%s' produces %d components per group, which does not fill the %d components of packed format '%s'",
				name,
				transformTo,
				outputComponentCount,
				packedComponentCount,
				packedFormat
			)

			local loadInputComponentCount =
				Pack.getInputComponentCount(transformFrom)
			local loadOutputComponentCount =
				Pack.getOutputComponentCount(transformFrom)

			assert(
				packedComponentCount % loadInputComponentCount == 0,
				"light model property '%s' packed format '%s' has %d components, which is not a multiple of the %d input components of transform '%s'",
				name,
				packedFormat,
				packedComponentCount,
				loadInputComponentCount,
				transformFrom
			)
			assert(
				loadOutputComponentCount
						* (packedComponentCount / loadInputComponentCount)
					== unpackedComponentCount,
				"light model property '%s' transform '%s' produces %d components per group, which does not fill the %d components of unpacked format '%s'",
				name,
				transformFrom,
				loadOutputComponentCount,
				unpackedComponentCount,
				unpackedFormat
			)

			assert(
				not BufferFormat.isFormatMatrix(unpackedFormat)
					and not BufferFormat.isFormatMatrix(packedFormat),
				"light model property '%s' declares a transform but matrix formats cannot be transformed",
				name
			)
		else
			assert(
				BufferFormat.getFormatComponentCount(packedFormat)
					== unpackedComponentCount,
				"light model property '%s' declares different unpacked format '%s' (%d components) and packed format '%s' (%d components) without a transform",
				name,
				unpackedFormat,
				unpackedComponentCount,
				packedFormat,
				BufferFormat.getFormatComponentCount(packedFormat)
			)
		end

		local value = propertyDefinition.value
		assert(
			value ~= nil,
			"light model property '%s' must declare a value",
			name
		)

		local valueComponents
		if type(value) == "number" then
			assert(
				unpackedComponentCount == 1,
				"light model property '%s' declares a scalar value for a multi-component unpacked format",
				name
			)
			valueComponents = { value }
		else
			assert(
				type(value) == "table",
				"light model property '%s' value must be a number or a table of numbers",
				name
			)

			valueComponents = {}
			for valueComponentIndex, valueComponent in ipairs(value) do
				assert(
					type(valueComponent) == "number",
					"light model property '%s' value component %d must be a number",
					name,
					valueComponentIndex
				)
				valueComponents[valueComponentIndex] = valueComponent
			end

			assert(
				#valueComponents <= unpackedComponentCount,
				"light model property '%s' value has %d components but its unpacked format '%s' only has %d components",
				name,
				#valueComponents,
				unpackedFormat,
				unpackedComponentCount
			)
		end

		--- @type RatScratch.Pipeline.LightModelProperties.Property
		local property = {
			name = name,
			unpackedFormat = unpackedFormat,
			packedFormat = packedFormat,
			transformTo = transformTo,
			transformFrom = transformFrom,
			valueComponents = valueComponents,
		}

		table.insert(properties, property)
		propertiesByName[name] = property
	end

	return properties
end

--- @private
--- @param definition RatScratch.Pipeline.LightModelPropertiesDefinition
--- @param properties RatScratch.Pipeline.LightModelProperties.Property[]
--- @return RatScratch.Pipeline.LightModelProperties.Attachment[], table<string, RatScratch.Pipeline.LightModelProperties.Storage>
function LightModelProperties._validateAttachments(definition, properties)
	local propertiesByName = {}
	for _, property in ipairs(properties) do
		propertiesByName[property.name] = property
	end

	local attachments = {}
	local attachmentsByName = {}
	local propertyStorage = {}
	local propertyChannelCounts = {}
	local propertyChannelKeys = {}

	local gbuffer = definition.gbuffer or {}
	local color = gbuffer.color or {}
	for attachmentIndex, attachmentDefinition in ipairs(color) do
		assert(
			type(attachmentDefinition) == "table",
			"G-buffer color attachment %d must be a table",
			attachmentIndex
		)

		local name = attachmentDefinition.name
		assert(
			type(name) == "string" and #name > 0,
			"G-buffer color attachment %d must declare a non-empty name",
			attachmentIndex
		)
		assert(
			not attachmentsByName[name],
			"G-buffer color attachment name '%s' is declared more than once",
			name
		)

		local format = attachmentDefinition.format
		assert(
			type(format) == "string" and PixelFormat.isValidFormat(format),
			"G-buffer color attachment '%s' has an unknown pixel format '%s'",
			name,
			tostring(format)
		)
		local formatComponentCount = PixelFormat.getFormatComponentCount(format)

		local channels = attachmentDefinition.channels
		assert(
			type(channels) == "table",
			"G-buffer color attachment '%s' must declare channels",
			name
		)

		local channelProperties = {}
		local channelComponents = {}
		local channelPropertyComponents = {}
		local channelPropertyRows = {}
		local occupiedComponents = {}
		for channelIndex, channelDefinition in ipairs(channels) do
			assert(
				type(channelDefinition) == "table",
				"G-buffer color attachment '%s' channel %d must be a property name and optional component pair",
				name,
				channelIndex
			)

			local propertyName = channelDefinition[1]
			local propertyComponent = channelDefinition[2]
			local propertyRow = channelDefinition[3]
			assert(
				type(propertyName) == "string" and #propertyName > 0,
				"G-buffer color attachment '%s' channel %d must declare a property name",
				name,
				channelIndex
			)

			local component = 1
			while occupiedComponents[component] do
				component = component + 1
			end

			assert(
				component <= formatComponentCount,
				"G-buffer color attachment '%s' channel %d exceeds pixel format '%s' component count %d",
				name,
				channelIndex,
				format,
				formatComponentCount
			)

			local builtinName = propertyName:match("^builtin::(.+)$")
			if builtinName then
				assert(
					LightModelProperties.BUILTIN_NAMES[builtinName],
					"G-buffer color attachment '%s' channel %d references unknown builtin '%s'",
					name,
					channelIndex,
					propertyName
				)
				assert(
					name == LightModelProperties.BUILTIN_ATTACHMENT_NAME,
					"builtin channel '%s' must live on the '%s' attachment, not '%s'",
					propertyName,
					LightModelProperties.BUILTIN_ATTACHMENT_NAME,
					name
				)
				assert(
					propertyComponent == nil and propertyRow == nil,
					"G-buffer color attachment '%s' channel %d builtin '%s' does not take a component index",
					name,
					channelIndex,
					propertyName
				)
			else
				local property = propertiesByName[propertyName]
				assert(
					property,
					"G-buffer color attachment '%s' channel %d references undeclared property '%s'",
					name,
					channelIndex,
					propertyName
				)

				assert(
					propertyComponent == nil
						or (
							math.floor(propertyComponent)
								== propertyComponent
							and propertyComponent >= 1
						),
					"G-buffer color attachment '%s' channel %d property component must be a 1-based integer, got %s",
					name,
					channelIndex,
					tostring(propertyComponent)
				)
				assert(
					propertyRow == nil
						or (
							math.floor(propertyRow) == propertyRow
							and propertyRow >= 1
						),
					"G-buffer color attachment '%s' channel %d property row must be a 1-based integer, got %s",
					name,
					channelIndex,
					tostring(propertyRow)
				)

				propertyComponent = propertyComponent or 1
				propertyRow = propertyRow or 1

				local storedFormat = property.transformTo
						and property.packedFormat
					or property.unpackedFormat
				local propertyComponentCount, propertyRowCount =
					BufferFormat.getFormatDimensions(storedFormat)

				assert(
					propertyComponent <= propertyComponentCount,
					"G-buffer color attachment '%s' channel %d property component %d exceeds property '%s' format '%s' component count %d",
					name,
					channelIndex,
					propertyComponent,
					propertyName,
					storedFormat,
					propertyComponentCount
				)
				assert(
					propertyRow <= propertyRowCount,
					"G-buffer color attachment '%s' channel %d property row %d exceeds property '%s' format '%s' row count %d",
					name,
					channelIndex,
					propertyRow,
					propertyName,
					storedFormat,
					propertyRowCount
				)

				local channelKey = ("%d:%d"):format(
					propertyComponent,
					propertyRow
				)
				propertyChannelKeys[propertyName] = propertyChannelKeys[propertyName]
					or {}
				assert(
					not propertyChannelKeys[propertyName][channelKey],
					"G-buffer color attachment '%s' channel %d writes property '%s' component %d row %d more than once",
					name,
					channelIndex,
					propertyName,
					propertyComponent,
					propertyRow
				)
				propertyChannelKeys[propertyName][channelKey] = true

				propertyChannelCounts[propertyName] = (
					propertyChannelCounts[propertyName] or 0
				) + 1

				propertyStorage[propertyName] = "gbuffer"
			end

			assert(
				not occupiedComponents[component],
				"G-buffer color attachment '%s' component %d is written by more than one channel",
				name,
				component
			)
			occupiedComponents[component] = true

			channelProperties[channelIndex] = propertyName
			channelComponents[channelIndex] = component
			channelPropertyComponents[channelIndex] = propertyComponent or 1
			channelPropertyRows[channelIndex] = propertyRow or 1
		end

		assert(
			#channelProperties > 0,
			"G-buffer color attachment '%s' must declare at least one channel",
			name
		)

		--- @type RatScratch.Pipeline.LightModelProperties.Attachment
		local attachment = {
			name = name,
			format = format,
			uniformName = "rat_GBuffer" .. name,
			channelProperties = channelProperties,
			channelComponents = channelComponents,
			channelPropertyComponents = channelPropertyComponents,
			channelPropertyRows = channelPropertyRows,
		}

		table.insert(attachments, attachment)
		attachmentsByName[name] = attachment
	end

	for propertyName, channelCount in pairs(propertyChannelCounts) do
		local property = propertiesByName[propertyName]
		local storedFormat = property.transformTo
				and property.packedFormat
			or property.unpackedFormat
		local storedComponentCount =
			BufferFormat.getFormatComponentCount(storedFormat)

		if property.transformTo then
			assert(
				channelCount == storedComponentCount,
				"property '%s' fills %d G-buffer channels but its packed format '%s' has %d components; transformed properties must store every packed component",
				propertyName,
				channelCount,
				property.packedFormat,
				storedComponentCount
			)
		else
			assert(
				channelCount <= storedComponentCount,
				"property '%s' fills %d G-buffer channels but its unpacked format '%s' only has %d components",
				propertyName,
				channelCount,
				property.unpackedFormat,
				storedComponentCount
			)
		end
	end

	return attachments, propertyStorage
end

--- @return integer
function LightModelProperties:getPropertyCount()
	return #self.properties
end

--- @param key string | integer
--- @return boolean
function LightModelProperties:hasProperty(key)
	local property = self.properties[self.propertyNameToIndex[key]]
		or self.properties[key]

	return property ~= nil
end

--- @private
--- @param key string | integer
--- @return RatScratch.Pipeline.LightModelProperties.Property
function LightModelProperties:_getProperty(key)
	local property = self.properties[self.propertyNameToIndex[key]]
		or self.properties[key]
	local propertyKey = tostring(key)
	assert(property, "unknown light model property '%s'", propertyKey)

	return property
end

--- @param key string | integer
--- @return string
function LightModelProperties:getPropertyName(key)
	local property = self:_getProperty(key)
	return property.name
end

--- @param key string | integer
--- @return string
function LightModelProperties:getPropertyUnpackedFormat(key)
	local property = self:_getProperty(key)
	return property.unpackedFormat
end

--- @param key string | integer
--- @return string
function LightModelProperties:getPropertyPackedFormat(key)
	local property = self:_getProperty(key)
	return property.packedFormat
end

--- @param key string | integer
--- @return string?
function LightModelProperties:getPropertyTransformTo(key)
	local property = self:_getProperty(key)
	return property.transformTo
end

--- @param key string | integer
--- @return string?
function LightModelProperties:getPropertyTransformFrom(key)
	local property = self:_getProperty(key)
	return property.transformFrom
end

--- @param key string | integer
--- @return integer
function LightModelProperties:getPropertyValueComponentCount(key)
	local property = self:_getProperty(key)
	return #property.valueComponents
end

--- @param key string | integer
--- @param component integer
--- @return number?
function LightModelProperties:getPropertyValueComponent(key, component)
	local property = self:_getProperty(key)

	return property.valueComponents[component]
end

--- @param key string | integer
--- @return RatScratch.Pipeline.LightModelProperties.Storage
function LightModelProperties:getPropertyStorage(key)
	local property = self:_getProperty(key)

	return self.propertyStorage[property.name] or "overflow"
end

--- @param key string | integer
--- @return integer
function LightModelProperties:getOverflowComponentCount(key)
	local property = self:_getProperty(key)

	return BufferFormat.getFormatComponentCount(property.packedFormat)
end

--- @return integer
function LightModelProperties:getAttachmentCount()
	return #self.attachments
end

--- @private
--- @param key string | integer
--- @return RatScratch.Pipeline.LightModelProperties.Attachment
function LightModelProperties:_getAttachment(key)
	local attachment = self.attachments[self.attachmentNameToIndex[key]]
		or self.attachments[key]
	assert(attachment, "unknown G-buffer color attachment")

	return attachment
end

--- @param key string | integer
--- @return string
function LightModelProperties:getAttachmentName(key)
	local attachment = self:_getAttachment(key)
	return attachment.name
end

--- @param key string | integer
--- @return RatScratch.Graphics.PixelFormat.Format
function LightModelProperties:getAttachmentFormat(key)
	local attachment = self:_getAttachment(key)
	return attachment.format
end

--- @return RatScratch.Graphics.PixelFormat.Format
function LightModelProperties:getLightOutputFormat()
	return self.lightOutputFormat
end

--- @param key string | integer
--- @return string
function LightModelProperties:getAttachmentUniformName(key)
	return self:_getAttachment(key).uniformName
end

--- @param key string | integer
--- @return integer
function LightModelProperties:getAttachmentChannelCount(key)
	local attachment = self:_getAttachment(key)
	return #attachment.channelProperties
end

--- @param key string | integer
--- @param channelIndex integer
--- @return string
function LightModelProperties:getAttachmentChannelProperty(key, channelIndex)
	local attachment = self:_getAttachment(key)
	local channelProperty = attachment.channelProperties[channelIndex]
	assert(
		channelProperty,
		"G-buffer color attachment '%s' channel %d is out of range (1..%d)",
		attachment.name,
		channelIndex,
		#attachment.channelProperties
	)

	return channelProperty
end

--- @param key string | integer
--- @param channelIndex integer
--- @return integer
function LightModelProperties:getAttachmentChannelComponent(key, channelIndex)
	local attachment = self:_getAttachment(key)
	local channelComponent = attachment.channelComponents[channelIndex]
	assert(
		channelComponent,
		"G-buffer color attachment '%s' channel %d is out of range (1..%d)",
		attachment.name,
		channelIndex,
		#attachment.channelComponents
	)

	return channelComponent
end

--- @param key string | integer
--- @param channelIndex integer
--- @return integer
function LightModelProperties:getAttachmentChannelPropertyComponent(
	key,
	channelIndex
)
	local attachment = self:_getAttachment(key)
	local channelPropertyComponent =
		attachment.channelPropertyComponents[channelIndex]
	assert(
		channelPropertyComponent,
		"G-buffer color attachment '%s' channel %d is out of range (1..%d)",
		attachment.name,
		channelIndex,
		#attachment.channelPropertyComponents
	)

	return channelPropertyComponent
end

--- @param key string | integer
--- @param channelIndex integer
--- @return integer
function LightModelProperties:getAttachmentChannelPropertyRow(key, channelIndex)
	local attachment = self:_getAttachment(key)
	local channelPropertyRow = attachment.channelPropertyRows[channelIndex]
	assert(
		channelPropertyRow,
		"G-buffer color attachment '%s' channel %d is out of range (1..%d)",
		attachment.name,
		channelIndex,
		#attachment.channelPropertyRows
	)

	return channelPropertyRow
end

return LightModelProperties
