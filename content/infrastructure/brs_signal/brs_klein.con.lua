function data()
return {
		availability = {
			yearFrom = 0,
			yearTo = 0,
			notifyWhenAvailable = false,
		},
		description = {
			attributes = {
				cost = { 3000, -1, },
				maintenanceCost = { 500, -1, },
				noise = { 0, -1, },
				pollution = { 0, -1, },
			},
			description = _("BRS_KLEIN_DESC"),
			icon = "brs_klein.tga",
			name = _("BRS_KLEIN_NAME"),
			previewIcon = "brs_klein_preview.tga",
		},
		menuCategory = {
			categories = {
				{
					category = "rail_signals",
					order = 3003,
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
			fileName = "brs_klein.script@updateFn",
			params = {
				lampModels = { resolve("brs_klein.mdl"), resolve("brs_klein_lit_top.mdl"), resolve("brs_klein_lit_bl.mdl"), resolve("brs_klein_lit_br.mdl") },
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
