-- Belgian main signal: what the game builds when the signal is placed.
-- Only the signal with dark lamps is built here. The lit lamps (red, double yellow, green) are
-- placed by the game script game_mechanics/brs_engine/brs_engine.script.lua.

-- Distance of the mast from the middle of the track, in metres.
-- Keep the same value as SIDE_DIST in brs_engine.script.lua.
local SIDE_DIST = 2.6

-- Size of the signal: 1.70 = 170 % of the model as it was made.
-- Keep the same value as MODEL_SCALE in brs_engine.script.lua.
-- A train stops where the game puts the signal on the track. Drawing the whole signal a few
-- metres further along the track would make a train come to a stand before the mast, as it does
-- in Belgium; STOP_BACK = 0 keeps the mast exactly where it is placed.
local STOP_BACK = 0.0
local MODEL_SCALE = 1.105  -- 65 % of the size it was drawn at

function data()

return {
	updateFn = function(captureParams, params)
		params = params or captureParams or {}

		-- Running on the left, as in Belgium, unless the mod setting says otherwise (read when
		-- the game lets a construction read it; keep the same reading as in brs_engine).
		local leftRun = true
		pcall(function()
			for k, v in pairs(api.engine.config.getModParams() or {}) do
				if string.find(tostring(k), "brs_belgian_signals", 1, true) and type(v) == "table" then
					if tonumber(v.brs_rijrichting) == 2 then leftRun = false end
				end
			end
		end)
		-- The regime decides the rest. A counter-track (TS) signal always stands on the side
		-- away from the normal running side and has its extension on the left; a normal-track
		-- (NS) signal has it on the right. Automatic: a signal built on that far side is a
		-- counter-track signal (keep the same rule in regimeOf in brs_engine).
		local right = (params.brs_side == 2)
		local regime = params.brs_regime
		local ts = (regime == 3) or (regime ~= 2 and right == leftRun)
		if ts then right = leftRun end
		-- +y is the left side of the track, seen in the direction of travel
		local y = right and -SIDE_DIST or SIDE_DIST
		-- the extension with the second yellow lamp: left (the mirrored models) for a TS signal
		local L = ts and "_l" or ""

		local result = {}
		result.signal = {
			soundevent = "",
			type = (params.brs_oneway == 2) and "ONE_WAY_PATH_SIGNAL" or "PATH_SIGNAL",
		}
		result.edgeModels = {
			{
				model = {
					-- the mast in this model stops behind the box; the piece above it is placed by
					-- game_mechanics/brs_engine when the signal has an upper panel
					id = resolve("brs_signal_main" .. L .. ".mdl"),
					-- The model was made with its lamps looking towards -y. On the track the lamps
					-- must look towards -x (at the train that comes), so the model is turned a
					-- quarter: its x becomes -y, its y becomes x.
					-- Keep the same turn in MODEL_TURN in brs_engine.script.lua.
					transf = {
						0, -MODEL_SCALE, 0, 0,
						MODEL_SCALE, 0, 0, 0,
						0, 0, MODEL_SCALE, 0,
						STOP_BACK, y, 0, 1,
					},
				},
			},
		}

		-- the speed board under the signal box (build option)
		if params.brs_board ~= 2 then
			table.insert(result.edgeModels, {
				model = {
					id = resolve("brs_board" .. L .. ".mdl"),
					transf = {
						0, -MODEL_SCALE, 0, 0,
						MODEL_SCALE, 0, 0, 0,
						0, 0, MODEL_SCALE, 0,
						STOP_BACK, y, 0, 1,
					},
				},
			})
		end

		-- the identification plate on the mast is placed by game_mechanics/brs_engine, which
		-- knows the regime (normaalspoor or tegenspoor) of the signal

		-- the telephone cabinet on the mast, under the identification plate (build option)
		local tel = params.brs_telefoon
		if type(tel) ~= "number" or tel < 1 then tel = 2 end
		if tel == 2 then
			table.insert(result.edgeModels, {
				model = {
					id = resolve("brs_telefoon.mdl"),
					transf = {
						0, -MODEL_SCALE, 0, 0,
						MODEL_SCALE, 0, 0, 0,
						0, 0, MODEL_SCALE, 0,
						STOP_BACK, y, 0, 1,
					},
				},
			})
		end

		-- the speed plate on the mast (build option): an upside-down triangle with a number
		-- (there is no 4: a 40 km/h limit is the default and gets no plate)
		local RUIT = { nil, 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12 }
		local ruit = params.brs_ruit
		if type(ruit) == "number" and RUIT[ruit] then
			table.insert(result.edgeModels, {
				model = {
					id = resolve("brs_ruit_" .. RUIT[ruit] .. ".mdl"),
					transf = {
						0, -MODEL_SCALE, 0, 0,
						MODEL_SCALE, 0, 0, 0,
						0, 0, MODEL_SCALE, 0,
						STOP_BACK, y, 0, 1,
					},
				},
			})
		end

		-- the chevron board above the signal box (build option)
		if params.brs_keper ~= 2 then
			table.insert(result.edgeModels, {
				model = {
					id = resolve("brs_keper" .. L .. ".mdl"),
					transf = {
						0, -MODEL_SCALE, 0, 0,
						MODEL_SCALE, 0, 0, 0,
						0, 0, MODEL_SCALE, 0,
						STOP_BACK, y, 0, 1,
					},
				},
			})
		end

		result.cost = 9000
		result.maintenanceCost = 1500

		return result
	end
}

end
