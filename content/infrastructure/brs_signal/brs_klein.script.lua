-- Belgian small stop signal (klein stopsein): a rounded triangle sitting right down at rail
-- height, with three moon white lamps. It speaks only to the kleine beweging, is always
-- managed and never permissive, and carries no regime.
-- It is a real path signal; game_mechanics/brs_engine lights the lamps: the two lower ones
-- for stop, top + lower right for go, and it holds a passing train to 40 km/h.

local SIDE_DIST = 2.6
-- A train stops where the game puts the signal on the track. Drawing the whole signal a few
-- metres further along the track would make a train come to a stand before the mast, as it does
-- in Belgium; STOP_BACK = 0 keeps the mast exactly where it is placed.
local STOP_BACK = 0.0
local MODEL_SCALE = 1.105  -- 65 % of the size it was drawn at

function data()

return {
	updateFn = function(captureParams, params)
		params = params or captureParams or {}

		-- +y is the left side of the track, seen in the direction of travel
		local y = (params.brs_side == 2) and -SIDE_DIST or SIDE_DIST
		local turn = {
			0, -MODEL_SCALE, 0, 0,
			MODEL_SCALE, 0, 0, 0,
			0, 0, MODEL_SCALE, 0,
			STOP_BACK, y, 0, 1,
		}

		local result = {}
		result.signal = {
			soundevent = "",
			type = "PATH_SIGNAL",
		}
		result.edgeModels = {
			{ model = { id = resolve("brs_klein.mdl"), transf = turn } },
		}

		result.cost = 3000
		result.maintenanceCost = 500
		return result
	end
}

end
