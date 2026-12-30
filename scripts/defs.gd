class_name Defs
## Shared game rules. Server and clients must agree on everything in here.

const TITLE := "BLOODKNUCKLE"
const HERO := "Knox Harlan"
const VERSION := "0.8.0"
const PROTOCOL := 6
const TICK := 1.0 / 60.0

# Movement (metres, seconds)
const RUN := 9.0
const WALK := 4.5
const CROUCH_SPEED := 3.6
const SWIM := 5.5
const JUMP := 7.6
const GRAVITY := 20.0
const STEP := 0.6
const STAND_H := 1.8
const CROUCH_H := 1.05
const RADIUS := 0.4
const JET_SPEED := 6.0
const JET_BURN := 8.0  # fuel per second out of 100

# Button bits in a player command
const B_JUMP := 1
const B_CROUCH := 2
const B_FIRE := 4
const B_ALT := 8
const B_USE := 16
const B_KICK := 32
const B_JET := 64
const B_WALK := 128
const B_MED := 256
const B_PUNCH := 512
const B_LIGHT := 1024
const B_ZOOM := 2048

# Physics layers
const L_WORLD := 1
const L_ACTOR := 2

enum W { BOOT, PISTOL, SHOTGUN, CHAIN, ROCKET, PIPE, MINE, FLAME, NADE, RAIL, FIST, RIFLE }
const SLOTS := 10          # selectable weapons; the fist has its own key
const CAMPAIGN := ["neon_gutter", "dead_weight", "blackout", "house_edge", "paper_trail", "hard_hat", "penthouse"]
const ARENAS := {scrapyard="SCRAPYARD SLAM", meltdown="MELTDOWN", high_tide="HIGH TIDE", cold_cuts="COLD CUTS", checkout="CHECKOUT TIME", breakfast="BREAKFAST OF CHUMPS"}
const SNIPER := {rooftops="ROOM WITH A VIEW"}   # maps for the snipers-only game
const BULLET_SPEED := 140.0   # the rifle: m/s, and how fast its bullet falls. The scope's marks follow from these.
const BULLET_FALL := 14.0
const SHARP := 2           # the fighter everybody plays there

## Playable characters. spread, melee, push: multipliers. scope: every gun can zoom.
const FIGHTERS := [
	{id="player", name="Knox Harlan", role="ALL-ROUNDER", about="No weaknesses, no manners.\nA fair fight, which is unusual for him.", hp=100, speed=1.0, r=0.4, size=1.0, spread=1.0, melee=1.0, push=1.0, jumps=1, scope=false, zoom_spread=1.0},
	{id="heavy", name="Big Berta Lund", role="HEAVY", about="Slow, but takes nearly twice the punishment.\nHits 60% harder with fists and boots.", hp=175, speed=0.78, r=0.46, size=1.14, spread=1.0, melee=1.6, push=0.5, jumps=1, scope=false, zoom_spread=1.0},
	{id="sniper", name="Silas Quill", role="SHARPSHOOTER", about="Fits a scope to anything. Hold RIGHT MOUSE to zoom:\nevery gun shoots far straighter. Less health.", hp=85, speed=1.0, r=0.4, size=1.0, spread=0.7, melee=0.9, push=1.0, jumps=1, scope=true, zoom_spread=0.2},
	{id="runner", name="Dash Moreno", role="RUNNER", about="20% faster and jumps twice.\nDo not get caught standing still.", hp=75, speed=1.2, r=0.4, size=0.97, spread=1.0, melee=1.0, push=1.2, jumps=2, scope=false, zoom_spread=1.0},
]
const WEAPONS := [
	{name="STEEL TOE", ammo="", rate=0.55, dmg=28, pellets=1, spread=0.0, range=2.3, use=0, snd="kick", auto=true},
	{name="SIDEWINDER", ammo="pistol", rate=0.17, dmg=9, pellets=1, spread=0.012, range=90.0, use=1, snd="pistol", auto=true},
	{name="DOORBELL", ammo="shells", rate=0.85, dmg=9, pellets=12, spread=0.125, range=60.0, use=1, snd="shotgun", auto=true},
	{name="SEWING MACHINE", ammo="chain", rate=0.075, dmg=9, pellets=1, spread=0.03, range=90.0, use=1, snd="chain", auto=true},
	{name="POSTMAN", ammo="rockets", rate=0.8, dmg=95, pellets=0, spread=0.0, range=0.0, use=1, snd="rocket", auto=true},
	{name="TIN CANS", ammo="pipes", rate=0.55, dmg=110, pellets=0, spread=0.0, range=0.0, use=1, snd="throw", auto=false},
	{name="PARTY CRASHER", ammo="mines", rate=0.7, dmg=120, pellets=0, spread=0.0, range=2.6, use=1, snd="throw", auto=false},
	{name="CREME BRULEE", ammo="fuel", rate=0.07, dmg=4, pellets=0, spread=0.0, range=8.5, use=1, snd="flame", auto=true},
	{name="HOUSEWARMER", ammo="nades", rate=0.6, dmg=100, pellets=0, spread=0.0, range=0.0, use=1, snd="thunk", auto=true},
	{name="LAST CALL", ammo="slugs", rate=1.25, dmg=130, pellets=0, spread=0.0, range=120.0, use=1, snd="rail", auto=true},
	{name="KNUCKLES", ammo="", rate=0.3, dmg=17, pellets=1, spread=0.0, range=2.1, use=0, snd="punch", auto=false},
	{name="LONG LEASE", ammo="", rate=1.4, dmg=60, pellets=1, spread=0.05, range=400.0, use=0, snd="rifle", auto=true},   # snipers only; a headshot always does it
]
const AMMO_MAX := {pistol=200, shells=50, chain=300, rockets=40, pipes=20, mines=10, fuel=200, nades=24, slugs=20}

const PICKUPS := {
	stim={label="Stim patch", hp=10, cap=100, col=Color(0.9, 0.2, 0.2), respawn=15},
	medbox={label="Med box", hp=30, cap=100, col=Color(1, 0.25, 0.25), respawn=20},
	atomic={label="GLOW-IN-THE-DARK HEALTH", hp=50, cap=200, col=Color(0.3, 1, 0.9), respawn=45},
	armor={label="Riot vest", armor=100, col=Color(0.3, 0.55, 1), respawn=30},
	medkit={label="Pocket medic", medkit=100, col=Color(1, 0.5, 0.5), respawn=40},
	jetpack={label="JETPACK", jet=100.0, col=Color(1, 0.7, 0.2), respawn=45},
	red_key={label="RED KEYCARD", key="red", col=Color(1, 0.1, 0.1), respawn=0},
	blue_key={label="BLUE KEYCARD", key="blue", col=Color(0.15, 0.4, 1), respawn=0},
	yellow_key={label="YELLOW KEYCARD", key="yellow", col=Color(1, 0.8, 0.1), respawn=0},
	w_shotgun={label="DOORBELL", weapon=2, ammo="shells", n=10, col=Color(1, 0.8, 0.4), respawn=20},
	w_chain={label="SEWING MACHINE", weapon=3, ammo="chain", n=60, col=Color(1, 0.8, 0.4), respawn=20},
	w_rocket={label="POSTMAN", weapon=4, ammo="rockets", n=6, col=Color(1, 0.8, 0.4), respawn=30},
	w_flame={label="CREME BRULEE", weapon=7, ammo="fuel", n=70, col=Color(1, 0.55, 0.2), respawn=30},
	w_nade={label="HOUSEWARMER", weapon=8, ammo="nades", n=6, col=Color(0.6, 1, 0.4), respawn=30},
	w_rail={label="LAST CALL", weapon=9, ammo="slugs", n=5, col=Color(0.5, 0.75, 1), respawn=40},
	a_fuel={label="Lighter fluid", ammo="fuel", n=60, col=Color(1, 0.45, 0.1), respawn=20},
	a_nades={label="Grenades", ammo="nades", n=5, col=Color(0.45, 0.9, 0.3), respawn=20},
	a_slugs={label="Rail slugs", ammo="slugs", n=4, col=Color(0.4, 0.65, 1), respawn=25},
	a_pistol={label="Pistol rounds", ammo="pistol", n=24, col=Color(0.8, 0.7, 0.4), respawn=15},
	a_shells={label="Shells", ammo="shells", n=10, col=Color(0.9, 0.3, 0.2), respawn=15},
	a_chain={label="Chain belt", ammo="chain", n=60, col=Color(0.7, 0.8, 0.4), respawn=15},
	a_rockets={label="Rockets", ammo="rockets", n=5, col=Color(0.6, 0.7, 0.5), respawn=20},
	a_pipes={label="Tin cans", weapon=5, ammo="pipes", n=5, col=Color(0.6, 0.6, 0.6), respawn=20},
	a_mines={label="Party crashers", weapon=6, ammo="mines", n=3, col=Color(1, 0.3, 0.8), respawn=25},
}

const MONSTERS := {
	scav={label="Scav", hp=40, speed=4.2, h=1.8, r=0.4, scale=1.0, dmg=6, rate=1.1, range=32.0, attack="gun", pain=0.45, col=Color(0.45, 0.5, 0.25)},
	drone={label="Drone", hp=35, speed=5.0, h=0.9, r=0.45, scale=1.0, dmg=12, rate=1.6, range=30.0, attack="plasma", pain=0.3, fly=true, col=Color(0.5, 0.52, 0.6)},
	brute={label="Brute", hp=130, speed=6.4, h=2.1, r=0.55, scale=1.2, dmg=20, rate=0.9, range=2.4, attack="melee", pain=0.12, col=Color(0.5, 0.2, 0.18)},
	welder={label="Welder", hp=95, speed=4.6, h=1.85, r=0.45, scale=1.02, dmg=5, rate=1.3, range=7.5, attack="flame", pain=0.2, col=Color(0.3, 0.4, 0.5)},
	suit={label="Bailiff", hp=70, speed=5.2, h=1.85, r=0.4, scale=1.0, dmg=6, rate=1.2, range=40.0, attack="gun", burst=6, pain=0.3, col=Color(0.1, 0.1, 0.15)},
	landlord={label="THE LANDLORD", hp=3200, speed=3.6, h=5.6, r=1.7, scale=1.45, dmg=40, rate=1.4, range=70.0, attack="landlord", pain=0.0, boss=true, col=Color(0.4, 0.05, 0.1)},
	foreman={label="THE FOREMAN", hp=900, speed=4.4, h=3.2, r=0.9, scale=1.85, dmg=40, rate=1.5, range=45.0, attack="rockets", pain=0.0, boss=true, col=Color(0.75, 0.45, 0.1)},
}

const SKILLS := [
	{name="TICKLE ME", dmg=0.5, hp=0.8, bot=0.25},
	{name="ROUGH ME UP", dmg=1.0, hp=1.0, bot=0.5},
	{name="BREAK MY NOSE", dmg=1.4, hp=1.2, bot=0.75},
	{name="CALL MY MOTHER", dmg=2.0, hp=1.5, bot=1.0},
]

const QUIPS := {
	kill=["That's coming out of your deposit.", "Sit. Stay. Good corpse.", "You dropped something. Everything.", "I've had tougher sandwiches.", "Return to sender.", "Put that on my tab."],
	gib=["Some assembly required.", "Mop to aisle five.", "Well, that's modern art."],
	weapon=["Oh, we're going to be good friends.", "Finders keepers.", "Now it's a party."],
	secret=["Nobody hides the good stuff from me.", "Finders fee: all of it."],
	hurt=["That was my favourite rib.", "Okay. Now I'm annoyed."],
	start=["They towed my car. Big mistake."],
	boss=["You must be management."],
	landlord=["You towed my car, fat man."],
	evicted=["Consider this my notice."],
	exit=["Shift's over.", "I'm going off meat.", "Never liked the train.", "The house always loses.", "Now it's in writing.", "Next stop: the man himself.", "Found my car."],
	jackpot=["Finally, a landlord that pays me.", "Beginner's luck."],
	dark=["Who forgot the power bill?"],
	fountain=["Tastes like pennies."],
}

## What you read when you put somebody down. Keyed by how it happened.
const GREETS := {
	head=["HEADSHOT", "RIGHT BETWEEN THE EYES", "HATS OFF"],
	pistol=["PUNCTURED", "SMALL GUN, BIG DAY"], shotgun=["DING DONG", "DOOR SLAMMED"], chain=["STITCHED UP", "HEMMED IN"],
	kick=["GET THE BOOT", "SHOE SIZE: LETHAL"], punch=["BLOODY KNUCKLES", "LIGHTS OUT", "FACE, MEET FIST"],
	rocket=["SPECIAL DELIVERY", "SIGNED FOR"], pipe=["CANNED", "BOOM. RECYCLED"], mine=["PARTY'S OVER", "WATCH YOUR STEP"],
	nade=["HOUSEWARMED", "CATCH!"], fire=["WELL DONE", "CRISPY"], rail=["LAST CALL", "STRAIGHT THROUGH"], rifle=["LEASE TERMINATED", "LONG DISTANCE CALL"], edge=["MIND THE GAP", "GRAVITY DID THE REST", "SHOWN THE DOOR"], barrel=["BARREL OF LAUGHS", "OVER A BARREL"],
}
const MULTI := {2: "DOUBLE EVICTION", 3: "TRIPLE EVICTION", 4: "WHOLE FLOOR CLEARED", 5: "CONDEMNED THE BUILDING"}
const STREAKS := {5: "ON A ROLL", 8: "UNTOUCHABLE", 12: "OWNS THE PLACE"}
## Kill feed words, and what the loser is told.
const HOW := {head="headshot", pistol="pistol", shotgun="shotgun", chain="chaingun", kick="boot", punch="fist", rocket="rocket", pipe="tin can", mine="trip mine", nade="grenade", fire="fire", rail="railgun", barrel="barrel", rifle="rifle", edge="over the edge",
	fall="fell a long way", lava="took a bath in molten steel", drown="forgot to breathe", acid="melted in the rain", lightning="was struck by lightning", quake="fell over"}
const WEATHER := ["acid", "lightning", "quake"]   # deaths that cost no points

const BOT_NAMES := ["Lugnut", "Dog Ear", "Mister Pickle", "Gravel", "Tax Season", "Big Oof", "Crowbar", "Wet Floor"]
const COLORS := [Color(0.9, 0.25, 0.15), Color(0.15, 0.5, 1), Color(0.2, 0.85, 0.3), Color(1, 0.8, 0.1), Color(0.8, 0.3, 1), Color(0.1, 0.9, 0.9), Color(1, 0.5, 0.1), Color(0.95, 0.95, 0.95)]

static func clean(s: String, n: int) -> String:
	## Names and chat arrive from other machines: keep plain printable ASCII only.
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 32 and c < 127 and not ch in ["[", "]", "<", ">", "{", "}", "`", "\\"]:
			out += ch
		if out.length() >= n:
			break
	return out.strip_edges()

const TRACKS := {eviction="EVICTION NOTICE", foreclosure="FORECLOSURE", landlord="THE LANDLORD", music="NIGHT SHIFT"}
const CREDITS := "Co-programmed by\nbjornhellem and Claude"

static func drop(d: float) -> float:
	## How far below the crosshair a rifle bullet is after d metres.
	return BULLET_FALL / 2 * (d / BULLET_SPEED) ** 2

static func arc(from: Vector3, dir: Vector3, d: float) -> Vector3:
	return from + dir * d + Vector3.DOWN * drop(d)
