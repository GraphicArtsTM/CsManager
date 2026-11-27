-- Names: генерация никнеймов, названий команд, спонсоров
local Names = {}

local NICK_BASE = {
	"zyra", "kovu", "frost", "blink", "vexa", "nimbus", "rako", "tusk", "orbit", "milo", "jinx", "drako", "sable", "pyro", "kito",
	"lumen", "brisk", "zeal", "havok", "quill", "rune", "snag", "torq", "vipr", "wisp", "yeti", "zorro", "axel", "bolt", "cinder",
	"dusk", "ember", "fjord", "grit", "hex", "ion", "jolt", "karma", "lynx", "mako", "nox", "onyx", "pulse", "quasar", "razz",
	"shard", "tempo", "umbra", "volt", "warden", "xeno", "yonder", "zenit", "arko", "bravo", "crank", "deimos", "eskimo", "flux", "gaze",
	"hollow", "inkk", "jaguar", "kestrel", "lotus", "moxie", "nebula", "otto", "panda", "quark", "rift", "sonar", "tundra", "uno", "vandal",
	"wasabi", "xpert", "yuki", "zest", "ace", "brutus", "cosmo", "dante", "echo", "fable", "gecko", "hydra", "icarus", "juno", "koda",
	"lazer", "mamba", "nova", "omen", "pixel", "quest", "reaper", "sly", "titan", "ultra", "vortex", "wolfy", "xyz", "yolo", "zappa",
	"azure", "barbos", "chilly", "dobro", "elixir", "fenix", "ghost", "huntr", "iceman", "jester", "kraken", "loki", "medic", "ninjaz", "oreo",
	"phaze", "qwerty", "rambo", "saint", "taco", "unit", "vibe", "wizz", "xan", "yara", "zulu", "aim", "bishop", "cobalt", "dingo",
	"elk", "fuse", "glitch", "hawk", "indigo", "jett", "kilo", "lucid", "mint", "nordic", "opal", "prism", "quiet", "rook", "sensei",
	"tox", "urchin", "vector", "whale", "xray", "yung", "zion", "boba", "crisp", "dash", "egg", "fizz", "gummy", "hush", "izzy",
}

local NICK_SUFFIX = { "", "", "", "", "x", "z", "o", "y", "1", "7", "99", "er", "ik", "ov", "_", "s", "ie", "ka" }

local TEAM_ADJ = {
	"Iron", "Neon", "Crimson", "Silent", "Atomic", "Polar", "Golden", "Shadow", "Rapid", "Lunar", "Royal", "Wild", "Toxic", "Static",
	"Solar", "Frozen", "Electric", "Mystic", "Savage", "Velvet", "Cyber", "Steel", "Hyper", "Phantom", "Rogue", "Storm", "Blazing",
	"Midnight", "Echo", "Arctic", "Scarlet", "Cobalt", "Ivory", "Obsidian", "Emerald", "Copper", "Vivid", "Hidden", "Northern", "Lucky",
}
local TEAM_NOUN = {
	"Wolves", "Owls", "Ravens", "Sharks", "Foxes", "Vipers", "Bears", "Titans", "Knights", "Hawks", "Lynx", "Cobras", "Spartans",
	"Pirates", "Monks", "Samurai", "Rhinos", "Falcons", "Jackals", "Ghosts", "Comets", "Bulls", "Hornets", "Dragons", "Panthers",
	"Rebels", "Nomads", "Giants", "Mavericks", "Wizards", "Squids", "Badgers", "Otters", "Yetis", "Crows", "Mantis", "Golems", "Bison",
}

local SPONSOR_A = { "Pottery", "Pixel", "Turbo", "Fresh", "Mega", "Nord", "Urban", "Cosmic", "Happy", "Prime", "Rocket", "Snack", "Blue", "Green", "Solid" }
local SPONSOR_B = { "Shed", "Barbers", "Energy", "Gear", "Bank", "Chairs", "Mouse", "Noodles", "Cola", "Motors", "Labs", "Hosting", "Coffee", "Peripherals", "Airlines" }

-- эмблемы команд по существительному в названии
local EMBLEMS = {
	Wolves = "🐺", Owls = "🦉", Ravens = "🐦", Sharks = "🦈", Foxes = "🦊", Vipers = "🐍", Bears = "🐻", Titans = "🗿",
	Knights = "⚔️", Hawks = "🦅", Lynx = "🐱", Cobras = "🐍", Spartans = "🛡️", Pirates = "🏴‍☠️", Monks = "📿", Samurai = "🗡️",
	Rhinos = "🦏", Falcons = "🦅", Jackals = "🐕", Ghosts = "👻", Comets = "☄️", Bulls = "🐂", Hornets = "🐝", Dragons = "🐉",
	Panthers = "🐆", Rebels = "✊", Nomads = "🐫", Giants = "🗻", Mavericks = "🐎", Wizards = "🧙", Squids = "🦑", Badgers = "🦡",
	Otters = "🦦", Yetis = "❄️", Crows = "🐦", Mantis = "🦗", Golems = "🪨", Bison = "🦬",
}
Names.EMBLEM_CHOICES = { "🐺", "🦅", "🐉", "🦈", "🦊", "🐻", "⚔️", "🛡️", "👑", "🔥", "⚡", "💀", "🚀", "⭐", "🎯", "🦁" }

function Names.emblem(name)
	for w in string.gmatch(name or "", "%S+") do
		if EMBLEMS[w] then
			return EMBLEMS[w]
		end
	end
	return "⭐"
end

function Names.nick(rng, used)
	for _ = 1, 50 do
		local n = rng:pick(NICK_BASE) .. rng:pick(NICK_SUFFIX)
		if rng:chance(0.18) then
			n = n:sub(1, 1):upper() .. n:sub(2)
		end
		if rng:chance(0.08) then
			n = n:upper()
		end
		if not used[n:lower()] then
			used[n:lower()] = true
			return n
		end
	end
	local n = rng:pick(NICK_BASE) .. tostring(rng:int(100, 9999))
	used[n:lower()] = true
	return n
end

function Names.team(rng, used)
	for _ = 1, 100 do
		local n = rng:pick(TEAM_ADJ) .. " " .. rng:pick(TEAM_NOUN)
		if not used[n] then
			used[n] = true
			return n
		end
	end
	local n = rng:pick(TEAM_ADJ) .. " " .. rng:pick(TEAM_NOUN) .. " " .. rng:int(2, 99)
	used[n] = true
	return n
end

function Names.short(name)
	local parts = {}
	for w in string.gmatch(name, "%S+") do
		parts[#parts + 1] = w
	end
	if #parts >= 2 then
		return (parts[1]:sub(1, 1) .. parts[2]:sub(1, 2)):upper()
	end
	return name:sub(1, 3):upper()
end

function Names.sponsor(rng)
	return rng:pick(SPONSOR_A) .. " " .. rng:pick(SPONSOR_B)
end

return Names
