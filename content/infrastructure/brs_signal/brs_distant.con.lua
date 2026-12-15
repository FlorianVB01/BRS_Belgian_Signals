function data()
return {
		availability = {
			yearFrom = 0,
			yearTo = 0,
			notifyWhenAvailable = false,
		},
		description = {
			attributes = {
				cost = { 6000, -1, },
				maintenanceCost = { 1000, -1, },
				noise = { 0, -1, },
				pollution = { 0, -1, },
			},
			description = _("BRS_DISTANT_DESC"),
			icon = "brs_distant.tga",
			name = _("BRS_DISTANT_NAME"),
			previewIcon = "brs_distant_preview.tga",
		},
		menuCategory = {
			categories = {
				{
					category = "rail_signals",
					order = 3001,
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
			fileName = "brs_distant.script@updateFn",
			params = {
				-- The lit lamps are placed by the game script (game_mechanics/brs_engine), not by this
				-- construction. They are listed here so that the game loads their models.
				lampModels = { resolve("brs_ruit_1.mdl"), resolve("brs_ruit_2.mdl"), resolve("brs_ruit_3.mdl"), resolve("brs_ruit_5.mdl"), resolve("brs_ruit_6.mdl"), resolve("brs_ruit_7.mdl"), resolve("brs_ruit_8.mdl"), resolve("brs_ruit_9.mdl"), resolve("brs_ruit_10.mdl"), resolve("brs_ruit_11.mdl"), resolve("brs_ruit_12.mdl"), resolve("brs_dkenmerk_ns.mdl"), resolve("brs_dkenmerk_ts.mdl"), resolve("brs_distant_main_l.mdl"), resolve("brs_digit_3.mdl"), resolve("brs_digit_4.mdl"), resolve("brs_digit_5.mdl"), resolve("brs_digit_6.mdl"), resolve("brs_digit_7.mdl"), resolve("brs_digit_8.mdl"), resolve("brs_digit_9.mdl"), resolve("brs_digit_10.mdl"), resolve("brs_digit_11.mdl"), resolve("brs_digit_12.mdl"), resolve("brs_digit_13.mdl"), resolve("brs_digit_14.mdl"), resolve("brs_digit_15.mdl"), resolve("brs_digit_16.mdl"),  resolve("brs_lamp_yellow.mdl"), resolve("brs_lamp_green.mdl") },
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
				key = "brs_regime",
				name = _("BRS_REGIME"),
				uiType = "IconButton",
				values = { "brs_belgian_signals::/infrastructure/brs_signal/brs_param_auto.tga", "brs_belgian_signals::/infrastructure/brs_signal/brs_distant.tga", "brs_belgian_signals::/infrastructure/brs_signal/brs_distant_flipped.tga" },
				tooltips = { _("BRS_REGIME_AUTO"), _("BRS_KENMERK_NS"), _("BRS_KENMERK_TS") },
				tooltip = _("BRS_REGIME_TT"),
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_kenmerk",
				name = _("BRS_KENMERK"),
				values = { _("BRS_NO"), _("BRS_YES") },
				tooltip = _("BRS_DKENMERK_TT"),
				displayMode = "Horizontal",
				defaultIndex = 2,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_ruit",
				name = _("BRS_RUIT"),
				values = { _("BRS_NO"), "1", "2", "3", "5", "6", "7", "8", "9", "10", "11", "12" },
				tooltip = _("BRS_RUIT_TT"),
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_side",
				name = _("BRS_SIDE"),
				values = { _("BRS_LEFT"), _("BRS_RIGHT") },
				tooltip = _("BRS_SIDE_TT"),
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
		},
	}
end
