-- Belgian simplified stop signal (vereenvoudigd stopsein): a small box with two lamps,
-- red over yellow. It stands either at ground level on a stub post or raised on a mast.
-- It is a real path signal: the game decides stop or go, and game_mechanics/brs_engine
-- lights the red (stop) or the yellow (go) lens by placing brs_ver_lit_<laag|hoog>_<colour>.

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
		local v = (params.brs_hoogte == 2) and "hoog" or "laag"

		local result = {}
		result.signal = {
			soundevent = "",
			type = "PATH_SIGNAL",
		}
		result.edgeModels = {
			{
				model = {
					id = resolve("brs_ver_" .. v .. ".mdl"),
					-- the model looks towards -y; on the track it must look towards -x
					transf = {
						0, -MODEL_SCALE, 0, 0,
						MODEL_SCALE, 0, 0, 0,
						0, 0, MODEL_SCALE, 0,
						STOP_BACK, y, 0, 1,
					},
				},
			},
		}

		result.cost = 4000
		result.maintenanceCost = 700
		return result
	end
}

end
