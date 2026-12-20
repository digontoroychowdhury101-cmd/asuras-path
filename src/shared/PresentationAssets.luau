--!strict
-- Only owned, uploaded IDs belong here. Missing textures stay disabled; never fake an ID.
-- SoundService.AsuraAudio/<key> Sound templates can override Audio slots in Studio.
local Assets = {}
Assets.Audio = {
	-- CC0 physical impacts via Godot demos; uploaded and typed-preloaded 2/2 on 2026-10-26.
	GithubLightImpact = "rbxassetid://84168306022631", GithubHeavyImpact = "rbxassetid://75064735099891",
	-- CC0 Superpowers pack: whooshes are active; the remaining cues are an audition library.
	GithubWhooshLight = "rbxassetid://110795098552792", GithubWhooshHeavy = "rbxassetid://128390103310574",
	GithubSwordHeavy = "rbxassetid://134923760317969", GithubSwordLight = "rbxassetid://90713694021705", GithubSecret = "rbxassetid://101518165997871",
	GithubMagic = "rbxassetid://111038929226449", GithubMonsterGrowl = "rbxassetid://111778581433967",
	Clash = "rbxassetid://112256493525265", ParryBass = "rbxassetid://132244224106707", Flesh = "rbxassetid://135539914951495", Blunt = "rbxassetid://96420173928383", Stone = "rbxassetid://99727362444008",
	BulletJump = "rbxassetid://100694818881612", Glide = "rbxassetid://120377372310702", Slide = "rbxassetid://96988662266744", Wind = "rbxassetid://122450130719273", Bell = "rbxassetid://123385330740698", Water = "rbxassetid://113213311649809", BossDrone = "rbxassetid://123393717022210",
	-- Signature-spell score (tools/assets/build_skill_audio.py, uploaded 2026-10-24); SkillAudio pitches owned stand-ins if a slot is blank.
	NovaVoid = "rbxassetid://129359188549606", NovaRing = "rbxassetid://134564910653256", NovaSwoop = "rbxassetid://110060527562569", NovaPlanet = "rbxassetid://70380265927325", NovaCharge = "rbxassetid://112033209229095", NovaBlast = "rbxassetid://133807813064998", NovaInk = "rbxassetid://131991190965773", NovaColumn = "rbxassetid://107313082560233", NovaWhite = "rbxassetid://96092388966263",
	SunTension = "rbxassetid://100202591727169", SunBoom = "rbxassetid://75096821018311", SunEmber = "rbxassetid://86447083540632", SunThorn = "rbxassetid://81636168021067", SunCharge = "rbxassetid://105215829186624", SunBlast = "rbxassetid://136996507247009", SunEyes = "rbxassetid://116302876643156", SunGauntlet = "rbxassetid://109867440300434", SunPulse = "rbxassetid://103546737552644",
	-- Grandmaster Shen's original layers (tools/assets/build_shen_audio.py, uploaded 2026-11-06; assets/opening_cast/GrandmasterShen_audio.uploaded.json).
	ShenAirTear = "rbxassetid://99024352933650", ShenBeadClick = "rbxassetid://79740303875604", ShenBeadLaunch = "rbxassetid://137249132163870", ShenBowedMetal = "rbxassetid://85328741462094",
	ShenBreathIntake = "rbxassetid://127062991110015", ShenBronzeContact = "rbxassetid://86716304278496", ShenClothRustle = "rbxassetid://72713305812421", ShenFalter = "rbxassetid://138781759573903",
	ShenGrowlExhale = "rbxassetid://84565434576697", ShenJadeChime = "rbxassetid://131113586075603", ShenLandImpact = "rbxassetid://88151905530507", ShenLowSweep = "rbxassetid://95100296507983",
	ShenRoar = "rbxassetid://117956831176106", ShenScrape = "rbxassetid://72889003724215", ShenSteelAir = "rbxassetid://112456288497359", ShenTensionRise = "rbxassetid://101196247814014",
	-- Moderated overworld landmark sound effects (2026-11-22, assets/OVERWORLD_AUDIO_UPLOADED.json).
	VesperBellGreat = "rbxassetid://128702221998510",
	VesperBellDistant = "rbxassetid://92658341982807",
	VesperWindSpires = "rbxassetid://74361622397313",
	VesperGateCreak = "rbxassetid://106418274898730",
	VesperGateSlam = "rbxassetid://119324656990868",
	VesperChain = "rbxassetid://88467400282494",
	VesperTorch = "rbxassetid://108311378068953",
	VesperCryptDrips = "rbxassetid://131448820002734",
	VesperRain = "rbxassetid://103863806061212",
	VesperChoir = "rbxassetid://106668797426143",
	VesperStoneDoor = "rbxassetid://74200473418156",
	VesperGargoyle = "rbxassetid://76189483075453",
	VesperRaven = "rbxassetid://87773898781698",
	BasinGong = "rbxassetid://137194649933625",
	BasinRibbons = "rbxassetid://111650986154482",
	BasinLake = "rbxassetid://102143866785254",
	BasinWaterfall = "rbxassetid://97819091093033",
	BasinRainTunnel = "rbxassetid://87105848281281",
	BasinBirdsInsects = "rbxassetid://88022528365588",
	BasinBoat = "rbxassetid://79887850462943",
	BasinChimes = "rbxassetid://100008474423569",
	FrostmereBlizzard = "rbxassetid://92117244492279",
	FrostmereIceCrack = "rbxassetid://83676906288166",
	AmberfallRoar = "rbxassetid://112448285053190",
	SaltreachSurf = "rbxassetid://101880220175941",
	AshenStairWind = "rbxassetid://131006012808636",
	TelegraphPerilous = "rbxassetid://70995263054593", -- the boss perilous warning sting, take g (creator yes 20 Dec; agy 5/5)
	CourtVeilHush = "rbxassetid://96074540487321", -- the court gate veil's own hush (creator yes 20 Dec; SFX_AUDITIONS section 42)
	-- win-87 beds and score (ElevenLabs, Approved 2026-11-24); ForestDay is the win-11 bed.
	ForestDay = "rbxassetid://105210588065430",
	ForestNight = "rbxassetid://121210729145538",
	SnowNight = "rbxassetid://73935634830381",
	ThemeDay = "rbxassetid://106605846831693",
	ThemeNight = "rbxassetid://115707864004169",
	ThemeVesperhold = "rbxassetid://116441703915606",
	Discovery = "rbxassetid://115536619279909", -- win-89 discovery stinger (ElevenLabs, Approved 2026-11-24)
	-- R&D slice voice, combat cues and forge bed (ElevenLabs, uploaded 2026-12-02, assets/RD_SLICE_AUDIO_UPLOADED.json).
	-- A slot stays blank until its readback shows Approved; callers skip a blank slot. All 35 read Approved on 2026-12-02.
	BladeClash = "rbxassetid://73188102636175",
	Deflect = "rbxassetid://86842949803985",
	HeavyImpactArmour = "rbxassetid://125569388428401",
	EnemyDefeat = "rbxassetid://88278404982505",
	PlayerHurt = "rbxassetid://91274351310929",
	StanceBreak = "rbxassetid://100901454652715",
	HeartbeatLowHealth = "rbxassetid://119049957471354",
	AnvilHammer = "rbxassetid://83161669126853",
	ForgeInterior = "rbxassetid://90506498169567",
	Voice_Lin_BellOffer = "rbxassetid://116150027616187",
	Voice_Lin_BellWho = "rbxassetid://87779783052637",
	Voice_Lin_BellAccepted = "rbxassetid://109822460710278",
	Voice_Lin_BellReminder = "rbxassetid://115665299174938",
	Voice_Lin_BellDone = "rbxassetid://101024822758333",
	Voice_Lin_ShenLate = "rbxassetid://115237777864690",
	Voice_Gao_BellOre = "rbxassetid://123359223376368",
	Voice_Gao_BellRing = "rbxassetid://115998713307114",
	Voice_Gao_BellForge = "rbxassetid://81161439911034",
	Voice_Hermit_SevenPoured = "rbxassetid://76542137010618",
	Voice_Hermit_SeventhBell = "rbxassetid://78706631580641",
	Bark_Monk_Sighted = "rbxassetid://135017629861205", -- tagged retake (creator, 20 Dec); was 97794024790301
	Bark_Monk_Falls = "rbxassetid://110634406159885",
	Voice_Gao_Greeting = "rbxassetid://78225790789507",
	Voice_Gao_Armor = "rbxassetid://108484516002232",
	Voice_Gao_Forge = "rbxassetid://86309025790666",
	Voice_Gao_Remembrance = "rbxassetid://131799601514997",
	Voice_Lin_Greeting = "rbxassetid://95251951403090",
	Voice_Lin_Ascend = "rbxassetid://93834646208573",
	Voice_Lin_Shen = "rbxassetid://137519126605743",
	Voice_Lin_Release = "rbxassetid://80074851354432",
	Voice_Lin_Summons = "rbxassetid://138964863605555",
	Voice_Lin_Postgame = "rbxassetid://130950601810041",
	Voice_Hermit_Greeting = "rbxassetid://73878817282037",
	Voice_Hermit_GreetingBells = "rbxassetid://73878817282037", -- the same spoken greeting, with the bell choice added
	Voice_Hermit_Trade = "rbxassetid://108544647304841",
	Voice_Hermit_Weakness = "rbxassetid://119655910739138",
	-- The prologue, read by Lin (outputs/research/opening-voice/OPENING_VO.md). Ids come from assets/OPENING_VO_UPLOADED.json,
	-- Approved rows only; a blank slot plays nothing and the cards keep their beat.
	Voice_Opening_1 = "rbxassetid://103522478670124",
	Voice_Opening_2 = "rbxassetid://73913776420918",
	Voice_Opening_3 = "rbxassetid://98789531685352",
	Voice_Opening_4 = "rbxassetid://100419246892003",
	-- One cue per beat of the new opening (OpeningController; none for the Duel). assets/SFX_DEC19_UPLOADED.json, Approved 19 Dec.
	Opening_Cutscene = "rbxassetid://96506326438359",
	Opening_Fall = "rbxassetid://71915460459948",
	Opening_Thread = "rbxassetid://80212112557581",
	Opening_Wake = "rbxassetid://75588907880110",
	-- ElevenLabs sound effects (outputs/research/sfx-auditions-2026-12/SFX_AUDITIONS.md). Ids come from
	-- assets/SFX_AUDITIONS_UPLOADED.json; the footstep slices are listed in SfxCues.
	Deathblow = "rbxassetid://128601330262161",
	TelegraphDeflect = "rbxassetid://125898685756737",
	StepsStone = "rbxassetid://107554569132087",
	StepsSnow = "rbxassetid://86235133380319",
	StormHeightWind = "rbxassetid://126507864916852",
	-- Skarn (WyrmSounds keys): ElevenLabs takes, uploaded and approved 10 Dec 19:22; ledger assets/SKARN_SFX_UPLOADED.json.
	-- Trimmed and levelled, each plays from 0; GlideWind is a seamless 3.52 s loop.
	Skarn_WingBeatA = "rbxassetid://71614739409704",
	Skarn_GlideWind = "rbxassetid://133014343787788",
	Skarn_DiveScream = "rbxassetid://121339796835192",
	Skarn_Roar = "rbxassetid://108733711007851",
	Skarn_BreathRoar = "rbxassetid://79072708034441",
	Skarn_WingSweepWhoosh = "rbxassetid://129394466913284",
	-- Boss lines and vocal sounds (BossVoiceCues, WyrmSounds, WyrmEffects): uploaded 19 Dec 2026 on the creator's yes;
	-- ledger assets/SFX_DEC19_UPLOADED.json, SFX_AUDITIONS section 34.
	Bulwark_ChainDrag = "rbxassetid://84715228195784", Bulwark_FurnaceOut = "rbxassetid://92471473963879", Bulwark_HelmSnort = "rbxassetid://99666184891544",
	Bulwark_ShieldBite = "rbxassetid://124821902847270", Cairn_HitGroan = "rbxassetid://124050568572179", Cairn_WakingBreath = "rbxassetid://82498005142920",
	Hester_HitBreath = "rbxassetid://107268623454769", Hester_HitHiss = "rbxassetid://87913432828029", Skarn_RainSteam = "rbxassetid://112696894621078",
	Skarn_Rumble = "rbxassetid://120087721595324", Skarn_StormFall = "rbxassetid://98479246074753", Voice_Anselm_Defeat = "rbxassetid://128683512069123",
	Voice_Anselm_Hit = "rbxassetid://80495405944507", Voice_Anselm_Intro = "rbxassetid://120151181585723", Voice_Anselm_Phase = "rbxassetid://78136267069149",
	Voice_Anselm_Taunt1 = "rbxassetid://71998514108038", Voice_Anselm_Taunt2 = "rbxassetid://75005351471747", Voice_Anselm_Taunt3 = "rbxassetid://119699330400948",
	Voice_Anselm_Victory = "rbxassetid://126771542520754", Voice_Bulwark_Intro = "rbxassetid://99171816099245", Voice_Bulwark_Oath = "rbxassetid://114755388254649",
	Voice_Cairn_Intro = "rbxassetid://127046535872876", Voice_Cairn_Kneel = "rbxassetid://71404865603129", Voice_Cairn_Taunt1 = "rbxassetid://89314061475552",
	Voice_Cairn_Taunt2 = "rbxassetid://123984504307217", Voice_Cairn_Taunt3 = "rbxassetid://104136484055768", Voice_Cairn_Victory = "rbxassetid://79874192705111",
	Voice_Hester_Defeat = "rbxassetid://108602043452366", Voice_Hester_Intro = "rbxassetid://79754320103493", Voice_Hester_Phase = "rbxassetid://116324303610927",
	Voice_Hester_Taunt1 = "rbxassetid://132023762941447", Voice_Hester_Taunt2 = "rbxassetid://111584955333477", Voice_Hester_Taunt3 = "rbxassetid://131879753194812",
	Voice_Hester_Victory = "rbxassetid://99573482308198", Voice_Voss_Fall = "rbxassetid://79121969818019", Voice_Voss_Intro = "rbxassetid://99581913420992",
	Voice_Voss_Oath = "rbxassetid://122734234773244", Voice_Voss_Taunt1 = "rbxassetid://113585262819582", Voice_Voss_Taunt2 = "rbxassetid://103214624806898",
	Voice_Voss_Taunt3 = "rbxassetid://118157207294575", Voice_Voss_Victory = "rbxassetid://101042471984502", Drust_Breath = "rbxassetid://132144417574091",
	Drust_Call = "rbxassetid://122114104841199", Drust_Click = "rbxassetid://111255332037070", Drust_Hiss = "rbxassetid://107675620185862",
	-- Drust's attack sounds (GameFeel Swing_<Actor>_<Move>, b398ab2f) and phase-2 hiss; creator's yes 19 Dec, ledger assets/SFX_DRUST19_UPLOADED.json
	Swing_VenerableBaize_MeteorPounce = "rbxassetid://101423138854409", Swing_VenerableBaize_FeralClaws = "rbxassetid://96296948195883", Swing_VenerableBaize_RidgeMaw = "rbxassetid://110619763184629", Drust_HitHissP2 = "rbxassetid://77024837227374",
	Drust_Huff = "rbxassetid://86258885478461", Drust_RoarCrimson = "rbxassetid://121273682210071", Drust_RoarWake = "rbxassetid://91113753509488",
	Drust_Rumble = "rbxassetid://105342693432499", Skarn_HitGruntA = "rbxassetid://122347887535229", Skarn_HitGruntB = "rbxassetid://82611334849026",
	Skarn_HitGruntC = "rbxassetid://134502938639647", Skarn_BoltStrike = "rbxassetid://118518405704228", Skarn_GroundImpact = "rbxassetid://96399514653831",
	-- Hester's blink (WuEffects; _P2 in phase 2): uploaded 19 Dec 2026 on the creator's yes; ledger
	-- assets/SFX_WUBLINK19_UPLOADED.json, SFX_AUDITIONS section 35.
	WuArrive_P2 = "rbxassetid://101929218779627", WuArrive = "rbxassetid://139976064631247", WuTeleportGather_P2 = "rbxassetid://129008448088152",
	WuTeleportGather = "rbxassetid://99751467102691", WuVanish_P2 = "rbxassetid://105871222985666", WuVanish = "rbxassetid://71853710961268",
	-- Group B (creator, 20 Dec, "Upload all 30"; ledger assets/SFX_GROUPB20_UPLOADED.json, SFX_AUDITIONS section 38).
	-- Cairn's rock magic: Titan clip markers RockGrow1 / clip start / landing / Impact (section 18). Skarn voice: WyrmSounds.
	Cairn_BoulderBurst = "rbxassetid://108775058670144", Cairn_HammerBite = "rbxassetid://103886835792031", Cairn_RipHeave = "rbxassetid://96728780944894", Cairn_RockGrow = "rbxassetid://95232452892270",
	Skarn_DeathCry = "rbxassetid://112671872078198", Skarn_DeathblowCry = "rbxassetid://87572506655884", Skarn_PostureGroan = "rbxassetid://123982280378221",
	-- Boss stingers: no player yet; sync by the lead in outputs/research/sfx-auditions-2026-12/stingers/leads.json (Intro_Shen: minus 0.171 s).
	Stinger_BossVictory = "rbxassetid://112164545249575", Stinger_Deathblow = "rbxassetid://76352236404430", Stinger_Enrage_Twins = "rbxassetid://138873129174019",
	Stinger_Intro_Baize = "rbxassetid://94312231359783", Stinger_Intro_Shen = "rbxassetid://99788651863036", Stinger_Intro_Titan = "rbxassetid://77028991708696",
	Stinger_Intro_Twins = "rbxassetid://135646776537800", Stinger_Intro_Wu = "rbxassetid://97794129792236", Stinger_Intro_Wyrm = "rbxassetid://101851708507810",
	Stinger_MinibossReward = "rbxassetid://94253457360471", Stinger_Phase_Baize = "rbxassetid://130395677386125", Stinger_Phase_Shen = "rbxassetid://84426684869668",
	Stinger_Phase_Wu = "rbxassetid://75049470946647", Stinger_Sig_Baize = "rbxassetid://100937521269043", Stinger_Sig_Bull = "rbxassetid://74614102266272",
	Stinger_Sig_Shen = "rbxassetid://128916986985448", Stinger_Sig_Titan = "rbxassetid://137382472672442", Stinger_Sig_Wu = "rbxassetid://84780426457174",
	Stinger_Sig_Wyrm = "rbxassetid://121107664252855", Stinger_SignatureFinisher = "rbxassetid://107557904603174", Stinger_Ult_BlazingSun = "rbxassetid://93584813171808",
	Stinger_Ult_Supernova = "rbxassetid://75780734670370",
	-- Boss footfalls (SfxCues.BossStep keys): one step each, plays from 0; ledger assets/BOSS_STEP_SFX_UPLOADED.json.
	DrustPaw = "rbxassetid://98580104323164",
	CairnFootfall = "rbxassetid://118350916034375",
	-- Ground footsteps (SfxCues.StepRegions keys, section 26); ledger assets/GROUND_STEP_SFX_UPLOADED.json.
	StepsDirt = "rbxassetid://132823257763618", StepsGrass = "rbxassetid://91863947051296", StepsSand = "rbxassetid://110918551852240",
	StepsMud = "rbxassetid://78703723887820", StepsWood = "rbxassetid://73556740552335", StepsWater = "rbxassetid://84749956469225",
	-- Combat's named cues (outputs/combat-system-2026-12-07/CUE_NAMES.md) and body sounds, sections 27-28; ledger
	-- assets/ACTION_SFX_UPLOADED.json. Each plays in place of today's cue; a name with no id keeps today's cue.
	Swing_Unarmed = "rbxassetid://115420092686081",
	Swing_Jian = "rbxassetid://92648432885997",
	Swing_Dao = "rbxassetid://81957573210662",
	Swing_Guandao = "rbxassetid://124946293459473",
	Swing_Odachi = "rbxassetid://73959971437834",
	Swing_TwinDaggers = "rbxassetid://119174462037252",
	Swing_ChainScythe = "rbxassetid://83336534539607",
	Swing_WarFan = "rbxassetid://116746534551730",
	Swing_Catalyst = "rbxassetid://126902673225177",
	Swing_PrayerOfTheDefiled = "rbxassetid://77435502167545",
	Dodge_Player = "rbxassetid://119734866960689",
	Jump_Player = "rbxassetid://124628753170227",
	Land_Player = "rbxassetid://128928282467550",
	HealDrink = "rbxassetid://76075036707745",
	HealLand = "rbxassetid://71921761470433",
	GuardBreakShatter = "rbxassetid://124353211336715",
	StanceBreakStumble = "rbxassetid://88300542485652",
	GraveDig = "rbxassetid://105881785199771",
	Swing_CalamityBoneCleaver = "rbxassetid://73959971437834", -- swings like the Odachi, as its clips do
	Swing_HeavenPiercingGuandao = "rbxassetid://124946293459473", -- swings like the Guandao
	-- A break is named after the defender, so every defender carries the one shatter (GuardBreakShatter) and stumble.
	GuardBreak_Unarmed = "rbxassetid://124353211336715", GuardBreak_Jian = "rbxassetid://124353211336715", GuardBreak_Dao = "rbxassetid://124353211336715", GuardBreak_Guandao = "rbxassetid://124353211336715",
	GuardBreak_Odachi = "rbxassetid://124353211336715", GuardBreak_TwinDaggers = "rbxassetid://124353211336715", GuardBreak_ChainScythe = "rbxassetid://124353211336715", GuardBreak_WarFan = "rbxassetid://124353211336715",
	GuardBreak_Catalyst = "rbxassetid://124353211336715", GuardBreak_PrayerOfTheDefiled = "rbxassetid://124353211336715", GuardBreak_CalamityBoneCleaver = "rbxassetid://124353211336715", GuardBreak_HeavenPiercingGuandao = "rbxassetid://124353211336715",
	GuardBreak_CorruptWanderingMonk = "rbxassetid://124353211336715", GuardBreak_CursedSwordsman = "rbxassetid://124353211336715", GuardBreak_GraveRobberDigger = "rbxassetid://124353211336715", GuardBreak_SaltRoadBandit = "rbxassetid://124353211336715",
	GuardBreak_StairDeserter = "rbxassetid://124353211336715", GuardBreak_SparringPhantom = "rbxassetid://124353211336715", GuardBreak_HollowBellWarden = "rbxassetid://124353211336715", GuardBreak_GraveRobberCaptain = "rbxassetid://124353211336715",
	GuardBreak_TollCaptain = "rbxassetid://124353211336715", GuardBreak_DeserterQuartermaster = "rbxassetid://124353211336715", GuardBreak_GrandmasterShen = "rbxassetid://124353211336715", GuardBreak_VenerableBaize = "rbxassetid://124353211336715",
	GuardBreak_SlumberingTitan = "rbxassetid://124353211336715", GuardBreak_SovereignWu = "rbxassetid://124353211336715", GuardBreak_TwinSentinels = "rbxassetid://124353211336715", GuardBreak_AzureWyrm = "rbxassetid://124353211336715",
	StanceBreak_Unarmed = "rbxassetid://88300542485652", StanceBreak_Jian = "rbxassetid://88300542485652", StanceBreak_Dao = "rbxassetid://88300542485652", StanceBreak_Guandao = "rbxassetid://88300542485652",
	StanceBreak_Odachi = "rbxassetid://88300542485652", StanceBreak_TwinDaggers = "rbxassetid://88300542485652", StanceBreak_ChainScythe = "rbxassetid://88300542485652", StanceBreak_WarFan = "rbxassetid://88300542485652",
	StanceBreak_Catalyst = "rbxassetid://88300542485652", StanceBreak_PrayerOfTheDefiled = "rbxassetid://88300542485652", StanceBreak_CalamityBoneCleaver = "rbxassetid://88300542485652", StanceBreak_HeavenPiercingGuandao = "rbxassetid://88300542485652",
	StanceBreak_CorruptWanderingMonk = "rbxassetid://88300542485652", StanceBreak_CursedSwordsman = "rbxassetid://88300542485652", StanceBreak_GraveRobberDigger = "rbxassetid://88300542485652", StanceBreak_SaltRoadBandit = "rbxassetid://88300542485652",
	StanceBreak_StairDeserter = "rbxassetid://88300542485652", StanceBreak_SparringPhantom = "rbxassetid://88300542485652", StanceBreak_HollowBellWarden = "rbxassetid://88300542485652", StanceBreak_GraveRobberCaptain = "rbxassetid://88300542485652",
	StanceBreak_TollCaptain = "rbxassetid://88300542485652", StanceBreak_DeserterQuartermaster = "rbxassetid://88300542485652", StanceBreak_GrandmasterShen = "rbxassetid://88300542485652", StanceBreak_VenerableBaize = "rbxassetid://88300542485652",
	StanceBreak_SlumberingTitan = "rbxassetid://88300542485652", StanceBreak_SovereignWu = "rbxassetid://88300542485652", StanceBreak_TwinSentinels = "rbxassetid://88300542485652", StanceBreak_AzureWyrm = "rbxassetid://88300542485652",
	-- Hits and blocks per weapon (SFX_AUDITIONS section 30, auditions/dec17/final_picks.sha256); uploaded 18 Dec 2026 on the creator's yes,
	-- ledger assets/SFX_DEC17_UPLOADED.json. Hit_<weapon> serves every move kind but Heavy (CombatCueNames chain).
	Hit_Unarmed = "rbxassetid://77966556000519", Hit_Unarmed_Heavy = "rbxassetid://121267215231649", Block_Unarmed = "rbxassetid://96101672651593",
	Hit_Jian = "rbxassetid://119610002957909", Hit_Jian_Heavy = "rbxassetid://88159522763815", Block_Jian = "rbxassetid://131196534426734",
	Hit_Dao = "rbxassetid://101417118576496", Hit_Dao_Heavy = "rbxassetid://120468197086514", Block_Dao = "rbxassetid://136230725962260",
	Hit_Guandao = "rbxassetid://100420658087533", Hit_Guandao_Heavy = "rbxassetid://83776528754720", Block_Guandao = "rbxassetid://105483076341287",
	Hit_Odachi = "rbxassetid://70410962932289", Hit_Odachi_Heavy = "rbxassetid://112641780059398", Block_Odachi = "rbxassetid://85148626983501",
	Hit_TwinDaggers = "rbxassetid://77634546057229", Hit_TwinDaggers_Heavy = "rbxassetid://72919982490621", Block_TwinDaggers = "rbxassetid://133774374428041",
	Hit_ChainScythe = "rbxassetid://131826344744777", Hit_ChainScythe_Heavy = "rbxassetid://120177589397754", Block_ChainScythe = "rbxassetid://104137824823164",
	Hit_WarFan = "rbxassetid://87489754332304", Hit_WarFan_Heavy = "rbxassetid://119938460148849", Block_WarFan = "rbxassetid://102241361811075",
	Hit_Catalyst = "rbxassetid://127608282166907", Hit_Catalyst_Heavy = "rbxassetid://100481814353511", Block_Catalyst = "rbxassetid://81245032355619",
	Hit_PrayerOfTheDefiled = "rbxassetid://90093114623156", Hit_PrayerOfTheDefiled_Heavy = "rbxassetid://109064052387869", Block_PrayerOfTheDefiled = "rbxassetid://118736900880463",
	Hit_CalamityBoneCleaver = "rbxassetid://74979156476000", Hit_CalamityBoneCleaver_Heavy = "rbxassetid://94605457156457", Block_CalamityBoneCleaver = "rbxassetid://84014687011149",
	Hit_HeavenPiercingGuandao = "rbxassetid://133250176761845", Hit_HeavenPiercingGuandao_Heavy = "rbxassetid://112043719432121", Block_HeavenPiercingGuandao = "rbxassetid://96557013608168",
	-- Midnight Scythe (weapon styles / Expansion own the weapon and its aura) and Skarn's steps (Wyrm owns SfxCues.BossStep).
	Swing_MidnightScythe = "rbxassetid://118301392508005", Swing_MidnightScythe_Heavy = "rbxassetid://96616615416729", Swing_MidnightScythe_WeaponArt = "rbxassetid://135204073175532", Aura_MidnightScythe = "rbxassetid://77464908550917",
	Skarn_Footfall_1 = "rbxassetid://105057655699823", Skarn_Footfall_2 = "rbxassetid://132046785265210", Skarn_Footfall_3 = "rbxassetid://119022264597935", Skarn_Footfall_4 = "rbxassetid://93886042792997",
	Skarn_LopeLand_1 = "rbxassetid://117416796461257", Skarn_LopeLand_2 = "rbxassetid://123309508247299", Skarn_DiveBeat_1 = "rbxassetid://80169687868264", Skarn_DiveBeat_2 = "rbxassetid://120469658288914", Skarn_DiveBeat_3 = "rbxassetid://115145497429706",
}
Assets.Textures = {
	-- CC0 Effekseer samples; uploaded and typed-preloaded 6/6 on 2026-10-26 (assets/GITHUB_UPLOADED.json).
	GithubThunder = "rbxassetid://91094113748034", GithubWind = "rbxassetid://138369746472175", GithubSpark = "rbxassetid://130696775636258",
	GithubThunderHorizontal = "rbxassetid://90786029633700",
	GithubShockwave = "rbxassetid://113620265045402", GithubSmoke = "rbxassetid://106136904847136", GithubFlame = "rbxassetid://91726489235085",
	Ember = "rbxassetid://71210522377346", Smoke = "rbxassetid://118836433841190", Flame = "rbxassetid://109612319904107", Blood = "rbxassetid://130551791057565", BloodStain = "rbxassetid://127759159077031", Rune = "rbxassetid://122602029003354",
	Shockwave = "rbxassetid://83732553901476", Ribbon = "rbxassetid://103002669230055", Leaf = "rbxassetid://79417774806659", LeafScatter = "rbxassetid://85184122225102", CrimsonBranch = "rbxassetid://133941376172785", Ash = "rbxassetid://84748845356339",
}
Assets.Sky = { Back = "rbxassetid://87628549041414", Down = "rbxassetid://103952866093370", Front = "rbxassetid://77637140898450", Left = "rbxassetid://83782412023406", Right = "rbxassetid://126646523881532", Up = "rbxassetid://94728124992475" }
-- Golden-hour Shrine sky (tools/assets/make_sunset_sky.py; assignment verified in Studio, assets/LOBBY_SKY_UPLOADED.json).
Assets.SunsetSky = { Front = "rbxassetid://108067720936233", Back = "rbxassetid://91892434596631", Left = "rbxassetid://132527418910759", Right = "rbxassetid://135495662234371", Up = "rbxassetid://111642714464286", Down = "rbxassetid://118353493252474" }
-- Volume multipliers for owned ids (SpatialAudio.play). The 19 Dec late-hit retakes bring the peak forward under the same
-- -3 dBTP ceiling and land quieter than the takes they replace; the creator chose a louder Sound over limiting the file.
-- Each factor is 10^(live LUFS - retake LUFS)/20, for the retakes more than 1 dB apart (SFX_AUDITIONS section 34).
Assets.AudioGain = {
	Hit_CalamityBoneCleaver_Heavy = 1.36, Hit_Catalyst = 2.51, Hit_ChainScythe = 1.51, Hit_ChainScythe_Heavy = 1.36,
	Hit_Dao = 1.88, Hit_Jian = 1.95, Hit_Odachi = 1.24, Hit_PrayerOfTheDefiled = 2.40, Hit_TwinDaggers = 2.43,
	Hit_TwinDaggers_Heavy = 1.64, Hit_Unarmed_Heavy = 1.84,
	-- Group B (agy, 20 Dec): dB as gain. Cairn_BoulderBurst +3, stingers Intro_Wu +7, Intro_Wyrm -4.5, Sig_Shen +5.5, Sig_Bull +4.5, Ult_BlazingSun -2.
	-- styl-vfx take g2d (20 Dec): Skarn's arrival landed only 3-6 dB over the boss score at 40 studs; +4 dB each.
	Skarn_BoltStrike = 1.58, Skarn_GroundImpact = 1.58,
	Cairn_BoulderBurst = 1.41, Stinger_Intro_Wu = 2.24, Stinger_Intro_Wyrm = 0.60, Stinger_Sig_Shen = 1.88, Stinger_Sig_Bull = 1.68,
	Stinger_Ult_BlazingSun = 0.79,
}
Assets.Limits = { Voices = 32, Bursts = 16, Shards = 96, Stains = 20, TrailActors = 24, Scenery = 100 }
return table.freeze(Assets)
