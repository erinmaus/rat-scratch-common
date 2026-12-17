-- rat awesome tester, or "rat" for short! tee-hee-hee ~

local function attachDebugger()
	local isDebug = false

	for i = 2, #arg do
		if arg[i] == "/debug" or arg[i] == "--debug" then
			isDebug = true
		end
	end

	isDebug = isDebug and os.getenv("LOCAL_LUA_DEBUGGER_VSCODE") == "1"
	if isDebug then
		require("lldebugger").start()

		io.stdout:setvbuf("no")
	end
end

attachDebugger()

love = require("love")
require("love.arg")
require("love.callbacks")

require("love.filesystem")
require("love.system")

require("love.data")
require("love.thread")
require("love.timer")
require("love.event")
require("love.keyboard")
require("love.joystick")
require("love.mouse")
require("love.touch")
require("love.sound")
require("love.sensor")
require("love.audio")
require("love.image")
require("love.video")
require("love.font")
require("love.window")
require("love.graphics")
require("love.math")
require("love.physics")

local failure = false

local function format(f, ...)
	return select("#", ...) == 0 and f or string.format(f, ...)
end

local function fail(f, ...)
	io.stderr:write("!!!", " ", format(f, ...), "\n")
	failure = true
end

local function timestamp()
	local utcDate = os.date("!*t")
	local localDate = os.date("*t")
	utcDate.isdst = localDate.isdst

	local seconds = os.time(utcDate)
	local ms = math.floor((require("socket").gettime() % 1) * 1000)

	return string.format("%s.%dZ", os.date("%Y-%m-%dT%T", seconds), ms)
end

local function info(f, ...)
	io.stderr:write(format(f, ...), "\n")
end

local function save(source, context)
	local prefix = timestamp()
	local suffix = context:sub(-100)
	local basename = ("%s_%s")
		:format(prefix, suffix)
		:gsub("[^%d%w_]", "_")
		:gsub("__+", "_")
	local filename = ("rat/%s.lua"):format(basename)

	love.filesystem.createDirectory("rat")
	love.filesystem.write(filename, source)
end

love.filesystem.init(arg[-1]) -- funky... monkey...

local IS_WINDOWS = love.system.getOS() == "Windows"

local mountPath = love.filesystem.getWorkingDirectory()
local chunks = {}
local filenames = {}
local stdin = false
local clipboard = false

for i = 1, #arg do
	local a = arg[i]
	local m = (IS_WINDOWS and a:match("^/mount:(.*)$"))
		or a:match("^%-%-mount=(.*)$")
	local f = not ((IS_WINDOWS and a:match("^/.*$")) or a:match("^%-%-.*$"))
	local e = (IS_WINDOWS and a:match("^/eval:(.*)$"))
		or a:match("^%-%-eval=(.*)$")
	local s = a == "--"
	local c = (IS_WINDOWS and a == "/clipboard") or a == "--clipboard"

	if m then
		mountPath = m
	end

	if e then
		table.insert(chunks, e)
	end

	if f then
		table.insert(filenames, a)
	end

	if s then
		stdin = true
	end

	if c then
		clipboard = true
	end
end

local success = love.filesystem.mountFullPath(mountPath, "/", "read")

if success then
	info("mounted '%s'", mountPath)
else
	fail("could not mount '%s'", mountPath)
	os.exit(1)
end

love.filesystem.setIdentity("rat-scratch-main")

rat = {}

--- @param func fun(dt: number)
--- @param step number
--- @param iterations integer
--- @return boolean
function rat.update(func, step, iterations)
	iterations = iterations or 100

	while iterations > 0 do
		love.event.pump()

		for name in love.event.poll() do
			if name == "quit" then
				info("received event 'love.quit' - exiting loop...")
				return true
			end

			info("skipping event 'love.%s'", name)
		end

		local dt = love.timer.step() or 0
		func(dt)

		love.timer.sleep(step or 0.1)
		iterations = iterations - 1
	end

	return false
end

--- @param func fun(dt: number)
--- @param step number
--- @param iterations integer
--- @return boolean
function rat.draw(func, step, iterations)
	love.window.setMode(800, 600, { vsync = false, depth = true })
	love.window.minimize()

	local s, r = xpcall(function()
		iterations = iterations or 100

		while iterations > 0 do
			love.event.pump()

			for name in love.event.poll() do
				if name == "quit" then
					info("received event 'love.quit' - exiting loop...")
					return true
				end

				info("skipping event 'love.%s'", name)
			end

			local dt = love.timer.step() or 0

			do
				love.graphics.origin()
				love.graphics.clear(love.graphics.getBackgroundColor())

				love.graphics.push("all")

				local s, e = xpcall(func, debug.traceback, dt)

				love.graphics.pop()

				if not s then
					error(e, 0)
				end

				love.graphics.present()
			end

			love.timer.sleep(step or 0.1)
			iterations = iterations - 1
		end
	end, debug.traceback)

	love.window.close()

	if not s then
		error(r, 0)
	end

	return r or false
end

if #filenames == 0 and #chunks == 0 and not stdin and not clipboard then
	info("no files to run; pass in something!")
	os.exit(1)
end

if clipboard then
	info("we need to make a window...")
	love.window.setMode(800, 600)

	local chunk = love.system.getClipboardText()
	if chunk == "" then
		info("no clipboard text...")
	else
		info("\n%s%s\n", chunk, chunk:match("\n$") and "" or "\n")

		local confirmation = love.window.showMessageBox(
			"Boo!",
			"Are you sure you want to run the program from the clipboard? The program is visible in `stderr`.",
			{ "Sure!", "No way!", escapebutton = 2, enterbutton = 1 }
		)
		if confirmation == 1 then
			save(chunk, "clipboard")
			info("moving forward... dun dun dun...")

			local f, m = load(chunk)
			if not f then
				fail("could not compile clipboard chunk: %s", m)
			else
				local s, r = xpcall(f, debug.traceback)
				if not s then
					fail("could not run clipboard chunk: %s", r)
				else
					info("ran clipboard chunk!")
				end
			end
		else
			info("phew! that was a close one!")
		end

		love.window.close()
		info("now we can close window...")
	end
end

if stdin then
	if IS_WINDOWS then
		info("reading 'stdin'... press ctrl + z to send EOF")
	else
		info("reading 'stdin'... press ctrl + d to send EOF")
	end

	local s, r = xpcall(dofile, debug.traceback)
	if not s then
		fail("could not run 'stdin': %s", r)
	else
		info("ran 'stdin'!")
	end
end

for i, chunk in ipairs(chunks) do
	info(("running 'chunk' %d..."):format(i))
	save(chunk, ("chunk%d"):format(i))

	local f, m = load(chunk)
	if not f then
		fail("could not compile chunk %d: %s", i, m)
	else
		local s, r = xpcall(f, debug.traceback)
		if not s then
			fail("could not run chunk %d: %s", i, r)
		else
			info("ran chunk %d!", i)
		end
	end
end

for _, filename in ipairs(filenames) do
	info(("running '%s'..."):format(filename))
	save(love.filesystem.read(filename) or "-- no file", filename)

	local chunk, m
	do
		local s, r = pcall(love.filesystem.load, filename)

		if s then
			chunk = r
		else
			m = r
		end
	end

	if not chunk then
		fail("could not load '%s': %s", filename, m)
	else
		local s, r = xpcall(chunk, debug.traceback)
		if not s then
			fail("could not run '%s': %s", filename, r)
		else
			info("ran '%s'!", filename)
		end
	end
end

if failure then
	fail("owo no failure! noooooo...!")
	os.exit(1)
end

info("done! ~ yippee ~ :3")
