return {
	UI = {
		ShowStatus = true,
	},

	Tween = {
		Speed = 65,          -- studs/sec
		DropOffset = 4.5,    -- studs above target center before dropping
		StopAtlas = true,    -- auto-pause Atlas during movement/tasks and resume after
		DisableAtlas = false,-- manual toggle to keep Atlas disabled
	},

	HiveLevelUp = {
		EvenFeed = true,
		ReserveTreats = 0,
		Delay = 0.45,
		FeedItem = "Treat",
		FeedMode = "Evenly",        -- "Evenly", "FixedAmount", "NextLevel", "TargetLevel", "UntilGifted"
		FixedAmount = 100,
		FruitBatch = 100,
		TargetLevel = 15,
		MutaBitterBatch = 50,
		MutaUseNeonberry = true,
		MutaTargetType = "Any",
		MutaMinValue = 0,
		FeedQueue = {},             -- Ordered filter rules: { { bee="Any", rarity="Any", gifted="Any", mutation="Any" }, ... }
	},

	AutoHiveBuilder = {
		EggType = "RoyalJelly", -- "RoyalJelly" or "StarJelly"
		DelayBetweenRolls = 0.45,
		SmartRoll = true,
		FreeRollMode = false,
		FastRoll = false,
		FastRollBee = "Auto",       -- "Auto" or specific bee name (e.g. "Fire")
		FastRollStopHigher = true,  -- true -> PlayerSettings RollToBeeTypeIgnoreHigher = false
		FastRollStopRarity = "Auto",-- "Auto", "Epic", "Legendary", "Mythic"
		FreeRollUntil = "None",     -- "None", "Legendary", "Mythic"
		FreeRollRequireGifted = false,
		FreeRollSkipDupes = false,
		HasCustomTargets = false,
		-- Target counts: { ["Precise"] = { normal = 10, gifted = 0 }, ... }
		TargetBees = {},
		-- Milestone rules when hive reaches N bees: { { atBees = 26, action = "Replace", fromBee = "Basic", fromGifted = false, toBee = "Precise", toGifted = false }, ... }
		PlannedMilestones = {},
		KeepFirstGifted = true,       -- Keep 1st unique Gifted of any bee (avoid losing Star Egg / Hive Bonus)
		KeepGiftedDupes = {},         -- Bees whose Gifted duplicates will NOT be skipped
		NeverSkipRarities = { Event = true, Mythic = true },
		NeverSkipBees = {},
		SacrificePriority = {},       -- Ordered array: { { bee = "Basic", gifted = false }, ... }
		AutoUseStarTreat = false,
		EventGiftOrder = {},          -- Strict ordered array of Event bee names: { "Tabby", "Bear", ... }
	},

	AutoAmulet = {
		Enabled = false,
		DryRun = true,
		Amulets = {
			["Star"] = {
				Enabled = false,
				AutoReplaceHigherTier = true,
				RequiredPassives = { "Scorching Star", "Star Saw" },
				Weights = {
					["PlayerAbility:Ability=Scorching Star"] = 1000,
					["PlayerAbility:Ability=Star Saw"]       = 1000,
					["PollenBonus:Color=Red"]                = 100,
					["PollenBonus"]                          = 95,
					["CriticalChance"]                       = 85,
					["BeeAbilityRate"]                       = 80,
					["PollenConversion"]                     = 75,
				},
			},
			["Ant"] = {
				Enabled = true,
				AutoReplaceHigherTier = true,
				Weights = {
					["PollenBonus:Color=Red"] = 100,
					["CriticalChance"]        = 95,
					["CriticalPower"]         = 90,
					["PollenBonus"]           = 80,
					["BeeAttack"]             = 70,
				},
			},
			["Moon"] = {
				Enabled = true,
				AutoReplaceHigherTier = true,
				Weights = {
					["TreatBondMultiplier"] = 100,
					["PollenValue"]         = 90,
					["PollenConversion"]    = 80,
					["PollenBonus"]         = 70,
					["ContainerSpace"]      = 50,
				},
			},
			["Cog"] = {
				Enabled = true,
				AutoReplaceHigherTier = true,
				Weights = {
					["PollenBonus:Color=Red"]              = 100,
					["PollenBonus:Tag=Flame"]              = 95,
					["SuperCritPower"]                     = 90,
					["BeeAttackMultiplier"]                = 85,
					["BeeAttack:Color=Blue,Colorless,Red"] = 85,
					["PollenConversion:Color=Red"]         = 80,
				},
			},
			["Stick Bug"] = {
				Enabled = true,
				AutoReplaceHigherTier = true,
				Weights = {
					["PollenBonus:Color=Red"]    = 100,
					["PollenBonus:Tag=Red Bomb"] = 90,
					["BeeAttackMultiplier"]      = 85,
					["BeeAttack:Color=Red"]      = 80,
					["PollenBonus"]              = 70,
				},
			},
			["Shell"] = {
				Enabled = true,
				AutoReplaceHigherTier = true,
				Weights = {
					["GooAmount"]                    = 100,
					["GooConversion"]                = 90,
					["PollenBonus"]                  = 80,
					["PollenBonus:Zone=Stump Field"] = 50,
				},
			},
			["King Beetle"] = {
				Enabled = true,
				AutoReplaceHigherTier = true,
				Weights = {
					["BeeAttack"]                         = 100,
					["BeeAttack:Color=Red"]               = 95,
					["PollenBonus:Zone=Strawberry Field"] = 85,
					["BaseProductionRate"]                = 60,
				},
			},
		},
	},
	
	Shops = {
		SelectedShop = "Royal Jelly Shop",
		BuyAmount = 10,
		TopUpTarget = 0,
	},

	WebDashboard = {
		Enabled = false,
		ServerUrl = "http://127.0.0.1:3000",
		AuthToken = "",
		SyncInterval = 2,
	},

	Remote = {
		WebhookUrl = "",
		BotToken = "",          -- Optional: Discord Bot Token to read commands from channel
		ChannelId = "",         -- Discord Channel ID for commands
		AllowedUserIds = "",    -- Comma-separated Discord User IDs allowed to run commands
		AccountAlias = "",      -- Optional short alias (e.g. "main", "alt1")
		AddedAccounts = "",     -- Comma-separated list of managed accounts (empty = any running)
		OnlyAddedAccounts = false,
		CommandPrefix = "!",
		PollInterval = 5,       -- Seconds between Discord polls (keep >= 4-5s for 10+ accounts)
		AutoConnect = false,
	},
}
