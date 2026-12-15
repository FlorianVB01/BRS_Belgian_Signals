function data()
return {
		availability = {
			yearFrom = 0,
			yearTo = 0,
			notifyWhenAvailable = false,
		},
		description = {
			attributes = {
				cost = { 4000, -1, },
				maintenanceCost = { 700, -1, },
				noise = { 0, -1, },
				pollution = { 0, -1, },
			},
			description = _("BRS_VER_DESC"),
			icon = "brs_ver.tga",
			name = _("BRS_VER_NAME"),
			previewIcon = "brs_ver_preview.tga",
		},
		menuCategory = {
			categories = {
				{
					category = "rail_signals",
					order = 3002,
				},
			},
		},
		soundConfig = {
			builderAudioRes = "::/gui/construction/sound/buildoze_construction_small.builder_audio",
			soundSet = {
				name = "",
			},
		},
		updateScript = {
			fileName = "brs_ver.script@updateFn",
			params = {
				-- listed here so that the game loads the models the script can place
				lampModels = { resolve("brs_ver_laag.mdl"), resolve("brs_ver_hoog.mdl"), resolve("brs_ver_lit_laag_red.mdl"), resolve("brs_ver_lit_laag_yellow.mdl"), resolve("brs_ver_lit_hoog_red.mdl"), resolve("brs_ver_lit_hoog_yellow.mdl") },
			},
		},
		configureHudIconsScript = {
			fileName = "::/gui/construction/construction_desc_hud_icons.script@configureDepotHudIconsFn",
			params = {
				depotType = "RAIL",
			},
		},
		edgeObject = {
			snapToTrack = true,
		},
		params = {
			{
				key = "brs_hoogte",
				name = _("BRS_HOOGTE"),
				values = { _("BRS_HOOGTE_LAAG"), _("BRS_HOOGTE_HOOG") },
				tooltip = _("BRS_HOOGTE_TT"),
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_side",
				name = _("BRS_SIDE"),
				values = { _("BRS_LEFT"), _("BRS_RIGHT") },
				displayMode = "Horizontal",
				defaultIndex = 2,
				yearFrom = 0,
				yearTo = 0,
			},
		},
	}
end
