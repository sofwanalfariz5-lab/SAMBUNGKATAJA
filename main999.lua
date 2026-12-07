--[[
    ============================================================================
    Sambung Kata Smart AI & Auto-Type v4.2.0 (100% Free & Open Source - MIT)
    ============================================================================
    Repository   : https://github.com/sofwanalfariz5-lab/NEW
    UI Library   : WindUI Open-Source (https://github.com/Footagesus/WindUI)
    Core Logic   : 100% V19/V27 Auto-Join Table Smart + Background Cloud Sync
                   + Multi-Target Suffix + Quick-Pick Word Pool + Hybrid
                   Real-Time O(1) PrefixCount + HARD_SUFFIX + Stage + Opponent
                   Pattern Reader + 2-Ply Lookahead + Anti-Repeat + 7 Modes
    Typing Engine: Fixed Zero Double-Letter Remote Native + Humanize Typo Fix
                   + VirtualInputManager Fallback (All Executors PC & Mobile)
    KBBI Sources : 121.641 kata bersih (KBBI v6.1.0 + Biasaemail + damzaky +
                   Sastrawi + geovedi + Hidayathamir + prodhokter)
    Validation   : Lazy On-Demand API (contek-sambung-kata.vercel.app) +
                   Append-Only Persistent Cache + Self-Healing Game Blacklist
    License      : MIT
    ============================================================================
]]

-- Cleanup instance lama jika script dijalankan ulang (anti-dobel UI, loop, & event listener)
if type(_G._SambungKataCleanup) == "function" then
	pcall(_G._SambungKataCleanup)
	task.wait(0.15)
end

-- ============================================================================
-- 1. SAFE CROSS-EXECUTOR SERVICES & HELPERS
-- ============================================================================
local cloneref = cloneref or clonereference or function(obj)
	return obj
end

local Services = {
	Players = cloneref(game:GetService("Players")),
	ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage")),
	HttpService = cloneref(game:GetService("HttpService")),
	VirtualInputManager = cloneref(game:GetService("VirtualInputManager")),
	UserInputService = cloneref(game:GetService("UserInputService")),
	RunService = cloneref(game:GetService("RunService")),
	Workspace = cloneref(game:GetService("Workspace")),
}

local LocalPlayer = Services.Players.LocalPlayer or Services.Players.PlayerAdded:Wait()
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local function clampNumber(val, minVal, maxVal)
	if math.clamp then
		return math.clamp(val, minVal, maxVal)
	end
	if val < minVal then
		return minVal
	elseif val > maxVal then
		return maxVal
	end
	return val
end

-- ============================================================================
-- 2. KONFIGURASI REPOSITORY, STORAGE, API & PENGATURAN USER
-- ============================================================================
local Config = {
	RepoOwner = "sofwanalfariz5-lab",
	RepoName = "NEW",
	RepoBranch = "main",
	ScriptVersion = "4.2.0",

	CacheFolder = "SambungKata_v4",
	Files = {
		Clean = "kbbi_clean.txt",
		Gold = "kbbi_gold.txt",
		Extended = "kbbi_extended.txt",
		Common = "kbbi_common.txt",
		TidakBaku = "kbbi_tidak_baku.txt",
		CacheValid = "cache_valid.txt",
		CacheInvalid = "cache_invalid.txt",
		GameBlacklist = "game_blacklist.txt",
		IndexUsed = "index_used.txt",
		SuffixProfiles = "suffix_profiles.json",
		Meta = "meta.json",
		Checkpoint = "checkpoint.txt",
	},

	ApiKamusBase = "https://contek-sambung-kata.vercel.app/api/kamus?text=",
	WatchdogTimeout = 14,
	MaxIndexPrefixLen = 4,
	TopNCandidates = 5,
	MaxApiProbesPerTurn = 3,
	ApiCooldownSeconds = 30,

	WindUiUrls = {
		"https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
		"https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
	},

	UpstreamWordlists = {
		biasaemail_clean = "https://raw.githubusercontent.com/Biasaemail/SAMBUNG-KATA/refs/heads/main/wordlistCLEAN.txt",
		kbbi_v6 = "https://raw.githubusercontent.com/aryakdaniswara/kbbi-v6-wordlist/refs/heads/main/all_entries_v6.1.0.txt",
		damzaky_list = "https://raw.githubusercontent.com/damzaky/kumpulan-kata-bahasa-indonesia-KBBI/master/list_1.0.0.txt",
		damzaky_legacy = "https://raw.githubusercontent.com/damzaky/kumpulan-kata-bahasa-indonesia-KBBI/master/legacy/indonesian-words.txt",
		sastrawi_dasar = "https://raw.githubusercontent.com/sastrawi/sastrawi/master/data/kata-dasar.txt",
		geovedi_kbbi3 = "https://raw.githubusercontent.com/geovedi/indonesian-wordlist/master/01-kbbi3-2001-sort-alpha.lst",
		prodhokter_baku = "https://raw.githubusercontent.com/prodhokter/dataset-kbbi-indonesia/master/kata-baku-tidak-baku.csv",
	},

	-- Pengaturan interaktif user (mencakup seluruh fitur V19 + v4.2)
	AutoDetect = true,
	AutoType = true,
	AutoRetry = true,
	AutoJoin = false,
	CloudAutoSync = true,
	HumanizeTyping = true,
	SimulateTypos = true,
	TypoChancePct = 12,
	LazyApiEnabled = true,
	UseExtendedDict = true,
	BlockTidakBaku = false,
	RequireLongerThanPrefix = true,
	EnableLookahead = true,
	AntiRepeatEnabled = true,
	DebugLog = false,

	SpeedName = "Natural (Rekomendasi)",
	TypingDelayMs = 70,         -- Slider langsung 1-900ms (sinkron dengan preset kecepatan)
	TargetSuffixRaw = "",
	Playstyle = "Smart Endgame (Jebakan Mematikan)",
	ChainMode = "Auto (Ikuti Stage & Pola Lawan)",
	SubmitMode = "Auto (Remote Native -> Keyboard)",
	StartDelayMs = 160,
	MaxRetries = 6,
}

Config.RepoUrl = "https://github.com/" .. Config.RepoOwner .. "/" .. Config.RepoName
Config.PrimaryDbBases = {
	"https://raw.githubusercontent.com/" .. Config.RepoOwner .. "/" .. Config.RepoName .. "/" .. Config.RepoBranch .. "/database",
	"https://raw.githubusercontent.com/" .. Config.RepoOwner .. "/sambung-kata/" .. Config.RepoBranch .. "/database",
}

-- ============================================================================
-- 3. KONSTANTA, HARD_SUFFIX KBBI, EMERGENCY WORDS, KEYCODES & PRESETS
-- ============================================================================
local Constants = {
	-- HARD_SUFFIX: akhiran langka berbasis analisis linguistik KBBI (skor 1-10, makin tinggi = makin mematikan)
	HardSuffix = {
		-- Konsonan ganda / kluster yang hampir mustahil jadi awalan bahasa Indonesia
		["tt"] = 10, ["rr"] = 10, ["nn"] = 10, ["ll"] = 10, ["mm"] = 10,
		["pp"] = 10, ["bb"] = 10, ["dd"] = 10, ["gg"] = 10, ["kk"] = 10,
		-- Kluster konsonan akhir yang sangat sulit dilanjut
		["rt"] = 9, ["lt"] = 9, ["st"] = 9, ["nt"] = 9, ["kt"] = 9, ["ft"] = 9, ["pt"] = 9,
		["rks"] = 10, ["lks"] = 10, ["nks"] = 10, ["rpt"] = 10, ["mpt"] = 10, ["rps"] = 10,
		["rf"] = 9, ["lf"] = 9, ["nf"] = 8, ["rb"] = 9, ["lb"] = 9, ["rq"] = 10, ["lq"] = 10,
		["rl"] = 9, ["lk"] = 9, ["rk"] = 9, ["sk"] = 8, ["nk"] = 7, ["ns"] = 8, ["rs"] = 8,
		-- Huruf asing yang sangat jarang jadi awalan
		["q"] = 9, ["x"] = 9, ["z"] = 7, ["f"] = 6, ["v"] = 6,
		["xz"] = 10, ["gx"] = 10, ["ax"] = 9, ["ix"] = 9, ["ox"] = 10, ["ux"] = 10,
		-- Kluster vokal / diftong langka
		["au"] = 6, ["oo"] = 8, ["ea"] = 7, ["oa"] = 7, ["ae"] = 8, ["ue"] = 7, ["ui"] = 7, ["oi"] = 8,
		-- Akhiran kata serapan & ilmiah mematikan
		["ex"] = 9, ["dex"] = 9, ["lex"] = 9, ["tex"] = 9, ["eks"] = 9, ["iks"] = 9, ["oks"] = 9,
		["ks"] = 8, ["ps"] = 8, ["if"] = 8, ["oid"] = 9, ["ism"] = 9, ["ion"] = 7,
		["ly"] = 8, ["cy"] = 9, ["ry"] = 7, ["sy"] = 7, ["ty"] = 7, ["ny"] = 7, ["kh"] = 7,
		["psy"] = 10,
		-- Akhiran 3 huruf yang sangat langka sebagai awalan
		["lea"] = 9, ["tid"] = 9, ["rah"] = 8, ["hoi"] = 9, ["die"] = 9,
		["agi"] = 8, ["pao"] = 9, ["graf"] = 9, ["isme"] = 9,
		-- Konsonan + h (tidak ada kata Indo berawalan rh, lh, nh)
		["rh"] = 9, ["lh"] = 9, ["nh"] = 9, ["sh"] = 7, ["th"] = 7,
		-- Vokal + h
		["ah"] = 6, ["oh"] = 8, ["ih"] = 7, ["uh"] = 8,
	},

	EmergencyWords = {
		a = { "ada", "akan", "anak", "atas", "adat", "akal", "alam", "ambil", "angin", "apel", "ayam", "air", "awan", "aktif", "abadi" },
		b = { "baru", "bisa", "buat", "baik", "bagi", "bawa", "beda", "beri", "bukan", "bulan", "benar", "besar", "bakso" },
		c = { "cara", "coba", "cari", "cerita", "cukup", "calon", "cabang", "cahaya", "cepat", "cuaca", "cerdas", "cilok" },
		d = { "dari", "dalam", "dapat", "darah", "dasar", "daya", "depan", "demi", "dekat", "desa", "dunia" },
		e = { "enak", "emas", "elang", "empat", "ekor", "efek", "edisi", "ekonomi", "ejaan", "elok", "energi" },
		f = { "fakta", "fisik", "fungsi", "faktor", "forum", "formal", "fokus", "foto", "fase", "figur", "filsafat" },
		g = { "guna", "guru", "gaya", "gerak", "gambar", "garis", "ganti", "gabung", "ganda", "gagal", "garam", "gawai" },
		h = { "hal", "hari", "hasil", "hidup", "harga", "huruf", "hutan", "harap", "hakim", "halus", "hukum" },
		i = { "itu", "ini", "ikut", "ingin", "ingat", "ilmu", "iman", "indah", "izin", "ikat", "iklim" },
		j = { "juga", "jadi", "jalan", "jauh", "jenis", "jelas", "jumlah", "jawab", "jiwa", "jaga", "janji" },
		k = { "kali", "kata", "kita", "kerja", "karena", "kuat", "kunci", "kulit", "kalau", "kabar", "kamus", "kantor", "kantin" },
		l = { "lalu", "lebih", "lain", "langkah", "lihat", "luar", "lagi", "lokasi", "lahir", "lemah", "langit" },
		m = { "maka", "masa", "mau", "milik", "mulai", "malam", "mata", "modal", "masuk", "masih", "makan", "mantan" },
		n = { "nama", "negara", "nilai", "nyata", "napas", "nalar", "niat", "naik", "normal", "nada", "nasihat" },
		o = { "oleh", "orang", "obat", "objek", "operasi", "optimal", "otak", "olah", "omong", "opsi", "ombak" },
		p = { "pada", "para", "pagi", "punya", "pakai", "pikir", "pola", "peran", "pesan", "perlu", "praktik" },
		q = { "qari", "qariah", "qasar", "qiraah", "qiraat", "qudsi", "quran" },
		r = { "rasa", "rata", "rakyat", "ruang", "rencana", "riset", "risiko", "ramah", "rapi", "ramai", "rumah" },
		s = { "satu", "sudah", "sama", "semua", "sabar", "sistem", "situasi", "sisi", "sakit", "saran", "strategi" },
		t = { "tetapi", "tidak", "tahun", "tempat", "tugas", "tujuan", "teknik", "tanda", "tepat", "terus", "tanah" },
		u = { "untuk", "uang", "usaha", "utama", "urusan", "unit", "upaya", "ulang", "umum", "ungkap", "udara" },
		v = { "visi", "valid", "variasi", "versi", "verbal", "vital", "virtual", "vaksin", "vektor", "volume" },
		w = { "waktu", "wajib", "warga", "wilayah", "wajar", "warisan", "warna", "wanita", "wahana", "wacana" },
		x = { "xilofon", "xenia", "xenofobia", "xenolit", "xantena", "xantofil" },
		y = { "yang", "yaitu", "yakni", "yakin", "yayasan", "yudisial", "yatim", "yodium", "yaksa" },
		z = { "zakat", "zona", "zaman", "ziarah", "zalim", "zahid", "zabur", "zaitun" },
	},

	RejectUsedKeywords = {
		"sudah dipakai", "sudah digunakan", "telah dipakai", "telah digunakan",
		"already used", "kata yang sama", "kata duplikat", "duplicate",
	},

	RejectInvalidKeywords = {
		"tidak valid", "kata salah", "wrong", "invalid", "kata tidak",
		"tidak ditemukan", "tidak terdaftar", "bukan kata", "kata gagal",
		"salah kata", "tidak ada", "kata anda", "not found", "not in dictionary",
		"terlalu pendek", "too short", "harus diawali", "must start with", "tidak sesuai",
	},

	AnchorStopwords = {
		HURUF = true, KATA = true, INI = true, ITU = true, YANG = true,
		ADALAH = true, DENGAN = true, WITH = true, LETTER = true, WORD = true,
		YOUR = true, TURN = true, MULAI = true, START = true, AWALAN = true,
		SAMBUNG = true, BERIKUT = true, SELANJUTNYA = true, DARI = true,
	},

	IgnoredUiWords = {
		PLAY = true, SHOP = true, MENU = true, SKIP = true, PASS = true, STOP = true,
		EXIT = true, CHAT = true, BACK = true, JOIN = true, HELP = true, INFO = true,
		HOME = true, MUTE = true, AUTO = true, WIN = true, LOSE = true, AFK = true,
		VIP = true, NEW = true, PRO = true, LOBBY = true, READY = true, START = true,
		CLOSE = true, NEXT = true, DONE = true, SEND = true, OK = true, YES = true,
		NO = true, BUY = true, SELL = true, GIFT = true, CODE = true, FREE = true,
		NEWS = true, VOTE = true, KICK = true, TEAM = true, SOLO = true, DUO = true,
		GAME = true, TIME = true, WAIT = true, GO = true, ROUND = true, SCORE = true,
		RANK = true, BEST = true, TOP = true, KILL = true, DEAD = true, LIVE = true,
		HOST = true, ROOM = true, HIDE = true, SHOW = true, SAVE = true, LOAD = true,
		EDIT = true, COPY = true, LOCK = true, OPEN = true, TIPS = true, RULE = true,
		RULES = true, STATS = true, SKIN = true, SKINS = true, STORE = true, TRADE = true,
		QUEST = true, DAILY = true, CLAIM = true, BONUS = true, LUCKY = true, SPIN = true,
		COINS = true, CASH = true, GEMS = true, GOLD = true, XP = true, LVL = true,
		LEVEL = true, MAX = true, MIN = true, ON = true, OFF = true, MAIN = true,
		MULAI = true, KELUAR = true, TOKO = true, SKOR = true, WAKTU = true, RONDE = true,
		KALAH = true, MENANG = true, SIAP = true, TUTUP = true, BUKA = true, KIRIM = true,
		HAPUS = true, RESET = true, ULANG = true, LANJUT = true, TUNGGU = true,
		FPS = true, MVP = true, PTS = true, HP = true, GG = true, EZ = true,
		SFX = true, BGM = true, HUD = true, PING = true, MS = true, LEFT = true,
	},

	IgnoredScreenGuiPrefixes = {
		"WindUI", "LynxGui", "ResultUI", "Chat", "BubbleChat",
		"Freecam", "Topbar", "RobloxGui", "Backpack", "PlayerList",
	},

	SingleSuffixOptions = {
		"A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
		"N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
	},

	DoubleSuffixOptions = {
		"AH", "OH", "IH", "UH", "KS", "PS", "PT", "RT", "LT", "ST", "NT", "KT", "IF",
		"RH", "LH", "NH", "NG", "NY", "KH", "SY", "AX", "EX", "IX", "OX", "UX", "OI", "AE",
	},

	TripleSuffixOptions = {
		"EKS", "IKS", "OKS", "RKS", "LKS", "NKS", "RPT", "MPT", "RPS",
		"DEX", "LEX", "TEX", "PSY", "OID", "ISM", "ION", "LEA", "TID", "HOI", "DIE",
	},

	KeycodeMap = {
		a = Enum.KeyCode.A, b = Enum.KeyCode.B, c = Enum.KeyCode.C, d = Enum.KeyCode.D,
		e = Enum.KeyCode.E, f = Enum.KeyCode.F, g = Enum.KeyCode.G, h = Enum.KeyCode.H,
		i = Enum.KeyCode.I, j = Enum.KeyCode.J, k = Enum.KeyCode.K, l = Enum.KeyCode.L,
		m = Enum.KeyCode.M, n = Enum.KeyCode.N, o = Enum.KeyCode.O, p = Enum.KeyCode.P,
		q = Enum.KeyCode.Q, r = Enum.KeyCode.R, s = Enum.KeyCode.S, t = Enum.KeyCode.T,
		u = Enum.KeyCode.U, v = Enum.KeyCode.V, w = Enum.KeyCode.W, x = Enum.KeyCode.X,
		y = Enum.KeyCode.Y, z = Enum.KeyCode.Z,
	},

	QwertyNeighbors = {
		a = { "q", "s" }, b = { "v", "n" }, c = { "x", "v" }, d = { "s", "f" },
		e = { "w", "r" }, f = { "d", "g" }, g = { "f", "h" }, h = { "g", "j" },
		i = { "u", "o" }, j = { "h", "k" }, k = { "j", "l" }, l = { "k", "p" },
		m = { "n", "k" }, n = { "b", "m" }, o = { "i", "p" }, p = { "o", "l" },
		q = { "a", "w" }, r = { "e", "t" }, s = { "a", "d" }, t = { "r", "y" },
		u = { "y", "i" }, v = { "c", "b" }, w = { "q", "e" }, x = { "z", "c" },
		y = { "t", "u" }, z = { "a", "x" },
	},

	SpeedPresets = {
		["Slow (Santai)"] = { delay = 0.19, hold = 0.018 },
		["Natural (Rekomendasi)"] = { delay = 0.070, hold = 0.012 },
		["Fast (Cepat)"] = { delay = 0.025, hold = 0.010 },
		["Ultra (Sangat Cepat)"] = { delay = 0.012, hold = 0.008 },
		["Instant (Kilat)"] = { delay = 0.004, hold = 0.005 },
	},

	-- 7 Mode Strategi Modern (gabungan Smart Endgame, Menang Cepat, Natural, Longest, Shortest, Complete Index, Normal)
	PlaystyleModes = {
		"Smart Endgame (Jebakan Mematikan)",
		"Menang Cepat (Pendek + Trap)",
		"Natural / Umum (Rekomendasi)",
		"Longest (Poin Panjang)",
		"Shortest (Kilat Terpendek)",
		"Complete Index (Farm Kata Baru)",
		"Normal (Acak Bervariasi)",
	},

	ChainLengthModes = {
		"Auto (Ikuti Stage & Pola Lawan)",
		"Kunci 1 Huruf (Akhiran 1H)",
		"Kunci 2 Huruf (Akhiran 2H)",
		"Kunci 3 Huruf (Akhiran 3H)",
		"Kunci 4 Huruf (Akhiran 4H)",
	},

	SubmitModes = {
		"Auto (Remote Native -> Keyboard)",
		"Remote Native (PC & Mobile)",
		"Keyboard (VirtualInputManager)",
	},
}

-- ============================================================================
-- 4. STRUCTURED RUNTIME STATE (DB, PERSISTENT CACHE, MATCH & REMOTE STATE)
-- ============================================================================
local DB = {
	allWords = {},
	wordTier = {},
	commonSet = {},
	tidakBakuSet = {},
	validKbbiSet = {},
	prefixIndexByLen = { [1] = {}, [2] = {}, [3] = {}, [4] = {} },
	prefixUnusedByLen = { [1] = {}, [2] = {}, [3] = {}, [4] = {} },
	goldUnusedByLen = { [1] = {}, [2] = {}, [3] = {}, [4] = {} },
	prefixCoverage = { 0, 0, 0, 0 },
	newWordsQueue = {},
	goldCount = 0,
	extendedCount = 0,
	commonCount = 0,
	tidakBakuCount = 0,
	startupLoadMs = 0,
	sourceSummary = "Memuat database KBBI...",
}

local Cache = {
	validSet = {},
	invalidSet = {},
	blacklistSet = {},
	indexUsedSet = {},      -- Riwayat kata yang pernah dipakai akun (untuk mode Complete Index)
	suffixProfiles = {},    -- Profil akhiran kustom tersimpan (suffix_profiles.json)
	validCount = 0,
	invalidCount = 0,
	blacklistCount = 0,
	indexUsedCount = 0,
	checkpointIndex = 1,
	apiCooldownUntil = 0,
	apiTotalCalls = 0,
	apiCacheHits = 0,
	bgSyncEnabled = false,
	bgSyncDelaySec = 1.8,
	bgSyncRunning = false,
}

local State = {
	-- Per-match lifecycle (reset HANYA saat match selesai / match baru mulai!)
	usedWords = {},
	usedCount = 0,
	triedThisTurn = {},
	rejectedThisMatch = {},
	matchState = "IDLE", -- "IDLE" | "ACTIVE" | "ENDED"
	matchNumber = 0,
	roundCount = 0,
	failCount = 0,
	botExecuting = false,
	currentTableName = nil,
	sessionSeed = math.random(1, 99999),
	lastMatchResult = "-",

	-- Opponent Pattern Reader & Anti-Repeat Tracking
	oppPatternHistory = {},
	oppPatternCurrent = 1,
	lastUsedEndings = {},
	crossMatchEndingCount = {},
	crossMatchWordCount = {},

	isAlive = true,
	dictLoaded = false,
	isLoadingDict = false,
	isTyping = false,
	stopRequested = false,
	activeSessionId = 0,
	typingStartTime = nil,

	filter1 = {},
	filter2 = {},
	filter3 = {},
	customSuffixes = {},

	lastDetectedPrefix = "",
	lastDetectMethod = "-",
	lastDetectTime = 0,
	lastTypedWord = nil,
	lastTurnSucceeded = false,
	lastTopCandidates = {},
	lastSearchBestWord = nil,
	lastSearchPrefix = nil,
	typedCharCount = 0,

	totalScore = 0,
	successCount = 0,
	rejectedCount = 0,
}

local RemoteState = {
	remotes = nil,
	hasNative = false,
	matchActive = false,
	isMyTurn = false,
	serverPrefix = "",
	validationResult = nil, -- nil | "SUCCESS" | "USED" | "INVALID" | "ENDED"
	connections = {},
}

local UI = {
	WindUI = nil,
	Window = nil,
	paragStatus = nil,
	paragMatch = nil,
	paragDetect = nil,
	paragWords = nil,
	paragStats = nil,
	paragDictInfo = nil,
	paragCacheInfo = nil,
	paragTestResult = nil,
	paragProfiles = nil,
	quickPickButtons = {},
	quickPickWords = {},
	quickPickPrefix = "",
}

-- ============================================================================
-- 5. CROSS-EXECUTOR HTTP & APPEND-ONLY PERSISTENT FILESYSTEM
-- ============================================================================
local Net = {}

function Net.getRequestFunc()
	if type(request) == "function" then
		return request
	end
	if type(http_request) == "function" then
		return http_request
	end
	if type(syn) == "table" and type(syn.request) == "function" then
		return syn.request
	end
	if type(http) == "table" and type(http.request) == "function" then
		return http.request
	end
	if type(fluxus) == "table" and type(fluxus.request) == "function" then
		return fluxus.request
	end
	return nil
end

function Net.httpGet(url, retries)
	retries = retries or 2
	local lastErr = "HTTP gagal"
	local lastStatus = 0
	local reqFn = Net.getRequestFunc()

	for attempt = 1, retries do
		if reqFn then
			local reqOk, res = pcall(reqFn, {
				Url = url,
				Method = "GET",
				Headers = {
					["Accept"] = "application/json, text/plain, */*",
					["User-Agent"] = "SambungKata-OpenSource/4.1",
				},
			})
			if reqOk and type(res) == "table" then
				local status = tonumber(res.StatusCode or res.Status) or 200
				lastStatus = status
				local body = res.Body
				if status >= 200 and status < 300 and type(body) == "string" and #body > 0 then
					local head = string.sub(body, 1, 32):lower()
					if not head:find("404: not found", 1, true) and not head:find("<!doctype html", 1, true) then
						return true, body, status
					end
					lastErr = "HTTP 404/HTML"
				elseif status == 429 or status == 503 then
					return false, "RATE_LIMIT_" .. tostring(status), status
				else
					lastErr = "HTTP " .. tostring(status)
				end
			else
				lastErr = tostring(res or "request error")
			end
		end

		local ok, body = pcall(function()
			return game:HttpGet(url)
		end)
		if ok and type(body) == "string" and #body > 0 then
			local head = string.sub(body, 1, 32):lower()
			if not head:find("404: not found", 1, true) and not head:find("<!doctype html", 1, true) then
				return true, body, 200
			end
			lastErr = "HTTP 404/HTML"
			lastStatus = 404
		else
			local errStr = tostring(body or "HttpGet error")
			if errStr:find("429", 1, true) then
				return false, "RATE_LIMIT_429", 429
			elseif errStr:find("503", 1, true) then
				return false, "RATE_LIMIT_503", 503
			end
			lastErr = errStr
		end

		if attempt < retries then
			task.wait(0.25 * attempt)
		end
	end

	return false, lastErr, lastStatus
end

local FS = {
	available = (type(readfile) == "function" and type(writefile) == "function"),
}

function FS.path(filename)
	return Config.CacheFolder .. "/" .. filename
end

function FS.ensureFolder()
	if not FS.available then
		return false
	end
	pcall(function()
		if type(isfolder) == "function" and type(makefolder) == "function" then
			if not isfolder(Config.CacheFolder) then
				makefolder(Config.CacheFolder)
			end
		elseif type(makefolder) == "function" then
			makefolder(Config.CacheFolder)
		end
	end)
	return true
end

function FS.exists(filename)
	if not FS.available then
		return false
	end
	local path = FS.path(filename)
	if type(isfile) == "function" then
		local ok, exists = pcall(isfile, path)
		return ok and exists == true
	end
	local ok, content = pcall(readfile, path)
	return ok and type(content) == "string"
end

function FS.read(filename, minBytes)
	if not FS.available then
		return nil
	end
	minBytes = minBytes or 0
	if not FS.exists(filename) then
		return nil
	end
	local ok, content = pcall(readfile, FS.path(filename))
	if ok and type(content) == "string" and #content >= minBytes then
		return content
	end
	return nil
end

function FS.write(filename, content)
	if not FS.available or type(content) ~= "string" then
		return false
	end
	FS.ensureFolder()
	local ok = pcall(writefile, FS.path(filename), content)
	return ok == true
end

function FS.appendLine(filename, line)
	if not FS.available or type(line) ~= "string" or #line == 0 then
		return false
	end
	FS.ensureFolder()
	local path = FS.path(filename)
	local payload = line .. "\n"
	if type(appendfile) == "function" then
		local ok = pcall(appendfile, path, payload)
		if ok then
			return true
		end
	end
	local existing = FS.read(filename, 0) or ""
	return FS.write(filename, existing .. payload)
end

function FS.appendLines(filename, lines)
	if not FS.available or type(lines) ~= "table" or #lines == 0 then
		return false
	end
	FS.ensureFolder()
	local path = FS.path(filename)
	local payload = table.concat(lines, "\n") .. "\n"
	if type(appendfile) == "function" then
		local ok = pcall(appendfile, path, payload)
		if ok then
			return true
		end
	end
	local existing = FS.read(filename, 0) or ""
	return FS.write(filename, existing .. payload)
end

function FS.delete(filename)
	if not FS.available then
		return
	end
	pcall(function()
		if type(delfile) == "function" and FS.exists(filename) then
			delfile(FS.path(filename))
		elseif type(writefile) == "function" then
			writefile(FS.path(filename), "")
		end
	end)
end

function FS.readJson(filename, fallback)
	local raw = FS.read(filename, 2)
	if not raw then
		return fallback or {}
	end
	local ok, decoded = pcall(function()
		return Services.HttpService:JSONDecode(raw)
	end)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return fallback or {}
end

function FS.writeJson(filename, tbl)
	local ok, encoded = pcall(function()
		return Services.HttpService:JSONEncode(tbl)
	end)
	if ok and type(encoded) == "string" then
		return FS.write(filename, encoded)
	end
	return false
end

-- ============================================================================
-- 6. LOAD WINDUI OPEN-SOURCE LIBRARY (MULTI-MIRROR)
-- ============================================================================
do
	local lastErr = "Unknown error"
	for _, url in ipairs(Config.WindUiUrls) do
		local ok, body = Net.httpGet(url, 2)
		if ok and type(body) == "string" and #body > 500 then
			local loadOk, lib = pcall(function()
				local fn, compileErr = loadstring(body)
				if not fn then
					error(compileErr or "loadstring gagal")
				end
				return fn()
			end)
			if loadOk and type(lib) == "table" then
				UI.WindUI = lib
				break
			else
				lastErr = tostring(lib)
			end
		else
			lastErr = tostring(body)
		end
	end

	if not UI.WindUI then
		warn("[SambungKata] WindUI gagal dimuat: " .. tostring(lastErr))
		return
	end
end

-- ============================================================================
-- 7. UTILITAS TEKS, INPUT SANITIZER & LOGGING
-- ============================================================================
local Util = {}

function Util.debugLog(msg)
	if Config.DebugLog then
		print("[SambungKata v4.1] " .. tostring(msg))
	end
end

function Util.safeSetDesc(paragraph, text)
	if not State.isAlive or not paragraph then
		return
	end
	pcall(function()
		paragraph:SetDesc(tostring(text))
	end)
end

function Util.notify(title, content, duration, icon)
	if not State.isAlive or not UI.WindUI then
		return
	end
	pcall(function()
		UI.WindUI:Notify({
			Title = title or "Sambung Kata",
			Content = tostring(content or ""),
			Duration = duration or 3,
			Icon = icon or "sparkles",
		})
	end)
end

function Util.formatNumber(num)
	local n = math.floor(tonumber(num) or 0)
	local str = tostring(n)
	local rem = #str % 3
	if rem == 0 then
		rem = 3
	end
	local result = string.sub(str, 1, rem)
	for i = rem + 1, #str, 3 do
		result = result .. "." .. string.sub(str, i, i + 2)
	end
	return result
end

function Util.trackConnection(conn)
	if conn then
		RemoteState.connections[#RemoteState.connections + 1] = conn
	end
	return conn
end

function Util.normalizeWord(str)
	if type(str) ~= "string" then
		return ""
	end
	local trimmed = str:match("^%s*(.-)%s*$") or ""
	return trimmed:lower()
end

-- Input Sanitizer Ketat: bersihkan RichText, label ("Awalan: TI "), titik ("An..."), simbol non a-z
function Util.sanitizePrefix(rawText)
	if type(rawText) ~= "string" then
		return ""
	end
	local cleaned = rawText:gsub("<[^>]+>", " ")
	cleaned = cleaned:match("^%s*(.-)%s*$") or ""
	if cleaned == "" then
		return ""
	end

	local extracted = cleaned:match("[Hh]urufnya%s+adalah%s*:?%s*([%a%.%-]+)")
		or cleaned:match("[Dd]imulai%s+dengan%s*:?%s*([%a%.%-]+)")
		or cleaned:match("[Mm]ulai%s+dengan%s*:?%s*([%a%.%-]+)")
		or cleaned:match("[Ss]tart%s+with%s*:?%s*([%a%.%-]+)")
		or cleaned:match("[Aa]walan%s*:%s*([%a%.%-]+)")
		or cleaned:match("[Hh]uruf%s+[Aa]wal%s*:?%s*([%a%.%-]+)")
		or cleaned:match("[Hh]uruf%s*:%s*([%a%.%-]+)")
		or cleaned:match("[Ll]etter%s*:%s*([%a%.%-]+)")

	local target = extracted or cleaned
	return target:lower():gsub("[^a-z]", "")
end

-- Exact prefix matching di posisi 1 (BUKAN pencarian substring sembarang!)
function Util.startsWithExact(word, prefix)
	if type(word) ~= "string" or type(prefix) ~= "string" then
		return false
	end
	local pLen = #prefix
	if pLen == 0 or #word < pLen then
		return false
	end
	return string.sub(word, 1, pLen) == prefix
end

function Util.getSuffix(word, len)
	if #word < len then
		return word
	end
	return string.sub(word, -len)
end

function Util.isPhoneticallyClean(word)
	if type(word) ~= "string" then
		return false
	end
	local len = #word
	if len < 2 or len > 24 then
		return false
	end
	if not word:match("^[a-z]+$") then
		return false
	end
	if not word:match("[aiueo]") then
		return false
	end
	for i = 1, len - 2 do
		local c = string.sub(word, i, i)
		if c == string.sub(word, i + 1, i + 1) and c == string.sub(word, i + 2, i + 2) then
			return false
		end
	end
	if word:match("[bcdfghjklmnpqrstvwxyz][bcdfghjklmnpqrstvwxyz][bcdfghjklmnpqrstvwxyz][bcdfghjklmnpqrstvwxyz][bcdfghjklmnpqrstvwxyz]") then
		return false
	end
	if word:match("[aiueo][aiueo][aiueo][aiueo]") then
		return false
	end
	if len >= 3 and string.sub(word, 1, 2) == "aa" then
		return false
	end
	return true
end

function Util.getDifficultyLabel(count)
	if count == 0 then
		return "SKAKMAT (0 opsi!)"
	elseif count <= 3 then
		return "Sangat Mematikan"
	elseif count <= 10 then
		return "Susah"
	elseif count <= 40 then
		return "Sedang"
	else
		return "Mudah"
	end
end

-- ============================================================================
-- 8. CORE ENGINE: STAGE, OPPONENT PATTERN, ANTI-REPEAT, CACHE & MATCH LIFECYCLE
-- ============================================================================
local Engine = {}

-- Dynamic Stage Detection: "early" | "mid" | "late"
function Engine.getStage(prefixLen)
	local sl = tonumber(prefixLen) or #RemoteState.serverPrefix
	if sl >= 3 then
		return "late"
	elseif sl == 2 or State.roundCount > 12 then
		return "mid"
	end
	return "early"
end

-- Opponent Pattern Reader: mendeteksi pola panjang huruf dominan (1/2/3/4H) dari 5 giliran terakhir
function Engine.recordOpponentPattern(serverLetter)
	local clean = Util.sanitizePrefix(serverLetter)
	local len = #clean
	if len < 1 then
		return
	end
	State.oppPatternHistory[#State.oppPatternHistory + 1] = len
	if #State.oppPatternHistory > 20 then
		table.remove(State.oppPatternHistory, 1)
	end
	local count = {}
	local startIdx = math.max(1, #State.oppPatternHistory - 4)
	for i = startIdx, #State.oppPatternHistory do
		local v = State.oppPatternHistory[i]
		count[v] = (count[v] or 0) + 1
	end
	local best, bestN = len, 0
	for v, n in pairs(count) do
		if n > bestN then
			bestN = n
			best = v
		end
	end
	State.oppPatternCurrent = clampNumber(best, 1, 4)
end

-- Anti-Repeat Recorder (per-match last 8 endings + cross-match diversity counter)
function Engine.recordEnding(word)
	local w = Util.sanitizePrefix(word)
	if #w < 2 then
		return
	end
	local e2 = #w >= 2 and string.sub(w, -2) or string.sub(w, -1)
	State.lastUsedEndings[#State.lastUsedEndings + 1] = e2
	if #State.lastUsedEndings > 8 then
		table.remove(State.lastUsedEndings, 1)
	end
	State.crossMatchEndingCount[e2] = (State.crossMatchEndingCount[e2] or 0) + 1
	State.crossMatchWordCount[w] = (State.crossMatchWordCount[w] or 0) + 1
end

function Engine.repeatPenalty(word)
	if not Config.AntiRepeatEnabled or #word < 1 then
		return 0
	end
	local e2 = #word >= 2 and string.sub(word, -2) or string.sub(word, -1)
	local pen = 0
	for _, v in ipairs(State.lastUsedEndings) do
		if v == e2 then
			pen = pen + 8000
		end
	end
	pen = pen + (State.crossMatchWordCount[word] or 0) * 12000
	pen = pen + math.min((State.crossMatchEndingCount[e2] or 0) * 3000, 60000)
	return pen
end

function Engine.resolveTargetChainLen(prefixLen)
	if Config.ChainMode == "Kunci 1 Huruf (Akhiran 1H)" then
		return 1
	elseif Config.ChainMode == "Kunci 2 Huruf (Akhiran 2H)" then
		return 2
	elseif Config.ChainMode == "Kunci 3 Huruf (Akhiran 3H)" then
		return 3
	elseif Config.ChainMode == "Kunci 4 Huruf (Akhiran 4H)" then
		return 4
	end
	if tonumber(prefixLen) and tonumber(prefixLen) >= 1 then
		return clampNumber(tonumber(prefixLen), 1, 4)
	end
	return clampNumber(State.oppPatternCurrent or 2, 1, 4)
end

function Engine.adjustPrefixCounters(word, delta)
	local tier = DB.wordTier[word]
	if not tier then
		return
	end
	local maxLen = math.min(Config.MaxIndexPrefixLen, #word)
	for len = 1, maxLen do
		local p = string.sub(word, 1, len)
		local uMap = DB.prefixUnusedByLen[len]
		if uMap[p] then
			uMap[p] = math.max(0, uMap[p] + delta)
		end
		if tier == 1 then
			local gMap = DB.goldUnusedByLen[len]
			if gMap[p] then
				gMap[p] = math.max(0, gMap[p] + delta)
			end
		end
	end
end

function Engine.rebuildUnusedCounters()
	for len = 1, Config.MaxIndexPrefixLen do
		DB.prefixUnusedByLen[len] = {}
		DB.goldUnusedByLen[len] = {}
		for p, list in pairs(DB.prefixIndexByLen[len]) do
			local totalAvail = 0
			local goldAvail = 0
			for _, w in ipairs(list) do
				if not State.usedWords[w] and not Cache.blacklistSet[w] then
					totalAvail = totalAvail + 1
					if DB.wordTier[w] == 1 then
						goldAvail = goldAvail + 1
					end
				end
			end
			DB.prefixUnusedByLen[len][p] = totalAvail
			DB.goldUnusedByLen[len][p] = goldAvail
		end
	end
end

function Engine.getBucketByPrefix(prefix)
	local p = Util.sanitizePrefix(prefix)
	local pLen = #p
	if pLen == 0 then
		return {}
	end
	if pLen <= Config.MaxIndexPrefixLen then
		return DB.prefixIndexByLen[pLen][p] or {}
	end
	local base = DB.prefixIndexByLen[Config.MaxIndexPrefixLen][string.sub(p, 1, Config.MaxIndexPrefixLen)]
	if not base then
		return {}
	end
	local narrowed = {}
	for _, w in ipairs(base) do
		if Util.startsWithExact(w, p) then
			narrowed[#narrowed + 1] = w
		end
	end
	return narrowed
end

function Engine.hasPrefixInDatabase(prefix)
	local p = Util.sanitizePrefix(prefix)
	local pLen = #p
	if pLen == 0 then
		return false
	end
	if pLen <= Config.MaxIndexPrefixLen then
		local b = DB.prefixIndexByLen[pLen][p]
		return b ~= nil and #b > 0
	end
	return #Engine.getBucketByPrefix(p) > 0
end

-- Real-time O(1) sisa opsi lawan (memperhitungkan usedWords & gameBlacklist di match berjalan!)
function Engine.countOptionsForPrefix(prefix)
	local p = Util.sanitizePrefix(prefix)
	local pLen = #p
	if pLen == 0 then
		return 0
	end
	if pLen <= Config.MaxIndexPrefixLen then
		return DB.prefixUnusedByLen[pLen][p] or 0
	end
	local bucket = Engine.getBucketByPrefix(p)
	local cnt = 0
	for _, w in ipairs(bucket) do
		if not State.usedWords[w] and not Cache.blacklistSet[w] then
			cnt = cnt + 1
		end
	end
	return cnt
end

function Engine.flushNewWordsQueue()
	if #DB.newWordsQueue == 0 then
		return
	end
	local batch = DB.newWordsQueue
	DB.newWordsQueue = {}
	FS.appendLines(Config.Files.Clean, batch)
end

function Engine.saveMeta()
	FS.writeJson(Config.Files.Meta, {
		version = Config.ScriptVersion,
		wordCount = #DB.allWords,
		indexUsedCount = Cache.indexUsedCount,
		cacheValidCount = Cache.validCount,
		gameBlacklistCount = Cache.blacklistCount,
		lastUpdate = math.floor(os.clock()),
	})
end

function Engine.updateCacheInfoUI()
	if not UI.paragCacheInfo then
		return
	end
	local now = tick()
	local apiState = "Siap (On-Demand)"
	if not Config.LazyApiEnabled then
		apiState = "Dimatikan (100% Lokal)"
	elseif now < Cache.apiCooldownUntil then
		apiState = string.format("Cooldown (%ds)", math.ceil(Cache.apiCooldownUntil - now))
	end
	local fsLabel = FS.available and ("Aktif (" .. Config.CacheFolder .. "/)") or "In-Memory Only"
	Util.safeSetDesc(
		UI.paragCacheInfo,
		string.format(
			"Storage: %s | Startup: %dms\n• cache_valid.txt: %s | cache_invalid.txt: %s\n• game_blacklist.txt (Self-Healing): %s | index_used.txt: %s\n• API Status: %s | Hit Cache: %s | Call API: %s\n• Background Sync Checkpoint: #%s / %s",
			fsLabel,
			math.floor(DB.startupLoadMs),
			Util.formatNumber(Cache.validCount),
			Util.formatNumber(Cache.invalidCount),
			Util.formatNumber(Cache.blacklistCount),
			Util.formatNumber(Cache.indexUsedCount),
			apiState,
			Util.formatNumber(Cache.apiCacheHits),
			Util.formatNumber(Cache.apiTotalCalls),
			Util.formatNumber(Cache.checkpointIndex),
			Util.formatNumber(#DB.allWords)
		)
	)
end

function Engine.updateMatchInfoUI()
	if not UI.paragMatch then
		return
	end
	local modeTag = RemoteState.hasNative and "Remote Native" or "GUI Scanner"
	local stg = Engine.getStage(#RemoteState.serverPrefix > 0 and #RemoteState.serverPrefix or #State.lastDetectedPrefix):upper()
	Util.safeSetDesc(
		UI.paragMatch,
		string.format(
			"Match #%d | Status: %s | Stage: %s (Ronde %d | Pola: %dH)\nTerpakai Match Ini: %d | Hasil Terakhir: %s | %s",
			State.matchNumber,
			State.matchState,
			stg,
			State.roundCount,
			State.oppPatternCurrent,
			State.usedCount,
			State.lastMatchResult,
			modeTag
		)
	)
end

function Engine.updateStatsDisplay(lastWord, usedPrefixLen)
	if not UI.paragStats then
		return
	end
	if not lastWord then
		Util.safeSetDesc(
			UI.paragStats,
			"Skor Match: " .. State.totalScore
				.. " | Terpakai: " .. State.usedCount
				.. " | Index Akun: " .. Util.formatNumber(Cache.indexUsedCount)
				.. "\nBerhasil: " .. State.successCount .. " | Ditolak: " .. State.rejectedCount
		)
		return
	end
	local targetLen = Engine.resolveTargetChainLen(usedPrefixLen or 2)
	local targetSuf = Util.getSuffix(lastWord, targetLen)
	local nextOpts = Engine.countOptionsForPrefix(targetSuf)
	Util.safeSetDesc(
		UI.paragStats,
		"Terakhir: " .. lastWord:upper()
			.. "\nLawan (" .. targetLen .. "H '" .. targetSuf:upper() .. "...'): " .. Util.formatNumber(nextOpts) .. " opsi (" .. Util.getDifficultyLabel(nextOpts) .. ")"
			.. "\nSkor: " .. State.totalScore .. " | Terpakai: " .. State.usedCount .. " | Index Akun: " .. Util.formatNumber(Cache.indexUsedCount)
			.. "\nBerhasil: " .. State.successCount .. " | Ditolak: " .. State.rejectedCount
	)
end

-- Catat kata terpakai di match berjalan (O(1) Hash Set)
function Engine.markWordUsed(word)
	local w = Util.sanitizePrefix(word)
	if #w < 2 then
		return false
	end
	if not State.usedWords[w] then
		State.usedWords[w] = true
		State.usedCount = State.usedCount + 1
		if not Cache.blacklistSet[w] then
			Engine.adjustPrefixCounters(w, -1)
		end
		return true
	end
	return false
end

-- Catat kata ke index_used.txt (untuk mode Complete Index — kata yang pernah dipakai akun)
function Engine.recordIndexUsed(word, persist)
	local w = Util.sanitizePrefix(word)
	if #w < 2 then
		return false
	end
	if not Cache.indexUsedSet[w] then
		Cache.indexUsedSet[w] = true
		Cache.indexUsedCount = Cache.indexUsedCount + 1
		if persist ~= false then
			FS.appendLine(Config.Files.IndexUsed, w)
		end
		return true
	end
	return false
end

function Engine.recordCacheValid(word, persist)
	local w = Util.sanitizePrefix(word)
	if #w < 2 or Cache.blacklistSet[w] then
		return false
	end
	if Cache.invalidSet[w] then
		Cache.invalidSet[w] = nil
		Cache.invalidCount = math.max(0, Cache.invalidCount - 1)
	end
	if not Cache.validSet[w] then
		Cache.validSet[w] = true
		Cache.validCount = Cache.validCount + 1
		if persist ~= false then
			FS.appendLine(Config.Files.CacheValid, w)
		end
		return true
	end
	return false
end

function Engine.recordCacheInvalid(word, persist)
	local w = Util.sanitizePrefix(word)
	if #w < 2 then
		return false
	end
	if not Cache.invalidSet[w] then
		Cache.invalidSet[w] = true
		Cache.invalidCount = Cache.invalidCount + 1
		if persist ~= false then
			FS.appendLine(Config.Files.CacheInvalid, w)
		end
		return true
	end
	return false
end

-- SELF-HEALING AUTO-BLACKLIST:
-- Kata ditolak sistem game -> pindahkan ke game_blacklist.txt & hapus dari cache_valid!
function Engine.markWordGameBlacklisted(word, persist)
	local w = Util.sanitizePrefix(word)
	if #w < 2 then
		return false
	end
	State.rejectedThisMatch[w] = true

	if Cache.validSet[w] then
		Cache.validSet[w] = nil
		Cache.validCount = math.max(0, Cache.validCount - 1)
	end

	if not Cache.blacklistSet[w] then
		Cache.blacklistSet[w] = true
		Cache.blacklistCount = Cache.blacklistCount + 1
		if not State.usedWords[w] then
			Engine.adjustPrefixCounters(w, -1)
		end
		if persist ~= false then
			FS.appendLine(Config.Files.GameBlacklist, w)
		end
		Util.debugLog("Self-Healing Blacklist: " .. w:upper() .. " -> " .. Config.Files.GameBlacklist)
		Engine.updateCacheInfoUI()
		return true
	end
	return false
end

-- Passive Learning dari server game (PlayerCorrect & ResultUI.Solves) + buffered flush ke disk
function Engine.learnGameConfirmedWord(word)
	local w = Util.sanitizePrefix(word)
	if #w < 2 or not Util.isPhoneticallyClean(w) then
		return
	end
	if not DB.wordTier[w] then
		DB.wordTier[w] = 1
		DB.validKbbiSet[w] = true
		DB.allWords[#DB.allWords + 1] = w
		DB.goldCount = DB.goldCount + 1
		DB.newWordsQueue[#DB.newWordsQueue + 1] = w
		local maxLen = math.min(Config.MaxIndexPrefixLen, #w)
		for len = 1, maxLen do
			local p = string.sub(w, 1, len)
			local bucket = DB.prefixIndexByLen[len][p]
			if not bucket then
				bucket = {}
				DB.prefixIndexByLen[len][p] = bucket
				DB.prefixUnusedByLen[len][p] = 0
				DB.goldUnusedByLen[len][p] = 0
				DB.prefixCoverage[len] = DB.prefixCoverage[len] + 1
			end
			bucket[#bucket + 1] = w
			if not State.usedWords[w] and not Cache.blacklistSet[w] then
				DB.prefixUnusedByLen[len][p] = DB.prefixUnusedByLen[len][p] + 1
				DB.goldUnusedByLen[len][p] = DB.goldUnusedByLen[len][p] + 1
			end
		end
	end
	if not Cache.blacklistSet[w] then
		Engine.recordCacheValid(w, true)
	end
end

-- Suffix Profiles Persistence (suffix_profiles.json)
function Engine.saveSuffixProfile(profileName)
	local name = tostring(profileName or ""):match("^%s*(.-)%s*$") or ""
	if #name == 0 then
		return false
	end
	local list1, list2, list3 = {}, {}, {}
	for k, v in pairs(State.filter1) do if v then list1[#list1 + 1] = k end end
	for k, v in pairs(State.filter2) do if v then list2[#list2 + 1] = k end end
	for k, v in pairs(State.filter3) do if v then list3[#list3 + 1] = k end end
	Cache.suffixProfiles[name] = {
		f1 = list1,
		f2 = list2,
		f3 = list3,
		custom = State.customSuffixes,
	}
	FS.writeJson(Config.Files.SuffixProfiles, Cache.suffixProfiles)
	return true
end

function Engine.loadSuffixProfile(profileName)
	local p = Cache.suffixProfiles[profileName]
	if type(p) ~= "table" then
		return false
	end
	State.filter1 = {}
	State.filter2 = {}
	State.filter3 = {}
	State.customSuffixes = {}
	if type(p.f1) == "table" then for _, s in ipairs(p.f1) do State.filter1[s] = true end end
	if type(p.f2) == "table" then for _, s in ipairs(p.f2) do State.filter2[s] = true end end
	if type(p.f3) == "table" then for _, s in ipairs(p.f3) do State.filter3[s] = true end end
	if type(p.custom) == "table" then
		for _, s in ipairs(p.custom) do State.customSuffixes[#State.customSuffixes + 1] = s end
	end
	return true
end

function Engine.loadPersistentCaches()
	Cache.validSet = {}
	Cache.invalidSet = {}
	Cache.blacklistSet = {}
	Cache.indexUsedSet = {}
	Cache.validCount = 0
	Cache.invalidCount = 0
	Cache.blacklistCount = 0
	Cache.indexUsedCount = 0

	-- 1. game_blacklist.txt duluan (source of truth!)
	local blContent = FS.read(Config.Files.GameBlacklist, 1)
	if blContent then
		for line in blContent:gmatch("[^\r\n]+") do
			local w = Util.sanitizePrefix(line)
			if #w >= 2 and not Cache.blacklistSet[w] then
				Cache.blacklistSet[w] = true
				Cache.blacklistCount = Cache.blacklistCount + 1
			end
		end
	end

	-- 2. cache_valid.txt (skip yang sudah masuk game_blacklist)
	local validContent = FS.read(Config.Files.CacheValid, 1)
	if validContent then
		for line in validContent:gmatch("[^\r\n]+") do
			local w = Util.sanitizePrefix(line)
			if #w >= 2 and not Cache.blacklistSet[w] and not Cache.validSet[w] then
				Cache.validSet[w] = true
				Cache.validCount = Cache.validCount + 1
			end
		end
	end

	-- 3. cache_invalid.txt
	local invalidContent = FS.read(Config.Files.CacheInvalid, 1)
	if invalidContent then
		for line in invalidContent:gmatch("[^\r\n]+") do
			local w = Util.sanitizePrefix(line)
			if #w >= 2 and not Cache.validSet[w] and not Cache.invalidSet[w] then
				Cache.invalidSet[w] = true
				Cache.invalidCount = Cache.invalidCount + 1
			end
		end
	end

	-- 4. index_used.txt (riwayat kata akun untuk Complete Index)
	local idxContent = FS.read(Config.Files.IndexUsed, 1)
	if idxContent then
		for line in idxContent:gmatch("[^\r\n]+") do
			local w = Util.sanitizePrefix(line)
			if #w >= 2 and not Cache.indexUsedSet[w] then
				Cache.indexUsedSet[w] = true
				Cache.indexUsedCount = Cache.indexUsedCount + 1
			end
		end
	end

	-- 5. suffix_profiles.json
	Cache.suffixProfiles = FS.readJson(Config.Files.SuffixProfiles, {})

	-- 6. checkpoint.txt
	local cpContent = FS.read(Config.Files.Checkpoint, 1)
	if cpContent then
		local idx = tonumber(cpContent:match("%d+"))
		if idx and idx >= 1 then
			Cache.checkpointIndex = math.floor(idx)
		end
	end
end

-- Parse HANYA field `hasil` ("ADA" / "TIDAK") dari respons API
function Engine.parseApiHasil(body)
	if type(body) ~= "string" or #body == 0 then
		return nil
	end
	local decOk, data = pcall(function()
		return Services.HttpService:JSONDecode(body)
	end)
	if decOk and type(data) == "table" and type(data.hasil) == "string" then
		local h = data.hasil:upper()
		if h == "ADA" or h == "TIDAK" then
			return h
		end
	end
	local rawHasil = body:match('"hasil"%s*:%s*"([^"]+)"')
	if rawHasil then
		local h = rawHasil:upper()
		if h == "ADA" or h == "TIDAK" then
			return h
		end
	end
	return nil
end

function Engine.validateWordWithApi(word)
	local w = Util.sanitizePrefix(word)
	if #w < 2 or Cache.blacklistSet[w] then
		return "INVALID"
	end
	if Cache.validSet[w] then
		Cache.apiCacheHits = Cache.apiCacheHits + 1
		return "VALID"
	end
	if Cache.invalidSet[w] then
		Cache.apiCacheHits = Cache.apiCacheHits + 1
		return "INVALID"
	end

	if tick() < Cache.apiCooldownUntil then
		return "SKIPPED"
	end

	Cache.apiTotalCalls = Cache.apiTotalCalls + 1
	local ok, body, status = Net.httpGet(Config.ApiKamusBase .. w, 1)

	if not ok then
		if status == 429 or status == 503 or tostring(body):find("RATE_LIMIT", 1, true) then
			Cache.apiCooldownUntil = tick() + Config.ApiCooldownSeconds
			Util.debugLog("API Rate Limit (" .. tostring(status) .. ") -> Cooldown " .. Config.ApiCooldownSeconds .. "s")
		else
			Cache.apiCooldownUntil = tick() + 10
			Util.debugLog("API error (" .. tostring(body) .. ") -> Cooldown 10s")
		end
		Engine.updateCacheInfoUI()
		return "SKIPPED"
	end

	local hasil = Engine.parseApiHasil(body)
	if hasil == "ADA" then
		Engine.recordCacheValid(w, true)
		Engine.updateCacheInfoUI()
		return "VALID"
	elseif hasil == "TIDAK" then
		Engine.recordCacheInvalid(w, true)
		Engine.updateCacheInfoUI()
		return "INVALID"
	end

	return "SKIPPED"
end

function UI.clearQuickPickButtons()
	UI.quickPickWords = {}
	UI.quickPickPrefix = ""
	for i = 1, #UI.quickPickButtons do
		local btn = UI.quickPickButtons[i]
		pcall(function()
			if btn and btn.SetTitle then
				btn:SetTitle("Saran #" .. i .. ": -")
			end
			if btn and btn.SetDesc then
				btn:SetDesc("Menunggu giliran / awalan...")
			end
		end)
	end
end

function UI.updateQuickPickButtons(candidates, prefix)
	UI.quickPickWords = {}
	UI.quickPickPrefix = Util.sanitizePrefix(prefix or "")
	local pLen = #UI.quickPickPrefix
	local targetLen = Engine.resolveTargetChainLen(pLen > 0 and pLen or 2)
	for i = 1, #UI.quickPickButtons do
		local btn = UI.quickPickButtons[i]
		local item = candidates and candidates[i] or nil
		if item and item.word then
			UI.quickPickWords[i] = item.word
			local suf = Util.getSuffix(item.word, targetLen)
			local opp = Engine.countOptionsForPrefix(suf)
			pcall(function()
				if btn and btn.SetTitle then
					btn:SetTitle(string.format("#%d %s (%dh)", i, item.word:upper(), #item.word))
				end
				if btn and btn.SetDesc then
					btn:SetDesc(string.format("Klik untuk ketik • Akhiran '%s' -> %d opsi (%s)", suf:upper(), opp, Util.getDifficultyLabel(opp)))
				end
			end)
		else
			pcall(function()
				if btn and btn.SetTitle then
					btn:SetTitle("Saran #" .. i .. ": -")
				end
				if btn and btn.SetDesc then
					btn:SetDesc("Tidak ada kandidat")
				end
			end)
		end
	end
end

-- ============================================================================
-- AUTO-JOIN TABLE SMART (100% V19.txt LOGIC: 2P prio 3 > 4P prio 2 > 8P prio 1)
-- ============================================================================
function Engine.countPlayersInTable(model)
	local count = 0
	local ok, descendants = pcall(function()
		return model:GetDescendants()
	end)
	if not ok or type(descendants) ~= "table" then
		return 0
	end
	for _, desc in ipairs(descendants) do
		if desc:IsA("Seat") and desc.Occupant then
			count = count + 1
		end
	end
	return count
end

function Engine.scanAndJoinTable(force)
	if (not force and not Config.AutoJoin) or RemoteState.matchActive or State.matchState == "ACTIVE" then
		return nil
	end
	local remotes = RemoteState.remotes
	if not remotes then
		return nil
	end

	local bestTable = nil
	local highestPriority = 0
	local ws = Services.Workspace
	local tablesFolder = (ws and ws:FindFirstChild("Tables")) or ws
	if not tablesFolder then
		return nil
	end

	local okCh, children = pcall(function()
		return tablesFolder:GetChildren()
	end)
	if not okCh or type(children) ~= "table" then
		return nil
	end

	for _, child in ipairs(children) do
		if child:IsA("Model") and type(child.Name) == "string" and child.Name:match("^Table_") then
			local inGameVal = child:FindFirstChild("InGame")
			local inGame = (inGameVal and inGameVal.Value == true) or false
			if not inGame then
				local plrs = Engine.countPlayersInTable(child)
				local maxPlrs = 8
				if child.Name:match("2P") then
					maxPlrs = 2
				elseif child.Name:match("4P") then
					maxPlrs = 4
				end

				if plrs > 0 and plrs < maxPlrs then
					local prio = 0
					if maxPlrs == 2 and plrs == 1 then
						prio = 3
					end
					if maxPlrs == 4 and plrs >= 2 then
						prio = 2
					end
					if maxPlrs == 8 and plrs >= 4 then
						prio = 1
					end

					if prio > highestPriority then
						highestPriority = prio
						bestTable = child.Name
					end
				end
			end
		end
	end

	local joinRemote = remotes:FindFirstChild("JoinTable")
	if bestTable and joinRemote and joinRemote:IsA("RemoteEvent") then
		pcall(function()
			joinRemote:FireServer(bestTable)
		end)
		State.currentTableName = bestTable
		Util.debugLog("Auto-Join Table: " .. bestTable .. " (prio " .. highestPriority .. ")")
		return bestTable
	end
	return nil
end

function Engine.leaveCurrentTable()
	local remotes = RemoteState.remotes
	if remotes then
		local leaveRemote = remotes:FindFirstChild("LeaveTable")
		if leaveRemote and leaveRemote:IsA("RemoteEvent") then
			pcall(function()
				leaveRemote:FireServer()
			end)
		end
	end
	State.currentTableName = nil
end

-- Reset usedWords HANYA saat Match Baru Mulai / Match Benar-Benar Selesai!
function Engine.resetMatchUsedWords(reason)
	State.usedWords = {}
	State.usedCount = 0
	State.triedThisTurn = {}
	State.rejectedThisMatch = {}
	State.roundCount = 0
	State.failCount = 0
	State.botExecuting = false
	State.lastUsedEndings = {}
	State.oppPatternHistory = {}
	State.oppPatternCurrent = 1
	State.totalScore = 0
	State.successCount = 0
	State.rejectedCount = 0
	State.lastDetectedPrefix = ""
	State.lastTypedWord = nil
	State.lastTopCandidates = {}
	UI.clearQuickPickButtons()
	if State.dictLoaded then
		Engine.rebuildUnusedCounters()
	end
	Engine.updateStatsDisplay(nil)
	Engine.updateMatchInfoUI()
	Util.debugLog("Reset usedWords (" .. tostring(reason) .. ")")
end

function Engine.onMatchStart(source)
	State.matchNumber = State.matchNumber + 1
	State.sessionSeed = math.random(1, 99999)
	State.matchState = "ACTIVE"
	State.stopRequested = false
	RemoteState.matchActive = true
	RemoteState.isMyTurn = false
	RemoteState.serverPrefix = ""
	Engine.resetMatchUsedWords("MatchStart:" .. tostring(source))
	Util.safeSetDesc(UI.paragStatus, "Match #" .. State.matchNumber .. " dimulai! Riwayat usedWords bersih.")
	Engine.updateMatchInfoUI()
end

function Engine.onMatchEnd(source, resultLabel)
	State.activeSessionId = State.activeSessionId + 1
	State.stopRequested = true
	State.isTyping = false
	State.botExecuting = false
	State.typingStartTime = nil
	State.currentTableName = nil
	RemoteState.matchActive = false
	RemoteState.isMyTurn = false
	RemoteState.serverPrefix = ""
	RemoteState.validationResult = "ENDED"

	if resultLabel and resultLabel ~= "" then
		State.lastMatchResult = tostring(resultLabel)
	end

	Engine.flushNewWordsQueue()
	if State.matchState ~= "ENDED" or State.usedCount > 0 then
		State.matchState = "ENDED"
		Engine.resetMatchUsedWords("MatchEnd:" .. tostring(source))
		Util.safeSetDesc(
			UI.paragStatus,
			"Match selesai (" .. State.lastMatchResult .. "). usedWords dihapus untuk match berikutnya."
		)
	else
		State.matchState = "ENDED"
		Engine.updateMatchInfoUI()
	end
end

-- ============================================================================
-- 9. HYBRID SCORING ENGINE (REAL PREFIXCOUNT + HARD_SUFFIX + 7 MODES + TOP-N)
-- ============================================================================
function Engine.hasActiveFilter()
	for _, active in pairs(State.filter1) do if active then return true end end
	for _, active in pairs(State.filter2) do if active then return true end end
	for _, active in pairs(State.filter3) do if active then return true end end
	return #State.customSuffixes > 0
end

function Engine.matchesSuffixFilter(word)
	local len = #word
	if #State.customSuffixes > 0 then
		for _, suf in ipairs(State.customSuffixes) do
			if len >= #suf and string.sub(word, -#suf) == suf then
				return true
			end
		end
	end
	if len >= 3 and State.filter3[string.sub(word, -3)] then return true end
	if len >= 2 and State.filter2[string.sub(word, -2)] then return true end
	if len >= 1 and State.filter1[string.sub(word, -1)] then return true end
	return false
end

-- Bonus target suffix dinamis sesuai stage (early: 500k, mid: 600k, late: 750k)
function Engine.suffixTargetBonus(word, prefixLen)
	if not Engine.hasActiveFilter() then
		return 0
	end
	if not Engine.matchesSuffixFilter(word) then
		return 0
	end
	local s = Engine.getStage(prefixLen)
	if s == "late" then
		return 750000
	elseif s == "mid" then
		return 600000
	end
	return 500000
end

-- Skor HARD_SUFFIX linguistik KBBI (pelengkap / booster data real PrefixCount)
function Engine.hardSuffixScore(word)
	local len = #word
	if len < 1 then
		return 0
	end
	local hs = Constants.HardSuffix
	local best = (hs[string.sub(word, -1)] or 0) * 8000
	if len >= 2 then
		best = math.max(best, (hs[string.sub(word, -2)] or 0) * 15000)
	end
	if len >= 3 then
		best = math.max(best, (hs[string.sub(word, -3)] or 0) * 20000)
	end
	if len >= 4 then
		best = math.max(best, (hs[string.sub(word, -4)] or 0) * 24000)
	end
	return best
end

-- 2-Ply Anti-Boomerang Lookahead: pastikan 1..5 sisa balasan lawan tidak membalikkan trap ke kita!
function Engine.evalTwoPlySafety(targetSuffix, targetLen)
	if not Config.EnableLookahead or #targetSuffix == 0 then
		return 0
	end
	local bucket = Engine.getBucketByPrefix(targetSuffix)
	if #bucket == 0 then
		return 120000
	end
	local checked = 0
	local safeReplies = 0
	local dangerousReplies = 0
	for _, oppWord in ipairs(bucket) do
		if #oppWord > #targetSuffix and not State.usedWords[oppWord] and not Cache.blacklistSet[oppWord] then
			checked = checked + 1
			local ourNextPrefix = Util.getSuffix(oppWord, targetLen)
			local ourOpts = Engine.countOptionsForPrefix(ourNextPrefix)
			if ourOpts >= 15 then
				safeReplies = safeReplies + 1
			elseif ourOpts <= 2 then
				dangerousReplies = dangerousReplies + 1
			end
			if checked >= 6 then
				break
			end
		end
	end
	if checked == 0 then
		return 120000
	end
	return (safeReplies * 22000) - (dangerousReplies * 45000)
end

-- Hybrid Trap Score: Real-Time O(1) remaining PrefixCount + HARD_SUFFIX + Stage + 2-Ply Lookahead!
function Engine.trapScore(word, prefixLen)
	local len = #word
	if len < 1 then
		return 0
	end
	local s = Engine.getStage(prefixLen)
	local targetLen = Engine.resolveTargetChainLen(prefixLen)
	local last1 = string.sub(word, -1)
	local opts1 = Engine.countOptionsForPrefix(last1)
	local hss = Engine.hardSuffixScore(word)

	if s == "early" and targetLen == 1 then
		local dbScore = (opts1 == 0) and 800000 or math.max(500000 - opts1 * 200, 0)
		if opts1 >= 1 and opts1 <= 5 then
			dbScore = dbScore + Engine.evalTwoPlySafety(last1, 1)
		end
		return math.max(dbScore, hss)
	end

	local last2 = len >= 2 and string.sub(word, -2) or last1
	local opts2 = Engine.countOptionsForPrefix(last2)
	local base = 0

	if opts2 == 0 then
		base = 1500000
	elseif opts2 <= 3 then
		base = 900000 + (3 - opts2) * 150000
		base = base + Engine.evalTwoPlySafety(last2, 2)
	elseif opts2 <= 10 then
		base = 400000 + (10 - opts2) * 40000
	else
		if opts1 == 0 then
			base = 600000
		elseif opts1 <= 3 then
			base = 200000 + (3 - opts1) * 50000
		else
			base = math.max(100000 - opts1 * 35, 0)
		end
	end

	if (s == "late" or targetLen >= 3) and len >= 3 then
		local last3 = string.sub(word, -3)
		local opts3 = Engine.countOptionsForPrefix(last3)
		if opts3 == 0 then
			base = base + 550000
		elseif opts3 <= 2 then
			base = base + 240000 + Engine.evalTwoPlySafety(last3, 3)
		elseif opts3 <= 6 then
			base = base + 90000
		end
	end

	if targetLen == 4 and len >= 4 then
		local opts4 = Engine.countOptionsForPrefix(string.sub(word, -4))
		if opts4 == 0 then
			base = base + 400000
		elseif opts4 <= 2 then
			base = base + 180000
		end
	end

	return math.max(base, hss)
end

function Engine.validateCandidate(word, prefix, opts)
	opts = opts or {}
	local w = Util.sanitizePrefix(word)
	local p = Util.sanitizePrefix(prefix)

	if #p == 0 then
		return "REJECTED", "INVALID_PREFIX"
	end
	if #w < 2 then
		return "REJECTED", "INVALID_WORD_FORMAT"
	end
	if not DB.wordTier[w] and not Cache.validSet[w] then
		return "REJECTED", "NOT_IN_DATABASE"
	end
	if not Util.startsWithExact(w, p) then
		return "REJECTED", "WRONG_PREFIX"
	end
	if opts.requireLonger == true and #w <= #p then
		return "REJECTED", "TOO_SHORT_FOR_PREFIX"
	end
	if opts.checkUsed ~= false and State.usedWords[w] then
		return "REJECTED", "ALREADY_USED"
	end
	if opts.checkBlacklist ~= false and Cache.blacklistSet[w] then
		return "REJECTED", "GAME_BLACKLISTED"
	end
	if opts.checkApiInvalid ~= false and Config.LazyApiEnabled and Cache.invalidSet[w] then
		return "REJECTED", "API_INVALID_CACHED"
	end
	if opts.tempSkip and opts.tempSkip[w] then
		return "REJECTED", "SKIPPED_THIS_TURN"
	end
	if opts.allowTidakBaku ~= true and Config.BlockTidakBaku and DB.tidakBakuSet[w] then
		return "REJECTED", "TIDAK_BAKU"
	end
	if opts.allowSuspicious ~= true and not DB.validKbbiSet[w] and not Cache.validSet[w] then
		return "REJECTED", "FAILED_PHONETIC_CHECK"
	end

	return "VALID", "OK"
end

-- Master Scoring Engine v4.1 (7 Modes Modern + KBBI Quality Bonus + Anti-Repeat + Stage Noise)
function Engine.scoreWord(word, playstyle, prefixLen)
	playstyle = playstyle or Config.Playstyle
	local wl = #word
	local targetLen = Engine.resolveTargetChainLen(prefixLen)
	local primarySuf = Util.getSuffix(word, targetLen)
	local oppOpts = Engine.countOptionsForPrefix(primarySuf)
	local oppOpts1 = Engine.countOptionsForPrefix(string.sub(word, -1))
	local sb = Engine.suffixTargetBonus(word, prefixLen)
	local pen = Engine.repeatPenalty(word)
	local s = Engine.getStage(prefixLen)
	local noiseMax = (s == "early") and 8000 or (s == "mid" and 3000 or 1000)
	local ns = math.random(1, noiseMax)

	-- Quality & cache bonus (dipakai lintas mode agar kata KBBI terverifikasi diprioritaskan)
	local qualityBonus = 0
	if Cache.validSet[word] then
		qualityBonus = qualityBonus + 65000
	end
	if DB.wordTier[word] == 1 then
		qualityBonus = qualityBonus + 18000
	end
	if DB.commonSet[word] then
		qualityBonus = qualityBonus + 12000
	end
	if DB.tidakBakuSet[word] then
		qualityBonus = qualityBonus - (Config.BlockTidakBaku and 250000 or 22000)
	end

	if playstyle == "Smart Endgame (Jebakan Mematikan)" then
		if oppOpts == 0 or oppOpts1 == 0 then
			return math.max(9999999 + qualityBonus - pen, 1)
		end
		local trap = Engine.trapScore(word, prefixLen)
		local lenBonus = (wl >= 8 and 20000) or (wl >= 6 and 10000 or 0)
		return math.max(trap + sb + qualityBonus + lenBonus + ns - pen, 1)
	end

	if playstyle == "Menang Cepat (Pendek + Trap)" then
		if oppOpts == 0 or oppOpts1 == 0 then
			return math.max(9500000 + qualityBonus - pen, 1)
		end
		local rareBonus = (oppOpts <= 2 and 380000) or (oppOpts <= 5 and 200000) or (oppOpts <= 12 and 80000) or 0
		local shortBonus = math.max(0, 9 - wl) * 14000
		return math.max(shortBonus + rareBonus + Engine.trapScore(word, prefixLen) * 0.40 + sb + qualityBonus - pen + ns, 1)
	end

	if playstyle == "Natural / Umum (Rekomendasi)" then
		local natBonus = DB.commonSet[word] and 180000 or 0
		local idealLen = (wl >= 4 and wl <= 7 and 55000) or (wl == 8 and 38000) or (wl >= 3 and wl <= 10 and 15000) or -15000
		local mildTrap = Engine.trapScore(word, prefixLen) * 0.12
		local h = 0
		for i = 1, wl do
			h = (h * 31 + string.byte(word, i)) % 50000
		end
		local variety = (h + State.sessionSeed + State.roundCount * 17 + State.matchNumber * 3331) % 45000
		return math.max(natBonus + idealLen + mildTrap + variety + sb + qualityBonus - pen + ns, 1)
	end

	if playstyle == "Longest (Poin Panjang)" then
		local aliveBonus = (oppOpts >= 10 and 8000) or (oppOpts >= 5 and 3000) or 0
		return math.max(wl * 6500 + aliveBonus + sb + (qualityBonus * 0.35) - pen + ns, 1)
	end

	if playstyle == "Shortest (Kilat Terpendek)" then
		if oppOpts == 0 or oppOpts1 == 0 then
			return math.max(9999999 + qualityBonus - pen, 1)
		end
		local shortBonus = (wl <= 2 and 90000) or (wl <= 3 and 60000) or (wl <= 5 and 25000) or 0
		return math.max((22 - wl) * 3500 + shortBonus + sb + (qualityBonus * 0.4) - pen + ns, 1)
	end

	if playstyle == "Complete Index (Farm Kata Baru)" then
		local newBonus = Cache.indexUsedSet[word] and 0 or 5000000
		local freshBonus = math.max(0, 100000 - (State.crossMatchWordCount[word] or 0) * 20000)
		return math.max(newBonus + freshBonus + qualityBonus + sb + ns, 1)
	end

	-- Default: Normal (Acak Bervariasi per Match & Ronde)
	local h = 0
	for i = 1, wl do
		h = (h * 31 + string.byte(word, i)) % 100000
	end
	local hashScore = (h + State.sessionSeed + State.roundCount * 17 + State.matchNumber * 3331) % 65000
	return math.max(hashScore + qualityBonus + sb - pen + ns, 1)
end

function Engine.getValidatedCandidates(prefix, opts)
	opts = opts or {}
	local p = Util.sanitizePrefix(prefix)
	local bucket = Engine.getBucketByPrefix(p)
	if #bucket == 0 then
		return {}
	end

	local maxTier = opts.maxTier or (Config.UseExtendedDict and 2 or 1)
	local useFilter = (not opts.ignoreFilter) and Engine.hasActiveFilter()
	local matched = {}

	for _, word in ipairs(bucket) do
		local tier = DB.wordTier[word] or 2
		if tier <= maxTier or Cache.validSet[word] then
			local status = Engine.validateCandidate(word, p, opts)
			if status == "VALID" then
				if (not useFilter) or Engine.matchesSuffixFilter(word) then
					matched[#matched + 1] = word
				end
			end
		end
	end

	return matched
end

function Engine.rankTopCandidates(candidates, topN, playstyle, prefixLen)
	local total = #candidates
	if total == 0 then
		return {}
	end
	topN = topN or Config.TopNCandidates
	playstyle = playstyle or Config.Playstyle

	local maxEval = 550
	local scored = {}

	if total <= maxEval then
		for i = 1, total do
			local w = candidates[i]
			scored[#scored + 1] = { word = w, score = Engine.scoreWord(w, playstyle, prefixLen) }
		end
	else
		local seen = {}
		local headCount = math.min(180, total)
		for i = 1, headCount do
			local w = candidates[i]
			seen[w] = true
			scored[#scored + 1] = { word = w, score = Engine.scoreWord(w, playstyle, prefixLen) }
		end
		-- Pastikan kata cache_valid & kata belum di index (mode Complete Index) ikut ter-evaluasi!
		local bonusAdded = 0
		for i = headCount + 1, total do
			local w = candidates[i]
			if not seen[w] and (Cache.validSet[w] or (playstyle == "Complete Index (Farm Kata Baru)" and not Cache.indexUsedSet[w])) then
				seen[w] = true
				scored[#scored + 1] = { word = w, score = Engine.scoreWord(w, playstyle, prefixLen) }
				bonusAdded = bonusAdded + 1
				if bonusAdded >= 90 then
					break
				end
			end
		end
		local rem = total - headCount
		local tailEval = math.max(60, maxEval - #scored)
		local step = rem / tailEval
		local offset = math.random() * step
		for k = 0, tailEval - 1 do
			local idx = math.min(total, math.floor(headCount + 1 + offset + k * step))
			local w = candidates[idx]
			if not seen[w] then
				seen[w] = true
				scored[#scored + 1] = { word = w, score = Engine.scoreWord(w, playstyle, prefixLen) }
			end
		end
	end

	table.sort(scored, function(a, b)
		return a.score > b.score
	end)

	local top = {}
	local limit = math.min(topN, #scored)
	for i = 1, limit do
		top[i] = scored[i]
	end
	return top
end

-- Mengembalikan Top-N kandidat + Priority 1 Cache Valid (0ms) + Priority 2 Lazy On-Demand API
function Engine.getTopCandidates(rawPrefix, opts)
	opts = opts or {}
	local p = Util.sanitizePrefix(rawPrefix)
	if #p == 0 then
		return {
			status = "NO_VALID_CANDIDATE",
			prefix = "",
			word = nil,
			candidates = {},
			level = 0,
			score = 0,
			reason = "INVALID_PREFIX",
		}
	end

	local pLen = #p
	local topN = opts.topN or Config.TopNCandidates
	local playstyle = opts.playstyle or Config.Playstyle
	local hasFilter = (opts.ignoreFilter ~= true) and Engine.hasActiveFilter()
	local tempSkip = opts.tempSkip or {}
	local reqLonger = opts.requireLonger
	if reqLonger == nil then
		reqLonger = Config.RequireLongerThanPrefix
	end
	local allowExactFallback = opts.allowExactFallback ~= false
	local doApiCheck = (opts.useLazyApi ~= false) and Config.LazyApiEnabled

	local function collectPool(reqLong)
		local c1 = Engine.getValidatedCandidates(p, {
			maxTier = 1,
			ignoreFilter = opts.ignoreFilter == true,
			allowSuspicious = false,
			allowTidakBaku = not Config.BlockTidakBaku,
			requireLonger = reqLong,
			tempSkip = tempSkip,
		})
		if #c1 > 0 then return c1, 1 end

		if hasFilter then
			local c2 = Engine.getValidatedCandidates(p, {
				maxTier = 1,
				ignoreFilter = true,
				allowSuspicious = false,
				allowTidakBaku = not Config.BlockTidakBaku,
				requireLonger = reqLong,
				tempSkip = tempSkip,
			})
			if #c2 > 0 then return c2, 2 end
		end

		if Config.UseExtendedDict then
			local c3 = Engine.getValidatedCandidates(p, {
				maxTier = 2,
				ignoreFilter = opts.ignoreFilter == true,
				allowSuspicious = false,
				allowTidakBaku = not Config.BlockTidakBaku,
				requireLonger = reqLong,
				tempSkip = tempSkip,
			})
			if #c3 == 0 and hasFilter then
				c3 = Engine.getValidatedCandidates(p, {
					maxTier = 2,
					ignoreFilter = true,
					allowSuspicious = false,
					allowTidakBaku = not Config.BlockTidakBaku,
					requireLonger = reqLong,
					tempSkip = tempSkip,
				})
			end
			if #c3 > 0 then return c3, 3 end
		end

		local c4 = Engine.getValidatedCandidates(p, {
			maxTier = 2,
			ignoreFilter = true,
			allowSuspicious = false,
			allowTidakBaku = true,
			requireLonger = reqLong,
			tempSkip = tempSkip,
		})
		if #c4 > 0 then return c4, 4 end

		local emList = Constants.EmergencyWords[string.sub(p, 1, 1)]
		if emList then
			local emMatched = {}
			for _, w in ipairs(emList) do
				if Util.startsWithExact(w, p) and (not reqLong or #w > pLen)
					and not State.usedWords[w] and not Cache.blacklistSet[w] and not tempSkip[w]
				then
					emMatched[#emMatched + 1] = w
				end
			end
			if #emMatched > 0 then return emMatched, 5 end
		end

		return {}, 0
	end

	local pool, level = collectPool(reqLonger)
	if #pool == 0 and reqLonger and allowExactFallback then
		pool, level = collectPool(false)
	end

	if #pool == 0 then
		return {
			status = "NO_VALID_CANDIDATE",
			prefix = p,
			word = nil,
			candidates = {},
			level = 0,
			score = 0,
			reason = "NO_CANDIDATES_FOR_PREFIX",
		}
	end

	local ranked = Engine.rankTopCandidates(pool, math.max(topN + Config.MaxApiProbesPerTurn, 10), playstyle, pLen)

	local verifiedList = {}
	local unverifiedList = {}
	for _, item in ipairs(ranked) do
		if Cache.validSet[item.word] then
			verifiedList[#verifiedList + 1] = {
				word = item.word,
				score = item.score,
				source = "cache_valid",
			}
		else
			unverifiedList[#unverifiedList + 1] = {
				word = item.word,
				score = item.score,
				source = (DB.wordTier[item.word] == 1) and "local_gold" or "local_ext",
			}
		end
	end

	local finalCandidates = {}

	if #verifiedList > 0 then
		Cache.apiCacheHits = Cache.apiCacheHits + 1
		for _, item in ipairs(verifiedList) do
			finalCandidates[#finalCandidates + 1] = item
			if #finalCandidates >= topN then break end
		end
		for _, item in ipairs(unverifiedList) do
			if #finalCandidates >= topN then break end
			finalCandidates[#finalCandidates + 1] = item
		end
	elseif doApiCheck and #unverifiedList > 0 then
		local probes = 0
		local fallbackKept = {}
		for _, item in ipairs(unverifiedList) do
			if probes < Config.MaxApiProbesPerTurn and #finalCandidates == 0 then
				probes = probes + 1
				local apiRes = Engine.validateWordWithApi(item.word)
				if apiRes == "VALID" then
					item.source = "api_live"
					finalCandidates[#finalCandidates + 1] = item
				elseif apiRes ~= "INVALID" then
					fallbackKept[#fallbackKept + 1] = item
					break
				end
			else
				fallbackKept[#fallbackKept + 1] = item
			end
		end
		for _, item in ipairs(fallbackKept) do
			if #finalCandidates >= topN then break end
			if not Cache.invalidSet[item.word] then
				finalCandidates[#finalCandidates + 1] = item
			end
		end
	else
		for i = 1, math.min(topN, #unverifiedList) do
			finalCandidates[#finalCandidates + 1] = unverifiedList[i]
		end
	end

	if #finalCandidates == 0 then
		return {
			status = "NO_VALID_CANDIDATE",
			prefix = p,
			word = nil,
			candidates = {},
			level = 0,
			score = 0,
			reason = "ALL_CANDIDATES_REJECTED_BY_API",
		}
	end

	return {
		status = "OK",
		prefix = p,
		word = finalCandidates[1].word,
		candidates = finalCandidates,
		level = level,
		score = finalCandidates[1].score,
		reason = "OK",
	}
end

-- ============================================================================
-- 10. GUI SCANNER & DUAL-MODE TYPING ENGINE (FIXED ZERO DOUBLE-LETTER!)
-- ============================================================================
local Input = {}

function Input.getTypingTimings()
	local preset = Constants.SpeedPresets[Config.SpeedName] or Constants.SpeedPresets["Natural (Rekomendasi)"]
	local delay = (tonumber(Config.TypingDelayMs) and Config.TypingDelayMs >= 1) and (Config.TypingDelayMs / 1000) or preset.delay
	local hold = preset.hold
	if Config.HumanizeTyping and delay >= 0.015 then
		delay = delay * (0.70 + math.random() * 0.90)
		hold = hold * (0.80 + math.random() * 0.45)
	end
	return delay, hold
end

function Input.isSessionActive(sessionId)
	return State.isAlive and (not State.stopRequested) and (sessionId == State.activeSessionId)
end

function Input.pressChar(ch, sessionId)
	if sessionId and not Input.isSessionActive(sessionId) then
		return false
	end
	local keyCode = Constants.KeycodeMap[ch:lower()]
	if not keyCode then
		return false
	end
	local _, hold = Input.getTypingTimings()
	local ok = pcall(function()
		Services.VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		task.wait(hold)
		Services.VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
	end)
	return ok
end

function Input.pressBackspaces(count, sessionId)
	if count <= 0 then
		return
	end
	for _ = 1, count do
		if not State.isAlive then break end
		if sessionId and sessionId ~= State.activeSessionId then break end
		pcall(function()
			Services.VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Backspace, false, game)
			task.wait(0.012)
			Services.VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Backspace, false, game)
		end)
		task.wait(0.014)
	end
	task.wait(0.05)
end

function Input.pressEnter(sessionId)
	if sessionId and not Input.isSessionActive(sessionId) then
		return
	end
	pcall(function()
		Services.VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Return, false, game)
		task.wait(0.012)
		Services.VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Return, false, game)
	end)
end

-- fireRemoteTypeSim: SET text suffix (game sudah prepend ServerLetter sendiri -> anti double huruf!)
function Input.fireRemoteTypeSim(suffixSoFar)
	local remotes = RemoteState.remotes
	if not remotes then
		return
	end
	for _, remoteName in ipairs({ "UpdateCurrentWord", "WordUpdate", "BillboardUpdate", "UpdateBillboard" }) do
		local r = remotes:FindFirstChild(remoteName)
		if r and r:IsA("RemoteEvent") then
			pcall(function()
				r:FireServer(suffixSoFar)
			end)
		end
	end
	local sfx = remotes:FindFirstChild("TypeSound")
	if sfx and sfx:IsA("RemoteEvent") then
		pcall(function()
			sfx:FireServer()
		end)
	end
end

function Input.shouldUseRemoteNative()
	if Config.SubmitMode == "Keyboard (VirtualInputManager)" then
		return false
	end
	return RemoteState.hasNative
end

function Input.shouldIgnoreScreenGui(gui)
	if not gui or not gui:IsA("ScreenGui") or gui.Enabled == false then
		return true
	end
	local name = (gui.Name or ""):lower()
	for _, prefix in ipairs(Constants.IgnoredScreenGuiPrefixes) do
		if string.sub(name, 1, #prefix) == prefix:lower() then
			return true
		end
	end
	return false
end

function Input.isGuiVisible(obj)
	local current = obj
	while current do
		if current:IsA("GuiObject") then
			if current.Visible == false then return false end
		elseif current:IsA("ScreenGui") then
			return current.Enabled ~= false
		end
		current = current.Parent
	end
	return true
end

function Input.getCleanText(obj)
	local ok, txt = pcall(function()
		local ct = obj.ContentText
		if type(ct) == "string" and #ct > 0 then return ct end
		return obj.Text
	end)
	if not ok or type(txt) ~= "string" then
		return ""
	end
	txt = txt:gsub("<[^>]+>", "")
	return txt:match("^%s*(.-)%s*$") or ""
end

function Input.getTextObjects(root)
	local results = {}
	local ok, descendants = pcall(function() return root:GetDescendants() end)
	if not ok or type(descendants) ~= "table" then return results end
	for _, obj in ipairs(descendants) do
		if obj:IsA("TextLabel") or obj:IsA("TextButton") then
			results[#results + 1] = obj
		end
	end
	return results
end

function Input.detectRejectionPopup()
	for _, gui in ipairs(PlayerGui:GetChildren()) do
		if not Input.shouldIgnoreScreenGui(gui) then
			for _, obj in ipairs(Input.getTextObjects(gui)) do
				if Input.isGuiVisible(obj) then
					local clean = Input.getCleanText(obj)
					if #clean >= 4 then
						local lowerText = clean:lower()
						for _, kw in ipairs(Constants.RejectUsedKeywords) do
							if lowerText:find(kw, 1, true) then return true, "used", clean end
						end
						for _, kw in ipairs(Constants.RejectInvalidKeywords) do
							if lowerText:find(kw, 1, true) then return true, "invalid", clean end
						end
					end
				end
			end
		end
	end
	return false, nil, nil
end

function Input.scanOpponentWords(textObjs)
	for _, obj in ipairs(textObjs) do
		if Input.isGuiVisible(obj) then
			local txt = Input.getCleanText(obj)
			if #txt >= 6 and #txt <= 64 then
				local lowerTxt = txt:lower()
				local prevWord = lowerTxt:match("kata%s+sebelumnya%s*:?%s*([a-z]+)")
					or lowerTxt:match("kata%s+terakhir%s*:?%s*([a-z]+)")
					or lowerTxt:match("last%s+word%s*:?%s*([a-z]+)")
					or lowerTxt:match("sebelumnya%s*:%s*([a-z]+)")
				if prevWord and #prevWord >= 2 and DB.wordTier[prevWord] and not State.usedWords[prevWord] then
					Engine.markWordUsed(prevWord)
					Util.debugLog("GUI mencatat kata lawan: " .. prevWord:upper())
				end
			end
		end
	end
end

function Input.isValidPrefixCandidate(txt, strictMode)
	local clean = Util.sanitizePrefix(txt)
	local len = #clean
	if len < 1 or len > 5 then return false, "" end
	local upper = clean:upper()
	if Constants.AnchorStopwords[upper] then return false, "" end
	if strictMode and Constants.IgnoredUiWords[upper] then return false, "" end
	return true, upper
end

function Input.detectCurrentPrefix()
	if RemoteState.hasNative and RemoteState.matchActive and #RemoteState.serverPrefix > 0 then
		return RemoteState.serverPrefix:upper(), "Remote Native (UpdateServerLetter)"
	end

	local detected = nil
	local methodUsed = nil

	for _, gui in ipairs(PlayerGui:GetChildren()) do
		if not Input.shouldIgnoreScreenGui(gui) then
			local textObjs = Input.getTextObjects(gui)
			Input.scanOpponentWords(textObjs)
			local anchorObj = nil

			for _, obj in ipairs(textObjs) do
				if Input.isGuiVisible(obj) then
					local txt = Input.getCleanText(obj)
					local lowerTxt = txt:lower()
					if lowerTxt:find("hurufnya%s+adalah")
						or lowerTxt:find("kata%s+dimulai%s+dengan")
						or lowerTxt:find("mulai%s+dengan")
						or lowerTxt:find("start%s+with")
					then
						anchorObj = obj
						local okCand, upperCand = Input.isValidPrefixCandidate(txt, false)
						if okCand then
							detected = upperCand
							methodUsed = "GUI Method 1 (Anchor Inline)"
							break
						end
						break
					end
				end
			end

			if anchorObj and not detected then
				local parent = anchorObj.Parent
				if parent then
					for _, child in ipairs(parent:GetChildren()) do
						if child ~= anchorObj and (child:IsA("TextLabel") or child:IsA("TextButton")) and Input.isGuiVisible(child) then
							local txt = Input.getCleanText(child)
							if #txt <= 10 then
								local okCand, upperCand = Input.isValidPrefixCandidate(txt, true)
								if okCand then detected = upperCand; methodUsed = "GUI Method 1 (Sibling)"; break end
							end
						end
					end
				end

				if not detected then
					local ancestor = anchorObj.Parent
					for _ = 1, 4 do
						if not ancestor or ancestor:IsA("ScreenGui") then break end
						ancestor = ancestor.Parent
						if ancestor then
							for _, desc in ipairs(ancestor:GetDescendants()) do
								if desc ~= anchorObj and (desc:IsA("TextLabel") or desc:IsA("TextButton")) and Input.isGuiVisible(desc) then
									local txt = Input.getCleanText(desc)
									if #txt <= 10 then
										local okCand, upperCand = Input.isValidPrefixCandidate(txt, true)
										if okCand then detected = upperCand; methodUsed = "GUI Method 1 (Ancestor)"; break end
									end
								end
							end
							if detected then break end
						end
					end
				end
			end

			if not detected then
				for _, obj in ipairs(textObjs) do
					if Input.isGuiVisible(obj) then
						local txt = Input.getCleanText(obj)
						local rawFound = txt:match("[Hh]uruf%s*:%s*([%a%.]+)")
							or txt:match("[Hh]uruf%s+[Aa]wal%s*:?%s*([%a%.]+)")
							or txt:match("[Aa]walan%s*:%s*([%a%.]+)")
							or txt:match("[Ll]etter%s*:%s*([%a%.]+)")
						if rawFound then
							local okCand, upperCand = Input.isValidPrefixCandidate(rawFound, false)
							if okCand then detected = upperCand; methodUsed = "GUI Method 2 (Label Prefix)"; break end
						end
					end
				end
			end

			if not detected then
				for _, obj in ipairs(textObjs) do
					if Input.isGuiVisible(obj) and Input.getCleanText(obj):lower():find("waktu bermain", 1, true) then
						local ancestor = obj.Parent
						for _ = 1, 4 do
							if not ancestor or ancestor:IsA("ScreenGui") then break end
							ancestor = ancestor.Parent
							if ancestor then
								for _, desc in ipairs(ancestor:GetDescendants()) do
									if (desc:IsA("TextLabel") or desc:IsA("TextButton")) and Input.isGuiVisible(desc) then
										local t = Input.getCleanText(desc)
										local isBigText = (desc.TextSize and desc.TextSize >= 20)
											or (desc.TextScaled and desc.AbsoluteSize and desc.AbsoluteSize.Y >= 24)
										if isBigText and #t <= 8 then
											local okCand, upperCand = Input.isValidPrefixCandidate(t, true)
											if okCand then detected = upperCand; methodUsed = "GUI Method 3 (Waktu Bermain)"; break end
										end
									end
								end
								if detected then break end
							end
						end
						break
					end
				end
			end

			if not detected then
				for _, obj in ipairs(textObjs) do
					if Input.isGuiVisible(obj) then
						local txt = Input.getCleanText(obj)
						if txt:match("^%u+%.?%.?%.?$") and #txt <= 7 then
							local okCand, upperCand = Input.isValidPrefixCandidate(txt, true)
							if okCand and #upperCand <= 4 then
								local isNotOwnTyped = (not State.lastTypedWord) or (upperCand:lower() ~= State.lastTypedWord:lower())
								local isLarge = (obj.TextSize and obj.TextSize >= 30)
									or (obj.TextScaled and obj.AbsoluteSize and obj.AbsoluteSize.Y >= 36)
								if isLarge and isNotOwnTyped and (not State.dictLoaded or Engine.hasPrefixInDatabase(upperCand)) then
									detected = upperCand; methodUsed = "GUI Method 4 (Large Caps)"; break
								end
							end
						end
					end
				end
			end

			if detected then break end
		end
	end

	return detected, methodUsed
end

function Input.forceReset()
	State.activeSessionId = State.activeSessionId + 1
	State.stopRequested = true
	State.isTyping = false
	State.typingStartTime = nil
end

-- Remote Native Typing Engine: kirim HANYA suffix setelah prefix (100% bebas bug double huruf!)
function Input.submitWordViaRemote(word, prefix, sessionId)
	if not Input.isSessionActive(sessionId) or not RemoteState.remotes then
		return "stopped", nil
	end
	local submitRemote = RemoteState.remotes:FindFirstChild("SubmitWord")
	if not submitRemote or not submitRemote:IsA("RemoteEvent") then
		return "fallback_keyboard", nil
	end

	local remaining = string.sub(word, #prefix + 1)
	if #remaining == 0 and Config.RequireLongerThanPrefix then
		return "rejected", "invalid"
	end

	RemoteState.validationResult = nil

	if Config.StartDelayMs > 0 then
		local waited = 0
		local targetSec = Config.StartDelayMs / 1000
		while waited < targetSec do
			if not Input.isSessionActive(sessionId) or not RemoteState.isMyTurn then
				return "stopped", nil
			end
			task.wait(0.03)
			waited = waited + 0.03
		end
	end

	-- Ketik suffix huruf demi huruf (game otomatis prepend ServerLetter!)
	local typed = ""
	for i = 1, #remaining do
		if not Input.isSessionActive(sessionId) or not RemoteState.isMyTurn then
			return "stopped", nil
		end
		local ch = string.sub(remaining, i, i)
		local delay = Input.getTypingTimings()

		-- Humanizer typo alami lalu koreksi
		if Config.SimulateTypos and Config.HumanizeTyping and delay >= 0.015
			and math.random(1, 100) <= Config.TypoChancePct and Constants.QwertyNeighbors[ch]
		then
			local nb = Constants.QwertyNeighbors[ch]
			local wrongCh = nb[math.random(1, #nb)]
			Input.fireRemoteTypeSim(typed .. wrongCh)
			task.wait(delay * 1.7)
			if not Input.isSessionActive(sessionId) or not RemoteState.isMyTurn then
				return "stopped", nil
			end
			Input.fireRemoteTypeSim(typed)
			task.wait(delay * 1.5)
		end

		typed = typed .. ch
		Input.fireRemoteTypeSim(typed)
		if delay <= 0.008 then
			Services.RunService.Heartbeat:Wait()
		else
			task.wait(delay)
		end
	end

	if not Input.isSessionActive(sessionId) or not RemoteState.isMyTurn then
		return "stopped", nil
	end

	Input.fireRemoteTypeSim(typed)
	task.wait(0.08)

	pcall(function()
		submitRemote:FireServer(remaining)
	end)

	local elapsed = 0
	local maxWait = 1.40
	while elapsed < maxWait do
		if not Input.isSessionActive(sessionId) then
			return "stopped", nil
		end
		if RemoteState.validationResult == "SUCCESS" then
			return "ok", nil
		elseif RemoteState.validationResult == "USED" then
			State.rejectedCount = State.rejectedCount + 1
			return "rejected", "used"
		elseif RemoteState.validationResult == "ENDED" then
			return "stopped", nil
		end
		if not RemoteState.isMyTurn then
			return "ok", nil
		end
		if Config.AutoRetry and elapsed >= 0.25 then
			local rej, reason = Input.detectRejectionPopup()
			if rej then
				State.rejectedCount = State.rejectedCount + 1
				return "rejected", reason or "invalid"
			end
		end
		task.wait(0.05)
		elapsed = elapsed + 0.05
	end

	if RemoteState.validationResult == "SUCCESS" or not RemoteState.isMyTurn then
		return "ok", nil
	end

	State.rejectedCount = State.rejectedCount + 1
	return "rejected", "invalid"
end

function Input.submitWordViaKeyboard(word, prefix, expectedPrefixUpper, sessionId)
	if not Input.isSessionActive(sessionId) then
		return "stopped", nil
	end

	if State.typedCharCount > 0 then
		Input.pressBackspaces(State.typedCharCount + 2, sessionId)
		State.typedCharCount = 0
	end

	if Config.StartDelayMs > 0 then
		local waited = 0
		local targetSec = Config.StartDelayMs / 1000
		while waited < targetSec do
			if not Input.isSessionActive(sessionId) then return "stopped", nil end
			task.wait(0.03)
			waited = waited + 0.03
		end
	end

	if expectedPrefixUpper then
		local livePrefix = Input.detectCurrentPrefix()
		if livePrefix and livePrefix ~= expectedPrefixUpper then
			return "stopped", nil
		end
	end

	local remainder = string.sub(word, #prefix + 1)
	local count = 0
	for i = 1, #remainder do
		if not Input.isSessionActive(sessionId) then
			State.typedCharCount = count
			return "stopped", nil
		end
		if Input.pressChar(string.sub(remainder, i, i), sessionId) then
			count = count + 1
		end
		local delay = Input.getTypingTimings()
		task.wait(delay)
	end

	State.typedCharCount = count
	task.wait(0.07)
	Input.pressEnter(sessionId)

	local pollDuration = 0.60
	local elapsed = 0
	local confirmedAccepted = false
	local sameEndingAsPrefix = expectedPrefixUpper
		and #expectedPrefixUpper > 0
		and Util.getSuffix(word, #expectedPrefixUpper) == expectedPrefixUpper:lower()

	while elapsed < pollDuration do
		if not Input.isSessionActive(sessionId) then return "stopped", nil end
		task.wait(0.05)
		elapsed = elapsed + 0.05

		if Config.AutoRetry then
			local rejected, reason = Input.detectRejectionPopup()
			if rejected then
				task.wait(0.08)
				Input.pressBackspaces(State.typedCharCount + 2, sessionId)
				State.typedCharCount = 0
				State.rejectedCount = State.rejectedCount + 1
				return "rejected", reason or "invalid"
			end
		end

		if expectedPrefixUpper and elapsed >= 0.25 then
			local nowPrefix = Input.detectCurrentPrefix()
			if nowPrefix ~= expectedPrefixUpper then
				local lateRej, lateReason = Input.detectRejectionPopup()
				if Config.AutoRetry and lateRej then
					task.wait(0.08)
					Input.pressBackspaces(State.typedCharCount + 2, sessionId)
					State.typedCharCount = 0
					State.rejectedCount = State.rejectedCount + 1
					return "rejected", lateReason or "invalid"
				end
				confirmedAccepted = true
				break
			end
		end

		if elapsed >= 0.20 then
			local okTb, tb = pcall(function() return Services.UserInputService:GetFocusedTextBox() end)
			if okTb and tb and tb.Text == "" then
				confirmedAccepted = true
				break
			end
		end
	end

	if confirmedAccepted then
		State.typedCharCount = 0
		return "ok", nil
	end

	if Config.AutoRetry then
		local okTb, tb = pcall(function() return Services.UserInputService:GetFocusedTextBox() end)
		if okTb and tb and #tb.Text > 0 then
			local tbLower = tb.Text:lower()
			if (#remainder > 0 and tbLower:find(remainder, 1, true)) or tbLower:find(word, 1, true) then
				Input.pressBackspaces(State.typedCharCount + 2, sessionId)
				State.typedCharCount = 0
				State.rejectedCount = State.rejectedCount + 1
				return "rejected", "invalid"
			end
		end

		if expectedPrefixUpper and not sameEndingAsPrefix then
			task.wait(0.12)
			local recheckPrefix = Input.detectCurrentPrefix()
			if recheckPrefix == expectedPrefixUpper then
				Input.pressBackspaces(State.typedCharCount + 2, sessionId)
				State.typedCharCount = 0
				State.rejectedCount = State.rejectedCount + 1
				return "rejected", "invalid"
			end
		end
	end

	State.typedCharCount = 0
	return "ok", nil
end

function Input.formatCandidateTag(word, src)
	if src == "cache_valid" or src == "api_live" or Cache.validSet[word] then
		return "[API✓]"
	elseif not Cache.indexUsedSet[word] and Config.Playstyle == "Complete Index (Farm Kata Baru)" then
		return "[NEW]"
	elseif DB.wordTier[word] == 1 and DB.commonSet[word] then
		return "[GOLD+]"
	elseif DB.wordTier[word] == 1 then
		return "[GOLD]"
	else
		return "[EXT]"
	end
end

function Input.autoTypeWithRetry(rawPrefix, explicitWord)
	if not State.dictLoaded or not State.isAlive then
		return
	end

	local cleanPrefix = Util.sanitizePrefix(rawPrefix)
	if #cleanPrefix == 0 then
		return
	end

	if State.matchState == "ENDED" then
		Engine.onMatchStart("NewTurnAfterEnded")
	elseif State.matchState == "IDLE" then
		State.matchNumber = math.max(1, State.matchNumber)
		State.matchState = "ACTIVE"
		Engine.updateMatchInfoUI()
	end

	if State.isTyping then
		State.activeSessionId = State.activeSessionId + 1
		State.stopRequested = true
		local waited = 0
		repeat
			task.wait(0.05)
			waited = waited + 0.05
		until not State.isTyping or waited > 2.5
		if State.isTyping then
			Input.forceReset()
		end
	end

	State.activeSessionId = State.activeSessionId + 1
	local mySession = State.activeSessionId
	State.isTyping = true
	State.botExecuting = true
	State.stopRequested = false
	State.lastTurnSucceeded = false
	State.typingStartTime = tick()

	local expectedPrefixUpper = cleanPrefix:upper()
	local prefixLen = #cleanPrefix

	task.spawn(function()
		local attempts = 0
		local succeeded = false
		local tempSkip = State.triedThisTurn
		local candidateQueue = {}
		local queueIdx = 1
		local searchLevel = 0

		if explicitWord then
			local wClean = Util.sanitizePrefix(explicitWord)
			local vSt = Engine.validateCandidate(wClean, cleanPrefix, {
				requireLonger = false,
				tempSkip = tempSkip,
			})
			if vSt == "VALID" then
				candidateQueue[#candidateQueue + 1] = {
					word = wClean,
					score = Engine.scoreWord(wClean, Config.Playstyle, prefixLen),
					source = Cache.validSet[wClean] and "cache_valid" or "manual",
				}
			end
		end

		while attempts < Config.MaxRetries and Input.isSessionActive(mySession) do
			if Input.shouldUseRemoteNative() and not RemoteState.isMyTurn then
				break
			end

			attempts = attempts + 1

			local pickedItem = nil
			while queueIdx <= #candidateQueue do
				local cand = candidateQueue[queueIdx]
				queueIdx = queueIdx + 1
				if not tempSkip[cand.word] and not State.usedWords[cand.word] and not Cache.blacklistSet[cand.word] then
					pickedItem = cand
					break
				end
			end

			if not pickedItem then
				local res = Engine.getTopCandidates(cleanPrefix, {
					topN = Config.TopNCandidates,
					tempSkip = tempSkip,
					requireLonger = Config.RequireLongerThanPrefix,
					allowExactFallback = true,
				})
				if res.status ~= "OK" or #res.candidates == 0 then
					Util.safeSetDesc(
						UI.paragStatus,
						"Tidak ada kandidat tersisa untuk '" .. expectedPrefixUpper .. "' (Trap Prefix / Habis)."
					)
					break
				end
				candidateQueue = res.candidates
				State.lastTopCandidates = res.candidates
				UI.updateQuickPickButtons(res.candidates, cleanPrefix)
				queueIdx = 2
				searchLevel = res.level
				pickedItem = candidateQueue[1]
			end

			local chosenWord = pickedItem.word
			tempSkip[chosenWord] = true

			local gateStatus = Engine.validateCandidate(chosenWord, cleanPrefix, {
				checkUsed = false,
				checkBlacklist = false,
				requireLonger = false,
			})
			if gateStatus == "VALID" then
				local targetLen = Engine.resolveTargetChainLen(prefixLen)
				local targetSuf = Util.getSuffix(chosenWord, targetLen)
				local oppOpts = Engine.countOptionsForPrefix(targetSuf)
				local topPreview = {}
				for i = 1, math.min(5, #candidateQueue) do
					local c = candidateQueue[i]
					local mark = (c.word == chosenWord) and "▸" or ""
					topPreview[#topPreview + 1] = mark .. c.word:upper()
				end

				Util.safeSetDesc(
					UI.paragWords,
					chosenWord:upper() .. " " .. Input.formatCandidateTag(chosenWord, pickedItem.source)
						.. " (L" .. searchLevel .. " | Stage: " .. Engine.getStage(prefixLen):upper() .. ")"
						.. "\nTop-5: " .. table.concat(topPreview, ", ")
						.. "\nLawan (" .. targetLen .. "H '" .. targetSuf:upper() .. "'): " .. oppOpts .. " opsi (" .. Util.getDifficultyLabel(oppOpts) .. ")"
				)
				Util.safeSetDesc(UI.paragStatus, "Mengetik (#" .. attempts .. "): " .. chosenWord:upper())

				local result, rejectReason
				if Input.shouldUseRemoteNative() then
					result, rejectReason = Input.submitWordViaRemote(chosenWord, cleanPrefix, mySession)
					if result == "fallback_keyboard" then
						result, rejectReason = Input.submitWordViaKeyboard(chosenWord, cleanPrefix, expectedPrefixUpper, mySession)
					end
				else
					result, rejectReason = Input.submitWordViaKeyboard(chosenWord, cleanPrefix, expectedPrefixUpper, mySession)
				end

				if result == "ok" then
					Engine.markWordUsed(chosenWord)
					Engine.recordEnding(chosenWord)
					Engine.recordIndexUsed(chosenWord, true)
					Engine.learnGameConfirmedWord(chosenWord)
					State.roundCount = State.roundCount + 1
					State.failCount = 0
					State.lastTypedWord = chosenWord
					State.totalScore = State.totalScore + #chosenWord
					State.successCount = State.successCount + 1
					Engine.updateStatsDisplay(chosenWord, prefixLen)
					Engine.updateMatchInfoUI()
					Engine.updateCacheInfoUI()
					Util.safeSetDesc(UI.paragStatus, "Berhasil: " .. chosenWord:upper())
					succeeded = true
					State.lastTurnSucceeded = true
					break
				elseif result == "rejected" then
					State.failCount = State.failCount + 1
					if rejectReason == "used" then
						Engine.markWordUsed(chosenWord)
						Util.safeSetDesc(UI.paragStatus, "Sudah terpakai: " .. chosenWord:upper() .. " -> coba kandidat berikutnya...")
					else
						Engine.markWordGameBlacklisted(chosenWord, true)
						Util.safeSetDesc(UI.paragStatus, "Ditolak game (Self-Healing Blacklist): " .. chosenWord:upper() .. " -> retry...")
					end
					Engine.updateStatsDisplay(State.lastTypedWord, prefixLen)
					Engine.updateMatchInfoUI()
					task.wait(0.10)
				elseif result == "stopped" then
					Util.safeSetDesc(UI.paragStatus, "Pengetikan dihentikan.")
					break
				end
			end
		end

		if mySession == State.activeSessionId then
			if not succeeded and not State.stopRequested and State.isAlive then
				Util.safeSetDesc(UI.paragStatus, "Selesai / tidak ada kandidat diterima untuk: " .. expectedPrefixUpper)
			end
			State.isTyping = false
			State.botExecuting = false
			State.stopRequested = false
			State.typingStartTime = nil
		end
	end)
end

-- ============================================================================
-- 11. GAME REMOTE & RESULTUI HOOKS (PER-MATCH LIFECYCLE + PATTERN READER)
-- ============================================================================
local function bindGameRemotesAndSignals()
	pcall(function()
		Util.trackConnection(LocalPlayer:GetAttributeChangedSignal("ResultOpen"):Connect(function()
			if not State.isAlive then return end
			local openVal = LocalPlayer:GetAttribute("ResultOpen")
			if openVal == true then
				Engine.onMatchEnd("Attribute:ResultOpen=true", State.lastMatchResult)
			elseif openVal == nil and State.matchState == "ENDED" then
				Util.debugLog("ResultOpen ditutup -> siap memulai match baru.")
			end
		end))
	end)

	task.spawn(function()
		local resultGui = PlayerGui:FindFirstChild("ResultUI") or PlayerGui:WaitForChild("ResultUI", 8)
		if resultGui and State.isAlive and resultGui:IsA("ScreenGui") then
			Util.trackConnection(resultGui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if not State.isAlive then return end
				if resultGui.Enabled == true then
					Engine.onMatchEnd("PlayerGui:ResultUI.Enabled", State.lastMatchResult)
				end
			end))
		end
	end)

	task.spawn(function()
		local remotes = Services.ReplicatedStorage:FindFirstChild("Remotes")
			or Services.ReplicatedStorage:WaitForChild("Remotes", 6)
		if not remotes or not State.isAlive then
			RemoteState.hasNative = false
			Engine.updateMatchInfoUI()
			return
		end

		RemoteState.remotes = remotes
		RemoteState.hasNative = (remotes:FindFirstChild("SubmitWord") ~= nil and remotes:FindFirstChild("MatchUI") ~= nil)
		Engine.updateMatchInfoUI()

		-- Hook ResultUI RemoteEvent (VICTORY / ELIMINATED / LEFT + passive learn Solves.Words)
		local resultRemote = remotes:FindFirstChild("ResultUI") or remotes:WaitForChild("ResultUI", 4)
		if resultRemote and resultRemote:IsA("RemoteEvent") and State.isAlive then
			Util.trackConnection(resultRemote.OnClientEvent:Connect(function(payload)
				if not State.isAlive then return end
				local resText = "FINISHED"
				if type(payload) == "table" then
					if type(payload.Result) == "string" then
						resText = payload.Result
					end
					if type(payload.Solves) == "table" and type(payload.Solves.Words) == "table" then
						for _, entry in ipairs(payload.Solves.Words) do
							if type(entry) == "table" and type(entry.Word) == "string" then
								Engine.learnGameConfirmedWord(entry.Word)
							end
						end
					end
				end
				Engine.onMatchEnd("Remote:ResultUI", resText)
			end))
		end

		-- Hook MatchUI RemoteEvent (ShowMatchUI, HideMatchUI, UpdateServerLetter, StartTurn, EndTurn)
		local matchRemote = remotes:FindFirstChild("MatchUI")
		if matchRemote and matchRemote:IsA("RemoteEvent") and State.isAlive then
			Util.trackConnection(matchRemote.OnClientEvent:Connect(function(cmd, value)
				if not State.isAlive then return end
				if cmd == "ShowMatchUI" then
					Engine.onMatchStart("Remote:ShowMatchUI")
				elseif cmd == "HideMatchUI" then
					Engine.onMatchEnd("Remote:HideMatchUI", State.lastMatchResult)
				elseif cmd == "UpdateServerLetter" then
					local prev = RemoteState.serverPrefix
					local clean = Util.sanitizePrefix(tostring(value or ""))
					RemoteState.serverPrefix = clean
					if #clean > 0 then
						if clean ~= prev then
							Engine.recordOpponentPattern(clean)
						end
						State.lastDetectedPrefix = clean:upper()
						State.lastDetectMethod = "Remote Native (UpdateServerLetter)"
						State.lastDetectTime = tick()
						local availCnt = State.dictLoaded and Engine.countOptionsForPrefix(clean) or 0
						Util.safeSetDesc(
							UI.paragDetect,
							"Server Awalan (" .. #clean .. "H | Stage: " .. Engine.getStage(#clean):upper() .. "): " .. clean:upper()
								.. "\nOpsi KBBI Tersedia: " .. Util.formatNumber(availCnt) .. " | Pola Lawan: " .. State.oppPatternCurrent .. "H"
						)
						Engine.updateMatchInfoUI()
					end
				elseif cmd == "StartTurn" then
					-- Giliran kita dimulai: JANGAN reset usedWords! (V19 exact: reset TriedThisTurn & BotExecuting)
					RemoteState.matchActive = true
					RemoteState.isMyTurn = true
					RemoteState.validationResult = nil
					State.triedThisTurn = {}
					State.botExecuting = false
					if type(value) == "string" and #Util.sanitizePrefix(value) > 0 then
						local clean = Util.sanitizePrefix(value)
						if clean ~= RemoteState.serverPrefix then
							Engine.recordOpponentPattern(clean)
						end
						RemoteState.serverPrefix = clean
					end
					if State.dictLoaded and #RemoteState.serverPrefix > 0 then
						if Config.AutoDetect and Config.AutoType and not State.botExecuting then
							Input.autoTypeWithRetry(RemoteState.serverPrefix)
						else
							local res = Engine.getTopCandidates(RemoteState.serverPrefix, { topN = Config.TopNCandidates })
							if res.status == "OK" then
								State.lastTopCandidates = res.candidates
								UI.updateQuickPickButtons(res.candidates, RemoteState.serverPrefix)
								local preview = {}
								for i, c in ipairs(res.candidates) do
									preview[#preview + 1] = i .. ". " .. c.word:upper() .. " " .. Input.formatCandidateTag(c.word, c.source)
								end
								Util.safeSetDesc(UI.paragWords, "Saran Top-5:\n" .. table.concat(preview, " | "))
							else
								UI.clearQuickPickButtons()
							end
						end
					end
				elseif cmd == "EndTurn" then
					-- Giliran selesai: JANGAN reset usedWords!
					RemoteState.isMyTurn = false
					State.botExecuting = false
					if RemoteState.validationResult == nil then
						RemoteState.validationResult = "SUCCESS"
					end
					UI.clearQuickPickButtons()
				end
			end))
		end

		-- Hook PlayerCorrect RemoteEvent (catat SEMUA kata terpakai: diri sendiri & lawan!)
		local correctRemote = remotes:FindFirstChild("PlayerCorrect")
		if correctRemote and correctRemote:IsA("RemoteEvent") and State.isAlive then
			Util.trackConnection(correctRemote.OnClientEvent:Connect(function(_, word)
				if not State.isAlive then return end
				if type(word) == "string" then
					local w = Util.sanitizePrefix(word)
					if #w >= 2 then
						if Engine.markWordUsed(w) then
							State.roundCount = State.roundCount + 1
						end
						Engine.learnGameConfirmedWord(w)
						Engine.updateMatchInfoUI()
					end
				end
				if RemoteState.isMyTurn then
					RemoteState.validationResult = "SUCCESS"
				end
			end))
		end

		-- Hook UsedWordWarn RemoteEvent (hanya masuk usedWords per-match, BUKAN blacklist permanen!)
		local usedWarnRemote = remotes:FindFirstChild("UsedWordWarn")
		if usedWarnRemote and usedWarnRemote:IsA("RemoteEvent") and State.isAlive then
			Util.trackConnection(usedWarnRemote.OnClientEvent:Connect(function(word)
				if not State.isAlive then return end
				if type(word) == "string" then
					local w = Util.sanitizePrefix(word)
					if #w >= 2 then
						Engine.markWordUsed(w)
						Engine.updateMatchInfoUI()
					end
				end
				if RemoteState.isMyTurn then
					RemoteState.validationResult = "USED"
				end
			end))
		end
	end)
end

-- ============================================================================
-- 12. SINGLE-PASS CLEAN DATABASE LOADER (<100ms STARTUP CACHE)
-- ============================================================================
local Loader = {}

function Loader.addWordToMemory(w, tier)
	local existing = DB.wordTier[w]
	if not existing then
		DB.wordTier[w] = tier
		DB.validKbbiSet[w] = true
		DB.allWords[#DB.allWords + 1] = w
		if tier == 1 then
			DB.goldCount = DB.goldCount + 1
		else
			DB.extendedCount = DB.extendedCount + 1
		end
		return true
	elseif tier < existing then
		DB.wordTier[w] = tier
		DB.goldCount = DB.goldCount + 1
		DB.extendedCount = math.max(0, DB.extendedCount - 1)
	end
	return false
end

function Loader.buildIndexSinglePass()
	local idx1, idx2, idx3, idx4 = {}, {}, {}, {}
	local u1, u2, u3, u4 = {}, {}, {}, {}
	local g1, g2, g3, g4 = {}, {}, {}, {}
	DB.prefixIndexByLen = { idx1, idx2, idx3, idx4 }
	DB.prefixUnusedByLen = { u1, u2, u3, u4 }
	DB.goldUnusedByLen = { g1, g2, g3, g4 }

	local cov1, cov2, cov3, cov4 = 0, 0, 0, 0
	local sub = string.sub
	local wordTier = DB.wordTier
	local commonSet = DB.commonSet
	local usedWords = State.usedWords
	local blacklistSet = Cache.blacklistSet

	local ordered, goldOther, extList = {}, {}, {}
	local nOrd, nGo, nExt = 0, 0, 0
	for i = 1, #DB.allWords do
		local w = DB.allWords[i]
		if wordTier[w] == 1 then
			if commonSet[w] then
				nOrd = nOrd + 1
				ordered[nOrd] = w
			else
				nGo = nGo + 1
				goldOther[nGo] = w
			end
		else
			nExt = nExt + 1
			extList[nExt] = w
		end
	end
	for i = 1, nGo do nOrd = nOrd + 1; ordered[nOrd] = goldOther[i] end
	for i = 1, nExt do nOrd = nOrd + 1; ordered[nOrd] = extList[i] end

	-- True Single-Pass Indexing (1H, 2H, 3H, 4H sekaligus dalam 1 iterasi!)
	for i = 1, nOrd do
		local word = ordered[i]
		local wLen = #word
		local isGold = (wordTier[word] == 1)
		local isAvail = (not usedWords[word]) and (not blacklistSet[word])

		local p1 = sub(word, 1, 1)
		local b1 = idx1[p1]
		if not b1 then b1 = {}; idx1[p1] = b1; u1[p1] = 0; g1[p1] = 0; cov1 = cov1 + 1 end
		b1[#b1 + 1] = word
		if isAvail then u1[p1] = u1[p1] + 1; if isGold then g1[p1] = g1[p1] + 1 end end

		if wLen >= 2 then
			local p2 = sub(word, 1, 2)
			local b2 = idx2[p2]
			if not b2 then b2 = {}; idx2[p2] = b2; u2[p2] = 0; g2[p2] = 0; cov2 = cov2 + 1 end
			b2[#b2 + 1] = word
			if isAvail then u2[p2] = u2[p2] + 1; if isGold then g2[p2] = g2[p2] + 1 end end
		end

		if wLen >= 3 then
			local p3 = sub(word, 1, 3)
			local b3 = idx3[p3]
			if not b3 then b3 = {}; idx3[p3] = b3; u3[p3] = 0; g3[p3] = 0; cov3 = cov3 + 1 end
			b3[#b3 + 1] = word
			if isAvail then u3[p3] = u3[p3] + 1; if isGold then g3[p3] = g3[p3] + 1 end end
		end

		if wLen >= 4 then
			local p4 = sub(word, 1, 4)
			local b4 = idx4[p4]
			if not b4 then b4 = {}; idx4[p4] = b4; u4[p4] = 0; g4[p4] = 0; cov4 = cov4 + 1 end
			b4[#b4 + 1] = word
			if isAvail then u4[p4] = u4[p4] + 1; if isGold then g4[p4] = g4[p4] + 1 end end
		end

		if i % 35000 == 0 then
			task.wait()
		end
	end

	DB.prefixCoverage = { cov1, cov2, cov3, cov4 }
end

function Loader.preprocessAndAddRaw(body, tier, markCommon)
	local added = 0
	local lines = 0
	for line in body:gmatch("[^\r\n]+") do
		local w = Util.normalizeWord(line)
		if Util.isPhoneticallyClean(w) then
			if Loader.addWordToMemory(w, tier) then
				added = added + 1
			end
			if markCommon and not DB.commonSet[w] then
				DB.commonSet[w] = true
				DB.commonCount = DB.commonCount + 1
			end
		end
		lines = lines + 1
		if lines % 30000 == 0 then task.wait() end
	end
	return added
end

function Loader.ingestPreCleanedList(body, tier)
	local added = 0
	local lines = 0
	for w in body:gmatch("[^\r\n]+") do
		if #w >= 2 then
			if Loader.addWordToMemory(w, tier) then
				added = added + 1
			end
		end
		lines = lines + 1
		if lines % 35000 == 0 then task.wait() end
	end
	return added
end

function Loader.ingestCommonList(body)
	local cnt = 0
	for w in body:gmatch("[^\r\n]+") do
		if #w >= 2 and DB.wordTier[w] and not DB.commonSet[w] then
			DB.commonSet[w] = true
			cnt = cnt + 1
		end
	end
	return cnt
end

function Loader.ingestTidakBakuList(body)
	local cnt = 0
	for w in body:gmatch("[^\r\n]+") do
		if #w >= 2 and not DB.tidakBakuSet[w] then
			DB.tidakBakuSet[w] = true
			cnt = cnt + 1
		end
	end
	return cnt
end

function Loader.ingestBakuCsv(body)
	local resmiMap = {}
	for line in body:gmatch("[^\r\n]+") do
		local trimmed = line:match("^%s*(.-)%s*$") or ""
		if #trimmed > 2 and string.sub(trimmed:lower(), 1, 6) ~= "salah;" then
			local salah, benar = trimmed:match("^([^;]+);([^;]+)")
			if salah and benar then
				salah = Util.normalizeWord(salah)
				benar = Util.normalizeWord(benar)
				if Util.isPhoneticallyClean(benar) then
					resmiMap[benar] = true
					Loader.addWordToMemory(benar, 1)
					if not DB.commonSet[benar] then
						DB.commonSet[benar] = true
						DB.commonCount = DB.commonCount + 1
					end
				end
				if #salah >= 2 and salah:match("^[a-z]+$") and salah ~= benar then
					DB.tidakBakuSet[salah] = true
				end
			end
		end
	end
	for w in pairs(resmiMap) do DB.tidakBakuSet[w] = nil end
end

function Loader.saveCleanLocalCaches()
	if not FS.available or #DB.allWords < 500 then
		return
	end
	local cleanBuf, goldBuf, extBuf, comBuf, tbBuf = {}, {}, {}, {}, {}
	for _, w in ipairs(DB.allWords) do
		cleanBuf[#cleanBuf + 1] = w
		if DB.wordTier[w] == 1 then
			goldBuf[#goldBuf + 1] = w
		else
			extBuf[#extBuf + 1] = w
		end
	end
	for w in pairs(DB.commonSet) do comBuf[#comBuf + 1] = w end
	for w in pairs(DB.tidakBakuSet) do tbBuf[#tbBuf + 1] = w end
	FS.write(Config.Files.Clean, table.concat(cleanBuf, "\n") .. "\n")
	if #goldBuf > 0 then FS.write(Config.Files.Gold, table.concat(goldBuf, "\n") .. "\n") end
	if #extBuf > 0 then FS.write(Config.Files.Extended, table.concat(extBuf, "\n") .. "\n") end
	if #comBuf > 0 then FS.write(Config.Files.Common, table.concat(comBuf, "\n") .. "\n") end
	if #tbBuf > 0 then FS.write(Config.Files.TidakBaku, table.concat(tbBuf, "\n") .. "\n") end
	Engine.saveMeta()
end

function Loader.fetchFirstMirror(urls)
	for _, url in ipairs(urls) do
		local ok, body = Net.httpGet(url, 2)
		if ok and type(body) == "string" and #body > 100 then
			return true, body, url
		end
	end
	return false, nil, nil
end

function Loader.loadAllDictionaries(bypassCache)
	if State.isLoadingDict then return end
	State.isLoadingDict = true
	State.dictLoaded = false
	local t0 = os.clock()

	DB.allWords = {}
	DB.wordTier = {}
	DB.commonSet = {}
	DB.tidakBakuSet = {}
	DB.validKbbiSet = {}
	DB.goldCount = 0
	DB.extendedCount = 0
	DB.commonCount = 0
	DB.tidakBakuCount = 0

	Engine.loadPersistentCaches()

	local sourceLabel = "Offline Emergency"
	local loadedOk = false

	-- PATH A: Single-Pass Local Cache
	if not bypassCache then
		local localGold = FS.read(Config.Files.Gold, 1000)
		local localClean = FS.read(Config.Files.Clean, 1000)
		if localGold then
			Util.safeSetDesc(UI.paragStatus, "Membaca cache bersih lokal (Single-Pass)...")
			Loader.ingestPreCleanedList(localGold, 1)
			local localExt = FS.read(Config.Files.Extended, 500)
			if localExt then Loader.ingestPreCleanedList(localExt, 2) end
			local localCom = FS.read(Config.Files.Common, 500)
			if localCom then DB.commonCount = Loader.ingestCommonList(localCom) end
			local localTb = FS.read(Config.Files.TidakBaku, 100)
			if localTb then DB.tidakBakuCount = Loader.ingestTidakBakuList(localTb) end
			loadedOk = (#DB.allWords > 1000)
			sourceLabel = "Cache Lokal Single-Pass"
		elseif localClean then
			Util.safeSetDesc(UI.paragStatus, "Membaca kbbi_clean.txt lokal (Single-Pass)...")
			Loader.ingestPreCleanedList(localClean, 1)
			loadedOk = (#DB.allWords > 1000)
			sourceLabel = "Cache Lokal (kbbi_clean.txt)"
		end
	end

	-- PATH B: Database Preprocessed dari Repo GitHub Utama
	if not loadedOk then
		Util.safeSetDesc(UI.paragStatus, "Mengunduh database KBBI bersih dari GitHub...")
		local goldUrls, extUrls, comUrls, tbUrls = {}, {}, {}, {}
		for _, base in ipairs(Config.PrimaryDbBases) do
			goldUrls[#goldUrls + 1] = base .. "/kbbi_gold.txt"
			extUrls[#extUrls + 1] = base .. "/kbbi_extended.txt"
			comUrls[#comUrls + 1] = base .. "/kbbi_common.txt"
			tbUrls[#tbUrls + 1] = base .. "/kbbi_tidak_baku.txt"
		end

		local okGold, bodyGold = Loader.fetchFirstMirror(goldUrls)
		if okGold and bodyGold then
			Loader.ingestPreCleanedList(bodyGold, 1)
			local okExt, bodyExt = Loader.fetchFirstMirror(extUrls)
			if okExt and bodyExt then Loader.ingestPreCleanedList(bodyExt, 2) end
			local okCom, bodyCom = Loader.fetchFirstMirror(comUrls)
			if okCom and bodyCom then DB.commonCount = Loader.ingestCommonList(bodyCom) end
			local okTb, bodyTb = Loader.fetchFirstMirror(tbUrls)
			if okTb and bodyTb then DB.tidakBakuCount = Loader.ingestTidakBakuList(bodyTb) end
			loadedOk = (#DB.allWords > 1000)
			sourceLabel = "GitHub (" .. Config.RepoOwner .. "/" .. Config.RepoName .. ")"
			if loadedOk then Loader.saveCleanLocalCaches() end
		end
	end

	-- PATH C: Live Fallback Upstream Multi-Mirror (Download -> Preprocess SEKALI -> Simpan lokal!)
	if not loadedOk then
		Util.safeSetDesc(UI.paragStatus, "Mengunduh & preprocessing KBBI dari upstream GitHub...")
		local okSast, bodySast = Net.httpGet(Config.UpstreamWordlists.sastrawi_dasar, 2)
		if okSast and bodySast then Loader.preprocessAndAddRaw(bodySast, 1, true) end
		local okLeg, bodyLeg = Net.httpGet(Config.UpstreamWordlists.damzaky_legacy, 2)
		if okLeg and bodyLeg then Loader.preprocessAndAddRaw(bodyLeg, 1, true) end
		local okBiasa, bodyBiasa = Net.httpGet(Config.UpstreamWordlists.biasaemail_clean, 2)
		if okBiasa and bodyBiasa then Loader.preprocessAndAddRaw(bodyBiasa, 1, false) end
		local okDam, bodyDam = Net.httpGet(Config.UpstreamWordlists.damzaky_list, 2)
		if okDam and bodyDam then Loader.preprocessAndAddRaw(bodyDam, 1, false) end
		local okV6, bodyV6 = Net.httpGet(Config.UpstreamWordlists.kbbi_v6, 2)
		if okV6 and bodyV6 then Loader.preprocessAndAddRaw(bodyV6, 2, false) end
		local okBaku, bodyBaku = Net.httpGet(Config.UpstreamWordlists.prodhokter_baku, 2)
		if okBaku and bodyBaku then Loader.ingestBakuCsv(bodyBaku) end

		if #DB.allWords > 1000 then
			loadedOk = true
			sourceLabel = "Upstream Multi-Mirror (Preprocessed)"
			Loader.saveCleanLocalCaches()
		end
	end

	-- PATH D: Emergency Words & cache_valid selalu hadir
	for _, list in pairs(Constants.EmergencyWords) do
		for _, w in ipairs(list) do
			Loader.addWordToMemory(w, 1)
			if not DB.commonSet[w] then
				DB.commonSet[w] = true
				DB.commonCount = DB.commonCount + 1
			end
		end
	end
	for w in pairs(Cache.validSet) do
		if Util.isPhoneticallyClean(w) and not Cache.blacklistSet[w] then
			Loader.addWordToMemory(w, 1)
		end
	end

	DB.tidakBakuCount = 0
	for _ in pairs(DB.tidakBakuSet) do DB.tidakBakuCount = DB.tidakBakuCount + 1 end

	Util.safeSetDesc(UI.paragStatus, "Membangun indeks prefix 1H-4H untuk " .. Util.formatNumber(#DB.allWords) .. " kata...")
	Loader.buildIndexSinglePass()

	DB.startupLoadMs = (os.clock() - t0) * 1000
	State.dictLoaded = (#DB.allWords > 0)
	State.isLoadingDict = false

	DB.sourceSummary = string.format(
		"Total: %s kata KBBI bersih (Load: %dms)\n• Tier 1 Gold: %s | Tier 2 Extended: %s\n• Populer: %s | Tidak Baku Ref: %s\n• Indeks Prefix: 1H=%d | 2H=%d | 3H=%s | 4H=%s\n• Sumber: %s",
		Util.formatNumber(#DB.allWords),
		math.floor(DB.startupLoadMs),
		Util.formatNumber(DB.goldCount),
		Util.formatNumber(DB.extendedCount),
		Util.formatNumber(DB.commonCount),
		Util.formatNumber(DB.tidakBakuCount),
		DB.prefixCoverage[1],
		DB.prefixCoverage[2],
		Util.formatNumber(DB.prefixCoverage[3]),
		Util.formatNumber(DB.prefixCoverage[4]),
		sourceLabel
	)
	Util.safeSetDesc(UI.paragDictInfo, DB.sourceSummary)
	Engine.updateCacheInfoUI()
	Engine.updateMatchInfoUI()

	if #DB.allWords > 500 then
		Util.safeSetDesc(
			UI.paragStatus,
			string.format("Siap! %s kata KBBI (%s | %dms).", Util.formatNumber(#DB.allWords), sourceLabel, math.floor(DB.startupLoadMs))
		)
		Util.notify("KBBI Siap!", Util.formatNumber(#DB.allWords) .. " kata dimuat dalam " .. math.floor(DB.startupLoadMs) .. "ms!", 4, "check")
	else
		Util.safeSetDesc(UI.paragStatus, "Mode Offline: " .. Util.formatNumber(#DB.allWords) .. " kata darurat aktif.")
		Util.notify("Mode Offline", "Koneksi terbatas, kata inti KBBI aktif.", 4, "wifi-off")
	end

	-- Jalankan Background Cloud Auto-Sync secara diam-diam (V19.txt logic)
	if Config.CloudAutoSync and State.isAlive then
		task.spawn(Loader.checkUpdatesInBackground)
	end
end

-- Background Cloud Auto-Sync (100% V19.txt flow: diam-diam tarik kata baru & simpan lokal tanpa lag!)
function Loader.checkUpdatesInBackground()
	task.wait(3)
	if not State.isAlive or not Config.CloudAutoSync or not State.dictLoaded then
		return 0
	end
	Util.debugLog("Cloud Auto-Sync mulai memeriksa kata baru...")
	local syncUrls = {
		Config.UpstreamWordlists.biasaemail_clean,
		Config.PrimaryDbBases[1] .. "/kbbi_gold.txt",
	}
	local newCount = 0
	for _, url in ipairs(syncUrls) do
		if not State.isAlive or not Config.CloudAutoSync then
			break
		end
		local ok, res = Net.httpGet(url, 1)
		if ok and type(res) == "string" and #res > 100 then
			local batch = 0
			for line in res:gmatch("[^\r\n]+") do
				local w = Util.normalizeWord(line)
				if Util.isPhoneticallyClean(w) and not DB.wordTier[w] and not Cache.blacklistSet[w] then
					Engine.learnGameConfirmedWord(w)
					newCount = newCount + 1
				end
				batch = batch + 1
				if batch % 20000 == 0 then
					task.wait()
				end
			end
		end
		task.wait(0.5)
	end

	if newCount > 0 then
		Engine.flushNewWordsQueue()
		Engine.saveMeta()
		Util.safeSetDesc(UI.paragStatus, "Cloud Sync: +" .. Util.formatNumber(newCount) .. " kata baru ditambahkan!")
		Util.notify("Cloud Auto-Sync", "+" .. Util.formatNumber(newCount) .. " kata baru tersimpan otomatis!", 3, "cloud-download")
	end
	return newCount
end

-- ============================================================================
-- 13. SELF-TEST SUITE LENGKAP (TEST A - TEST M)
-- ============================================================================
function Engine.runMandatorySelfTests()
	if not State.dictLoaded then
		return "Database belum selesai dimuat. Tunggu sebentar lalu coba lagi."
	end

	local lines = {}
	local passCount = 0
	local totalTests = 13

	local function record(name, passed, detail)
		if passed then passCount = passCount + 1 end
		local line = string.format("[%s] %s -> %s", passed and "PASS" or "FAIL", name, detail)
		lines[#lines + 1] = line
		print("[SambungKata SelfTest] " .. line)
	end

	local resA = Engine.getTopCandidates("A", { useLazyApi = false, requireLonger = true })
	record("Test A (Prefix 1H 'A')", resA.status == "OK" and resA.word ~= nil and Util.startsWithExact(resA.word, "a") and #resA.word > 1, tostring(resA.word))

	local resB = Engine.getTopCandidates("AN", { useLazyApi = false, requireLonger = true })
	record("Test B (Prefix 2H 'AN')", resB.status == "OK" and resB.word ~= nil and Util.startsWithExact(resB.word, "an") and #resB.word > 2, tostring(resB.word))

	local resC = Engine.getTopCandidates("KAN", { useLazyApi = false, requireLonger = true })
	record("Test C (Prefix 3H 'KAN')", resC.status == "OK" and resC.word ~= nil and Util.startsWithExact(resC.word, "kan") and #resC.word > 3, tostring(resC.word))

	local sanD = Util.sanitizePrefix("  Awalan: ANDI... ! ")
	local resD = Engine.getTopCandidates("  Awalan: ANDI... ! ", { useLazyApi = false, requireLonger = true })
	record("Test D (Sanitizer + 'ANDI')", sanD == "andi" and resD.status == "OK" and resD.word ~= nil and Util.startsWithExact(resD.word, "andi"), "san='" .. sanD .. "' word=" .. tostring(resD.word))

	local resE = Engine.getTopCandidates("qqzx", { useLazyApi = false, requireLonger = true })
	record("Test E (Fallback Kosong 'QQZX')", resE.status == "NO_VALID_CANDIDATE" and resE.word == nil and #resE.candidates == 0, resE.status)

	local stF, rsnF = Engine.validateCandidate("audilan", "a")
	record("Test F (Not in DB 'audilan')", stF == "REJECTED" and rsnF == "NOT_IN_DATABASE", stF .. " (" .. tostring(rsnF) .. ")")

	local stG, rsnG = Engine.validateCandidate("kantor", "a")
	record("Test G (Wrong Prefix 'kantor'/'a')", stG == "REJECTED" and rsnG == "WRONG_PREFIX", stG .. " (" .. tostring(rsnG) .. ")")

	local resH = Engine.getTopCandidates("ma", { useLazyApi = false, topN = 5 })
	record("Test H (Top-N Kandidat 'MA')", resH.status == "OK" and #resH.candidates >= 3, "count=" .. #resH.candidates)

	local sanI = Util.sanitizePrefix("<font color='#fff'>Ti...</font>")
	record("Test I (Sanitizer RichText)", sanI == "ti", "'" .. sanI .. "'")

	local testWord = resA.word or "ada"
	local prevUsed = State.usedWords[testWord]
	State.usedWords[testWord] = true
	local stJ, rsnJ = Engine.validateCandidate(testWord, "a")
	State.usedWords[testWord] = prevUsed
	record("Test J (UsedWords O(1) Skip)", stJ == "REJECTED" and rsnJ == "ALREADY_USED", stJ .. " (" .. tostring(rsnJ) .. ")")

	local dummyW = "xilofon"
	local prevBl = Cache.blacklistSet[dummyW]
	Cache.blacklistSet[dummyW] = true
	local stK, rsnK = Engine.validateCandidate(dummyW, "x")
	Cache.blacklistSet[dummyW] = prevBl
	record("Test K (Self-Healing Blacklist)", stK == "REJECTED" and rsnK == "GAME_BLACKLISTED", stK .. " (" .. tostring(rsnK) .. ")")

	local hsScore = Engine.hardSuffixScore("kompleks")
	record("Test L (HARD_SUFFIX 'kompleks')", hsScore >= 180000, "score=" .. tostring(hsScore))

	local okStage = (Engine.getStage(1) == "early" or State.roundCount > 12) and Engine.getStage(2) == "mid" and Engine.getStage(3) == "late"
	record("Test M (Dynamic Stage 1H/2H/3H)", okStage, Engine.getStage(1) .. "/" .. Engine.getStage(2) .. "/" .. Engine.getStage(3))

	local summary = string.format("Hasil Self-Test: %d/%d PASS\n%s", passCount, totalTests, table.concat(lines, "\n"))
	Util.safeSetDesc(UI.paragTestResult, summary)
	return summary
end

-- ============================================================================
-- 14. WINDUI OPEN-SOURCE INTERFACE (4 TAB LENGKAP, PC & MOBILE FRIENDLY)
-- ============================================================================
local function buildInterface()
	local WindUI = UI.WindUI
	local Window = WindUI:CreateWindow({
		Title = "Sambung Kata Smart AI",
		Author = "v" .. Config.ScriptVersion .. " • Open Source • Free",
		Folder = "SambungKata_OpenSource_v4",
		Icon = "book-open",
		Theme = "Dark",
		Size = UDim2.fromOffset(610, 480),
		ToggleKey = Enum.KeyCode.RightControl,
		NewElements = true,
		HideSearchBar = false,
		OpenButton = {
			Title = "Sambung Kata",
			Icon = "book-open",
			CornerRadius = UDim.new(1, 0),
			StrokeThickness = 2,
			Enabled = true,
			Draggable = true,
			OnlyMobile = false,
			Scale = 0.55,
			Color = ColorSequence.new(
				Color3.fromHex("#38BDF8"),
				Color3.fromHex("#6366F1")
			),
		},
	})
	UI.Window = Window

	pcall(function()
		Window:Tag({
			Title = "v" .. Config.ScriptVersion .. " FREE",
			Icon = "github",
			Color = Color3.fromHex("#10B981"),
			Border = true,
		})
	end)

	-- TAB 1: UTAMA
	local MainTab = Window:Tab({ Title = "Utama", Icon = "house", Border = true })

	do
		local StatusSection = MainTab:Section({ Title = "Monitor Live, Stage & Match Lifecycle", Opened = true })
		UI.paragStatus = StatusSection:Paragraph({ Title = "Status Sistem", Desc = "Menyiapkan database KBBI bersih..." })
		UI.paragMatch = StatusSection:Paragraph({ Title = "Match, Stage & Pola Lawan", Desc = "Match #0 | Status: IDLE | Menunggu pertandingan..." })
		UI.paragDetect = StatusSection:Paragraph({ Title = "Deteksi Awalan", Desc = "Menunggu giliran / huruf dari game..." })
		UI.paragWords = StatusSection:Paragraph({ Title = "Top-5 Kandidat & Pilihan AI", Desc = "-" })
		UI.paragStats = StatusSection:Paragraph({ Title = "Statistik Match & Index Akun", Desc = "Skor Match: 0 | Terpakai: 0 | Index Akun: 0" })

		local EngineSection = MainTab:Section({ Title = "Mesin Auto-Type & Kompatibilitas Game", Opened = true })

		EngineSection:Dropdown({
			Title = "Mode Pengiriman Jawaban",
			Desc = "Auto memakai Remote Native (bebas bug double huruf, stabil PC & Mobile) + fallback Keyboard.",
			Values = Constants.SubmitModes,
			Value = Config.SubmitMode,
			Callback = function(v)
				if type(v) == "string" then
					Config.SubmitMode = v
					Util.safeSetDesc(UI.paragStatus, "Mode Submit: " .. v)
				end
			end,
		})

		EngineSection:Toggle({
			Title = "Auto Detect Huruf",
			Desc = "Membaca otomatis awalan dari Server Remote / UI game dengan Input Sanitizer ketat.",
			Value = true,
			Callback = function(v)
				Config.AutoDetect = v
				if not v then
					State.lastDetectedPrefix = ""
					Util.safeSetDesc(UI.paragDetect, "Deteksi dimatikan.")
				end
			end,
		})

		EngineSection:Toggle({
			Title = "Auto Type Otomatis",
			Desc = "Langsung mengetik & mengirim kandidat Top-1 saat giliran kita tiba.",
			Value = true,
			Callback = function(v)
				Config.AutoType = v
				Util.safeSetDesc(UI.paragStatus, v and "Auto Type aktif." or "Auto Type dimatikan (mode saran Top-5).")
			end,
		})

		EngineSection:Toggle({
			Title = "Auto Retry + Self-Healing Blacklist",
			Desc = "Jika ditolak game, langsung coba kandidat #2/#3 & simpan kata invalid ke game_blacklist.txt.",
			Value = true,
			Callback = function(v) Config.AutoRetry = v end,
		})

		EngineSection:Toggle({
			Title = "Auto Join Table Smart (V19)",
			Desc = "Otomatis masuk meja paling cepat penuh (prioritas: 2P 1/2 -> 4P >=2 -> 8P >=4).",
			Value = false,
			Callback = function(v)
				Config.AutoJoin = v
				Util.safeSetDesc(UI.paragStatus, v and "Auto Join Table aktif." or "Auto Join Table dimatikan.")
			end,
		})

		EngineSection:Toggle({
			Title = "Background Cloud Auto-Sync (V19)",
			Desc = "Diam-diam sinkronisasi kata baru dari GitHub di latar belakang & simpan lokal.",
			Value = true,
			Callback = function(v) Config.CloudAutoSync = v end,
		})

		EngineSection:Toggle({
			Title = "Humanize Ketikan (Anti-Robot)",
			Desc = "Variasi jeda ketik alami antar huruf.",
			Value = true,
			Callback = function(v) Config.HumanizeTyping = v end,
		})

		EngineSection:Toggle({
			Title = "Simulasi Typo Alami (Remote Native)",
			Desc = "Sesekali salah ketik 1 huruf lalu koreksi seperti manusia.",
			Value = true,
			Callback = function(v) Config.SimulateTypos = v end,
		})

		EngineSection:Input({
			Title = "Target Akhiran Cepat (Multi-Suffix)",
			Desc = "Pisahkan koma seperti V19, contoh: if,x,cy (kosongkan untuk matikan).",
			Placeholder = "Cth: if,x,cy,ks...",
			Value = Config.TargetSuffixRaw,
			Callback = function(rawText)
				if type(rawText) ~= "string" then return end
				Config.TargetSuffixRaw = rawText
				State.customSuffixes = {}
				for token in rawText:lower():gmatch("[^,%s]+") do
					local clean = token:gsub("[^a-z]", "")
					if #clean >= 1 and #clean <= 4 then
						State.customSuffixes[#State.customSuffixes + 1] = clean
					end
				end
				if #State.customSuffixes > 0 then
					Util.notify("Target Akhiran", "Aktif: " .. table.concat(State.customSuffixes, ", "):upper(), 2, "target")
				end
			end,
		})

		local TimingSection = MainTab:Section({ Title = "Kecepatan & Timing", Opened = true })

		TimingSection:Dropdown({
			Title = "Preset Kecepatan Mengetik",
			Desc = "Preset cepat (otomatis mengubah Typing Delay ms).",
			Values = { "Slow (Santai)", "Natural (Rekomendasi)", "Fast (Cepat)", "Ultra (Sangat Cepat)", "Instant (Kilat)" },
			Value = Config.SpeedName,
			Callback = function(selected)
				if type(selected) == "string" and Constants.SpeedPresets[selected] then
					Config.SpeedName = selected
					Config.TypingDelayMs = math.max(1, math.floor(Constants.SpeedPresets[selected].delay * 1000))
				end
			end,
		})

		TimingSection:Slider({
			Title = "Kecepatan Ketik Detail (1-900ms)",
			Desc = "Atur jeda antar huruf presisi seperti V19 (makin kecil = makin cepat).",
			Step = 5,
			IsTooltip = true,
			Value = { Min = 1, Max = 900, Default = Config.TypingDelayMs },
			Callback = function(val)
				local num = tonumber(val)
				if num then Config.TypingDelayMs = clampNumber(math.floor(num), 1, 900) end
			end,
		})

		TimingSection:Slider({
			Title = "Delay Awal Sebelum Ketik (ms)",
			Desc = "Jeda setelah giliran masuk agar input game siap.",
			Step = 10,
			IsTooltip = true,
			Value = { Min = 0, Max = 1500, Default = Config.StartDelayMs },
			Callback = function(val)
				local num = tonumber(val)
				if num then Config.StartDelayMs = clampNumber(math.floor(num), 0, 1500) end
			end,
		})

		TimingSection:Slider({
			Title = "Batas Maksimal Retry",
			Desc = "Jumlah percobaan kandidat Top-N per giliran.",
			Step = 1,
			IsTooltip = true,
			Value = { Min = 1, Max = 12, Default = Config.MaxRetries },
			Callback = function(val)
				local num = tonumber(val)
				if num then Config.MaxRetries = clampNumber(math.floor(num), 1, 12) end
			end,
		})

		local QuickPickSection = MainTab:Section({ Title = "Quick-Pick Saran Kata (Klik untuk Ketik)", Opened = true })
		UI.quickPickButtons = {}
		for idx = 1, 5 do
			local slot = idx
			local qBtn = QuickPickSection:Button({
				Title = "Saran #" .. slot .. ": -",
				Desc = "Menunggu giliran / awalan...",
				Icon = "sparkles",
				Callback = function()
					local word = UI.quickPickWords[slot]
					local pref = UI.quickPickPrefix
					if not word or word == "" then
						Util.notify("Quick-Pick", "Belum ada saran kata di slot #" .. slot .. ".", 2, "info")
						return
					end
					if pref == "" then
						pref = RemoteState.serverPrefix ~= "" and RemoteState.serverPrefix or State.lastDetectedPrefix
					end
					Input.autoTypeWithRetry(pref, word)
				end,
			})
			UI.quickPickButtons[slot] = qBtn
		end

		local ControlSection = MainTab:Section({ Title = "Kontrol Cepat & Meja", Opened = true })

		ControlSection:Button({
			Title = "Ketik Kata Terbaik Sekarang",
			Desc = "Trigger manual berdasarkan awalan aktif saat ini.",
			Icon = "send",
			Callback = function()
				if not State.dictLoaded then Util.notify("Sambung Kata", "Kamus masih dimuat.", 2, "clock"); return end
				if State.isTyping then Util.notify("Sambung Kata", "Sedang mengetik...", 2, "loader"); return end
				local det = Input.detectCurrentPrefix()
				local activePrefix = det or State.lastDetectedPrefix
				if not activePrefix or activePrefix == "" then
					Util.notify("Sambung Kata", "Belum ada awalan terdeteksi.", 2, "circle-alert")
					return
				end
				State.lastDetectedPrefix = activePrefix
				Input.autoTypeWithRetry(activePrefix)
			end,
		})

		ControlSection:Button({
			Title = "Join Table Terbaik Sekarang",
			Desc = "Cari & langsung masuk meja aktif terbaik (2P/4P/8P).",
			Icon = "log-in",
			Callback = function()
				local joined = Engine.scanAndJoinTable(true)
				if joined then
					Util.notify("Auto Join", "Bergabung ke meja: " .. joined, 3, "check")
				else
					Util.notify("Auto Join", "Belum ada meja kosong dengan pemain aktif.", 2, "info")
				end
			end,
		})

		ControlSection:Button({
			Title = "Keluar Meja (Leave Table)",
			Desc = "Keluar dari meja saat ini via LeaveTable remote.",
			Icon = "log-out",
			Callback = function()
				Engine.leaveCurrentTable()
				Util.notify("Meja", "Permintaan keluar meja dikirim.", 2, "info")
			end,
		})

		ControlSection:Button({
			Title = "Cek Deteksi Layar Sekarang",
			Desc = "Uji deteksi awalan & lihat jumlah opsi KBBI tersedia.",
			Icon = "search",
			Callback = function()
				local det, method = Input.detectCurrentPrefix()
				if det and det ~= "" then
					local avail = Engine.countOptionsForPrefix(det)
					Util.safeSetDesc(UI.paragDetect, "Terdeteksi (" .. #det .. "H): " .. det .. " via " .. tostring(method) .. "\nOpsi tersedia: " .. Util.formatNumber(avail))
					Util.notify("Deteksi Berhasil", "Awalan " .. det .. " -> " .. Util.formatNumber(avail) .. " kata", 3, "check")
				else
					Util.notify("Deteksi Kosong", "Belum ada awalan aktif di layar.", 3, "circle-alert")
				end
			end,
		})

		ControlSection:Button({
			Title = "Stop Typing",
			Desc = "Hentikan paksa sesi mengetik saat ini.",
			Icon = "square",
			Callback = function()
				Input.forceReset()
				Util.safeSetDesc(UI.paragStatus, "Pengetikan dihentikan paksa.")
			end,
		})

		ControlSection:Button({
			Title = "Reset Kata Terpakai (Match Baru Manual)",
			Desc = "Otomatis jalan tiap ResultUI/MatchUI; tombol ini untuk reset manual.",
			Icon = "rotate-ccw",
			Callback = function()
				Engine.onMatchStart("ManualButton")
				Util.notify("Match Baru", "Riwayat usedWords dikosongkan.", 2, "check")
			end,
		})
	end

	-- TAB 2: STRATEGI, PROFIL AKHIRAN & FILTER
	do
		local StrategyTab = Window:Tab({ Title = "Strategi & Filter", Icon = "sliders-horizontal", Border = true })
		local ModeSection = StrategyTab:Section({ Title = "7 Mode Scoring Modern (Hybrid PrefixCount + HARD_SUFFIX)", Opened = true })

		ModeSection:Dropdown({
			Title = "Mode Strategi AI",
			Desc = "Smart Endgame (jebakan), Menang Cepat, Natural/Umum, Longest, Shortest, Complete Index (kata baru), Normal.",
			Values = Constants.PlaystyleModes,
			Value = Config.Playstyle,
			Callback = function(selected)
				if type(selected) == "string" then
					Config.Playstyle = selected
					Util.safeSetDesc(UI.paragStatus, "Mode Strategi: " .. selected)
				end
			end,
		})

		ModeSection:Dropdown({
			Title = "Target Panjang Akhiran",
			Desc = "Auto mengikuti Stage (early/mid/late) & Opponent Pattern Reader.",
			Values = Constants.ChainLengthModes,
			Value = Config.ChainMode,
			Callback = function(selected)
				if type(selected) == "string" then Config.ChainMode = selected end
			end,
		})

		ModeSection:Toggle({
			Title = "Anti-Repeat (Per-Match & Cross-Match)",
			Desc = "Penalti pengulangan akhiran & kata lintas match agar variasi selalu segar.",
			Value = true,
			Callback = function(v) Config.AntiRepeatEnabled = v end,
		})

		ModeSection:Toggle({
			Title = "2-Ply Lookahead (Anti-Bumerang)",
			Desc = "Evaluasi balasan lawan agar jebakan tidak berbalik menjebak kita.",
			Value = true,
			Callback = function(v) Config.EnableLookahead = v end,
		})

		ModeSection:Toggle({
			Title = "Panjang Kata > Panjang Prefix",
			Desc = "Hindari kata yang sama persis dengan awalan (fallback otomatis jika kosong).",
			Value = true,
			Callback = function(v) Config.RequireLongerThanPrefix = v end,
		})

		ModeSection:Toggle({
			Title = "Gunakan KBBI Extended (Tier 2)",
			Desc = "Aktifkan 48.000+ kata tambahan KBBI v6.1.0 jika Tier 1 habis.",
			Value = true,
			Callback = function(v) Config.UseExtendedDict = v end,
		})

		ModeSection:Toggle({
			Title = "Blokir Kata Tidak Baku (Ketat)",
			Desc = "Hindari 1.270 kata tidak baku resmi (praktek, apotik, resiko, dll.).",
			Value = false,
			Callback = function(v) Config.BlockTidakBaku = v end,
		})

		local FilterSection = StrategyTab:Section({ Title = "Filter Akhiran Target (1H, 2H, 3H & Profil)", Opened = true })

		local dropdownFilter1 = FilterSection:Dropdown({
			Title = "Filter Akhiran 1 Huruf",
			Values = Constants.SingleSuffixOptions,
			Value = {},
			Multi = true,
			AllowNone = true,
			SearchBarEnabled = true,
			Callback = function(selected)
				State.filter1 = {}
				if type(selected) == "table" then
					for _, item in ipairs(selected) do
						local s = type(item) == "table" and item.Title or item
						if type(s) == "string" and #s == 1 then State.filter1[s:lower()] = true end
					end
				end
			end,
		})

		local dropdownFilter2 = FilterSection:Dropdown({
			Title = "Filter Akhiran 2 Huruf (HARD_SUFFIX)",
			Values = Constants.DoubleSuffixOptions,
			Value = {},
			Multi = true,
			AllowNone = true,
			SearchBarEnabled = true,
			Callback = function(selected)
				State.filter2 = {}
				if type(selected) == "table" then
					for _, item in ipairs(selected) do
						local s = type(item) == "table" and item.Title or item
						if type(s) == "string" and #s == 2 then State.filter2[s:lower()] = true end
					end
				end
			end,
		})

		local dropdownFilter3 = FilterSection:Dropdown({
			Title = "Filter Akhiran 3 Huruf (HARD_SUFFIX)",
			Values = Constants.TripleSuffixOptions,
			Value = {},
			Multi = true,
			AllowNone = true,
			SearchBarEnabled = true,
			Callback = function(selected)
				State.filter3 = {}
				if type(selected) == "table" then
					for _, item in ipairs(selected) do
						local s = type(item) == "table" and item.Title or item
						if type(s) == "string" and #s == 3 then State.filter3[s:lower()] = true end
					end
				end
			end,
		})

		FilterSection:Input({
			Title = "Filter Akhiran Kustom (1-4 Huruf)",
			Desc = "Pisahkan koma: eks, rks, dex, psy, ox (kosongkan untuk matikan).",
			Placeholder = "Contoh: eks, rks, dex, ox...",
			Value = "",
			Callback = function(input)
				State.customSuffixes = {}
				if type(input) ~= "string" or input == "" then return end
				for token in input:lower():gmatch("[^,%s]+") do
					local clean = token:gsub("[^a-z]", "")
					if #clean >= 1 and #clean <= 4 then
						State.customSuffixes[#State.customSuffixes + 1] = clean
					end
				end
				if #State.customSuffixes > 0 then
					Util.notify("Filter Kustom", "Aktif: " .. table.concat(State.customSuffixes, ", "):upper(), 2, "check")
				end
			end,
		})

		local profileNameDraft = "JebakanKu"
		FilterSection:Input({
			Title = "Nama Profil Akhiran (Save / Load JSON)",
			Placeholder = "Nama profil, mis: Killer1",
			Value = profileNameDraft,
			Callback = function(val)
				if type(val) == "string" and #val > 0 then profileNameDraft = val end
			end,
		})

		FilterSection:Button({
			Title = "Simpan Profil Akhiran Sekarang",
			Desc = "Simpan kombinasi filter 1H/2H/3H/Kustom ke suffix_profiles.json.",
			Icon = "save",
			Callback = function()
				if Engine.saveSuffixProfile(profileNameDraft) then
					Util.notify("Profil Disimpan", "Profil '" .. profileNameDraft .. "' tersimpan permanen!", 2, "check")
				end
			end,
		})

		FilterSection:Button({
			Title = "Muat Profil Akhiran",
			Desc = "Terapkan profil sesuai nama di kotak atas.",
			Icon = "folder-open",
			Callback = function()
				if Engine.loadSuffixProfile(profileNameDraft) then
					Util.notify("Profil Dimuat", "Profil '" .. profileNameDraft .. "' diaktifkan!", 2, "check")
				else
					Util.notify("Profil Tidak Ada", "Belum ada profil bernama '" .. profileNameDraft .. "'.", 2, "circle-alert")
				end
			end,
		})

		FilterSection:Button({
			Title = "Preset Jebakan Mematikan (HARD_SUFFIX)",
			Desc = "Aktifkan Q, X, Z, F, V + KS, RT, LT, RH, LH, OX, EX + EKS, RKS, DEX, PSY.",
			Icon = "zap",
			Callback = function()
				pcall(function()
					dropdownFilter1:Select({ "Q", "X", "Z", "F", "V" })
					dropdownFilter2:Select({ "KS", "RT", "LT", "RH", "LH", "OX", "EX" })
					dropdownFilter3:Select({ "EKS", "RKS", "DEX", "PSY" })
				end)
				State.filter1 = { q = true, x = true, z = true, f = true, v = true }
				State.filter2 = { ks = true, rt = true, lt = true, rh = true, lh = true, ox = true, ex = true }
				State.filter3 = { eks = true, rks = true, dex = true, psy = true }
				Util.notify("Preset Aktif", "Filter HARD_SUFFIX diaktifkan!", 3, "zap")
			end,
		})

		FilterSection:Button({
			Title = "Bersihkan Semua Filter",
			Icon = "x",
			Callback = function()
				State.filter1 = {}
				State.filter2 = {}
				State.filter3 = {}
				State.customSuffixes = {}
				pcall(function()
					dropdownFilter1:Select({})
					dropdownFilter2:Select({})
					dropdownFilter3:Select({})
				end)
				Util.notify("Filter Direset", "Semua filter akhiran dimatikan.", 2, "check")
			end,
		})
	end

	-- TAB 3: DATABASE, CACHE & LAZY API
	do
		local DictTab = Window:Tab({ Title = "Database & Cache", Icon = "database", Border = true })
		local CacheSection = DictTab:Section({ Title = "Lazy API, Persistent Cache & Complete Index", Opened = true })

		UI.paragCacheInfo = CacheSection:Paragraph({ Title = "Status Cache, API & Index", Desc = "Memuat cache lokal..." })

		CacheSection:Toggle({
			Title = "Lazy API Validation (On-Demand)",
			Desc = "Prioritas 1: cache_valid (0ms). Prioritas 2: cek 1 kandidat ke API & simpan append-only.",
			Value = true,
			Callback = function(v)
				Config.LazyApiEnabled = v
				Engine.updateCacheInfoUI()
			end,
		})

		CacheSection:Toggle({
			Title = "Background Sync (Checkpoint + Rate Limit)",
			Desc = "Validasi kamus pelan-pelan di latar belakang & otomatis resume dari checkpoint.txt.",
			Value = false,
			Callback = function(v)
				Cache.bgSyncEnabled = v
				Util.notify("Background Sync", v and ("Aktif (" .. string.format("%.1fs", Cache.bgSyncDelaySec) .. "/kata)") or "Dijeda.", 2, v and "refresh-cw" or "pause")
			end,
		})

		CacheSection:Slider({
			Title = "Jeda Rate-Limit Background Sync (detik)",
			Step = 0.1,
			IsTooltip = true,
			Value = { Min = 1.0, Max = 5.0, Default = Cache.bgSyncDelaySec },
			Callback = function(val)
				local num = tonumber(val)
				if num then Cache.bgSyncDelaySec = clampNumber(num, 1.0, 5.0) end
			end,
		})

		CacheSection:Button({
			Title = "Reset Game Blacklist (game_blacklist.txt)",
			Icon = "eraser",
			Callback = function()
				Cache.blacklistSet = {}
				Cache.blacklistCount = 0
				FS.delete(Config.Files.GameBlacklist)
				if State.dictLoaded then Engine.rebuildUnusedCounters() end
				Engine.updateCacheInfoUI()
				Util.notify("Blacklist Direset", "game_blacklist.txt dikosongkan.", 2, "check")
			end,
		})

		CacheSection:Button({
			Title = "Reset Cache Invalid API (cache_invalid.txt)",
			Icon = "trash",
			Callback = function()
				Cache.invalidSet = {}
				Cache.invalidCount = 0
				FS.delete(Config.Files.CacheInvalid)
				Engine.updateCacheInfoUI()
				Util.notify("Cache Invalid", "cache_invalid.txt dikosongkan.", 2, "check")
			end,
		})

		local SearchSection = DictTab:Section({ Title = "Explorer Awalan & Cek API Live", Opened = true })
		local paragSearch = SearchSection:Paragraph({ Title = "Hasil Top-12 Kandidat", Desc = "Ketik awalan (mis: a, an, kan, andi) untuk melihat rekomendasi terbaik." })

		SearchSection:Input({
			Title = "Cari berdasarkan Awalan",
			Placeholder = "Contoh: a, an, kan, andi...",
			Value = "",
			Callback = function(input)
				if not State.dictLoaded or type(input) ~= "string" then return end
				local clean = Util.sanitizePrefix(input)
				if #clean < 1 then
					State.lastSearchBestWord = nil
					State.lastSearchPrefix = nil
					Util.safeSetDesc(paragSearch, "Masukkan minimal 1 huruf.")
					return
				end
				local res = Engine.getTopCandidates(clean, { topN = 12, useLazyApi = false, requireLonger = false })
				if res.status ~= "OK" or #res.candidates == 0 then
					State.lastSearchBestWord = nil
					State.lastSearchPrefix = nil
					Util.safeSetDesc(paragSearch, "Tidak ada kata KBBI valid untuk awalan '" .. clean:upper() .. "'.")
					return
				end
				State.lastSearchBestWord = res.candidates[1].word
				State.lastSearchPrefix = clean
				local targetLen = Engine.resolveTargetChainLen(#clean)
				local lines = {}
				for i, item in ipairs(res.candidates) do
					local w = item.word
					local suf = Util.getSuffix(w, targetLen)
					local opp = Engine.countOptionsForPrefix(suf)
					lines[#lines + 1] = string.format(
						"%d. %s %s (Lawan '%s': %d opsi)",
						i, w:upper(), Input.formatCandidateTag(w, item.source), suf:upper(), opp
					)
				end
				Util.safeSetDesc(
					paragSearch,
					"Awalan '" .. clean:upper() .. "' (" .. Util.formatNumber(Engine.countOptionsForPrefix(clean)) .. " opsi):\n"
						.. table.concat(lines, "\n")
				)
			end,
		})

		SearchSection:Button({
			Title = "Ketik Hasil #1 dari Explorer",
			Icon = "keyboard",
			Callback = function()
				if not State.lastSearchBestWord or not State.lastSearchPrefix then
					Util.notify("Explorer", "Cari awalan terlebih dahulu.", 2, "info")
					return
				end
				Input.autoTypeWithRetry(State.lastSearchPrefix, State.lastSearchBestWord)
			end,
		})

		local paragAnalysis = SearchSection:Paragraph({ Title = "Analisis & Cek API 1 Kata", Desc = "Ketik 1 kata lengkap untuk cek lokal + validasi API KBBI live." })

		SearchSection:Input({
			Title = "Cek Kata (Lokal + API)",
			Placeholder = "Contoh: mantan, kompleks...",
			Value = "",
			Callback = function(input)
				if not State.dictLoaded or type(input) ~= "string" then return end
				local clean = Util.sanitizePrefix(input)
				if #clean < 2 then return end
				local tier = DB.wordTier[clean]
				local localStatus = Cache.blacklistSet[clean] and "GAME BLACKLISTED"
					or (tier == 1 and "KBBI Gold (Tier 1)" or (tier == 2 and "KBBI Extended (Tier 2)" or "Tidak di lokal"))
				Util.safeSetDesc(paragAnalysis, "Mengecek '" .. clean:upper() .. "'...")
				task.spawn(function()
					local apiRes = Config.LazyApiEnabled and Engine.validateWordWithApi(clean) or "SKIPPED"
					local s1, s2 = Util.getSuffix(clean, 1), Util.getSuffix(clean, 2)
					Util.safeSetDesc(
						paragAnalysis,
						string.format(
							"Kata: %s (%d huruf) | TrapScore: %s\n• Lokal: %s | API: %s | Index: %s\n• Match: %s | 1H '%s': %s | 2H '%s': %s",
							clean:upper(), #clean, Util.formatNumber(Engine.trapScore(clean, 2)),
							localStatus, apiRes, Cache.indexUsedSet[clean] and "Pernah" or "BARU",
							State.usedWords[clean] and "TERPAKAI" or "TERSEDIA",
							s1:upper(), Util.formatNumber(Engine.countOptionsForPrefix(s1)),
							s2:upper(), Util.formatNumber(Engine.countOptionsForPrefix(s2))
						)
					)
				end)
			end,
		})

		local DictManageSection = DictTab:Section({ Title = "Informasi Database KBBI", Opened = true })
		UI.paragDictInfo = DictManageSection:Paragraph({ Title = "Statistik Database", Desc = DB.sourceSummary })

		DictManageSection:Button({
			Title = "Reload & Rebuild Database KBBI (Bypass Cache)",
			Icon = "refresh-cw",
			Callback = function()
				if State.isLoadingDict then Util.notify("Database", "Sedang dimuat...", 2, "loader"); return end
				task.spawn(function() Loader.loadAllDictionaries(true) end)
			end,
		})
	end

	-- TAB 4: PENGATURAN & SELF-TEST
	do
		local SettingsTab = Window:Tab({ Title = "Pengaturan", Icon = "settings", Border = true })
		local TestSection = SettingsTab:Section({ Title = "Self-Test Integritas Logika (Test A - M)", Opened = true })

		UI.paragTestResult = TestSection:Paragraph({
			Title = "Hasil Self-Test",
			Desc = "Klik tombol di bawah untuk menguji seluruh validasi, sanitizer, HARD_SUFFIX, stage, Top-N, & fallback.",
		})

		TestSection:Button({
			Title = "Jalankan Self-Test Lengkap (Test A - M)",
			Icon = "check",
			Callback = function()
				Engine.runMandatorySelfTests()
				Util.notify("Self-Test Selesai", "Lihat ringkasan di panel atau Console F9.", 3, "check")
			end,
		})

		local UiSection = SettingsTab:Section({ Title = "Tampilan & Kontrol UI", Opened = true })

		UiSection:Keybind({
			Title = "Tombol Buka/Tutup UI",
			Value = "RightControl",
			Callback = function(keyName)
				pcall(function()
					if type(keyName) == "string" and Enum.KeyCode[keyName] then
						Window:SetToggleKey(Enum.KeyCode[keyName])
					end
				end)
			end,
		})

		UiSection:Dropdown({
			Title = "Tema WindUI",
			Values = { "Dark", "Midnight", "Indigo", "Sky", "Emerald", "Violet", "Rose", "Crimson", "Amber", "Light" },
			Value = "Dark",
			Callback = function(themeName)
				pcall(function() WindUI:SetTheme(themeName) end)
			end,
		})

		UiSection:Toggle({
			Title = "Debug Log (Console F9)",
			Value = false,
			Callback = function(v) Config.DebugLog = v end,
		})

		local InfoSection = SettingsTab:Section({ Title = "Tentang & Cleanup", Opened = true })

		InfoSection:Paragraph({
			Title = "Sambung Kata Smart AI v" .. Config.ScriptVersion,
			Desc = "100% Gratis & Open Source (MIT License).\nGUI: WindUI Open Source.\nScoring: Hybrid Real-Time PrefixCount + HARD_SUFFIX + Stage + Opponent Pattern + 2-Ply Lookahead + Anti-Repeat + 7 Modes.\nRepo: " .. Config.RepoUrl,
			Buttons = {
				{
					Title = "Salin Link GitHub",
					Icon = "copy",
					Callback = function()
						if type(setclipboard) == "function" then
							pcall(setclipboard, Config.RepoUrl)
							Util.notify("GitHub", "Link repository disalin ke clipboard!", 2, "check")
						else
							Util.notify("GitHub", Config.RepoUrl, 4, "link")
						end
					end,
				},
			},
		})

		InfoSection:Button({
			Title = "Tutup & Hentikan Script (Destroy)",
			Color = Color3.fromHex("#EF4444"),
			Icon = "power",
			Callback = function()
				if type(_G._SambungKataCleanup) == "function" then
					_G._SambungKataCleanup()
				end
			end,
		})
	end

	pcall(function() MainTab:Select() end)
end

buildInterface()

-- ============================================================================
-- 15. CLEANUP HANDLER & PUBLIC DIAGNOSTIC API
-- ============================================================================
local function cleanup()
	if not State.isAlive then return end
	State.isAlive = false
	Cache.bgSyncEnabled = false
	State.activeSessionId = State.activeSessionId + 1
	State.stopRequested = true
	State.isTyping = false
	State.typingStartTime = nil
	Engine.flushNewWordsQueue()

	for _, conn in ipairs(RemoteState.connections) do
		pcall(function()
			if conn and conn.Disconnect then conn:Disconnect() end
		end)
	end
	RemoteState.connections = {}

	pcall(function()
		if UI.Window and UI.Window.Destroy then UI.Window:Destroy() end
	end)
end

_G._SambungKataCleanup = cleanup
_G.SambungKataRunTests = Engine.runMandatorySelfTests

_G._SambungKataAPI = {
	version = Config.ScriptVersion,
	Config = Config,
	Constants = Constants,
	State = State,
	Cache = Cache,
	Util = Util,
	Engine = Engine,
	Input = Input,
	Loader = Loader,
	getState = function()
		return {
			dictLoaded = State.dictLoaded,
			totalWords = #DB.allWords,
			usedCount = State.usedCount,
			matchState = State.matchState,
			matchNumber = State.matchNumber,
			roundCount = State.roundCount,
			oppPatternCurrent = State.oppPatternCurrent,
			lastMatchResult = State.lastMatchResult,
			cacheValidCount = Cache.validCount,
			cacheInvalidCount = Cache.invalidCount,
			gameBlacklistCount = Cache.blacklistCount,
			indexUsedCount = Cache.indexUsedCount,
			checkpointIndex = Cache.checkpointIndex,
			startupLoadMs = DB.startupLoadMs,
			apiTotalCalls = Cache.apiTotalCalls,
			apiCacheHits = Cache.apiCacheHits,
		}
	end,
}

pcall(function()
	if UI.Window and UI.Window.OnDestroy then
		UI.Window:OnDestroy(function() cleanup() end)
	end
end)

-- ============================================================================
-- 16. BACKGROUND TASKS (REMOTES, WATCHDOG, FLUSHER, GUI FALLBACK, BG SYNC, DB)
-- ============================================================================
bindGameRemotesAndSignals()

-- Task 1: Watchdog Anti-Macet
task.spawn(function()
	while State.isAlive do
		task.wait(2.5)
		if not State.isAlive then break end
		if State.isTyping and State.typingStartTime and (tick() - State.typingStartTime) > Config.WatchdogTimeout then
			Util.safeSetDesc(UI.paragStatus, "Watchdog: pengetikan macet > " .. Config.WatchdogTimeout .. "d, sesi direset!")
			Input.forceReset()
			State.lastDetectedPrefix = ""
		end
	end
end)

-- Task 2: Buffered Flusher untuk NewWordsQueue (tiap 5 detik, zero micro-stutter)
task.spawn(function()
	while State.isAlive do
		task.wait(5)
		if not State.isAlive then break end
		Engine.flushNewWordsQueue()
	end
end)

-- Task 3: Loop Auto-Detect GUI Fallback (hanya berjalan jika mode Keyboard / tanpa Remote Native)
task.spawn(function()
	while State.isAlive do
		if State.dictLoaded and Config.AutoDetect and not State.isTyping and not Input.shouldUseRemoteNative() then
			local okDet, detected, detMethod = pcall(Input.detectCurrentPrefix)
			if not okDet then detected = nil; detMethod = nil end

			local now = tick()
			local shouldTrigger = detected and detected ~= ""
				and (detected ~= State.lastDetectedPrefix or (now - State.lastDetectTime) > 3.5)

			if shouldTrigger and detected then
				if detected ~= State.lastDetectedPrefix then
					Engine.recordOpponentPattern(detected)
				end
				State.lastDetectedPrefix = detected
				State.lastDetectMethod = detMethod or "-"
				State.lastDetectTime = now
				local availCnt = Engine.countOptionsForPrefix(detected)
				Util.safeSetDesc(
					UI.paragDetect,
					"Terdeteksi (" .. #detected .. "H | Stage: " .. Engine.getStage(#detected):upper() .. "): " .. detected
						.. "\nMetode: " .. State.lastDetectMethod .. " | Opsi KBBI: " .. Util.formatNumber(availCnt)
				)

				if Config.AutoType then
					Input.autoTypeWithRetry(detected)
					local waited = 0
					repeat
						task.wait(0.1)
						waited = waited + 0.1
					until not State.isTyping or not State.isAlive or waited > (Config.WatchdogTimeout + 4)

					if not State.isAlive then break end
					if State.isTyping then
						Input.forceReset()
						Util.safeSetDesc(UI.paragStatus, "Loop timeout, sesi direset otomatis.")
					end

					task.wait(0.45)
					if State.lastTurnSucceeded then
						State.lastDetectedPrefix = ""
						State.lastDetectTime = 0
					else
						State.lastDetectTime = tick()
					end
				else
					local res = Engine.getTopCandidates(detected, { topN = Config.TopNCandidates })
					if res.status == "OK" then
						State.lastTopCandidates = res.candidates
						local preview = {}
						for i, c in ipairs(res.candidates) do
							preview[#preview + 1] = i .. ". " .. c.word:upper() .. " " .. Input.formatCandidateTag(c.word, c.source)
						end
						Util.safeSetDesc(UI.paragWords, "Saran Top-5:\n" .. table.concat(preview, " | "))
					else
						Util.safeSetDesc(UI.paragWords, "Tidak ada kandidat untuk: " .. detected)
					end
				end
			end
		end
		task.wait(0.25)
	end
end)

-- Task 4: Background Sync Opsional (Checkpoint + Rate Limit Sekuensial)
task.spawn(function()
	while State.isAlive do
		if State.dictLoaded and Cache.bgSyncEnabled and not State.isTyping and tick() >= Cache.apiCooldownUntil then
			Cache.bgSyncRunning = true
			if Cache.checkpointIndex > #DB.allWords then
				Cache.bgSyncEnabled = false
				Cache.bgSyncRunning = false
				Util.notify("Background Sync", "Seluruh kamus selesai divalidasi!", 4, "check")
			else
				local word = DB.allWords[Cache.checkpointIndex]
				if word and not Cache.validSet[word] and not Cache.invalidSet[word] and not Cache.blacklistSet[word] then
					local res = Engine.validateWordWithApi(word)
					if res == "VALID" or res == "INVALID" then
						Cache.checkpointIndex = Cache.checkpointIndex + 1
						FS.write(Config.Files.Checkpoint, tostring(Cache.checkpointIndex))
						Engine.updateCacheInfoUI()
					end
					task.wait(Cache.bgSyncDelaySec)
				else
					Cache.checkpointIndex = Cache.checkpointIndex + 1
					if Cache.checkpointIndex % 250 == 0 then
						FS.write(Config.Files.Checkpoint, tostring(Cache.checkpointIndex))
						Engine.updateCacheInfoUI()
						task.wait(0.05)
					end
				end
			end
		else
			Cache.bgSyncRunning = false
			task.wait(1.0)
		end
	end
end)

-- Task 5: Auto-Join Table Smart Loop (100% V19.txt: cek tiap 1 detik saat tidak sedang match)
task.spawn(function()
	while State.isAlive do
		task.wait(1)
		if not State.isAlive then break end
		if Config.AutoJoin then
			pcall(Engine.scanAndJoinTable, false)
		end
	end
end)

-- Task 6: Inisialisasi Database KBBI (Single-Pass Local Cache -> GitHub -> Upstream -> Cloud Auto-Sync)
task.spawn(function()
	Loader.loadAllDictionaries(false)
end)
