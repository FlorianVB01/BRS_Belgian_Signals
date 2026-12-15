function data()
return {
		availability = {
			yearFrom = 0,
			yearTo = 0,
			notifyWhenAvailable = false,
		},
		description = {
			attributes = {
				cost = { 9000, -1, },
				maintenanceCost = { 1500, -1, },
				noise = { 0, -1, },
				pollution = { 0, -1, },
			},
			description = _("BRS_SIGNAL_DESC"),
			icon = "brs_signal.tga",
			name = _("BRS_SIGNAL_NAME"),
			previewIcon = "brs_signal_preview.tga",
		},
		menuCategory = {
			categories = {
				{
					category = "rail_signals",
					order = 3000,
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
			fileName = "brs_signal.script@updateFn",
			params = {
				-- The lit lamps are placed by the game script (game_mechanics/brs_engine), not by this
				-- construction. They are listed here so that the game loads their models.
				lampModels = { resolve("brs_ruit_1.mdl"), resolve("brs_ruit_2.mdl"), resolve("brs_ruit_3.mdl"), resolve("brs_ruit_5.mdl"), resolve("brs_ruit_6.mdl"), resolve("brs_ruit_7.mdl"), resolve("brs_ruit_8.mdl"), resolve("brs_ruit_9.mdl"), resolve("brs_ruit_10.mdl"), resolve("brs_ruit_11.mdl"), resolve("brs_ruit_12.mdl"), resolve("brs_board.mdl"), resolve("brs_board_l.mdl"), resolve("brs_kenmerk_ns.mdl"), resolve("brs_kenmerk_ts.mdl"), resolve("brs_telefoon.mdl"), resolve("brs_keper.mdl"), resolve("brs_keper_lit.mdl"), resolve("brs_keper_l.mdl"), resolve("brs_keper_lit_l.mdl"), resolve("brs_signal_main_l.mdl"), resolve("brs_digit_1.mdl"), resolve("brs_digit_2.mdl"), resolve("brs_digit_3.mdl"), resolve("brs_digit_4.mdl"), resolve("brs_digit_5.mdl"), resolve("brs_digit_6.mdl"), resolve("brs_digit_7.mdl"), resolve("brs_digit_8.mdl"), resolve("brs_digit_9.mdl"), resolve("brs_digit_10.mdl"), resolve("brs_digit_11.mdl"), resolve("brs_digit_12.mdl"), resolve("brs_digit_13.mdl"), resolve("brs_digit_14.mdl"), resolve("brs_digit_15.mdl"), resolve("brs_digit_16.mdl"), resolve("brs_boven_dood.mdl"), resolve("brs_geel_1.mdl"), resolve("brs_geel_2.mdl"), resolve("brs_geel_3.mdl"), resolve("brs_geel_4.mdl"), resolve("brs_geel_5.mdl"), resolve("brs_geel_6.mdl"), resolve("brs_geel_7.mdl"), resolve("brs_geel_8.mdl"), resolve("brs_geel_9.mdl"), resolve("brs_geel_10.mdl"), resolve("brs_geel_11.mdl"), resolve("brs_geel_12.mdl"), resolve("brs_geel_13.mdl"), resolve("brs_geel_14.mdl"), resolve("brs_geel_15.mdl"), resolve("brs_geel_16.mdl"),  resolve("brs_lamp_red.mdl"), resolve("brs_lamp_yellow.mdl"), resolve("brs_lamp_green.mdl"), resolve("brs_lamp_white.mdl") },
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
				key = "brs_oneway",
				name = _("BRS_ONEWAY"),
				values = { _("BRS_NO"), _("BRS_YES") },
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_keper",
				name = _("BRS_KEPER"),
				-- icons in the order of the values the game stored before: Yes, No
				uiType = "IconButton",
				values = { "brs_belgian_signals::/infrastructure/brs_signal/brs_param_keper.tga", "brs_belgian_signals::/infrastructure/brs_signal/brs_param_none.tga" },
				tooltips = { _("BRS_KEPER_YES_TT"), _("BRS_KEPER_NO_TT") },
				tooltip = _("BRS_KEPER_TT"),
				displayMode = "Horizontal",
				defaultIndex = 2,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_board",
				name = _("BRS_BOARD"),
				-- icons in the order of the values the game stored before: Yes, No
				uiType = "IconButton",
				values = { "brs_belgian_signals::/infrastructure/brs_signal/brs_param_board.tga", "brs_belgian_signals::/infrastructure/brs_signal/brs_param_none.tga" },
				tooltips = { _("BRS_BOARD_YES_TT"), _("BRS_BOARD_NO_TT") },
				tooltip = _("BRS_BOARD_TT"),
				displayMode = "Horizontal",
				defaultIndex = 2,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_regime",
				name = _("BRS_REGIME"),
				-- icons in the order of the values the game stored before: Automatic, NS, TS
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
				key = "brs_side",
				name = _("BRS_SIDE"),
				values = { _("BRS_LEFT"), _("BRS_RIGHT") },
				tooltip = _("BRS_SIDE_TT"),
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_dood",
				name = _("BRS_DOOD"),
				values = { _("BRS_REGIME_AUTO"), _("BRS_ALWAYS"), _("BRS_NEVER") },
				tooltip = _("BRS_DOOD_TT"),
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_white",
				name = _("BRS_WHITE"),
				-- Keep this order: the game stores the choice as a number, so swapping the
				-- values would turn the white lamp on at every signal that had it off.
				uiType = "IconButton",
				values = { "brs_belgian_signals::/infrastructure/brs_signal/brs_distant_rw.tga", "brs_belgian_signals::/infrastructure/brs_signal/brs_param_none.tga" },
				tooltips = { _("BRS_WHITE_YES_TT"), _("BRS_WHITE_NO_TT") },
				tooltip = _("BRS_WHITE_TT"),
				displayMode = "Horizontal",
				defaultIndex = 2,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_speed",
				name = _("BRS_SPEED"),
				values = { _("BRS_SPEED_NONE"), "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16" },
				tooltip = _("BRS_SPEED_TT"),
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_speed_auto",
				name = _("BRS_SPEED_AUTO"),
				values = { _("BRS_NO"), _("BRS_YES") },
				tooltip = _("BRS_SPEED_AUTO_TT"),
				displayMode = "Horizontal",
				defaultIndex = 1,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_kenmerk",
				name = _("BRS_KENMERK"),
				values = { _("BRS_NO"), _("BRS_YES") },
				tooltip = _("BRS_KENMERK_TT"),
				displayMode = "Horizontal",
				defaultIndex = 2,
				yearFrom = 0,
				yearTo = 0,
			},
			{
				key = "brs_telefoon",
				name = _("BRS_TELEFOON"),
				values = { _("BRS_NO"), _("BRS_YES") },
				tooltip = _("BRS_TELEFOON_TT"),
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
		},
	}
end
