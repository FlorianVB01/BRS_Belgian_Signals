-- Belgian signals: the game script that makes the signals work.
--
-- The game itself only knows two states for a signal: red and green. This script looks at the
-- trains and the track several times per second, works out the Belgian aspect of every Belgian
-- signal and lights the matching lamps:
--
--   R   red            the train may not pass (the block behind the signal is not free)
--   RW  red + white    the game lets the train into the block although a train stands in it
--                      (drive on sight; in the game this is rare)
--   YY  double yellow  the block is free, but the next signal shows red
--   GYh green-yellow horizontal  free; from the next signal on 40 km/h applies
--   GYv green-yellow vertical    free; from the next signal on the speed on the number board
--   G   green          the block is free and the next signal does not show red
--
-- A speed limit begins at a signal and is announced by the signal before it (and by a distant
-- signal before that). By default it is found automatically: a diverging switch or a slow curve in
-- the block after that signal, on the route of the train that comes. It can also be set by hand
-- on the signal where it begins.
--
-- The aspects are shown only. The trains keep the speed the game gives them; a signal that
-- shows double yellow is a clear signal as far as the game is concerned.
-- after red + white at most SIGHT_KMH up to the next signal; an announced speed limit from the
-- signal where it begins until the whole train has left the switch or curve (a limit set by hand:
-- until the next signal). The game's own red (stop) stays as it is.
--
-- The distant signal (verwittigingssein) is a waypoint for the game and repeats the next main
-- signal: double yellow when that shows red, green otherwise.
--
-- The lit lamps are small separate models ("custom entities") that are placed over the dark
-- glass of the signal. A lamp that is off is shrunk to almost nothing.
--
-- The game runs this file in several Lua states at once (one per worker thread). Everything
-- that must be remembered is therefore kept in the game script's saved state (`st`); the
-- tables at the top of this file are only caches that every Lua state fills for itself.
--
-- Everything this script writes to the game log (stdout) starts with "BRS".

local VERSION = 121
-- TEST BUILD: every lamp on the head is lit and the upper panel shows the dead-end sign, so the
-- whole signal can be looked at without building a scenario for it. Set back to false to ship.
local TEST_ALL = false
local TEST_SHOW = 12
local MOD_ID = "brs_belgian_signals"
local DIR = "/infrastructure/brs_signal/"

-- ============================================================================================
-- Settings
-- ============================================================================================

-- Write more to the log: every aspect change of every signal.
local DEBUG = false

-- Distance of the mast from the middle of the track (metres).
-- Keep the same value as SIDE_DIST in infrastructure/brs_signal/brs_signal.script.lua.
local SIDE_DIST = 2.6

-- Size of the signal: 1.70 = 170 % of the model as it was made.
-- Keep the same value as MODEL_SCALE in infrastructure/brs_signal/brs_signal.script.lua.
local MODEL_SCALE = 1.105  -- 65 % of the size it was drawn at

-- How the signal model is turned when it is placed (the same as `transf` in
-- brs_signal.script.lua, without the distance from the track): the model's lamps look towards
-- -y, on the track they must look towards -x.
local MODEL_TURN = {
	0, -1, 0, 0,
	1, 0, 0, 0,
	0, 0, 1, 0,
	0, 0, 0, 1,
}

-- Where the middle of each lamp glass is in the models: { x, y, z } in metres, in the model's
-- own frame (the lamps look towards -y; x is to the right for the driver; z is up).
-- CHANGE THESE when the lamps move in the model.
local LAMPS = {
	keper   = { 0, 0, 0 },                 -- the lit chevron: its model stands on the signal's origin
	green   = { -0.165, -0.4078, 4.290 },
	uitbouw = {  0.455, -0.4078, 4.290 },  -- the yellow lamp beside the green one
	red     = { -0.165, -0.4078, 3.945 },
	yellow  = { -0.165, -0.4078, 3.600 },
	white   = { -0.165, -0.4078, 3.255 },
}

-- The model of each lit lamp.
local LAMP_MODEL = {
	keper = "brs_keper_lit",
	red = "brs_lamp_red",
	yellow = "brs_lamp_yellow",
	uitbouw = "brs_lamp_yellow",
	green = "brs_lamp_green",
	white = "brs_lamp_white",
}

-- The two kinds of signal: which lamps they have, which model they use, and which lamps are
-- lit for each aspect.
local KIND = {
	main = {
		con = "brs_signal.con",
		model = "brs_signal_main",
		lamps = { "red", "yellow", "uitbouw", "green", "white", "keper" },
		aspect = {
			R = { red = true },
			RW = { red = true, white = true },
			YY = { yellow = true, uitbouw = true },
			GYh = { green = true, uitbouw = true },
			GYv = { green = true, yellow = true },
			G = { green = true },
		},
	},
	distant = {
		con = "brs_distant.con",
		model = "brs_distant_main",
		lamps = { "yellow", "uitbouw", "green" },
		aspect = {
			YY = { yellow = true, uitbouw = true },
			GYh = { green = true, uitbouw = true },
			GYv = { green = true, yellow = true },
			G = { green = true },
		},
	},
	-- the simplified stop signal: red over yellow; yellow is the game's clear
	ver = {
		con = "brs_ver.con",
		model = "brs_ver_laag",
		models = { "brs_ver_laag", "brs_ver_hoog" },
		lamps = { "red", "yellow" },
		baked = true,          -- its lit lenses are models of their own, already in place
		aspect = {
			R = { red = true },
			G = { yellow = true },
		},
	},
	-- the small stop signal: three moon white lamps; the two lower ones = stop,
	-- the top one with the lower right = clear
	klein = {
		con = "brs_klein.con",
		model = "brs_klein",
		models = { "brs_klein" },
		lamps = { "top", "bl", "br" },
		baked = true,
		aspect = {
			R = { bl = true, br = true },
			G = { top = true, br = true },
		},
	},
}
local SIMPLE = { ver = true, klein = true }   -- kinds that only show the game's stop / clear

-- The number board: where the digit stands (model frame), and the speeds of the build option
-- "Speed limit from this signal" (index 1 = automatic, 2 = none, then tens of km/h).
local DIGIT_POS = { -0.085, -0.320, 2.626 }
-- the face of the upper panel: the chevron, the dead-end sign and the amber figure share it
-- the chevron and the dead-end sign stand above the straight column, the figure above the
-- shoulder; the left-hand variant mirrors both along with the rest of the signal
local BOVEN_SYM = { -0.085, -0.320, 4.821 }
local BOVEN_NUM = {  0.515, -0.320, 4.821 }
-- How short a section counts as short depends on how fast trains run there: a train at 160 km/h
-- needs far more room to stop than one at 40. SHORT_PER_KMH metres per km/h of the line speed
-- (160 -> 400 m, 100 -> 250 m, 40 -> 100 m). In the real world the distances are much greater,
-- but in the game signals stand far closer together.
local SHORT_PER_KMH = 2.5
local SHORT_MIN_M, SHORT_MAX_M = 60, 900

-- Speeds the trains keep (km/h):
-- Every signal rests at red and opens only when a way has been set towards it: the game opens the
-- first signal in front of a train, and from there CALL_RANGE_M metres of its path are opened as
-- well, up to the first busy block. Without that second part a train would see double yellow at
-- every signal, because the signal beyond the one it is looking at would always be at rest.
local REST_RED = true
local CALL_RANGE_M = 1500
-- green-yellow vertical says: the section after the next signal is short. A train holds this
-- speed (km/h) until it passes a signal showing plain green.
local GYV_KMH = 100
-- the automatic regime: true = by the side of the track the signal was built on (what the
-- construction does for the extension too); false = from the parallel tracks (older rule)
local AUTO_BY_SIDE = true
local SIGHT_KMH = 40        -- after passing a signal at red + white, up to the next signal
local BRAKE_PLAN = 1.5      -- m/s2: braking curves (towards an announced limit, towards red + white, and
                            -- towards a stop at the next signal after double yellow) are planned with
                            -- this comfortable value: a train on its curve brakes this gently
local BRAKE = 3.0           -- m/s2: the most a train is slowed down per second when it is above its
                            -- curve (a board or signal came too late for the gentle curve): it then
                            -- brakes hard to catch up with the curve instead of overshooting the limit
local TRACE = false         -- one log line per second for every train that is being slowed down
-- This mod only paints the signals. What a Belgian aspect means is shown, never imposed: a
-- signal showing double yellow is, to the game, simply a clear signal, and the train keeps its
-- own speed. Holding trains to the announced speed belongs in a mod of its own; the code for it
-- is still below and comes back by setting this to true.
local ENFORCE_SPEED = false
-- The three cases where this mod does hold a train: 40 km/h after a small stop signal, behind
-- a signal with a dead end, and after passing red + white; until the next main signal.
local ENFORCE_40 = true
local MIN_SCALE = 0.05      -- a train is never slowed below this part of its top speed

-- Automatic speed limits: a switch or curve in the block after the next signal counts when its
-- curve speed (only the curve speed: the speed limit of the track type does not count) is below
-- AUTO_MAX_KMH and at least AUTO_DROP_KMH below the curve speed where the signal stands; the
-- limit shown is rounded down to tens, never below AUTO_MIN_KMH.
local AUTO_MAX_KMH = 140
local AUTO_DROP_KMH = 5
local AUTO_MIN_KMH = 40

-- What a signal shows when the script does not know its block yet (no train has had the signal
-- on its path). "G" = green, "R" = red.
local UNKNOWN_ASPECT = "G"

-- A signal goes to a better aspect (red -> yellow -> green) only when this many calculations
-- in a row agree. 1 = at once (can flicker for a moment when a train gets a new path).
local CONFIRM = 2

local PERIOD = 0.1          -- seconds between two calculations
local PERIOD_CALLS = 20     -- ... or this many update calls, when the clock can not be read
local LOOKAHEAD = 220       -- how many track pieces of a train's path are read ahead of the train
local LOOKBACK = 60         -- ... and behind it
local MAX_BLOCK = 160       -- longest block that is remembered, in track pieces
local SCANS_PER_TICK = 12   -- how many train paths are read again per calculation (to keep them fresh)
local NEW_PATHS_PER_TICK = 40  -- how many trains with a new path are read per calculation
local PATH_MAX_AGE = 300    -- a train's path is read again after this many calculations
local RESCAN_EVERY = 600    -- the map is searched for new signals after this many calculations
local CHECK_EVERY = 50      -- a signal and its lamps are checked after this many calculations
local REFRESH_EVERY = 600   -- the lamps are put in place again after this many calculations
local PENDING_RETRY = 80    -- a lamp that was not created is asked for again after this many
local STATUS_EVERY = 1200   -- a status line is written to the log after this many calculations (2 minutes)
local OFF_SCALE = 0.0001    -- size of a lamp that is off
-- Tegenspoor: the lamps blink. One blink is this many calculations (10 = one second at
-- PERIOD 0.1), lit for the first ON_TICKS of them.
local BLINK_TICKS = 10
local BLINK_ON = 5
-- The regime of a signal comes from its track: on a double track line one track is
-- normaalspoor and the other tegenspoor. In Belgium trains run on the left, so the left track
-- is normaalspoor; the mod setting "running side" turns that round for players who run right.
local TRAFFIC_LEFT_DEFAULT = true
local PAR_MIN, PAR_MAX = 3.5, 8.0   -- a parallel track lies this far from the signal's own track, in metres (track spacing)
local PAR_SEARCH = 12.0             -- tracks further than this from the signal are not looked at
local PAR_DOT = 0.85                -- and runs this nearly in the same direction (cosine)
local GRID = 24                     -- cell size of the coarse grid of track pieces

-- ============================================================================================
-- Small helpers
-- ============================================================================================

local logCount = 0
local function log(...)
	if logCount > 400 then return end
	logCount = logCount + 1
	print("BRS", ...)
end
local DIAG = { tn = 0, tnFail = 0, be = 0, beFail = 0, nodes = 0, switches = 0, nodeFail = 0, said = {} }
local function once(key, ...)
	if DIAG.said[key] then return end
	DIAG.said[key] = true
	log(...)
end
local function dbg(...)
	if DEBUG then print("BRS", ...) end
end

local seenErrors = {}
local function guard(label, f, ...)
	local ok, e = pcall(f, ...)
	if ok then return true end
	local line = label .. ": " .. tostring(e)
	if not seenErrors[line] then
		seenErrors[line] = true
		log("ERROR", line)
	end
	return false
end

local function clock()
	local ok, t = pcall(function() return os.clock() end)
	return ok and type(t) == "number" and t or nil
end

local function CT() return api.type.ComponentType end

local function comp(e, c)
	local ok, r = pcall(api.engine.getComponent, e, c)
	if ok then return r end
	return nil
end

local function exists(e)
	local ok, r = pcall(api.engine.entityExists, e)
	return ok and r == true
end

-- a game matrix (or a Lua table) -> a Lua table with 16 numbers
local function mat16(m)
	if m == nil then return nil end
	local t = {}
	local ok = pcall(function()
		for i = 1, 16 do t[i] = m[i] end
	end)
	if ok and type(t[16]) == "number" then return t end
	t = {}
	ok = pcall(function()
		for i = 0, 15 do t[i + 1] = m:get(i) end
	end)
	if ok and type(t[16]) == "number" then return t end
	return nil
end

-- a Lua table with 16 numbers -> a game matrix
local function mat4f(m)
	local V = api.type.Vec4f.new
	return api.type.Mat4f.new(V(m[1], m[2], m[3], m[4]), V(m[5], m[6], m[7], m[8]), V(m[9], m[10], m[11], m[12]), V(m[13], m[14], m[15], m[16]))
end

-- first `a`, then `b` (two tables with 16 numbers)
local function matMul(a, b)
	local r = {}
	for i = 0, 3 do
		for j = 1, 4 do
			local s = 0
			for k = 0, 3 do s = s + a[i * 4 + k + 1] * b[k * 4 + j] end
			r[i * 4 + j] = s
		end
	end
	return r
end

-- ============================================================================================
-- Our signals on the map
-- ============================================================================================

local function edgeObject(e)
	return comp(e, CT().EDGE_OBJECT)
end

-- is this edge object one of the Belgian signals? -> "main", "distant" or nil
local function kindOf(e)
	local eo = edgeObject(e)
	if eo == nil then return nil end
	local ok, con = pcall(function() return eo.edgeObjectConstruction end)
	if not ok or type(con) ~= "string" then return nil end
	for k, d in pairs(KIND) do
		if string.find(con, d.con, 1, true) ~= nil then return k, eo end
	end
	return nil
end
local function isOurs(e) return kindOf(e) ~= nil end

-- the mod settings from the mod menu (1 = first value), read through the game
local MODP = nil
local function modParam(key)
	if MODP == nil then
		MODP = {}
		pcall(function()
			for k, v in pairs(api.engine.config.getModParams() or {}) do
				if string.find(tostring(k), "brs_belgian_signals", 1, true) and type(v) == "table" then
					for kk, vv in pairs(v) do MODP[kk] = tonumber(vv) end
				end
			end
		end)
	end
	return MODP[key]
end
local function trafficLeft()
	local v = modParam("brs_rijrichting")
	if v == 2 then return false end
	if v == 1 then return true end
	return TRAFFIC_LEFT_DEFAULT
end

-- A coarse grid of all track pieces on the map, for finding the track next to a signal.
-- Rebuilt whenever the map is searched for signals.
local TRACKS = nil
local REGC = {}     -- signal -> regime, reset at every scan
local TRACK_N = nil -- number of track pieces in the grid, for the log
local GRIDV = nil   -- st.gridv this copy of the script last built its grid for
local function gkey(x, y) return math.floor(x / GRID) .. ":" .. math.floor(y / GRID) end
local SEEDS = {}    -- track pieces seen under trains: where the walk over the track starts
local SEED_N = 0
local function seedTrack(en)
	if type(en) == "number" and en >= 0 and not SEEDS[en] then SEEDS[en] = true; SEED_N = SEED_N + 1 end
end
local GRID_MAX = 30000  -- at most this many track pieces are walked

local function buildTrackGrid(st)
	local grid, n, err = {}, 0, nil
	local function visit(en)
		local ok, e = pcall(function()
			local be = comp(en, CT().BASE_EDGE)
			if be == nil then return end
			local n0, n1 = comp(be.node0, CT().BASE_NODE), comp(be.node1, CT().BASE_NODE)
			if n0 == nil or n1 == nil then return end
			local p0, p1 = n0.position, n1.position
			local seg = { p0.x, p0.y, p1.x, p1.y, (p0.z + p1.z) / 2, en }
			for cx = math.floor(math.min(p0.x, p1.x) / GRID), math.floor(math.max(p0.x, p1.x) / GRID) do
				for cy = math.floor(math.min(p0.y, p1.y) / GRID), math.floor(math.max(p0.y, p1.y) / GRID) do
					local k = cx .. ":" .. cy
					local cell = grid[k]
					if cell == nil then cell = {}; grid[k] = cell end
					cell[#cell + 1] = seg
				end
			end
			n = n + 1
		end)
		if not ok and err == nil then err = tostring(e) end
	end
	-- 1) list every track piece at once, if the game allows it (the component type differs
	--    between game versions, and not every type can be looped over)
	local ok, e = false, "no component type found"
	for _, name in ipairs({ "BASE_EDGE_TRACK", "TRACK_EDGE", "BASE_EDGE", "TRANSPORT_NETWORK" }) do
		local ctype = nil
		pcall(function() ctype = CT()[name] end)
		if ctype ~= nil then
			local vis = visit
			if name == "BASE_EDGE" or name == "TRANSPORT_NETWORK" then
				-- streets included: keep the edges that are not a street
				vis = function(en)
					local street = nil
					pcall(function() street = api.engine.getComponent(en, CT().BASE_EDGE_STREET) end)
					if street == nil then visit(en) end
				end
			end
			ok, e = pcall(function() api.engine.forEachEntityWithComponent(vis, ctype) end)
			if ok and n > 0 then once("gridtype", "track grid: track pieces listed with " .. name); break end
			if not ok then once("gridfail" .. name, "track grid: cannot list the track pieces with " .. name .. ": " .. tostring(e)) end
			ok = false
			grid, n = {}, 0
		end
	end
	-- 2) or else walk over the track from the pieces that trains have driven on (and the
	--    pieces under our signals), node by node, with getNodeTrackSegments
	if not ok then
		local seen, queue, qi = {}, {}, 1
		local function push(en)
			if type(en) == "number" and en >= 0 and not seen[en] then seen[en] = true; queue[#queue + 1] = en end
		end
		for en in pairs(SEEDS) do push(en) end
		if st ~= nil then
			for _, b in pairs(st.bl or {}) do for _, en in ipairs(b.ents or {}) do push(en) end end
			for _, sg in pairs(st.sig or {}) do
				pcall(function()
					local ed = api.engine.system.streetSystem.getEdgeForEdgeObject(sg.e)
					if type(ed) == "number" then push(ed) elseif ed ~= nil and ed.entity then push(ed.entity) end
				end)
			end
		end
		local seeds = #queue
		while qi <= #queue and qi <= GRID_MAX do
			local en = queue[qi]; qi = qi + 1
			visit(en)
			pcall(function()
				local be = comp(en, CT().BASE_EDGE)
				if be == nil then return end
				for _, nd in ipairs({ be.node0, be.node1 }) do
					local segs = api.engine.system.streetSystem.getNodeTrackSegments(nd)
					if segs ~= nil then for i = 1, #segs do push(segs[i]) end end
				end
			end)
		end
		ok = true
		if n > 0 then once("gridwalk", "track grid: " .. n .. " track pieces found by walking the track from " .. seeds .. " known pieces") end
	end
	if err then once("gridvisit", "track grid: cannot read a track piece: " .. err) end
	TRACKS = ok and grid or nil
	if n ~= TRACK_N then log("track pieces on the map: " .. n); TRACK_N = n end
	return n
end

-- Which side of this signal's own track has a parallel track: "left", "right", "both" or
-- "none", seen in the direction of travel. The own track is the parallel piece nearest to
-- the signal (it stands some 2.6 m beside it); a neighbour is another parallel piece at
-- track spacing (PAR_MIN..PAR_MAX) from that one.
local function parallelSides(h, ownRight)
	if TRACKS == nil or h == nil then return nil end
	local px, py, pz = h[13], h[14], h[15]
	local dx, dy = h[5], h[6]                       -- the direction of travel
	local dl = math.sqrt(dx * dx + dy * dy)
	if dl < 1e-6 then return nil end
	dx, dy = dx / dl, dy / dl
	local lx, ly = -dy, dx                          -- to the left of it
	local sides = {}                                -- signed distances of parallel pieces, + = left
	local cx, cy = math.floor(px / GRID), math.floor(py / GRID)
	for gx = cx - 1, cx + 1 do
		for gy = cy - 1, cy + 1 do
			for _, sg in ipairs(TRACKS[gx .. ":" .. gy] or {}) do
				if math.abs(sg[5] - pz) < 3.5 then
					local ux, uy = sg[3] - sg[1], sg[4] - sg[2]
					local ul = math.sqrt(ux * ux + uy * uy)
					if ul > 0.5 and math.abs((ux * dx + uy * dy) / ul) > PAR_DOT then
						-- the point of this piece nearest to the signal
						local t = ((px - sg[1]) * ux + (py - sg[2]) * uy) / (ul * ul)
						if t >= -0.05 and t <= 1.05 then
							t = math.max(0, math.min(1, t))
							local qx, qy = sg[1] + t * ux - px, sg[2] + t * uy - py
							local side = qx * lx + qy * ly
							local along = qx * dx + qy * dy
							if math.abs(along) < 6 and math.abs(side) <= PAR_SEARCH then sides[#sides + 1] = side end
						end
					end
				end
			end
		end
	end
	if #sides == 0 then return nil end
	-- the own track: the nearest piece on the side the signal was built on (a signal on the
	-- left of its track has that track on its right); a neighbour at track spacing on the
	-- signal's own side can be nearer still, so the side matters
	local own = nil
	for _, sd in ipairs(sides) do
		if (ownRight and sd < 0) or (not ownRight and sd > 0) then
			if own == nil or math.abs(sd) < math.abs(own) then own = sd end
		end
	end
	if own == nil then
		own = sides[1]
		for _, sd in ipairs(sides) do if math.abs(sd) < math.abs(own) then own = sd end end
	end
	local hasL, hasR = false, false
	for _, sd in ipairs(sides) do
		local d = sd - own
		if math.abs(d) >= PAR_MIN and math.abs(d) <= PAR_MAX then
			if d > 0 then hasL = true else hasR = true end
		end
	end
	if hasL and hasR then return "both" end
	if hasL then return "left" end
	if hasR then return "right" end
	return "none"
end

local function scanSignals(st)
	local found, new = 0, 0
	local function visit(e)
		local kind = kindOf(e)
		if kind ~= nil then
			found = found + 1
			local key = tostring(e)
			if st.sig[key] == nil then
				st.sig[key] = { e = e, kind = kind, lamps = {}, pend = {} }
				new = new + 1
			elseif st.sig[key].kind ~= kind then
				st.sig[key].kind = kind
				st.sig[key].a = nil
			end
		end
	end
	local ok = pcall(function() api.engine.forEachEntityWithComponent(visit, CT().EDGE_OBJECT) end)
	if not ok then
		found, new = 0, 0
		ok = guard("scan", function() api.engine.forEachEntity(visit) end)
	end
	-- the track may have changed: look at the neighbouring tracks and the mod settings again.
	-- (st.gridv tells the other copies of this script, which the game runs in turn, to do the same)
	local pieces = buildTrackGrid(st)
	REGC = {}
	MODP = nil
	st.gridv = (st.gridv or 0) + 1
	GRIDV = st.gridv
	if (st.scans or 0) == 0 then log("running on the " .. (trafficLeft() and "left" or "right") .. " (" .. pieces .. " track pieces)") end
	if new > 0 then log("signals on the map: " .. found .. " (" .. new .. " new)") end
	st.scans = (st.scans or 0) + 1
	-- forget the blocks of signals that are gone
	for key, b in pairs(st.bl or {}) do
		if not exists(tonumber(key)) then st.bl[key] = nil end
	end
end

-- a build option of a signal, as chosen in the menu
local function optionOf(eo, key)
	local v = nil
	pcall(function() v = eo.params[key] end)
	if v == nil then pcall(function() v = eo.params.edgeObjectParams[key] end) end
	return v
end

-- side of the track chosen when the signal was built: 1 = left, 2 = right
local function sideOf(eo)
	return (optionOf(eo, "brs_side") == 2) and 2 or 1
end

-- the build options of a signal that matter here (cached per Lua state):
-- white = may show red + white; speed = speed limit from this signal (tens of km/h) or nil;
-- board = has a number board
local OPTC = {}
local function optionsOf(e)
	local o = OPTC[e]
	if o == nil then
		local _, eo = kindOf(e)
		o = { white = false, board = false, keper = false }
		if eo ~= nil then
			-- the white lamp: when it is there, the signal shows red + white instead of green
			o.white = optionOf(eo, "brs_white") == 1
			o.hoog = optionOf(eo, "brs_hoogte") == 2
			-- (signals built with an older version of the mod may hold 0 or nil: the default)
			local b = optionOf(eo, "brs_board")
			o.board = b ~= 2
			o.boardAll = o.board
			o.keper = optionOf(eo, "brs_keper") ~= 2
			-- the regime: 1 = worked out from the track, 2 = normaalspoor, 3 = tegenspoor
			o.regime = optionOf(eo, "brs_regime")
			-- the identification plate on the mast (an older save may still hold 1/2/3 = no/NS/TS)
			o.kenmerk = optionOf(eo, "brs_kenmerk") ~= 1
			-- the section behind this signal ends at a buffer stop: the upper panel shows the U
			-- 1 = work it out from the track, 2 = always, 3 = never
			o.dood = optionOf(eo, "brs_dood")
			-- the slider: position 1 is "none", positions 2..21 are 1..20 (tens of km/h).
			-- "Automatic" is a button of its own now; it is kept for the engine that will
			-- work out the limit from the track itself, and stands off by default.
			local i = optionOf(eo, "brs_speed")
			o.speed = (type(i) == "number" and i > 1) and math.min(i - 1, 16) or nil   -- the boards stop at 16
			-- the button "automatic" has no effect in this mod: it is kept for the mod that will
			-- work the limit out from the track
		end
		OPTC[e] = o
	end
	return o
end
local function whiteAllowed(e) return optionsOf(e).white end

local modelNames = {}   -- lamp model name -> model id
local nameFormat = nil
local function modelId(name)
	local id = modelNames[name]
	if id ~= nil then return id end
	local names = {
		MOD_ID .. "::" .. DIR .. name .. ".mdl",
		MOD_ID .. "::" .. string.sub(DIR, 2) .. name .. ".mdl",
		DIR .. name .. ".mdl",
		string.sub(DIR, 2) .. name .. ".mdl",
	}
	if nameFormat ~= nil then table.insert(names, 1, table.remove(names, nameFormat)) end
	for i, p in ipairs(names) do
		local ok, r = pcall(api.res.modelRep.find, p)
		if ok and type(r) == "number" and r >= 0 then
			if nameFormat == nil then nameFormat = i; dbg("models are found as: " .. p) end
			modelNames[name] = r
			return r
		end
	end
	return nil
end

-- The place of the signal model in the world: a table with 16 numbers.
local function headMatrix(e, kind)
	-- 1) the model the game has placed for this signal
	local found = nil
	pcall(function()
		local mil = comp(e, CT().MODEL_INSTANCE_LIST)
		if mil == nil or mil.fatInstances == nil then return end
		local K = KIND[kind or "main"]
		local want = {}
		for _, nm in ipairs(K.models or { K.model }) do
			local a, b = modelId(nm), modelId(nm .. "_l")
			if a ~= nil then want[a] = true end
			if b ~= nil then want[b] = true end
		end
		local any = next(want) == nil
		for i = 1, #mil.fatInstances do
			local fi = mil.fatInstances[i]
			if any or want[fi.modelId] then
				found = mat16(fi.transf)
				if found ~= nil then return end
			end
		end
		if found == nil and #mil.fatInstances >= 1 then found = mat16(mil.fatInstances[1].transf) end
	end)
	if found ~= nil then return found, "instance" end
	-- 2) worked out from the place on the track, the chosen side and the turn of the model
	local eo = edgeObject(e)
	local m = eo and mat16(eo.transf)
	if m == nil then return nil end
	local turn = {}
	for i = 1, 16 do turn[i] = MODEL_TURN[i] * ((i <= 12) and MODEL_SCALE or 1) end
	turn[14] = (sideOf(eo) == 2) and -SIDE_DIST or SIDE_DIST
	return matMul(turn, m), "calculated"
end

-- The place of one lamp: the signal's matrix `h`, moved to the lamp `p`, with size `sc`.
-- The regime of a signal: "ns" or "ts". Set by hand in the build menu, or else worked out
-- from the track: with running on the left, a parallel track on the right means this is the
-- left track and so normaalspoor; a parallel track on the left means tegenspoor. A single
-- track, or a track with neighbours on both sides, is normaalspoor.
local function regimeOf(e, kind)
	local r = REGC[e]
	if r ~= nil then return r end
	local o = optionsOf(e)
	if SIMPLE[kind or kindOf(e)] then r = "ns"
	elseif o.regime == 2 then r = "ns"
	elseif o.regime == 3 then r = "ts"
	elseif AUTO_BY_SIDE then
		-- a signal built on the far side of its track (the right, when running on the left as
		-- in Belgium) is a counter-track signal; the construction uses the same rule for the
		-- side of the extension (brs_signal.script.lua)
		local eo = edgeObject(e)
		local right = eo ~= nil and sideOf(eo) == 2
		r = (right == trafficLeft()) and "ts" or "ns"
		once("regime" .. tostring(e), "signal " .. tostring(e) .. ": regime " .. string.upper(r) .. " (built on the " .. (right and "right" or "left") .. ")")
	else
		-- built on the left of its track (option 1) -> the own track lies to the right
		local eo = edgeObject(e)
		local sides = parallelSides((headMatrix(e, kind or kindOf(e) or "main")), (eo == nil) or sideOf(eo) ~= 2)
		local left = trafficLeft()
		if sides == "left" then r = left and "ts" or "ns"
		elseif sides == "right" then r = left and "ns" or "ts"
		else r = "ns" end
		once("regime" .. tostring(e), "signal " .. tostring(e) .. ": regime " .. string.upper(r) .. " (parallel track: " .. tostring(sides) .. ")")
	end
	REGC[e] = r
	return r
end

local function lampMatrix(h, p, sc)
	return {
		h[1] * sc, h[2] * sc, h[3] * sc, 0,
		h[5] * sc, h[6] * sc, h[7] * sc, 0,
		h[9] * sc, h[10] * sc, h[11] * sc, 0,
		h[13] + p[1] * h[1] + p[2] * h[5] + p[3] * h[9],
		h[14] + p[1] * h[2] + p[2] * h[6] + p[3] * h[10],
		h[15] + p[1] * h[3] + p[2] * h[7] + p[3] * h[11],
		1,
	}
end

-- ============================================================================================
-- Trains, blocks and aspects
-- ============================================================================================

-- Caches of this Lua state (not saved; every Lua state fills its own):
local NETVER = 0     -- the state's build counter these caches belong to
local SIGC = {}      -- track piece -> signal standing on it, per direction
local SIGTYPE = {}   -- signal -> true when it is a waypoint (our distant signals count as signals)
local TR = {}        -- train -> what was read from its path

-- What a track piece is like (cached per Lua state, forgotten when something is built):
-- len (m), curve and limit (m/s), sw0 / sw1 (a switch at its ends)
local EINFO, NODEC = {}, {}
local function isSwitchNode(n)
	if type(n) ~= "number" or n < 0 then return false end
	local c = NODEC[n]
	if c == nil then
		local ok, segs = pcall(function() return api.engine.system.streetSystem.getNodeTrackSegments(n) end)
		local cnt = nil
		if ok and segs ~= nil then pcall(function() cnt = #segs end) end
		if not ok then DIAG.nodeFail = DIAG.nodeFail + 1; once("nodefail", "track: getNodeTrackSegments fails: " .. tostring(segs)) end
		DIAG.nodes = DIAG.nodes + 1
		c = (cnt ~= nil and cnt >= 3) or false
		if c then DIAG.switches = DIAG.switches + 1; once("switch", "track: first switch found at node " .. tostring(n) .. " (" .. cnt .. " tracks)") end
		NODEC[n] = c
	end
	return c
end
local function edgeInfo(en, ix)
	local a = EINFO[en]
	if a == nil then a = {}; EINFO[en] = a end
	local r = a[ix]
	if r == nil then
		r = { curve = 1e9, limit = 1e9 }
		local ok, e = pcall(function()
			local tn = comp(en, CT().TRANSPORT_NETWORK)
			local x = tn and tn.edges[ix + 1]
			if x == nil then error("no TRANSPORT_NETWORK edge " .. tostring(ix)) end
			if type(x.curveSpeedLimit) == "number" then r.curve = x.curveSpeedLimit end
			if type(x.speedLimit) == "number" then r.limit = x.speedLimit end
			r.len = x.geometry and x.geometry.length or nil
		end)
		if ok then DIAG.tn = DIAG.tn + 1 else DIAG.tnFail = DIAG.tnFail + 1; once("tnfail", "track: cannot read a track piece: " .. tostring(e)) end
		ok, e = pcall(function()
			local be = comp(en, CT().BASE_EDGE)
			if be == nil then error("no BASE_EDGE") end
			r.sw0 = isSwitchNode(be.node0); r.sw1 = isSwitchNode(be.node1)
		end)
		if ok then DIAG.be = DIAG.be + 1 else DIAG.beFail = DIAG.beFail + 1; if DEBUG then once("befail", "track: cannot read the ends of a track piece: " .. tostring(e)) end end
		if DIAG.tn + DIAG.tnFail == 1 then
			once("tnfirst", string.format("track: first piece read: len %s, curve %s km/h, limit %s km/h, switch at ends %s/%s",
				tostring(r.len), r.curve < 1e8 and string.format("%.0f", r.curve * 3.6) or "-", r.limit < 1e8 and string.format("%.0f", r.limit * 3.6) or "-", tostring(r.sw0), tostring(r.sw1)))
		end
		seedTrack(en)
		a[ix] = r
	end
	return r
end

-- The speed limit (km/h, tens) over the block of a train's path from position i0a to i0b: a
-- switch or curve that is clearly slower than the line. nil = none.
local autoLogs = 0
local function autoSpeed(T, i0a, i0b)
	if i0b == nil or i0b <= i0a + 0 then return nil end
	if autoLogs < 6 then
		autoLogs = autoLogs + 1
		local parts = {}
		for q = i0a, i0b do
			local r = edgeInfo(T.ents[q], T.ix[q])
			parts[#parts + 1] = string.format("%s%.0fm c%s l%s%s%s", q == i0a and "[" or "", r.len or -1,
				r.curve < 1e8 and string.format("%.0f", r.curve * 3.6) or "-", r.limit < 1e8 and string.format("%.0f", r.limit * 3.6) or "-",
				r.sw0 and " <W" or "", r.sw1 and " W>" or "")
		end
		log("block examined for a speed limit, train " .. tostring(T.v) .. ": " .. table.concat(parts, " | "))
	end
	-- the curve speed where the signal stands (the fastest of the last few pieces)
	local line = nil
	for q = i0a, math.max(i0a - 3, T.lo), -1 do
		local r = edgeInfo(T.ents[q], T.ix[q])
		if r.len ~= nil and r.len >= 2 and (line == nil or r.curve * 3.6 > line) then line = r.curve * 3.6 end
	end
	if line == nil then line = AUTO_MAX_KMH end
	local kmh = nil
	local zone = {}   -- the track pieces (entities) of the switch or curve, in order
	local R = {}
	for q = i0a + 1, i0b do R[q] = edgeInfo(T.ents[q], T.ix[q]) end
	-- runs of slow pieces in a row; a run counts when it touches a switch somewhere
	local q = i0a + 1
	while q <= i0b do
		local r = R[q]
		local v = r.curve * 3.6
		if v < AUTO_MAX_KMH and v < line - AUTO_DROP_KMH then
			local q0, near, vmin = q, false, v
			while q <= i0b do
				local rq = R[q]
				local vq = rq.curve * 3.6
				if not (vq < AUTO_MAX_KMH and vq < line - AUTO_DROP_KMH) then break end
				if rq.sw0 or rq.sw1 or (R[q - 1] ~= nil and (R[q - 1].sw0 or R[q - 1].sw1)) or (R[q + 1] ~= nil and (R[q + 1].sw0 or R[q + 1].sw1)) then near = true end
				if vq < vmin then vmin = vq end
				q = q + 1
			end
			if near then
				local t = math.floor(vmin / 10 + 0.05) * 10
				if t < AUTO_MIN_KMH then t = AUTO_MIN_KMH end
				if kmh == nil or t < kmh then kmh = t end
				for k = q0, q - 1 do
					if zone[#zone] ~= T.ents[k] and #zone < 60 then zone[#zone + 1] = T.ents[k] end
				end
			end
		else
			q = q + 1
		end
	end
	return kmh, zone
end

local function pieceLen(T, q)
	local en = T.ents[q]
	if en == nil then return 0 end
	local r = edgeInfo(en, T.ix[q])
	return r.len or 0
end

-- distance (m) along a train's path from its front (T.fi, T.fp) to the point (i0, u)
local function distTo(T, i0, u)
	if T.fi == nil then return nil end
	if i0 < T.fi or (i0 == T.fi and u < T.fp) then return -1 end
	local d = 0
	for q = T.fi, i0 do
		local l = pieceLen(T, q)
		local a = (q == T.fi) and T.fp or 0
		local b = (q == i0) and u or 1
		d = d + l * math.max(0, b - a)
	end
	return d
end

-- the front of the train: the game's path position is the middle of the train, so the front is
-- half a train further (or the front bound when the game gives it)
local HEADC = {}
local function headOffset(v)
	local f = HEADC[v]
	if f ~= nil then return f end
	f = 0
	pcall(function()
		local vd = api.engine.system.carriageListSystem.getVehicleData(v)
		if vd.bounds ~= nil and type(vd.bounds.front) == "number" and vd.bounds.front > 0 then f = vd.bounds.front
		elseif type(vd.length) == "number" and vd.length > 0 then f = 0.5 * vd.length end
	end)
	HEADC[v] = f
	return f
end

-- walks `metres` forward along the path from (i0, p) and gives the point reached
local function advance(T, i0, p, metres)
	local q, pos = i0, p
	while metres > 0 and q <= T.hi do
		local l = pieceLen(T, q)
		local rest = l * (1 - pos)
		if rest > metres then
			pos = pos + (l > 0 and metres / l or 0)
			return q, pos
		end
		metres = metres - rest
		q, pos = q + 1, 0
	end
	return math.min(q, T.hi), pos
end

-- walks `metres` back along the path from (i0, p)
local function retreat(T, i0, p, metres)
	local q, pos = i0, p
	while metres > 0 and q >= T.lo do
		local l = pieceLen(T, q)
		local done = l * pos
		if done > metres then
			pos = pos - (l > 0 and metres / l or 0)
			return q, pos
		end
		metres = metres - done
		q, pos = q - 1, 1
	end
	return math.max(q, T.lo), pos
end

-- the position of a signal on its piece, in the direction of travel
local function sigPos(ed, e)
	local p = 0.5
	pcall(function()
		local eo = edgeObject(e)
		if eo ~= nil and type(eo.param) == "number" then p = eo.param end
	end)
	if ed.dir == false then p = 1 - p end
	return p
end

local function signalOn(SS, ed)
	local ok, sid = pcall(function() return SS.getSignal(ed.edgeId, ed.dir) end)
	if ok and sid ~= nil and sid.entity ~= nil and sid.entity >= 0 then return sid.entity end
	return nil
end

local function firstSignal(e)
	local sl = comp(e, CT().SIGNAL_LIST)
	if sl == nil then return nil end
	local ok, s = pcall(function()
		if #sl.signals < 1 then return nil end
		return sl.signals[1]
	end)
	return ok and s or nil
end

local function isWaypoint(e)
	local w = SIGTYPE[e]
	if w == nil then
		w = false
		local s = firstSignal(e)
		if s ~= nil then
			local ok = pcall(function() w = (s.type == api.type.Signal.Type.WAYPOINT) end)
			if not ok then pcall(function() w = (s.type == 2) end) end
		end
		if w and kindOf(e) == "distant" then w = false end
		SIGTYPE[e] = w
	end
	return w
end

-- is this signal one of our distant signals? (cached per Lua state)
local DIST = {}
local function isDistant(e)
	local d = DIST[e]
	if d == nil then d = (kindOf(e) == "distant"); DIST[e] = d end
	return d
end

-- is the signal green for the game (a train has its way reserved past it)?
local function nativeGreen(e)
	local s = firstSignal(e)
	if s == nil then return false end
	local ok, g = pcall(function() return s.state == 1 or tonumber(tostring(s.state)) == 1 end)
	return ok and g == true
end

-- Reads a part of a train's path: the track pieces and the signals on them, and the block of
-- every signal (the track pieces up to the next signal). Blocks are also written to the saved
-- state, so that they are still known when no train has the signal on its path any more.
-- Positions on the path are counted from 0, like the game does.
local function readPath(st, v, mp, hd, tl)
	local edges = mp.path.edges
	local n = #edges
	local lo = math.max(0, tl - LOOKBACK)
	local hi = math.min(n - 1, hd + LOOKAHEAD)
	local T = { v = v, n = n, lo = lo, hi = hi, ents = {}, ix = {}, sigs = {}, at = {}, atU = {}, blk = {}, ver = NETVER, tick = st.tick }
	local SS = api.engine.system.signalSystem
	for i0 = lo, hi do
		local ed = edges[i0 + 1]
		local eid = ed.edgeId
		local en, ix, dir = eid.entity, eid.index, ed.dir
		T.ents[i0] = en
		T.ix[i0] = ix
		local c = SIGC[en]
		if c == nil then c = {}; SIGC[en] = c end
		local k = ix * 2 + (dir and 1 or 0)
		local s = c[k]
		if s == nil then s = signalOn(SS, ed) or false; c[k] = s end
		if s and not isWaypoint(s) and T.at[s] == nil then
			T.sigs[#T.sigs + 1] = { i0 = i0, e = s, vs = isDistant(s), u = sigPos(ed, s) }
			T.at[s] = i0
			T.atU[s] = T.sigs[#T.sigs].u
		end
	end
	-- the block of a signal runs to the next main signal; distant signals in between are skipped
	for j = 1, #T.sigs do
		local a = T.sigs[j]
		local b = nil
		for k = j + 1, #T.sigs do
			if not T.sigs[k].vs then b = T.sigs[k]; break end
		end
		local e0 = T.ents[a.i0]
		local ents, last, len = {}, nil, 0
		for i0 = a.i0 + 1, (b and b.i0 or hi) do
			local en = T.ents[i0]
			if en ~= nil and en ~= last and en ~= e0 and #ents < MAX_BLOCK then ents[#ents + 1] = en end
			last = en
			len = len + pieceLen(T, i0)
		end
		local blk = { next = b and b.e or nil, ents = ents, e0 = e0, full = (b ~= nil), i0 = a.i0, i1 = b and b.i0 or hi, len = b and len or nil }
		T.blk[a.e] = blk
		local key = tostring(a.e)
		local old = st.bl[key]
		if old == nil or (blk.full and (not old.full or old.next ~= blk.next or #old.ents ~= #ents)) then
			st.bl[key] = blk
		end
	end
	return T
end

-- Works out the aspect of every Belgian signal. Returns: signal key -> "R", "YY" or "G" (+ why).
local function computeAspects(st)
	local tick = st.tick
	local occ = {}      -- track piece -> train standing on it
	local res = {}      -- track piece -> train that has it reserved (its way up to the next red signal)
	local inside = {}   -- signal -> train that is driving past it right now
	local held = {}     -- signal -> train whose front is on the signal's track piece while it is red
	local appr = {}     -- signal -> { d = distance in track pieces, t = the nearest train coming towards it }
	local onPath = {}   -- signal -> its block as read from the path of some train
	local green = {}    -- signal -> green for the game? (read once per calculation)

	local function isGreen(e)
		local g = green[e]
		if g == nil then g = nativeGreen(e); green[e] = g end
		return g
	end

	local trains = {}
	guard("trains", function()
		local list = api.engine.util.vehicle.getVehiclesByCarrier(api.type.enum.Carrier.RAIL)
		for i = 1, #list do trains[#trains + 1] = list[i] end
	end)

	local alive = {}
	local budget, budgetNew = SCANS_PER_TICK, NEW_PATHS_PER_TICK
	local nTrains, nRead = #trains, 0
	local wantKmh = {}   -- train -> speed limit it must keep now (km/h), with the reason
	local passes = {}    -- signals passed by a train in this calculation: { v, T, S, r, old }
	local limited = {}   -- trains with a record of limits: { v, T, r }
	for _, v in ipairs(trains) do
		local vk = tostring(v)
		alive[vk] = true
		guard("train", function()
			local mp = comp(v, CT().MOVE_PATH)
			if mp == nil then TR[v] = nil; return end
			local idx = mp.dyn.pathPos.edgeIndex or 0
			local ob, of = mp.occupiedBackIndex, mp.occupiedFrontIndex
			local hd = idx
			if type(of) == "number" and of > hd then hd = of end
			local tl = hd
			if type(ob) == "number" and ob < tl then tl = ob end
			if tl < 0 then tl = 0 end
			local n = #mp.path.edges

			local T = TR[v]
			-- a new path must be read at once; an old one is read again now and then
			local new = T == nil or T.n ~= n or hd < T.lo or tl < T.lo or hd > T.hi
			local old = not new and (T.ver ~= NETVER or (hd > T.hi - 10 and T.hi < n - 1) or tick - T.tick > PATH_MAX_AGE or tick < T.tick)
			if new and budgetNew > 0 then
				budgetNew = budgetNew - 1
				T = readPath(st, v, mp, hd, tl)
				TR[v] = T
			elseif old and budget > 0 then
				budget = budget - 1
				T = readPath(st, v, mp, hd, tl)
				TR[v] = T
			elseif new then
				return
			end
			nRead = nRead + 1
			T.hd = hd

			-- the front of the train, to the metre
			local p01 = tonumber(mp.dyn.pathPos.pos01) or 0.5
			local fi, fp = advance(T, math.max(idx, T.lo), p01, headOffset(v))
			if fi < hd then fi, fp = hd, 0 end   -- (never behind the piece the game says is occupied)
			T.fi, T.fp = fi, fp
			local ti, tp = retreat(T, math.max(idx, T.lo), p01, headOffset(v))
			if ti > tl then ti, tp = tl, 1 end
			T.ti, T.tp = ti, tp

			-- the track pieces the train stands on
			for i0 = tl, hd do
				local en = T.ents[i0]
				if en ~= nil then occ[en] = v end
			end

			-- the signals on its path
			local stop = nil       -- the first signal ahead that is not green for the game
			local passed, pj = nil, nil   -- the last signal the front of the train has passed
			for j, s in ipairs(T.sigs) do
				local b = T.blk[s.e]
				local known = onPath[s.e]
				if b ~= nil and (known == nil or (b.full and not known.full)) then onPath[s.e] = b end
				local isPast = s.i0 < fi or (s.i0 == fi and fp > s.u)
				if isPast and not s.vs then passed, pj = s.e, j end
				if s.i0 < hd then
					if s.i0 >= tl then inside[s.e] = v end
				elseif isPast then
					-- the front is past the signal but still on its piece
					inside[s.e] = v
				else
					local a = appr[s.e]
					if a == nil or s.i0 - hd < a.d then appr[s.e] = { d = s.i0 - hd, t = T } end
					if not s.vs and stop == nil and not isGreen(s.e) then
						stop = s.i0
						if s.i0 == hd then held[s.e] = v end
					end
				end
			end

			-- its way is reserved up to the first signal that is not green
			for i0 = hd + 1, (stop or T.hi) do
				local en = T.ents[i0]
				if en ~= nil then res[en] = v end
			end

			-- Learn blocks by driving, for blocks that no path shows in one piece (a train that
			-- gets a new path at every station): the track pieces from the signal passed last
			-- to the signal passed now. Kept in the saved state, per train.
			local r = st.tr[vk]
			if r == nil and passed == nil then
				-- a train seen for the first time with no signal behind it: known from now on, so
				-- that its first pass counts as a real pass
				r = { last = false }
				st.tr[vk] = r
			end
			local justPassed = passed ~= nil and (r == nil or r.last ~= passed)
			if justPassed then
				if r ~= nil and r.trail ~= nil and #r.trail > 0 then
					local before = nil
					for k = pj - 1, 1, -1 do
						if not T.sigs[k].vs then before = T.sigs[k].e; break end
					end
					local known = st.bl[tostring(r.last)]
					-- (not when a signal in between was missed, and never over a block read from a path)
					if (before == nil or before == r.last) and (known == nil or not known.full) then
						st.bl[tostring(r.last)] = { next = passed, ents = r.trail, e0 = r.e0, full = true }
					end
				end
				-- (the first signal seen for a train: where its block began is not known)
				local old = r
				r = { last = passed, e0 = T.ents[T.at[passed]], trail = (r ~= nil) and {} or nil }
				st.tr[vk] = r
				-- the limit announced at the signal before begins here; what this signal showed is
				-- worked out below, once the blocks of all trains are known
				-- (a limit over a switch stays until the train has left the switch, see below)
				r.kb = old and old.kb or nil
				r.kbS = old and old.kbS or nil
				r.gy = old and old.gy or nil
				r.gyS = old and old.gyS or nil
				-- seen for the first time (after loading, or a new train): the signal behind it was
				-- passed who knows when, so it says nothing about the train's speed now
				r.fresh = (old == nil) or nil
				passes[#passes + 1] = { v = v, T = T, S = passed, r = r }
			end
			-- a limit over a switch or curve ends when the whole train has entered and left its
			-- track pieces (or when the train turns out to go another way)
			if r ~= nil and r.zone ~= nil then
				local isZone = {}
				for _, z in ipairs(r.zone.ents) do isZone[z] = true end
				local under, ahead = false, false
				for q = tl, hd do if isZone[T.ents[q]] then under = true; break end end
				if not under then
					for q = hd + 1, T.hi do if isZone[T.ents[q]] then ahead = true; break end end
				end
				if under then r.zone.entered = true end
				if (r.zone.entered and not under) or (not r.zone.entered and not ahead) then
					dbg("train", v, (r.zone.entered and "has left the switch: " or "does not reach the switch: ") .. r.zone.kmh .. " km/h ends")
					r.zone = nil
				end
			end
			if r ~= nil then
				limited[#limited + 1] = { v = v, T = T, r = r }
			end
			if r ~= nil and r.trail ~= nil then
				local en = T.ents[hd]
				if en ~= nil and en ~= r.trail[#r.trail] and en ~= r.e0 and #r.trail < MAX_BLOCK then
					r.trail[#r.trail + 1] = en
				end
			end
		end)
	end
	for v in pairs(TR) do
		if not alive[tostring(v)] then TR[v] = nil end
	end
	for vk in pairs(st.tr) do
		if not alive[vk] then st.tr[vk] = nil end
	end
	for vk in pairs(st.spd) do
		if not alive[vk] then st.spd[vk] = nil end
	end
	st.trainList = trains
	st.alive = alive

	-- the block of a signal: as the nearest train coming towards it will drive, else as read
	-- from another train's path, else as remembered
	local function blockOf(S)
		local a = appr[S]
		if a ~= nil and a.t.blk[S] ~= nil then return a.t.blk[S] end
		local b, m = onPath[S], st.bl[tostring(S)]
		if b ~= nil and (b.full or m == nil or not m.full) then return b end
		return m
	end

	-- Does the track behind this signal end at a buffer stop? The block's last piece is looked
	-- up and its far node asked how many track pieces meet there: one means the end of the line.
	-- A path that merely stops short ends at a node with two or more, so it does not count.
	local DEADC = {}
	local function deadEndAhead(S)
		local d = DEADC[S]
		if d ~= nil then return d end
		d = false
		local b = blockOf(S)
		local rec = st.sig[tostring(S)]
		if b ~= nil and b.next ~= nil then
			-- there is a next signal, so the track runs on: no dead end. This also undoes an
			-- earlier wrong guess, made while the track beyond this signal was not known yet.
			d = false
			if rec ~= nil and rec.dd then
				rec.dd = false
				log("signal " .. tostring(S) .. ": no dead end after all, the track runs on to signal " .. tostring(b.next))
			end
		elseif b == nil or b.ents == nil or #b.ents == 0 then
			-- nothing known yet: then it is no dead end. (An earlier guess is not kept: a wrong
			-- one would hold every train that passes to 40 km/h.)
			d = false
		else
			local ents = b.ents
			local be = comp(ents[#ents], CT().BASE_EDGE)
			if be ~= nil then
				local far = be.node1
				if #ents > 1 then
					local pe = comp(ents[#ents - 1], CT().BASE_EDGE)
					-- the node the last piece does not share with the one before it
					if pe ~= nil and (be.node1 == pe.node0 or be.node1 == pe.node1) then far = be.node0 end
				else
					-- one piece only: the far node is the one the direction of travel points at
					local h = headMatrix(S, "main")
					local n0, n1 = comp(be.node0, CT().BASE_NODE), comp(be.node1, CT().BASE_NODE)
					if h ~= nil and n0 ~= nil and n1 ~= nil then
						local d0 = (n0.position.x - h[13]) * h[5] + (n0.position.y - h[14]) * h[6]
						local d1 = (n1.position.x - h[13]) * h[5] + (n1.position.y - h[14]) * h[6]
						if d0 > d1 then far = be.node0 end
					end
				end
				local segs = nil
				pcall(function() segs = api.engine.system.streetSystem.getNodeTrackSegments(far) end)
				if segs ~= nil and #segs <= 1 then d = true end
			end
			if rec ~= nil and rec.dd ~= d then
				rec.dd = d
				once("dood" .. tostring(S) .. tostring(d), "signal " .. tostring(S) .. ": " .. (d and "dead end behind it" or "no dead end behind it"))
			end
		end
		DEADC[S] = d
		return d
	end

	-- the dead-end sign: worked out from the track, or set by hand on the signal
	local function doodOf(S)
		local o = optionsOf(S).dood
		if o == 2 then return true end
		if o == 3 then return false end
		return deadEndAhead(S)
	end

	-- the train on track piece `en` of the block `b`, or nil when the only train there has already
	-- passed the signal at the end of the block (the piece runs on beyond that signal)
	local function occupant(b, en)
		local o = occ[en]
		if o == nil then return nil end
		if b.next ~= nil then
			local To = TR[o]
			local i0 = To and To.at[b.next]
			-- (only on the piece where that signal stands, which runs on beyond the signal: the
			-- train does not count once its tail is past the signal)
			if i0 ~= nil and To.ents[i0] == en and To.ti ~= nil then
				local u = To.atU[b.next] or 0.5
				if To.ti > i0 or (To.ti == i0 and To.tp > u) then return nil end
			end
		end
		return o
	end

	local freeMemo = {}
	-- Which signals a way has been set towards. A signal rests at red; the game opens the first
	-- signal in front of a train, and from there we open the signals further along that train's
	-- path, up to the first busy block or CALL_RANGE_M metres. So a driver sees green, green,
	-- double yellow, red instead of double yellow everywhere.
	local called = {}
	if REST_RED then
		for _, T in pairs(TR) do
			local hd = T.hd
			if hd ~= nil then
				local dist, prev, started = 0, hd, true
				for _, sg in ipairs(T.sigs) do
					if sg.i0 >= hd and not sg.vs then
						for q = prev, sg.i0 - 1 do dist = dist + pieceLen(T, q) end
						prev = sg.i0
						if dist > CALL_RANGE_M then break end
						if started then
							-- the game must have opened the first one: at a platform nothing is set yet
							if not isGreen(sg.e) then break end
							started = false
						end
						called[sg.e] = true
						-- no further than the first block that is not clear
						local blk = T.blk[sg.e] or st.bl[tostring(sg.e)]
						local clear = true
						if blk ~= nil then
							for _, en in ipairs(blk.ents) do
								-- the train we are setting the way for does not block its own way
								local o, rv = occ[en], res[en]
								if (o ~= nil and o ~= T.v) or (rv ~= nil and rv ~= T.v) then clear = false; break end
							end
						end
						if not clear then break end
					end
				end
			end
		end
	end

	local function isFree(S)
		local m = freeMemo[S]
		if m ~= nil then return m[1], m[2], m[3] end
		local free, why, white
		if inside[S] ~= nil then
			free, why = false, "train " .. tostring(inside[S]) .. " is passing"
		elseif isGreen(S) then
			free, why = true, "way reserved by the game"
			-- a train in the block all the same: the game lets the next one in on sight -> red + white
			local b = blockOf(S)
			local a = appr[S]
			local me = a ~= nil and a.t.v or nil
			if b ~= nil and whiteAllowed(S) then
				for _, en in ipairs(b.ents) do
					local who = occupant(b, en)
					if who ~= nil and who ~= me then white, why = who, "train " .. tostring(who) .. " in the block, way reserved by the game: on sight"; break end
				end
			end
		elseif held[S] ~= nil then
			free, why = false, "train " .. tostring(held[S]) .. " at the signal"
		elseif REST_RED and not called[S] then
			-- no way set towards this signal: it rests at red, as Belgian signals do
			free, why = false, "no way set towards this signal: at rest"
		else
			local b = blockOf(S)
			if b == nil then
				free, why = (UNKNOWN_ASPECT ~= "R"), "block not known yet"
			else
				free, why = true, "block free"
				-- a train on the signal's own track piece that is not on its way towards the signal
				local o = b.e0 ~= nil and occ[b.e0] or nil
				if o ~= nil then
					local T = TR[o]
					local i0 = T and T.at[S]
					if i0 == nil or T.hd == nil or i0 < T.hd then
						free, why = false, "train " .. tostring(o) .. " just behind the signal"
					end
				end
				if free then
					for _, en in ipairs(b.ents) do
						local who = occupant(b, en)
						if who ~= nil then free, why = false, "train " .. tostring(who) .. " in the block"; break end
						who = res[en]
						if who ~= nil then free, why = false, "block reserved by train " .. tostring(who); break end
					end
				end
			end
		end
		freeMemo[S] = { free, why, white }
		return free, why, white
	end

	-- The speed a train must keep now: its limit, the switch limit, and a gentle slope down towards
	-- the signal where an announced limit begins. After double yellow the limit ends as soon as the
	-- next signal is free again (the driver sees it clear).
	local function wantFor(v, T, r)
		-- the 40 km/h holds from the signal onwards; nothing is asked before it (the game
		-- brakes the train at the signal itself)
		-- a limit whose signal has dropped out of the train's path window (far behind the
		-- train) is over by now: a safety valve against a limit that was never released
		if r.kbS ~= nil and T ~= nil and T.at[r.kbS] == nil then
			log("train " .. tostring(v) .. ": signal " .. tostring(r.kbS) .. " is far behind, the 40 km/h ends")
			r.kb, r.kbS = nil, nil
		end
		if r.gyS ~= nil and T ~= nil and T.at[r.gyS] == nil then
			log("train " .. tostring(v) .. ": signal " .. tostring(r.gyS) .. " is far behind, the " .. tostring(GYV_KMH) .. " km/h ends")
			r.gy, r.gyS = nil, nil
		end
		local kmh, why = nil, nil
		if r.kb ~= nil then kmh, why = SIGHT_KMH, r.kb
		elseif r.gy ~= nil then kmh, why = GYV_KMH, r.gy end
		wantKmh[v] = kmh ~= nil and { kmh = kmh, why = why } or nil
	end

	local nBlocks = 0
	for _ in pairs(st.bl) do nBlocks = nBlocks + 1 end
	st.info = { trains = nTrains, read = nRead, blocks = nBlocks }

	-- the speed limit (tens of km/h) that begins at signal nx, for a train with path T (or nil)
	local function announced(nx, T)
		local sp = optionsOf(nx).speed
		local bn = T and T.blk[nx] or nil
		local switch, zone = nil, nil
		if bn ~= nil and bn.i1 ~= nil then
			local kmh, z = autoSpeed(T, bn.i0, bn.i1)
			if kmh ~= nil then switch = math.floor(kmh / 10 + 0.5); zone = z end
		end
		if sp == "auto" then sp = switch else zone = nil end
		if switch ~= nil then once("ann" .. tostring(nx), "signal " .. tostring(nx) .. ": a switch or slow curve after it, " .. switch .. "0 km/h, announced by the signal before it") end
		return sp, switch ~= nil, zone
	end

	local keperOn = {}   -- main signal -> true when the regime changes at the next main signal
	local function blockLen(b) return b and b.len or nil end
	-- how short a section counts as short here: from the speed of the track the signal stands on
	local function shortSectionM(S)
		local kmh = nil
		local b = blockOf(S)
		local en = b and b.e0 or nil
		if en ~= nil then
			local ok, r = pcall(edgeInfo, en, 0)
			if ok and r ~= nil and type(r.limit) == "number" and r.limit > 0 then kmh = r.limit * 3.6 end
		end
		if kmh == nil then kmh = 160 end
		return math.max(SHORT_MIN_M, math.min(SHORT_MAX_M, SHORT_PER_KMH * kmh))
	end
	-- the aspect of a main signal (+ why, + the number on its board or nil)
	local mainMemo = {}
	local function mainAspect(S)
		local m = mainMemo[S]
		if m ~= nil then return m[1], m[2], m[3], m[4], m[5] end
		local a, why, digit, here, boven
		local free, w, white = isFree(S)
		local so = optionsOf(S)
		local sk = st.sig[tostring(S)] and st.sig[tostring(S)].kind or "main"
		if SIMPLE[sk] then
			-- the simplified and the small stop signal: open or shut, nothing more. They rest at
			-- red like the main signals (isFree takes care of that).
			a, why = free and "G" or "R", w
		elseif not free then
			a, why = "R", w
		elseif doodOf(S) then
			-- a dead end behind the signal: double yellow with the U while the block is free, with
			-- 40 on the lower panel; never green
			a, why, digit, boven = "YY", w .. "; dead end behind the signal", 4, "dood"
		elseif so.white then
			-- a signal with a white lamp never shows green: red + white (on sight) when the game
			-- has cleared it, red otherwise
			if isGreen(S) then a, why = "RW", w .. "; white lamp: on sight" else a, why = "R", w .. "; white lamp, not cleared by the game" end
		elseif white ~= nil then
			a, why = "RW", w
		else
			local b = blockOf(S)
			local nx = b and b.next or nil
			local ap = appr[S]
			local T = ap and ap.t or nil
			-- the limit that begins at this signal (automatic: from the track, on the route of the
			-- train that comes): its number on the board, the chevron when the route diverges
			here = announced(S, T)
			if here ~= nil then digit = here end
			-- the chevron: the next main signal is of the other regime
			keperOn[S] = (nx ~= nil and exists(nx) and regimeOf(S, "main") ~= regimeOf(nx, "main")) or nil
			if nx ~= nil and exists(nx) then
				local f2, why2 = isFree(nx)
				if f2 and optionsOf(nx).white then f2, why2 = false, "on sight (white lamp)" end
				if f2 then
					local sp = announced(nx, T)
					if sp ~= nil then
						-- green-yellow horizontal: a reduced speed from the next signal on; 40 km/h when
						-- no number is shown, else the number on the upper panel, in amber
						a, why = "GYh", w .. "; next signal " .. tostring(nx) .. " not red, " .. sp .. "0 km/h from there"
						boven = sp                                      -- the figure shows for every value, 4 included
					else
						-- green-yellow vertical: the next signal is open but the section behind it is
						-- too short to stop in, and the signal after it is red
						local b2 = blockOf(nx)
						local nx2 = b2 and b2.next or nil
						local l2 = blockLen(b2)
						local shortM = shortSectionM(nx)
						if nx2 ~= nil and exists(nx2) and l2 ~= nil and l2 < shortM and not isFree(nx2) then
							a, why = "GYv", w .. "; next signal " .. tostring(nx) .. " not red, short section (" .. math.floor(l2) .. " m, short is under " .. math.floor(shortM) .. " m) up to red signal " .. tostring(nx2)
						else
							a, why = "G", w .. "; next signal " .. tostring(nx) .. " not red"
						end
					end
				else a, why = "YY", w .. "; next signal " .. tostring(nx) .. " red: " .. tostring(why2) end
			elseif b == nil and UNKNOWN_ASPECT == "R" then
				a, why = "R", w
			else
				a, why = "G", w .. "; no next signal known"
			end
		end
		if a == "R" or a == "RW" or (a == "YY" and boven ~= "dood") then here = nil; boven = nil end
		if a == "R" then digit = nil end
		mainMemo[S] = { a, why, digit, here, boven }
		return a, why, digit, here, boven
	end

	-- What passing a signal means for the train. This mod holds a train to 40 km/h in three
	-- cases only: after a small stop signal, after a signal with a dead end behind it, and after
	-- a signal passed at red + white. That ends when the train passes a main signal showing a
	-- normal aspect. Everything else a signal shows is a picture; the train keeps its own speed.
	for _, ps in ipairs(passes) do
		local r, S = ps.r, ps.S
		local rec = st.sig[tostring(S)]
		if rec ~= nil and rec.kind ~= "distant" then
			-- the aspect the driver saw on the way up to the signal, not the red it shows while
			-- the train is right on top of it
			local shown = rec.aq or rec.a
			local was, wasGy = r.kb, r.gy
			if r.fresh then
				-- first sighting of this train: the signal behind it was not passed just now
				r.fresh = nil
			elseif shown == nil and rec.kind == "main" then
				-- the main signal had no aspect yet (just loaded): nothing can be concluded from it
			else
				-- green-yellow vertical: a short section ahead, so no more than GYV_KMH until the
				-- train passes a signal that shows plain green
				if rec.kind == "main" then
					if shown == "G" then r.gy, r.gyS = nil, nil
					elseif shown == "GYv" then r.gy, r.gyS = "short section after signal " .. tostring(S), S end
				end
				if rec.kind == "klein" then
					r.kb, r.kbS = "small stop signal " .. tostring(S), S
				elseif rec.kind == "main" then
					-- only a main signal can begin or end the 40 km/h. A simplified stop signal says
					-- nothing about it: the limit of the signal before it simply runs on.
					if doodOf(S) then
						r.kb, r.kbS = "dead end behind signal " .. tostring(S), S
					elseif shown == "RW" then
						r.kb, r.kbS = "red + white at signal " .. tostring(S), S
					else
						-- any other main signal passed ends the 40 km/h, whatever it showed at that very
						-- moment (it may already have fallen to red behind the train)
						r.kb, r.kbS = nil, nil
					end
				end
			end
			if (r.kb ~= was or r.gy ~= wasGy or (DIAG.passLogs or 0) < 30) and (DIAG.kbLogs or 0) < 80 then
				DIAG.kbLogs = (DIAG.kbLogs or 0) + 1
				DIAG.passLogs = (DIAG.passLogs or 0) + 1
				log("train " .. tostring(ps.v) .. " passed " .. tostring(rec.kind) .. " signal " .. tostring(S)
					.. " showing " .. tostring(shown)
					.. (r.kb and (": held to 40 km/h, " .. r.kb) or r.gy and (": held to " .. GYV_KMH .. " km/h, " .. r.gy) or ": own speed"))
			end
		end
	end
	for _, L in ipairs(limited) do wantFor(L.v, L.T, L.r) end
	st.want = wantKmh

	local out, reason, digits, kepers, bovens = {}, {}, {}, {}, {}
	for key, rec in pairs(st.sig) do
		local S = rec.e
		if rec.kind == "distant" then
			-- the distant signal repeats the next main signal: double yellow when that shows red
			local b = blockOf(S)
			local nx = b and b.next or nil
			if nx ~= nil and exists(nx) and not isDistant(nx) then
				-- the distant signal announces the main signal: double yellow when that is red, green-
				-- yellow horizontal (+ number) when a limit begins there, else green
				local a, why, digit, here = mainAspect(nx)
				if a == "R" or a == "RW" then out[key], reason[key] = "YY", "main signal " .. tostring(nx) .. " red: " .. tostring(why)
				elseif here ~= nil then
					-- a distant signal has no number board, so it only announces the limit
					out[key], reason[key] = "GYh", "main signal " .. tostring(nx) .. " " .. a .. ", " .. here .. "0 km/h from there"
				else out[key], reason[key] = "G", "main signal " .. tostring(nx) .. " " .. a end
			else
				out[key], reason[key] = "G", "no main signal known"
			end
		else
			local _a, _w, _d, _h, _b = mainAspect(S)
			out[key], reason[key], digits[key], bovens[key] = _a, _w, _d, _b
			kepers[key] = keperOn[S]
		end
	end
	return out, reason, digits, kepers, bovens
end

-- ============================================================================================
-- Lamps
-- ============================================================================================

local function dropSignal(st, key, rec, work)
	for _, id in pairs(rec.lamps or {}) do work.destroy[#work.destroy + 1] = id end
	st.sig[key] = nil
	st.bl[key] = nil
end

local RANK = { R = 0, RW = 1, YY = 2, GYh = 3, GYv = 3, G = 4 }

local function updateSignal(st, key, rec, work, aspect, why, replace, digit, keper, boven)
	local check = rec.a == nil or (st.tick + rec.e) % CHECK_EVERY == 0
	if not exists(rec.e) or (check and not isOurs(rec.e)) then
		dropSignal(st, key, rec, work)
		dbg("signal gone", rec.e)
		return
	end
	rec.lamps = rec.lamps or {}
	rec.pend = rec.pend or {}
	local K = KIND[rec.kind or "main"]
	local LAMP_ORDER, ASPECT = K.lamps, K.aspect
	local opts = optionsOf(rec.e)
	local simple = SIMPLE[rec.kind] or false
	if simple then
		opts = { keper = false, board = false, boardAll = false, kenmerk = false, dood = 3, hoog = opts.hoog }
	end
	-- a counter-track signal has its extension on the left: the mirrored model, every lamp at -x
	local left = (not simple) and regimeOf(rec.e, rec.kind) == "ts" or false
	if rec.left ~= nil and rec.left ~= left and rec.lamps.keper ~= nil then
		-- the chevron lamp is a mirrored model of its own: made anew on the other side
		work.destroy[#work.destroy + 1] = rec.lamps.keper; rec.lamps.keper = nil
	end
	rec.left = left
	if not opts.keper then
		-- no chevron board on this signal: its lamp is not made
		LAMP_ORDER = {}
		for _, c in ipairs(K.lamps) do if c ~= "keper" then LAMP_ORDER[#LAMP_ORDER + 1] = c end end
		if rec.lamps.keper ~= nil then work.destroy[#work.destroy + 1] = rec.lamps.keper; rec.lamps.keper = nil end
	end
	keper = keper and opts.keper and aspect ~= "R" and aspect ~= "RW" or false
	if ASPECT[aspect] == nil then aspect = (aspect == "RW") and "R" or ((aspect == "R") and "YY" or "G") end

	if rec.kind == "ver" and rec.hoog ~= opts.hoog then
		for c, id in pairs(rec.lamps) do work.destroy[#work.destroy + 1] = id; rec.lamps[c] = nil end
		rec.hoog = opts.hoog
	end
	-- lamps this kind of signal does not have (another version of the mod) are removed
	local mine = { digit = true, boven = true, kenmerk = true, mastkop = true }
	for _, c in ipairs(LAMP_ORDER) do mine[c] = true end
	for c, id in pairs(rec.lamps) do
		if not mine[c] then
			work.destroy[#work.destroy + 1] = id
			rec.lamps[c] = nil
		end
	end

	-- all lamps must exist
	local complete = true
	for _, c in ipairs(LAMP_ORDER) do
		local id = rec.lamps[c]
		if id ~= nil and check and not exists(id) then rec.lamps[c] = nil; id = nil; rec.a = nil end
		if id == nil then
			complete = false
			if rec.pend[c] == nil or st.tick - rec.pend[c] > PENDING_RETRY or st.tick < rec.pend[c] then
				rec.pend[c] = st.tick
				local mname = LAMP_MODEL[c]
				if rec.kind == "ver" then mname = "brs_ver_lit_" .. (opts.hoog and "hoog" or "laag") .. "_" .. c
				elseif rec.kind == "klein" then mname = "brs_klein_lit_" .. c
				elseif c == "keper" and left then mname = mname .. "_l" end
				work.create[#work.create + 1] = { key, c, mname }
			end
		end
	end
	if not complete then return end

	-- to a better aspect (and to red + white, which can flicker for a moment when a train passes)
	-- only when a few calculations in a row agree
	if rec.a ~= nil and aspect ~= rec.a and (RANK[aspect] > RANK[rec.a] or aspect == "RW") then
		if rec.w == aspect then rec.wn = (rec.wn or 1) + 1 else rec.w, rec.wn = aspect, 1 end
		if rec.wn < CONFIRM then aspect = rec.a end
	else
		rec.w, rec.wn = nil, nil
	end

	-- the number on the board: a digit model of its own, swapped when the number changes
	rec.sp = (aspect == "G" or aspect == "GYh" or aspect == "GYv") and digit or nil
	if not opts.board then digit = nil
	elseif aspect == "G" or aspect == "GYh" or aspect == "GYv" then -- the speed that begins here, or the announced one
	elseif opts.boardAll and aspect == "RW" then digit = math.floor(SIGHT_KMH / 10 + 0.5)
	else digit = nil end
	if rec.lamps.digit ~= nil and check and not exists(rec.lamps.digit) then rec.lamps.digit = nil end
	if rec.dn ~= digit or (rec.lamps.digit == nil and digit ~= nil) then
		if rec.lamps.digit ~= nil and rec.dn ~= digit then
			work.destroy[#work.destroy + 1] = rec.lamps.digit
			rec.lamps.digit = nil
		end
		rec.dn = digit
		if digit ~= nil and rec.lamps.digit == nil then
			if rec.pend.digit == nil or st.tick - rec.pend.digit > PENDING_RETRY or st.tick < rec.pend.digit then
				rec.pend.digit = st.tick
				work.create[#work.create + 1] = { key, "digit", "brs_digit_" .. digit, digit }
			end
		end
	end

	-- the upper panel: the dead-end sign, the amber figure, the chevron or nothing, one at a time
	if not opts.keper then boven = nil end
	if rec.dd and opts.dood ~= 3 and opts.keper and aspect == "YY" then boven = "dood" end
	if opts.dood == 2 and opts.keper and aspect == "YY" then boven = "dood" end
	if TEST_ALL then
		if TEST_SHOW == "keper" then boven = nil; keper = true
		else boven = TEST_SHOW end
	end
	if boven ~= nil then keper = false end
	if rec.lamps.boven ~= nil and check and not exists(rec.lamps.boven) then rec.lamps.boven = nil end
	if rec.bn ~= boven or (rec.lamps.boven == nil and boven ~= nil) then
		if rec.lamps.boven ~= nil and rec.bn ~= boven then
			work.destroy[#work.destroy + 1] = rec.lamps.boven
			rec.lamps.boven = nil
		end
		rec.bn = boven
		if boven ~= nil and rec.lamps.boven == nil then
			if rec.pend.boven == nil or st.tick - rec.pend.boven > PENDING_RETRY or st.tick < rec.pend.boven then
				rec.pend.boven = st.tick
				local mdl = (boven == "dood") and "brs_boven_dood" or ("brs_geel_" .. boven)
				work.create[#work.create + 1] = { key, "boven", mdl, boven }
			end
		end
	end

	-- The top of the mast, behind the upper panel. The signal's own model carries the mast only
	-- up to the box, so that a signal built without the upper panel has the short mast even when
	-- it was placed by an older version of the mod; this piece is added when the panel is there.
	local kop = (rec.kind == "main") and opts.keper and "brs_mast_top" or nil
	if rec.lamps.mastkop ~= nil and check and not exists(rec.lamps.mastkop) then rec.lamps.mastkop = nil end
	if rec.mk ~= kop or (rec.lamps.mastkop == nil and kop ~= nil) then
		if rec.lamps.mastkop ~= nil and kop == nil then
			work.destroy[#work.destroy + 1] = rec.lamps.mastkop
			rec.lamps.mastkop = nil
		end
		rec.mk = kop
		if kop ~= nil and rec.lamps.mastkop == nil then
			if rec.pend.mastkop == nil or st.tick - rec.pend.mastkop > PENDING_RETRY or st.tick < rec.pend.mastkop then
				rec.pend.mastkop = st.tick
				work.create[#work.create + 1] = { key, "mastkop", kop, kop }
			end
		end
	end

	-- the identification plate on the mast: NS or TS as the regime says, placed by the engine so
	-- that it always agrees with the lamps
	local regime = regimeOf(rec.e, rec.kind)
	local plate = opts.kenmerk and (((rec.kind == "distant") and "brs_dkenmerk_" or "brs_kenmerk_") .. regime) or nil
	if rec.lamps.kenmerk ~= nil and check and not exists(rec.lamps.kenmerk) then rec.lamps.kenmerk = nil end
	if rec.kn ~= plate or (rec.lamps.kenmerk == nil and plate ~= nil) then
		if rec.lamps.kenmerk ~= nil and rec.kn ~= plate then
			work.destroy[#work.destroy + 1] = rec.lamps.kenmerk
			rec.lamps.kenmerk = nil
		end
		rec.kn = plate
		if plate ~= nil and rec.lamps.kenmerk == nil then
			if rec.pend.kenmerk == nil or st.tick - rec.pend.kenmerk > PENDING_RETRY or st.tick < rec.pend.kenmerk then
				rec.pend.kenmerk = st.tick
				work.create[#work.create + 1] = { key, "kenmerk", plate, plate }
			end
		end
	end

	-- tegenspoor: the lamps blink, in step with the calculation counter
	local ts = (regime == "ts")
	local phaseOn = (not ts) or (st.tick % BLINK_TICKS) < BLINK_ON
	local blinkChanged = ts and (rec.ph ~= phaseOn)

	local refresh = replace or (st.tick + rec.e) % REFRESH_EVERY == 0
	if aspect == rec.a and keper == (rec.kp or false) and not refresh and not blinkChanged then return end

	local h, src = headMatrix(rec.e, rec.kind)
	if h == nil then return end
	local lit = ASPECT[aspect]
	rec.ph = phaseOn
	for _, c in ipairs(LAMP_ORDER) do
		local on = lit[c] or (c == "keper" and keper)
		if TEST_ALL and c ~= "keper" then on = true end
		if on and not phaseOn and c ~= "keper" then on = false end   -- the off half of a blink
		local p = K.baked and { 0, 0, 0 } or LAMPS[c]
		if left then p = { -p[1], p[2], p[3] } end
		work.move[#work.move + 1] = { rec.lamps[c], lampMatrix(h, p, on and 1 or OFF_SCALE) }
	end
	if keper ~= (rec.kp or false) then dbg("signal", rec.e, keper and "chevron on" or "chevron off") end
	rec.kp = keper
	if rec.lamps.digit ~= nil then
		work.move[#work.move + 1] = { rec.lamps.digit, lampMatrix(h, DIGIT_POS, 1) }
	end
	if rec.lamps.boven ~= nil then
		local p = (rec.bn == "dood") and BOVEN_SYM or BOVEN_NUM
		if left then p = { -p[1], p[2], p[3] } end
		work.move[#work.move + 1] = { rec.lamps.boven, lampMatrix(h, p, 1) }
	end
	if rec.lamps.kenmerk ~= nil then
		work.move[#work.move + 1] = { rec.lamps.kenmerk, lampMatrix(h, { 0, 0, 0 }, 1) }
	end
	if rec.lamps.mastkop ~= nil then
		work.move[#work.move + 1] = { rec.lamps.mastkop, lampMatrix(h, { 0, 0, 0 }, 1) }
	end
	if aspect ~= rec.a then
		dbg("signal", rec.e, tostring(rec.a) .. " -> " .. aspect, why or "", "(place from " .. src .. ")")
		rec.w, rec.wn = nil, nil
	end
	-- what the driver saw: while a train is passing the signal it shows red, so the aspect from
	-- just before that is the one that counts for the train
	if aspect ~= "R" or rec.aq == nil then rec.aq = aspect end
	rec.a = aspect
end

-- ============================================================================================
-- Train speeds
-- ============================================================================================

local TOPC, TOPC_ERR = {}, {}   -- train -> top speed (m/s), cached per Lua state
local SPEED_GROUPS = { "railVehicle", "landVehicle", "transportVehicle", "vehicle", "trainVehicle", "engine", "performance", "dynamics" }
local SPEED_FIELDS = { "topSpeed", "maxSpeed", "speed", "vMax", "topSpeedKmh" }
local function topSpeedOfModel(id, probe)
	local md = api.res.modelRep.get(id).metadata
	local found = nil
	local seen = {}
	for _, g in ipairs(SPEED_GROUPS) do
		local okG, grp = pcall(function() return md[g] end)
		if okG and grp ~= nil then
			seen[#seen + 1] = g
			for _, f in ipairs(SPEED_FIELDS) do
				local okF, val = pcall(function() return grp[f] end)
				if okF and type(val) == "number" and val > 0 then
					if f == "topSpeedKmh" then val = val / 3.6 end
					seen[#seen] = g .. "." .. f .. "=" .. string.format("%.1f", val)
					if found == nil then found = val end
					break
				end
			end
		end
	end
	if probe then
		local keys = {}
		pcall(function() for k in pairs(md) do keys[#keys + 1] = tostring(k) end end)
		once("mdprobe", "vehicle model " .. tostring(id) .. ": metadata groups found: " .. (#seen > 0 and table.concat(seen, ", ") or "none")
			.. (#keys > 0 and ("; all keys: " .. table.concat(keys, " ")) or "; keys not listable"))
	end
	return found
end
local function topSpeed(v)
	local t = TOPC[v]
	if t ~= nil then return t or nil end
	local best = nil
	local ok, e = pcall(function()
		local tv = comp(v, CT().TRANSPORT_VEHICLE)
		local vs = tv.transportVehicleConfig.vehicles
		for i = 1, #vs do
			local id = vs[i].part.modelId
			local ts = topSpeedOfModel(id, i == 1 and not DIAG.said.mdprobe)
			if type(ts) == "number" and ts > 0 and (best == nil or ts < best) then best = ts end
		end
	end)
	if not ok then TOPC_ERR[v] = e elseif best == nil then TOPC_ERR[v] = "no top speed in the vehicle models" end
	TOPC[v] = best or false
	return best
end

local function speedNow(v)
	local ok, sp = pcall(function() return api.engine.util.vehicle.getSpeed(v) end)
	return (ok and type(sp) == "number") and sp or nil
end

local function curScale(v)
	local ok, sc = pcall(function() return comp(v, CT().TRANSPORT_VEHICLE).modifiers.topSpeedScale end)
	return (ok and type(sc) == "number") and sc or nil
end

-- Sets the top speed of the trains that must keep a limit, and gives it back when the limit ends.
-- The top speed of a train comes from its vehicle models; when the game does not give it, it is
-- measured: the highest speed seen, divided by the scale that was set at that moment. On top of
-- that the speed is watched: a train that still goes faster than its limit is scaled down further.
local function trainSpeeds(st, work)
	if not ENFORCE_40 then
		-- Give every train this mod has ever slowed its own top speed back, once, and from then
		-- on leave the trains alone.
		for vk, S in pairs(st.spd or {}) do
			local v = tonumber(vk)
			if exists(v) then work.speed[#work.speed + 1] = { v, S.orig } end
			st.spd[vk] = nil
		end
		st.est = {}
		return
	end
	local want = st.want or {}
	st.est = st.est or {}
	-- measure every train (cheap), so that an estimate is ready when it is needed
	for _, v in ipairs(st.trainList or {}) do
		local vk = tostring(v)
		local sp = speedNow(v)
		local S = st.spd[vk]
		local sc = S and S.cur or (curScale(v) or 1)
		if sp ~= nil and sc > 0 then
			local est = sp / sc
			if est > (st.est[vk] or 0) then st.est[vk] = est end
		end
	end
	for v, w in pairs(want) do
		local vk = tostring(v)
		local top = topSpeed(v)
		local S = st.spd[vk]
		local src = "model"
		if top == nil then
			top = st.est[vk]
			src = "measured"
			if top ~= nil and top * 3.6 < w.kmh + 3 then top = nil end
		end
		if top == nil then
			once("top" .. vk, "train " .. vk .. ": top speed unknown (" .. tostring(TOPC_ERR[v]) .. "); it is measured while the train drives")
		else
			once("top" .. vk, string.format("train %s: top speed %.0f km/h (%s), must keep %.0f km/h (%s)", vk, top * 3.6, src, w.kmh, tostring(w.why)))
		end
		if top ~= nil and w.kmh / 3.6 < top then
			if S == nil then
				-- (the train's own scale is 1; it is not read back from the game, because a command
				-- sent a moment ago may not have been applied yet)
				S = { orig = 1, cur = curScale(v) or 1 }
				st.spd[vk] = S
			end
			-- the cap comes down step by step (BRAKE), starting from the speed the train has now;
			-- it never runs far ahead of a train that brakes harder for other reasons, and it goes
			-- up at once when the limit rises or ends
			local sp = speedNow(v)
			if sp == nil then once("nospeed", "train speed cannot be read (getSpeed); the braking ramp starts from the current top speed instead") end
			local spEff = sp or (S.cur * top)
			local target = w.kmh / 3.6
			local cap = S.cap
			if cap == nil or cap > target + 50 then cap = spEff end
			if cap > spEff + 3 then cap = spEff + 3 end
			cap = math.max(target, cap - BRAKE * (st.dt or PERIOD))
			if target >= spEff and target > cap then cap = target end
			S.cap = cap
			local scale = math.max(MIN_SCALE, math.min(1, cap / top))
			if TRACE and (DIAG.trace or 0) < 400 then
				S.tr = (S.tr or 0) + (st.dt or PERIOD)
				if S.tr >= 1 then
					S.tr = 0
					DIAG.trace = (DIAG.trace or 0) + 1
					log(string.format("trace train %s: speed %s km/h, wants %.0f km/h, cap %.0f km/h, scale sent %.3f, game scale %s, dt %.2f (%s)",
						vk, sp and string.format("%.0f", sp * 3.6) or "?", w.kmh, cap * 3.6, S.cur, tostring(curScale(v)), st.dt or -1, tostring(w.why)))
				end
			end
			-- still faster than the cap (the top speed was estimated too low): scale down further
			if sp ~= nil and sp > cap + 0.6 and S.cur <= scale + 1e-6 then
				scale = math.max(MIN_SCALE, S.cur * cap / sp)
				st.est[vk] = math.max(st.est[vk] or 0, sp / S.cur)
			end
			scale = math.floor(scale * 1000 + 0.5) / 1000
			if math.abs(scale - S.cur) > 0.0015 then
				S.cur = scale
				work.speed[#work.speed + 1] = { v, scale }
				if S.told ~= w.why then
					S.told = w.why
					dbg("train", v, string.format("top speed set to %.0f km/h, scale %.3f (%s)", w.kmh, scale, tostring(w.why)))
				end
			end
		elseif S ~= nil then
			work.speed[#work.speed + 1] = { v, S.orig }
			st.spd[vk] = nil
			dbg("train", v, "own top speed again")
		end
	end
	for vk in pairs(st.est) do
		if not st.alive or not st.alive[vk] then st.est[vk] = nil end
	end
	for vk, S in pairs(st.spd) do
		local v = tonumber(vk)
		if want[v] == nil then
			if exists(v) then work.speed[#work.speed + 1] = { v, S.orig } end
			st.spd[vk] = nil
			dbg("train", v, "own top speed again")
		end
	end
end

local firstRun = true   -- of this Lua state

local function tick(st, work)
	st.tick = (st.tick or 0) + 1
	st.bl = st.bl or {}
	st.tr = st.tr or {}
	st.spd = st.spd or {}
	if st.ver ~= VERSION then
		-- a save made with another version of the mod: read everything again
		st.ver = VERSION
		st.bl, st.tr, st.spd, st.rescan = {}, {}, {}, true
		for _, rec in pairs(st.sig) do
			for _, id in pairs(rec.lamps or {}) do work.destroy[#work.destroy + 1] = id end
			rec.lamps, rec.a, rec.aq, rec.w, rec.wn, rec.pend, rec.dd = {}, nil, nil, nil, nil, {}, nil
		end
	end
	-- no track known yet but trains have shown us some: look again soon, not in a minute
	if (TRACK_N or 0) == 0 and SEED_N > 0 and st.tick % 50 == 0 then st.rescan = true end
	if st.rescan or st.scans == nil or st.tick % RESCAN_EVERY == 0 then
		st.rescan = nil
		scanSignals(st)
	elseif TRACKS == nil or GRIDV ~= st.gridv then
		-- another copy of this script did the last scan: this copy builds its own track grid
		buildTrackGrid(st)
		REGC = {}
		MODP = nil
		GRIDV = st.gridv
	end
	if (st.netver or 0) ~= NETVER then
		-- something was built or removed: forget which signal stands on which track piece
		NETVER = st.netver or 0
		SIGC, SIGTYPE, DIST, OPTC, EINFO, NODEC, HEADC = {}, {}, {}, {}, {}, {}, {}
	end
	local aspects, reason, digits, kepers, bovens = {}, {}, {}, {}, {}
	guard("aspects", function() aspects, reason, digits, kepers, bovens = computeAspects(st) end)
	local count = { R = 0, RW = 0, YY = 0, GYh = 0, GYv = 0, G = 0 }
	local n, lit = 0, 0
	for key, rec in pairs(st.sig) do
		guard("signal " .. key, updateSignal, st, key, rec, work, aspects[key] or "R", reason[key], firstRun, digits[key], kepers[key], bovens[key])
		n = n + 1
		if rec.a ~= nil then lit = lit + 1; count[rec.a] = (count[rec.a] or 0) + 1 end
	end
	guard("speeds", trainSpeeds, st, work)
	firstRun = false
	-- a line in the log one minute after the first signal was built, and then now and then
	if n > 0 and (st.told == nil or st.told < st.tick - 1 or st.told > st.tick + 700) then st.told = st.tick + 600 end
	if st.tick % STATUS_EVERY == 0 or st.told == st.tick then
		local nl = 0
		for _, rec in pairs(st.sig) do for _ in pairs(rec.lamps or {}) do nl = nl + 1 end end
		log("lamps placed: " .. nl .. " (6 for a main signal with chevron board, 3 for a distant signal, + 1 per lit number)")
		local i = st.info or {}
		local ns = 0
		for _ in pairs(st.spd) do ns = ns + 1 end
		log(string.format("status: %d signals (%d lit: %d red, %d red-white, %d double yellow, %d green-yellow, %d green), %d trains (%d read, %d slowed down), %d blocks known; track pieces read %d (failed %d), nodes %d, switches %d",
			n, lit, count.R, count.RW, count.YY, count.GYh + count.GYv, count.G, i.trains or 0, i.read or 0, ns, i.blocks or 0, DIAG.tn, DIAG.tnFail, DIAG.nodes, DIAG.switches))
	end
end

-- ============================================================================================
-- Commands to the game (create, move and remove lamps)
-- ============================================================================================

local function sendWork(state, work)
	if type(work) ~= "table" then return end
	for _, cr in ipairs(work.create or {}) do
		local key, color, model, number = cr[1], cr[2], cr[3], cr[4]
		local id = modelId(model)
		if id == nil then
			guard("lamp model", function() error("model not found: " .. model .. ".mdl (is the mod folder complete?)") end)
		else
			guard("create lamp", function()
				api.cmd.sendCommand(api.cmd.makeCustomEntityCreateCmd(id), function(d, success)
					guard("create lamp callback", function()
						local ce = success and d and d.resultEntity or nil
						if type(ce) ~= "number" or ce < 0 then error("lamp was not created") end
						local st = state:get() or {}
						local rec = st.sig and st.sig[key]
						-- the number must still be the one that was asked for: the lower panel keeps it
						-- in rec.dn, the upper one in rec.bn
						local want = (color == "boven") and rec and rec.bn or (color == "kenmerk") and rec and rec.kn
							or (color == "mastkop") and rec and rec.mk or rec and rec.dn
						if rec ~= nil and (rec.lamps or {})[color] == nil and (number == nil or want == number) then
							rec.lamps = rec.lamps or {}
							rec.lamps[color] = ce
							rec.pend = rec.pend or {}
							rec.pend[color] = nil
							rec.a = nil
							state:set(st)
						else
							api.cmd.sendCommand(api.cmd.makeCustomEntityDestroyCmd(ce))
						end
					end)
				end)
			end)
		end
	end
	for _, mv in ipairs(work.move or {}) do
		guard("move lamp", function()
			api.cmd.sendCommand(api.cmd.makeCustomEntityUpdateTransformationCmd(mv[1], mat4f(mv[2])))
		end)
	end
	for _, ce in ipairs(work.destroy or {}) do
		pcall(function() api.cmd.sendCommand(api.cmd.makeCustomEntityDestroyCmd(ce)) end)
	end
	for _, sp in ipairs(work.speed or {}) do
		guard("train speed", function()
			local v, scale = sp[1], sp[2]
			if not exists(v) then return end
			local m = api.type.TransportVehicle.Modifiers.new()
			local cur = comp(v, CT().TRANSPORT_VEHICLE).modifiers
			for _, k in ipairs({ "noiseScale", "pollutionScale", "comfortScale" }) do
				m[k] = (cur ~= nil and type(cur[k]) == "number") and cur[k] or 1
			end
			m.topSpeedScale = scale
			api.cmd.sendCommand(api.cmd.makeVehicleSetModifiersCmd(v, m), function(res, success)
				if success then once("spdok", string.format("train %s: top speed scale %.3f accepted by the game", tostring(v), scale))
				else once("spdfail" .. tostring(v), "train " .. tostring(v) .. ": the game refused the top speed command") end
			end)
		end)
	end
end

-- ============================================================================================
-- What the game calls
-- ============================================================================================

local myLast, calls = nil, 0

-- Is it time for a calculation? The time of the last one is kept in the saved state, because
-- the next call may come in another Lua state.
local function due(st, t)
	if t == nil then
		calls = calls + 1
		if calls < PERIOD_CALLS then return false end
		calls = 0
		return true
	end
	local last = st.clk
	if type(last) == "number" and t >= last and t - last < PERIOD - 0.001 then return false end
	-- the real time since the last calculation (for the braking ramp)
	if type(last) == "number" and t > last and t - last < 1 then st.dt = math.max(0.05, math.min(0.3, t - last)) else st.dt = PERIOD end
	st.clk = t
	return true
end

function data()
	return {
		update = function(userParams, state, dt)
			local work = { create = {}, move = {}, destroy = {}, speed = {} }
			-- be told when something is built or removed
			guard("subscribe", function()
				if not state:hasEventSubscriptions() then
					state:subscribeToEvent("onPostBuildProposal")
				end
			end)
			guard("update", function()
				local t = clock()
				-- (a quick answer without reading the saved state)
				if t ~= nil and myLast ~= nil and t >= myLast and t - myLast < PERIOD then return end
				local st = state:get() or {}
				if not due(st, t) then
					if t ~= nil and type(st.clk) == "number" then myLast = st.clk end
					return
				end
				myLast = t
				st.sig = st.sig or {}
				-- one line in the log when a game is started or loaded
				if firstRun and (t == nil or type(st.hello) ~= "number" or t < st.hello or t - st.hello > 20) then
					log("game script started, version " .. VERSION)
					st.hello = t or 0
				end
				tick(st, work)
				state:set(st)
			end)
			return work
		end,

		postUpdate = function(userParams, state, dt, work)
			guard("postUpdate", sendWork, state, work)
		end,

		handleEvent = function(userParams, state, src, id, name, param)
			guard("handleEvent", function()
				if name ~= "onPostBuildProposal" then return end
				local st = state:get() or {}
				st.rescan = true
				st.netver = (st.netver or 0) + 1
				state:set(st)
			end)
		end,

		guiUpdate = function(userParams, state, guiState)
		end,
	}
end
