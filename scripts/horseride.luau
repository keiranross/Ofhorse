--!strict
-- Ofhorse for GTA VI (VISE): ride the game's own horses. Of course you can.
--
-- GTA VI has no riding system and no rider clips (RE 2026-12-19: no mount native,
-- the "mount" natives are vehicle ones). It does have a saddled horse
-- (crm_horse_generic_m_00) with its own walk / trot / canter / gallop. So this fakes it:
-- you're attached to the horse's back holding a dirt bike's seat pose, and the horse
-- is walked where the stick points by the game's own go-to task, so its legs are its own.
--
-- Keys (the game's own controls, so any controller the game takes works, a DualSense too):
-- F / Triangle (the game's enter, as for a car): a horse within reach -> get on; riding ->
-- get off. H / D-pad left: no horse near -> one is brought next to you; one further off ->
-- it comes to you.
-- Riding: WASD / left stick steer and walk (where the camera looks is forward); hold
-- Shift / Cross (A) (the game's sprint) to gallop. User 2026-12-19: the stick alone made it
-- run ("the horse just starts running, it should have a sprint button").
local VERSION = "1.0.1"

local function log(m: string)
	vise.log("horseride: " .. m)
end

-- The game's saddled horse (its kit carries saddle_00 and blanket_00).
local HORSE = vise.mm3_64("crm_horse_generic_m_00")
-- Our own riding pose (mods/stream/addon/horseride@rider.zcd, made by models/rider/pose.py
-- on Jason's skeleton): seat in the saddle, feet in its stirrups, fists on the reins.
-- The game's quad and motorbike seats are still there to cycle to (P / D-pad right).
local POSE = {
	dict = vise.joaat("horseride@ride"),
	clip = vise.joaat("ride_idle"),
}
-- Getting on and off (models/rider/mount.py, same dict): Jason walks to the horse's left side,
-- is attached to the saddle as when riding, and the clip carries his body from the ground up
-- into the seat (it ends on sit_reins exactly); getting off is the same motion backwards, then
-- he is let go standing where the clip left him. The game ignores the clips' translation
-- tracks (root and pelvis, live 2026-12-19, DevBridge): the clip turns and bends him, and the
-- script carries him along MOUNT_PATH by moving the attach offset every tick.
local RIDER_DICT = vise.joaat("horseride@rider")
local RIDE_DICT = vise.joaat("horseride@ride") -- the riding loops, a dictionary of their own (small files)
local GAIT = { vise.joaat("ride_idle"), vise.joaat("ride_walk"), vise.joaat("ride_trot"), vise.joaat("ride_gallop") }
local GAIT_TROT, GAIT_GALLOP = 1.7, 2.5 -- speeds (1 walk .. 3 gallop) where the trot and gallop loops take over
local GAIT_STICK = 0.15
local GAIT_BLEND_S = 0.4
local GAIT_MIN_S = 0.3 -- POSE.dict changes with the pose; the mount clips are always here
local MOUNT_S = 2.2 -- the clips' length (66 frames at 30 a second)
local MOUNT_HANDOFF_S = 0.15 -- sit_reins starts this long before the mount clip ends (its last frames are the seat)
local STAND = { x = -0.64, y = 0.112 } -- where he stands to get on, his origin in the horse's frame (right, forward)
local STAND_DZ = -0.783 -- his origin standing, under his origin in the saddle
local APPROACH_S = 3.0 -- the walk to that spot, at most this long
local APPROACH_NEAR = 0.35 -- close enough to start getting on
-- MOUNT_PATH begin (made by models/rider/mount.py: don't edit by hand)
local MOUNT_PATH = {
	{ -0.6400, 0.1205, -0.7829 },
	{ -0.6332, 0.1155, -0.7755 },
	{ -0.6226, 0.1084, -0.7691 },
	{ -0.6118, 0.0986, -0.7601 },
	{ -0.5996, 0.0868, -0.7516 },
	{ -0.5881, 0.0731, -0.7458 },
	{ -0.5762, 0.0601, -0.7395 },
	{ -0.5646, 0.0487, -0.7272 },
	{ -0.5538, 0.0392, -0.7062 },
	{ -0.5426, 0.0320, -0.6746 },
	{ -0.5306, 0.0285, -0.6343 },
	{ -0.5179, 0.0298, -0.5859 },
	{ -0.5063, 0.0352, -0.5291 },
	{ -0.4948, 0.0440, -0.4655 },
	{ -0.4831, 0.0554, -0.3964 },
	{ -0.4717, 0.0708, -0.3223 },
	{ -0.4591, 0.0904, -0.2441 },
	{ -0.4451, 0.1139, -0.1634 },
	{ -0.4295, 0.1410, -0.0815 },
	{ -0.4124, 0.1703, -0.0007 },
	{ -0.3947, 0.2006, 0.0769 },
	{ -0.3771, 0.2304, 0.1484 },
	{ -0.3601, 0.2575, 0.2048 },
	{ -0.3452, 0.2800, 0.2052 },
	{ -0.3325, 0.2966, 0.2053 },
	{ -0.3219, 0.3065, 0.2056 },
	{ -0.3131, 0.3088, 0.2065 },
	{ -0.3067, 0.3056, 0.2086 },
	{ -0.3010, 0.2976, 0.2109 },
	{ -0.2949, 0.2854, 0.2131 },
	{ -0.2878, 0.2706, 0.2151 },
	{ -0.2789, 0.2552, 0.2165 },
	{ -0.2684, 0.2402, 0.2173 },
	{ -0.2566, 0.2264, 0.2174 },
	{ -0.2435, 0.2152, 0.2167 },
	{ -0.2296, 0.2059, 0.2154 },
	{ -0.2159, 0.1975, 0.2139 },
	{ -0.2018, 0.1920, 0.2121 },
	{ -0.1867, 0.1851, 0.2099 },
	{ -0.1708, 0.1786, 0.2072 },
	{ -0.1543, 0.1725, 0.2018 },
	{ -0.1372, 0.1667, 0.1927 },
	{ -0.1194, 0.1614, 0.1829 },
	{ -0.1016, 0.1561, 0.1715 },
	{ -0.0838, 0.1505, 0.1593 },
	{ -0.0666, 0.1440, 0.1464 },
	{ -0.0499, 0.1362, 0.1314 },
	{ -0.0343, 0.1256, 0.1143 },
	{ -0.0201, 0.1106, 0.0950 },
	{ -0.0087, 0.0927, 0.0741 },
	{ 0.0010, 0.0718, 0.0519 },
	{ 0.0067, 0.0509, 0.0313 },
	{ 0.0080, 0.0337, 0.0171 },
	{ 0.0074, 0.0199, 0.0086 },
	{ 0.0057, 0.0094, 0.0049 },
	{ 0.0039, 0.0022, 0.0031 },
	{ 0.0026, -0.0022, 0.0014 },
	{ 0.0021, -0.0025, 0.0007 },
	{ 0.0015, -0.0020, 0.0001 },
	{ 0.0008, -0.0012, -0.0001 },
	{ 0.0004, -0.0005, -0.0000 },
	{ 0.0001, -0.0001, 0.0000 },
	{ 0.0000, -0.0000, 0.0000 },
	{ 0.0000, -0.0000, 0.0000 },
	{ 0.0000, -0.0000, 0.0000 },
	{ 0.0000, -0.0000, 0.0000 },
	{ 0.0000, 0.0000, 0.0000 },
}
-- MOUNT_PATH end

-- Where the body is along the path, `frac` 0..1 of the clip; backwards for the dismount.
local function path_at(frac: number, backwards: boolean): (number, number, number)
	local n = #MOUNT_PATH
	local f = math.clamp(frac, 0, 1) * (n - 1)
	if backwards then
		f = (n - 1) - f
	end
	local i = math.floor(f)
	local u = f - i
	local a = MOUNT_PATH[i + 1]
	local b = MOUNT_PATH[math.min(i + 2, n)]
	return a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
end

local function mount_clip(on: boolean): number
	return vise.joaat(if on then "mount" else "dismount")
end
-- Seated poses to pick from while riding (P / D-pad right cycles, the name goes to the log):
-- the quad's arms hold handlebars up in the air (user 2026-12-19: "arms are just floating"),
-- a passenger's hands sit lower and forward.
local MB = "gameplay@vehicles@motorbike@in_seat@"
local POSES = {
	-- { name, dict, clip, seat { x, y } on bone 42 (default 0.05, -0.28) }
	{ "rider (ours)", "horseride@ride", "ride_idle", { 0.124, -0.385 } },
	{ "quad rider", MB .. "quad@default@front@normal@moving@base", "sit_slow" },
	{ "quad passenger", MB .. "quad@verus@rear@normal@base", "still" },
	{ "dirt bike passenger", MB .. "dirt_bike@default@rear@normal@base@stance_left", "still" },
	{ "sport bike passenger", MB .. "sport_bike@default@rear@normal@base@stance_left", "still" },
	{ "classic bike passenger", MB .. "classic@default@rear@normal@base@stance_left", "still" },
	{ "scooter passenger", MB .. "scooter@default@rear@normal@base@stance_left", "still" },
	{ "dirt bike rider, slow", MB .. "dirt_bike@default@front@normal@moving@base", "sit_slow" },
}
local pose_i = 1
-- Where you sit, from the horse's root: metres right, forward, up. Tuned live
-- through the "horseride.tune" event without a reload: { y = .., z = .. }, and the
-- pose by name { dict = "...", clip = "..." }. (0.1.0's y -0.15 z 0.95 in the standing
-- pose put your feet on its back over the withers, live 2026-12-19.)
-- bone: the horse's bone you're pinned to (-1 its root, which glides while the back bobs);
-- rx/ry/rz: your turn on it, radians. Horse spine (live bone read 2026-12-19, from the root:
-- forward, up): 39 -0.26 0.37, 42 -0.09 0.33, 44 0.09 0.34, 46 0.26 0.36.
-- The attach's turn is in RADIANS in 1.0.2.1 (90 gave 116.6 degrees, live 2026-12-19).
-- Bone 42's axes (live): x = the horse's forward, y = down, z = left; turned by
-- (0, pi/2, -pi/2) you're upright facing forward, and this offset (in the bone's axes)
-- puts your root 0.61 m over the horse's root, 5 cm back: you bob with its back.
local SEAT = { x = 0.124, y = -0.385, z = 0.0, bone = 42, rx = 0.0, ry = math.pi / 2, rz = -math.pi / 2 }
local REACH_M = 3.5 -- get on from this close
local FIND_M = 40.0 -- a horse this close is yours to call over
local BRING_M = 2.5 -- a new horse is made this far to your right (within REACH_M)
local KEEP_S = 3600.0 -- the game doesn't clean your horse up for this long
-- The go-to point, this far along the horse's way, given again at least this often
-- while moving. A gallop covers about 10 m a second: 12 m and 1.5 s let it reach the
-- point and pull up going straight (user 2026-12-19: "the horse will kinda try to stop").
local STEER_AHEAD_M = 40.0
local STEER_EVERY_S = 0.8
local STEER_TASK_MS = 30000 -- the straight go-to's time limit
-- The go-to point at most this far round from the horse's nose, and, while turning, this
-- close: the horse turns harder at a point nearer and further round. 25/8 deg at 40 m kept
-- the slide to 3 deg but turned it only 13-15 deg/s (user 2026-12-19: "turning is too slow").
local LEAD_WALK, LEAD_GALLOP = math.rad(30), math.rad(15)
local BODY_TURN_WALK, BODY_TURN_GALLOP = math.rad(120), math.rad(60) -- the body is turned at most this much a second
local WAY_AHEAD = math.rad(40) -- the way is kept within this of the horse's nose
local STEER_TURNING_S = 0.3 -- while its nose is still coming round, the point is given again this often
local STEER_GAP_S = 0.3 -- and never sooner than this after the last one (each restart gave a push: 16 m/s at 0.15 s)
local STEER_TURN = math.rad(4) -- the way turned this much since the last go-to: a new one (small steps:
-- the straight go-to turns the horse to its point at once, bigger steps showed as snaps)
local STEER_SPEED = 0.2 -- the speed changed this much since the last go-to: a new one
local DEAD = 0.18 -- stick push under this is no push
local WALK, TROT, GALLOP = 1.0, 2.0, 3.0 -- the go-to's move speed
-- Smoothing (user 2026-12-19: "too snappy and glitchy"): the stick is eased, the way
-- turns at a rate that falls with speed, the speed builds and falls off, and a let-go
-- stick slows the horse to a walk before it stands.
local STICK_EASE_S = 0.15 -- the stick's ease time
local ACCEL = 0.8 -- speed gained a second (1 walk .. 3 gallop)
local DECEL = 1.4 -- speed lost a second
-- The way turns at most this much a second: a turning circle that widens with speed, about
-- 20 m across at a gallop (55 deg/s slid it sideways at 14-16 m/s, user 2026-12-19: "should
-- have a turning radius like it does when walking.. not just warp to the side").
local TURN_WALK, TURN_GALLOP = math.rad(120), math.rad(45)
local TURN_ACCEL = math.rad(150) -- the turn itself builds and eases at this much a second, a second
local TURN_BACK = math.rad(110) -- asked to turn more than this: it slows to a walk to come round
local STEER_LOG_S = 3.0 -- a quiet steering line this often while moving
local POSE_CHECK_S = 2.0
local ATTACH_TRIES = 3 -- the game dropped the attach this many times: off you get
local LOOPED = 0x30 -- clip player flags: playing, looped
local BLEND_S = 0.25

local warned: { [string]: boolean } = {}
-- TEMPORARY spawn-lag probe: logs native calls over 2 ms, ticks over 4 ms and game frames
-- over 50 ms (from dt). Off once the spawn lag is fixed.
local PROF_ON = false
local prof_clock = (vise.time :: any).clock
local function call(name: string, sig: string, ...: any): (boolean, any, any, any)
	local t0 = if PROF_ON then prof_clock() else 0
	local ok, a, b, c = pcall(vise.native.call, name, sig, ...)
	if PROF_ON then
		local ms = (prof_clock() - t0) * 1000
		if ms > 2 then
			vise.log(string.format("horseride: prof: %s %.1f ms", name, ms))
		end
	end
	if not ok then
		if not warned[name] then
			warned[name] = true
			log(name .. " failed: " .. tostring(a))
		end
		return false, nil, nil, nil
	end
	return true, a, b, c
end

local function valid(h: any): boolean
	return type(h) == "string" and vise.native.handle_valid(h)
end

local EMPTY_HANDLE = string.rep("\0", 16)

local function me(): string?
	local ok, ped = call("PLAYER::PLAYER_PED_ID", "->h")
	return if ok and valid(ped) then ped else nil
end

local function position(e: string): (number?, number?, number?)
	local ok, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
	if ok and type(x) == "number" then
		return x, y, z
	end
	return nil, nil, nil
end

local function heading(e: string): number?
	local ok, h = call("ENTITY::GET_ENTITY_HEADING", "h->f32", e)
	return if ok and type(h) == "number" then h else nil
end

local function alive(p: string): boolean
	local ok, dead = call("ENTITY::IS_ENTITY_DEAD", "h->b", p)
	return ok and dead ~= true
end

local function dist(x1: number, y1: number, x2: number, y2: number): number
	return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
end

-- The _GET_ENTITIES_NEAR_POINT type that lists people (1 or 3), learned from you.
local ped_type: number? = nil

-- People within r of a point with their models (upper case), as Help Me lists them.
local function near(kind: number, x: number, y: number, z: number, r: number): { [string]: string }
	local found: { [string]: string } = {}
	local ok_set, set = call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
	if not ok_set then
		return found
	end
	if call("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, r, set, kind) then
		local ok_n, n = call("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set)
		if ok_n and type(n) == "number" then
			for i = 0, n - 1 do
				local ok_i, item = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set)
				if ok_i then
					local ok_e, e = call("MISC::_GET_PED_FROM_INDEXED_ITEM", "i32->h", item)
					if ok_e and valid(e) then
						local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", e)
						found[e] = if ok_m and type(model) == "string" then string.upper(model) else "?"
					end
				end
			end
		end
	end
	call("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
	return found
end

local function find_ped_type(ped: string)
	local x, y, z = position(ped)
	if x == nil or y == nil or z == nil then
		return
	end
	for _, t in { 1, 3 } do
		if near(t, x, y, z, 5.0)[ped] ~= nil then
			ped_type = t
			return
		end
	end
end

-- Horses within r of a point, nearest first.
local function horses_near(x: number, y: number, z: number, r: number): { string }
	local list: { { h: string, d: number } } = {}
	local kind = ped_type
	if kind == nil then
		return {}
	end
	local want = string.upper(HORSE)
	for p, model in near(kind, x, y, z, r) do
		if model == want and alive(p) then
			local hx, hy = position(p)
			if hx ~= nil and hy ~= nil then
				table.insert(list, { h = p, d = dist(hx, hy, x, y) })
			end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	local out = {}
	for _, e in list do
		table.insert(out, e.h)
	end
	return out
end

-- A made person can come out see-through (as Help Me and viDuty found).
local function show(p: string)
	call("ENTITY::RESET_ENTITY_ALPHA", "h->", p)
	call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", p, true)
	call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", p, 255, false)
end

-- Your horse keeps calm: no fleeing from shots or you, not cleaned up.
local function tame(h: string)
	show(h)
	call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
	call("PED::_BLOCK_PED_CLEANUP_FOR_TIME", "h,f32->", h, KEEP_S)
	call("PED::SET_PED_KEEP_TASK", "h,b->", h, true)
end

-- PLAY_ENTITY_SCRIPTED_ANIM's params (viDuty clips.luau, RE 2026-12-08).
local function clip_params(clip: number, loop: boolean, blend: number): buffer
	local b = buffer.create(0x90)
	buffer.writeu32(b, 0x08, RIDER_DICT)
	buffer.writeu32(b, 0x0C, clip)
	buffer.writef32(b, 0x14, 1.0)
	buffer.writef32(b, 0x18, 1.0)
	buffer.writef32(b, 0x20, blend)
	buffer.writef32(b, 0x24, BLEND_S)
	buffer.writef32(b, 0x50, -1.0)
	buffer.writei32(b, 0x28, -1)
	buffer.writeu32(b, 0x38, if loop then 0x1 else 0x0)
	buffer.writeu32(b, 0x40, if loop then LOOPED else 0x10)
	buffer.writeu32(b, 0x48, 1) -- leg IK off
	return b
end

local function pose_params(): buffer
	local b = buffer.create(0x90)
	buffer.writeu32(b, 0x08, POSE.dict)
	buffer.writeu32(b, 0x0C, POSE.clip)
	buffer.writef32(b, 0x14, 1.0)
	buffer.writef32(b, 0x18, 1.0)
	buffer.writef32(b, 0x20, BLEND_S)
	buffer.writef32(b, 0x24, BLEND_S)
	buffer.writef32(b, 0x50, -1.0)
	buffer.writei32(b, 0x28, -1)
	buffer.writeu32(b, 0x38, 0x1) -- TAF_LOOPING
	buffer.writeu32(b, 0x40, LOOPED)
	buffer.writeu32(b, 0x48, 1) -- leg IK off: your legs hang over the horse, not reach for the ground
	return b
end

type State = {
	phase: string, -- "none" | "load" | "find" | "idle" | "riding"
	horse: string?,
	polls: number,
	before: { [string]: boolean },
	at: { number }?, -- where a new horse was asked for
	-- riding
	attach_lost: number,
	steer_at: number,
	steer_dir: number?,
	steer_speed: number,
	sx: number, sy: number, -- the eased stick
	way: number?, -- where the horse is going (math angle, radians), turned bit by bit
	spd: number, -- its speed now (0 standing, 1 walk .. 3 gallop)
	log_at: number,
	sprint: boolean,
	turn_rate: number, -- radians a second the way is turning now
	pose_at: number,
	still: boolean,
	move_at: number, -- when the walk up, the mount or the dismount began
	gait_at: number, -- when the riding loop last changed
}
local st: State = {
	phase = "none", polls = 0, before = {}, attach_lost = 0, steer_at = 0, steer_dir = nil,
	steer_speed = 0, pose_at = 0, still = true, sx = 0, sy = 0, way = nil, spd = 0, log_at = 0, sprint = false, turn_rate = 0, move_at = 0, gait_at = 0,
}
local clock = 0.0

local function pose_ready(request: boolean): boolean
	local ok, loaded = call("STREAMING::HAS_ANIM_DICT_LOADED", "u32->b", POSE.dict)
	if ok and loaded == true then
		return true
	end
	if request then
		call("STREAMING::REQUEST_ANIM_DICT", "u32->", POSE.dict)
	end
	return false
end

local function pose_on(p: string)
	if pose_ready(true) then
		call("TASK::PLAY_ENTITY_SCRIPTED_ANIM", "h,buf->", p, pose_params())
	end
end

local function pose_playing(p: string): boolean
	local ok, on = call("ENTITY::IS_ENTITY_PLAYING_ANIM", "h,u32,u32,i32->b", p, POSE.dict, POSE.clip, 1)
	return ok and on == true
end

-- The seat goes with the pose: ours puts the hips on the saddle (pose.py's origin),
-- the game's seats sit lower in their clips.
local function seat_for_pose()
	local seat = POSES[pose_i][4] or { 0.05, -0.28 }
	SEAT.x, SEAT.y = seat[1], seat[2]
end

local function attach(p: string, h: string): boolean
	-- The 4th bool true for a person (as viDuty attaches people).
	local ok = call("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", p, h, SEAT.bone,
		SEAT.x, SEAT.y, SEAT.z, SEAT.rx, SEAT.ry, SEAT.rz, false, false, false, true, 2)
	call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", p, h, false)
	return ok
end

-- The attach moved by (dx right, dy forward, dz up) in the horse's frame: bone 42's axes
-- are x = forward, y = down, z = left (see SEAT).
local function attach_moved(p: string, h: string, dx: number, dy: number, dz: number)
	call("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", p, h, SEAT.bone,
		SEAT.x + dy, SEAT.y - dz, SEAT.z - dx, SEAT.rx, SEAT.ry, SEAT.rz, false, false, false, true, 2)
end

local function attached(p: string, h: string): boolean
	local ok, on = call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", p, h)
	return ok and on == true
end

local function stand(h: string)
	call("TASK::TASK_STAND_STILL", "h,i32->", h, -1)
end

local function ride_state(h: string)
	st.horse = h
	st.attach_lost, st.steer_at, st.steer_dir, st.steer_speed = 0, 0, nil, 0
	st.sx, st.sy, st.way, st.spd = 0, 0, nil, 0
	st.pose_at, st.still = clock, true
	if pose_i == 1 then
		POSE.clip = GAIT[1] -- standing to begin with
	end
end

local function rider_ready(): boolean
	local all = true
	for _, d in { RIDER_DICT, RIDE_DICT } do
		local ok, loaded = call("STREAMING::HAS_ANIM_DICT_LOADED", "u32->b", d)
		if not (ok and loaded == true) then
			call("STREAMING::REQUEST_ANIM_DICT", "u32->", d)
			all = false
		end
	end
	return all
end

-- The riding loop for the horse's speed (ours only): standing, walk, trot, gallop. Each
-- moves at its gait's rhythm (ride_loops.py); a change blends over GAIT_BLEND_S.
local function gait_clip(spd: number, now: number): number
	local cur = now
	local function above(v: number, edge: number): boolean
		-- a little stickiness so a speed on an edge doesn't flick between two loops
		return v >= edge + (if cur == GAIT[1] then 0 else -GAIT_STICK)
	end
	if spd <= 0 then
		return GAIT[1]
	elseif above(spd, GAIT_GALLOP) then
		return GAIT[4]
	elseif above(spd, GAIT_TROT) then
		return GAIT[3]
	end
	return GAIT[2]
end

local function gait_tick(p: string)
	if pose_i ~= 1 then
		return
	end
	local want = gait_clip(st.spd, POSE.clip)
	if want ~= POSE.clip and clock - st.gait_at >= GAIT_MIN_S then
		st.gait_at = clock
		POSE.clip = want
		local b = pose_params()
		buffer.writef32(b, 0x20, GAIT_BLEND_S)
		call("TASK::PLAY_ENTITY_SCRIPTED_ANIM", "h,buf->", p, b)
	end
end

-- Our own seat with its clips loaded: getting on and off is animated.
local function animated(): boolean
	return pose_i == 1 and rider_ready()
end

local function stand_spot(h: string): (number?, number?, number?)
	local ok, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", h, STAND.x, STAND.y, 0.0)
	if not ok or type(x) ~= "number" then
		return nil, nil, nil
	end
	return x, y, z
end

-- The mount itself: on the saddle, the clip from the ground up.
local function start_mount(p: string, h: string)
	call("TASK::CLEAR_PED_TASKS", "h,b->", p, false)
	if not attach(p, h) then
		log("the game didn't take the attach")
		st.phase = "idle"
		return
	end
	attach_moved(p, h, path_at(0, false))
	call("TASK::PLAY_ENTITY_SCRIPTED_ANIM", "h,buf->", p, clip_params(mount_clip(true), false, 0.1))
	ride_state(h)
	st.phase, st.move_at = "mounting", clock
	log("getting on")
end

local function get_on(p: string, h: string)
	call("TASK::CLEAR_PED_TASKS", "h,b->", h, false)
	stand(h)
	if animated() then
		-- Walk to its left side first (the clip starts there), straight, at a walk.
		st.horse, st.phase, st.move_at = h, "approach", clock
		local x, y = stand_spot(h)
		local px, py = position(p)
		if x ~= nil and y ~= nil and px ~= nil and py ~= nil and dist(x, y, px, py) <= APPROACH_NEAR then
			start_mount(p, h)
			return
		end
		call("TASK::TASK_GO_STRAIGHT_TO_COORD_RELATIVE_TO_ENTITY", "h,h,v3,f32,i32,i32->", p, h, STAND.x, STAND.y, 0.0, 1.0,
			math.floor(APPROACH_S * 1000), 0)
		return
	end
	if not attach(p, h) then
		log("the game didn't take the attach")
		return
	end
	pose_on(p)
	st.phase, st.horse = "riding", h
	st.attach_lost, st.steer_at, st.steer_dir, st.steer_speed = 0, 0, nil, 0
	st.sx, st.sy, st.way, st.spd = 0, 0, nil, 0
	st.pose_at, st.still = clock, true
	log("riding")
end

local bob_off: () -> () -- the camera bob's stop (defined with the bob below)

-- Let go standing beside the horse, where the dismount clip leaves him.
local function let_go(p: string, h: string?)
	local spot_x, spot_y, spot_z, hd = nil, nil, nil, nil
	if h ~= nil and valid(h) then
		spot_x, spot_y, spot_z = stand_spot(h)
		hd = heading(h)
	end
	call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p, RIDER_DICT, mount_clip(false), 1000.0)
	call("ENTITY::DETACH_ENTITY", "h,b,b->", p, false, false)
	-- STOP_ANIM_TASK left a held clip playing (live 2026-12-19, DevBridge); clearing his
	-- tasks ends it at once.
	call("TASK::CLEAR_PED_TASKS", "h,b->", p, true)
	if spot_x ~= nil and spot_y ~= nil and spot_z ~= nil and hd ~= nil then
		local _, _, oz = position(p) -- already down there: the path ends where he stands
		local z = if oz ~= nil then oz else spot_z + STAND_DZ
		call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", p, spot_x, spot_y, z, false, false, false, 0.0)
		local face = hd - math.pi / 2 -- facing the horse
		call("ENTITY::SET_ENTITY_HEADING", "h,f32->", p, math.atan2(math.sin(face), math.cos(face)))
	end
end

local function get_off(p: string, why: string)
	local h = st.horse
	if why == "you got off" and h ~= nil and valid(h) and alive(h) and attached(p, h) and rider_ready() then
		-- The dismount: the clip down to the ground, still on the saddle; let go at its end.
		-- It starts from our own seat: back to it first if one of the game's is on.
		call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p, POSE.dict, POSE.clip, 1000.0)
		if pose_i ~= 1 then
			pose_i = 1
			POSE.dict, POSE.clip = vise.joaat(POSES[1][2]), vise.joaat(POSES[1][3])
			seat_for_pose()
			call("ENTITY::DETACH_ENTITY", "h,b,b->", p, false, false)
			attach(p, h)
		end
		bob_off()
		stand(h)
		call("TASK::PLAY_ENTITY_SCRIPTED_ANIM", "h,buf->", p, clip_params(mount_clip(false), false, 0.1))
		st.phase, st.move_at = "dismounting", clock
		log("getting off")
		return
	end
	call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p, POSE.dict, POSE.clip, 8.0)
	if st.phase == "mounting" or st.phase == "dismounting" then
		call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p, RIDER_DICT, mount_clip(true), 8.0)
		call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p, RIDER_DICT, mount_clip(false), 8.0)
	end
	call("ENTITY::DETACH_ENTITY", "h,b,b->", p, false, false)
	bob_off()
	if h ~= nil and valid(h) then
		call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", p, h, true)
		stand(h)
	end
	st.phase = if h ~= nil and valid(h) then "idle" else "none"
	log("off the horse: " .. why)
end

-- Asks the game for a horse BRING_M to your right.
local function bring(p: string)
	local x, y, z = position(p)
	local hd = heading(p)
	if x == nil or y == nil or z == nil or hd == nil then
		return
	end
	call("STREAMING::REQUEST_MODEL", "u64->", HORSE)
	-- Right of heading h is (cos h, sin h) (forward is (-sin h, cos h), live).
	st.at = { x + math.cos(hd) * BRING_M, y + math.sin(hd) * BRING_M, z, hd }
	st.phase, st.polls = "load", 0
	log("bringing a horse")
end

local function load_tick()
	st.polls += 1
	local ok, loaded = call("STREAMING::HAS_MODEL_LOADED", "u64->b", HORSE)
	if not (ok and loaded == true) then
		if st.polls > 40 then
			st.phase = "none"
			log("the horse model did not load")
		end
		return
	end
	local at = st.at :: { number }
	st.before = {}
	for _, h in horses_near(at[1], at[2], at[3], 15.0) do
		st.before[h] = true
	end
	local ok_c, r = call("VISE::_CREATE_PED", "u64,v3,f32->i32", HORSE, at[1], at[2], at[3] + 0.3, at[4])
	if ok_c and r == 1 then
		st.phase, st.polls = "find", 0
	elseif not ok_c or r ~= 0 or st.polls > 80 then
		st.phase = "none"
		log("the game didn't take the horse (" .. tostring(r) .. ")")
	end
end

local function find_tick()
	st.polls += 1
	local at = st.at :: { number }
	for _, h in horses_near(at[1], at[2], at[3], 15.0) do
		if not st.before[h] then
			tame(h)
			stand(h)
			st.horse, st.phase = h, "idle"
			log("a horse is here")
			return
		end
	end
	if st.polls > 20 then
		st.phase = "none"
		log("the horse did not appear")
	end
end

-- In a vehicle, or getting into one: H, D-pad left and F are the car's there (headlights,
-- radio, getting out). Calling or getting on then broke the controls (issue 2).
local function in_vehicle(p: string): boolean
	local ok, car = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
	return ok and valid(car)
end

-- The F / Triangle press (enter) or the H / D-pad left press (call).
local function action(p: string, kind: string)
	if st.phase == "riding" then
		get_off(p, "you got off")
		return
	end
	if in_vehicle(p) then
		return
	end
	if st.phase == "approach" or st.phase == "mounting" or st.phase == "dismounting" then
		return -- busy getting on or off
	end
	if st.phase == "load" or st.phase == "find" then
		return
	end
	local x, y, z = position(p)
	if x == nil or y == nil or z == nil then
		return
	end
	local list = horses_near(x, y, z, FIND_M)
	local nearest = list[1]
	if nearest ~= nil then
		local hx, hy = position(nearest)
		if hx ~= nil and hy ~= nil and dist(hx, hy, x, y) <= REACH_M then
			tame(nearest)
			get_on(p, nearest)
			return
		end
		if kind == "enter" then
			return -- F / Triangle further off is the game's (a car door)
		end
		-- Further off: it comes to you.
		tame(nearest)
		st.horse, st.phase = nearest, "idle"
		call("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", nearest, p, -1, 2.0, 2.0)
		log("a horse is coming")
		return
	end
	if kind == "enter" then
		return
	end
	bring(p)
end

-- The game's controls (joaat of the INPUT_ names, all in the game's action list),
-- read for the player (pad 0) with PAD natives: the game maps keyboard and any pad it
-- takes onto them. VISE's own pad read is XInput only, so a DualSense never showed
-- there (user 2026-12-19: "doesnt work with controller").
local PLAYER_CONTROL = 0
local INPUT_ENTER = 0xCEFD9220 -- F / Triangle / Y
local INPUT_SPRINT = 0x8FFC75D6 -- Shift (a pad's sprint never reads while riding)
-- Cross / A while riding reads as the game's jump (live sweep 2026-12-19: JUMP,
-- FRONTEND_ACCEPT, GAME_MENU_ACCEPT ... but not SPRINT), so jump gallops too.
local INPUT_JUMP = 0xD9D0E1C0
local INPUT_MOVE_LR = 0x4D8FB4C1 -- -1 left .. 1 right
local INPUT_MOVE_UD = 0xFDA83190 -- -1 up .. 1 down (the car's UD reads down positive, Lightbar)
-- D-pad as the game reads it for scripts, never switched off (viDuty radiopanel.luau READ:
-- GAME_MENU_*, SCRIPT_PAD_*, FRONTEND_*, the car's).
local DPAD_LEFT_READS = { 0xAD7FCC5B, 0x1AF81D9E, 0xA65EBAB4, 0x540B2C5C }
local DPAD_RIGHT_READS = { 0x65F9EC5B, 0x82A9B758, 0xDEB34313, 0xC1989F95 }

local function control_down(action: number): boolean
	local ok, on = call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", PLAYER_CONTROL, action)
	return ok and on == true
end

local function control_normal(action: number): number
	local ok, v = call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", PLAYER_CONTROL, action)
	return if ok and type(v) == "number" then v else 0.0
end

local function any_down(list: { number }): boolean
	for _, a in list do
		if control_down(a) then
			return true
		end
	end
	return false
end

-- A press = down now, up last tick (IS_CONTROL_JUST_PRESSED is true on one game frame
-- only and a script tick can skip it: viDuty talk.luau).
local was: { [string]: boolean } = {}
local function edge(name: string, down: boolean): boolean
	local before = was[name] == true
	was[name] = down
	return down and not before
end

-- Stick or WASD, -1..1 each (up and right positive), and gallop held.
local function steer_input(): (number, number, boolean)
	local lx, ly = control_normal(INPUT_MOVE_LR), -control_normal(INPUT_MOVE_UD)
	local sprint = control_down(INPUT_SPRINT) or control_down(INPUT_JUMP)
	local inp = vise.input
	if inp ~= nil then
		local okx, ax = pcall(inp.pad_axis, "LX")
		local oky, ay = pcall(inp.pad_axis, "LY")
		if okx and type(ax) == "number" and math.abs(ax) > math.abs(lx) then lx = ax end
		if oky and type(ay) == "number" and math.abs(ay) > math.abs(ly) then ly = ay end
		local function key(k: string): boolean
			local ok, d = pcall(inp.is_down, k)
			return ok and d == true
		end
		if key("W") then ly = 1 end
		if key("S") then ly = -1 end
		if key("A") then lx = -1 end
		if key("D") then lx = 1 end
		local ok_a, a = pcall(inp.pad_is_down, "A")
		return lx, ly, sprint or key("SHIFT") or (ok_a and a == true)
	end
	return lx, ly, sprint
end

local function angle_diff(a: number, b: number): number
	local d = (a - b + math.pi) % (2 * math.pi) - math.pi
	return math.abs(d)
end

local function i32(u: number): number
	return if u >= 0x80000000 then u - 0x100000000 else u
end

local function bone_of(e: string, name: string): number?
	local ok, b = call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,i32->i32", e, i32(vise.joaat(string.lower(name))))
	if ok and type(b) == "number" and b > 0 and b < 1024 then
		return b
	end
	return nil
end

local function bone_at(e: string, b: number): (number?, number?, number?)
	local ok, x, y, z = call("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", e, b)
	if ok and type(x) == "number" then
		return x, y, z
	end
	return nil
end

-- Camera bob while riding (user 2026-12-19: "it should bob like in rdr2 where it does it
-- with the movement"; the game's HAND_SHAKE only swayed). A script camera copies the
-- game camera each frame (place, turn, zoom: the stick still turns it) and adds how the
-- horse's back really rises and falls: the height of its spine bone over its root, less
-- a slow average, as height and a slight nod. Natives as Bodycam's (live from a tick);
-- SET_CAM_COORD "i32,v3,b->" ran live 2026-12-19 (DevBridge).
local CAM_TYPE = vise.joaat("DEFAULT_SCRIPTED_CAMERA")
local CAM_ORDER = 2
local BOB_GAIN = 1.0 -- metres of camera per metre the horse's back moves
local BOB_NOD = 0.35 -- radians of nod per metre
local BOB_MOST = 0.15 -- metres, either way
local BOB_MEAN_S = 0.9 -- the slow average the bob is measured from
local bob = { cam = 0, frame = -1, mean = nil :: number?, now = 0.0, lo = 0.0, hi = 0.0 }

local function bob_make(): boolean
	local ok_c, x, y, z = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
	local ok_r, rx, ry, rz = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", CAM_ORDER)
	if not ok_c or not ok_r or type(x) ~= "number" or type(rx) ~= "number" then
		return false
	end
	local ok, made = call("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32",
		CAM_TYPE, x, y, z, rx, ry, rz, 50.0, true, CAM_ORDER)
	if not ok or type(made) ~= "number" or made == 0 then
		log("camera: the game made no camera (" .. tostring(made) .. ")")
		return false
	end
	bob.cam = made
	call("CAMERA::SET_CAM_ACTIVE", "i32,b->", made, true)
	call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
	log("camera: riding camera " .. made .. " on")
	return true
end

local function bob_tick(h: string, dt: number)
	local ok_f, frame = call("MISC::GET_FRAME_COUNT", "->i32")
	if ok_f and frame == bob.frame then
		return -- once a frame: several ticks can share one
	end
	bob.frame = if ok_f then frame else -1
	if bob.cam == 0 then
		if not bob_make() then
			return
		end
	elseif not select(2, call("CAMERA::DOES_CAM_EXIST", "i32->b", bob.cam)) then
		bob.cam = 0
		return
	end
	-- The horse's back over its root.
	local _, _, bz = bone_at(h, SEAT.bone)
	local _, _, hz = position(h)
	local rise = if bz ~= nil and hz ~= nil then bz - hz else nil
	if rise ~= nil then
		if bob.mean == nil then
			bob.mean = rise
		end
		bob.mean = (bob.mean :: number) + (rise - (bob.mean :: number)) * (1 - math.exp(-dt / BOB_MEAN_S))
		bob.now = math.clamp((rise - (bob.mean :: number)) * BOB_GAIN, -BOB_MOST, BOB_MOST)
		bob.lo, bob.hi = math.min(bob.lo, bob.now), math.max(bob.hi, bob.now)
	end
	local ok_c, x, y, z = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
	local ok_r, rx, ry, rz = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", CAM_ORDER)
	if not ok_c or not ok_r or type(x) ~= "number" or type(rx) ~= "number" then
		return
	end
	-- The trailing flag false (as Bodycam): true marks the camera changed each frame and the
	-- picture went grainy (user 2026-12-19: "it adds grain"; the upscaler's history reset).
	call("CAMERA::SET_CAM_COORD", "i32,v3,b->", bob.cam, x, y, z + bob.now, false)
	call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", bob.cam, rx - bob.now * BOB_NOD, ry, rz, CAM_ORDER, false)
	local ok_v, fov = call("CAMERA::GET_GAMEPLAY_CAM_FOV", "->f32")
	if ok_v and type(fov) == "number" and fov > 1 then
		call("CAMERA::SET_CAM_FOV", "i32,f32->", bob.cam, fov)
	end
end

function bob_off()
	if bob.cam ~= 0 then
		call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
		call("CAMERA::DESTROY_CAM", "i32,b->", bob.cam, false)
		log(string.format("camera: riding camera off (bob %.3f .. %.3f m)", bob.lo, bob.hi))
	end
	bob.cam, bob.frame, bob.mean, bob.now, bob.lo, bob.hi = 0, -1, nil, 0.0, 0.0, 0.0
end

local REC_ON = false
local rec = { buf = {} :: { string }, at = 0.0, flush = 0.0, sent = false }

local REIN_N = 7
local rn = { objs = {} :: { [number]: string }, spots = {} :: { [number]: { number } }, phase = "none", wait = 0, asks = 0, next = 1 }
local CARROT_I = 2 * REIN_N + 1 -- one more segment, hidden: the point the horse follows (steer)
local CARROT_M = 14.0 -- the lead point, this far ahead of the horse along the way
local CARROT_EVERY_S = 6.0 -- the follow is given again this often anyway
-- Which way the horse is steered: "straight" (straight go-to, keeps speed, turned the body
-- straight round) or "lead" (follows the hidden lead point, its own curves, braked
-- live 2026-12-19 like the "any means" go-to). Being measured.
local STEER_MODE = "straight"

-- The hidden lead point, CARROT_M ahead of the horse along the way, on its ground height.
local function carrot_place(h: string, way: number)
	local o = rn.objs[CARROT_I]
	if rn.phase ~= "on" or o == nil then
		return
	end
	local x, y, z = position(h)
	if x == nil or y == nil or z == nil then
		return
	end
	call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", o,
		x + math.cos(way) * CARROT_M, y + math.sin(way) * CARROT_M, z, false, false, false, 0.0)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function steer(h: string, dt: number)
	local lx, ly, fast = steer_input()
	local ease = 1 - math.exp(-dt / STICK_EASE_S)
	st.sx += (lx - st.sx) * ease
	st.sy += (ly - st.sy) * ease
	local push = math.min(1.0, math.sqrt(st.sx * st.sx + st.sy * st.sy))
	-- Where the stick points (camera-relative: forward is where the camera looks).
	local want: number? = nil
	if push >= DEAD then
		local ok_r, _, _, cz = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
		local cam = if ok_r and type(cz) == "number" then cz else (heading(h) or 0)
		local fx, fy = -math.sin(cam), math.cos(cam)
		local rx, ry = math.cos(cam), math.sin(cam)
		want = math.atan2(fy * st.sy + ry * st.sx, fx * st.sy + rx * st.sx)
	end
	if fast ~= st.sprint then
		st.sprint = fast
		log(if fast then "steer: sprint held" else "steer: sprint let go")
	end
	-- The speed it's asked for: the stick walks, sprint held gallops.
	local target = 0.0
	if want ~= nil then
		target = if fast then GALLOP else WALK
		if st.way == nil then
			-- Starting off: from the way the horse faces (its heading + 90 deg is the math angle).
			local hd = heading(h)
			st.way = if hd ~= nil then wrap(hd + math.pi / 2) else want
		end
		local diff = wrap((want :: number) - (st.way :: number))
		if math.abs(diff) > TURN_BACK and st.spd > WALK + 0.3 then
			target = WALK -- slow down to come round, don't spin at a gallop
		end
		local k = math.clamp((st.spd - WALK) / (GALLOP - WALK), 0, 1)
		local rate = TURN_WALK + (TURN_GALLOP - TURN_WALK) * k
		-- The turn rate it wants: full until close, then easing in (so it doesn't overshoot),
		-- and the rate itself changes at most TURN_ACCEL a second.
		local want_rate = math.clamp(diff * 2.5, -rate, rate)
		local dr = math.clamp(want_rate - st.turn_rate, -TURN_ACCEL * dt, TURN_ACCEL * dt)
		st.turn_rate += dr
		local turn = st.turn_rate * dt
		if math.abs(turn) > math.abs(diff) and turn * diff > 0 then
			turn, st.turn_rate = diff, 0
		end
		st.way = wrap((st.way :: number) + turn)
		-- Never far ahead of the horse's nose (its body turns slower than the way can):
		-- else a held turn kept going after the stick was straightened.
		local hn = heading(h)
		if hn ~= nil then
			local nose = hn + math.pi / 2
			st.way = wrap(nose + math.clamp(wrap((st.way :: number) - nose), -WAY_AHEAD, WAY_AHEAD))
		end
	end
	if target > st.spd then
		st.spd = if st.spd < WALK then WALK else math.min(target, st.spd + ACCEL * dt)
	else
		st.spd = math.max(target, st.spd - DECEL * dt)
	end
	if st.spd < WALK * 0.9 then
		-- Slowed right down with the stick let go: it stands.
		st.spd = 0
		if not st.still then
			st.still = true
			st.way, st.steer_dir, st.turn_rate = nil, nil, 0
			stand(h)
		end
		return
	end
	local way = st.way :: number
	carrot_place(h, way)
	-- Turn the horse's body ourselves, at most BODY_TURN_* a second: the go-to alone moved it
	-- off sideways while its body barely came round (ride record 0.7.3: moving direction
	-- jumped at each go-to, body 13-20 deg/s behind; user 2026-12-19: "the actual horse
	-- isnt turning"). It runs where its body faces, so turning the body turns the run.
	local hb = heading(h)
	if hb ~= nil then
		local off = wrap(way - (hb + math.pi / 2))
		if math.abs(off) > math.rad(0.5) then
			local kb = math.clamp((st.spd - WALK) / (GALLOP - WALK), 0, 1)
			local brate = BODY_TURN_WALK + (BODY_TURN_GALLOP - BODY_TURN_WALK) * kb
			local step = math.clamp(off, -brate * dt, brate * dt)
			call("ENTITY::SET_ENTITY_HEADING", "h,f32->", h, wrap(hb + step))
		end
	end
	local since = clock - st.steer_at
	local turned = st.steer_dir == nil or angle_diff(way, st.steer_dir :: number) > STEER_TURN
	local sped = math.abs(st.spd - st.steer_speed) > STEER_SPEED
	local hd_now = heading(h)
	local coming_round = hd_now ~= nil and math.abs(wrap(way - (hd_now + math.pi / 2))) > math.rad(3) and since >= STEER_TURNING_S
	if st.still or ((turned or sped) and since >= STEER_GAP_S) or coming_round or since >= STEER_EVERY_S then
		local carrot = rn.objs[CARROT_I]
		if STEER_MODE == "lead" and rn.phase == "on" and carrot ~= nil and valid(carrot) then
			-- The horse follows a hidden point kept CARROT_M ahead along the way (moved
			-- below every tick): one go-to-entity runs on, so nothing restarts and the
			-- horse runs its own curves to the point (user 2026-12-19: "the horse should
			-- face where its turning it still pivots" with the straight go-to; the
			-- "any means" go-to braked at each restart). Given again only when it was
			-- standing or the speed changed.
			if st.still or sped or since >= CARROT_EVERY_S then
				carrot_place(h, way)
				call("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", h, carrot, -1, 1.0, st.spd)
			else
				st.steer_dir = way
				return
			end
		else
			-- No lead point (no bridle, or not made yet): a straight go-to in the horse's own
			-- frame (x right, y ahead), no route finding; the point is fixed when sent.
			local hd = heading(h)
			if hd == nil then
				return
			end
			-- The way, turned from where it faces (left +), never more than LEAD_* off: the
			-- straight go-to moves the horse at its point at once while its body turns after,
			-- so a point far round slid it sideways (ride record 2026-12-19: moving 10-43 deg
			-- off its facing, 16 m/s; user: "the horse still slides to the side"). Kept just
			-- ahead of its nose it goes where it faces and turns its body to follow.
			local k = math.clamp((st.spd - WALK) / (GALLOP - WALK), 0, 1)
			local lead = LEAD_WALK + (LEAD_GALLOP - LEAD_WALK) * k
			local raw = wrap(way - (hd + math.pi / 2))
			local d = math.clamp(raw, -lead, lead)
			local ahead = STEER_AHEAD_M
			call("TASK::TASK_GO_STRAIGHT_TO_COORD_RELATIVE_TO_ENTITY", "h,h,v3,f32,i32,i32->", h, h,
				-math.sin(d) * ahead, math.cos(d) * ahead, 0.0, st.spd, STEER_TASK_MS, 0)
		end
		st.steer_at, st.steer_dir, st.steer_speed, st.still = clock, way, st.spd, false
		rec.sent = true
	end
	if clock - st.log_at >= STEER_LOG_S then
		st.log_at = clock
		local hd = heading(h)
		log(string.format("steer: stick %.2f,%.2f way %.0f horse %.0f speed %.2f",
			st.sx, st.sy, math.deg(way), if hd ~= nil then math.deg(wrap(hd + math.pi / 2)) else -1, st.spd))
	end
end

-- Temporary ride recorder (2026-12-19, "iron out the movement glitches"): 10 samples a
-- second, a log line every 2 s: t asked-speed actual-speed way horse-heading, "*" where
-- a go-to was sent since the last sample.

local function rec_tick(h: string)
	if not REC_ON then
		return
	end
	if clock - rec.at >= 0.1 then
		rec.at = clock
		local ok, sp = call("ENTITY::GET_ENTITY_SPEED", "h->f32", h)
		local hd = heading(h)
		local okv, vx, vy = call("ENTITY::GET_ENTITY_VELOCITY", "h->v3", h)
		local vdir = if okv and type(vx) == "number" and (vx * vx + vy * vy) > 0.25 then math.deg(math.atan2(vy, vx)) else 999
		table.insert(rec.buf, string.format("%.1f %.1f %.1f %.0f %.0f %.0f%s", clock, st.spd, if ok and type(sp) == "number" then sp else -1,
			if st.way ~= nil then math.deg(st.way :: number) else -1, if hd ~= nil then math.deg(wrap(hd + math.pi / 2)) else -1,
			vdir, if rec.sent then "*" else ""))
		rec.sent = false
	end
	if clock - rec.flush >= 2.0 and #rec.buf > 0 then
		rec.flush = clock
		log("rec: " .. table.concat(rec.buf, " | "))
		rec.buf = {}
	end
end

-- The walk up, the mount and the dismount, a tick at a time.
local function move_tick(p: string)
	local h = st.horse
	if h == nil or not valid(h) or not alive(h) or not alive(p) then
		if st.phase ~= "approach" then
			get_off(p, "the horse is gone")
		else
			st.phase = "none"
		end
		return
	end
	local since = clock - st.move_at
	if st.phase == "approach" then
		local x, y = stand_spot(h)
		local px, py = position(p)
		local near = x ~= nil and y ~= nil and px ~= nil and py ~= nil and dist(x, y, px, py) <= APPROACH_NEAR
		if near or since >= APPROACH_S then
			start_mount(p, h)
		end
	elseif st.phase == "mounting" then
		attach_moved(p, h, path_at(since / MOUNT_S, false))
		if since >= MOUNT_S - MOUNT_HANDOFF_S then
			attach(p, h)
			pose_on(p) -- the seat: the mount's last frames are this pose
			st.phase, st.pose_at = "riding", clock
			log("riding")
		end
	elseif st.phase == "dismounting" then
		attach_moved(p, h, path_at(since / MOUNT_S, true))
		if since >= MOUNT_S then
			let_go(p, h)
			call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", p, h, true)
			stand(h)
			st.phase = "idle"
			log("off the horse: you got off")
		end
	end
end

local function ride_tick(p: string, dt: number)
	local h = st.horse
	if h == nil or not valid(h) or not alive(h) then
		get_off(p, "the horse is gone")
		return
	end
	if not alive(p) then
		get_off(p, "you died")
		return
	end
	if not attached(p, h) then
		st.attach_lost += 1
		if st.attach_lost >= ATTACH_TRIES then
			get_off(p, "the game kept dropping the attach")
			return
		end
		log("the game dropped the attach: attached again")
		attach(p, h)
		pose_on(p)
	end
	if clock - st.pose_at >= POSE_CHECK_S then
		st.pose_at = clock
		if not pose_playing(p) then
			pose_on(p)
		end
	end
	steer(h, dt)
	gait_tick(p)
	bob_tick(h, dt)
	rec_tick(h)
end

-- Live seat tuning without a reload: vise.events.emit("horseride.tune", { y = -0.2, z = 1.0 }).
if vise.events ~= nil then
	pcall(vise.events.on, "horseride.tune", function(t: any)
		if type(t) ~= "table" then
			return
		end
		for _, k in { "x", "y", "z", "bone", "rx", "ry", "rz" } do
			if type(t[k]) == "number" then
				(SEAT :: any)[k] = t[k]
			end
		end
		local p0 = me()
		if type(t.dict) == "string" or type(t.clip) == "string" then
			if p0 ~= nil then
				call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p0, POSE.dict, POSE.clip, 8.0)
			end
			if type(t.dict) == "string" then POSE.dict = vise.joaat(t.dict) end
			if type(t.clip) == "string" then POSE.clip = vise.joaat(t.clip) end
			log("pose now " .. tostring(t.dict or "(same dict)") .. " / " .. tostring(t.clip or "(same clip)"))
		end
		log(string.format("seat now bone %d x %.2f y %.2f z %.2f rot %.2f %.2f %.2f", SEAT.bone, SEAT.x, SEAT.y, SEAT.z,
			SEAT.rx, SEAT.ry, SEAT.rz))
		local p = me()
		if p ~= nil and st.phase == "riding" and st.horse ~= nil then
			call("ENTITY::DETACH_ENTITY", "h,b,b->", p, false, false)
			attach(p, st.horse :: string)
			pose_on(p)
		end
	end)
end

-- P / D-pad right while riding: the next pose.
local function next_pose(p: string)
	call("TASK::STOP_ANIM_TASK", "h,u32,u32,f32->", p, POSE.dict, POSE.clip, 8.0)
	pose_i = pose_i % #POSES + 1
	local e = POSES[pose_i]
	POSE.dict, POSE.clip = vise.joaat(e[2]), vise.joaat(e[3])
	seat_for_pose()
	if st.horse ~= nil then
		attach(p, st.horse)
	end
	pose_on(p)
	st.pose_at = clock
	log(string.format("pose %d of %d: %s", pose_i, #POSES, e[1]))
end

local function key_down(k: string): boolean
	local inp = vise.input
	if inp == nil then
		return false
	end
	local ok, d = pcall(inp.is_down, k)
	return ok and d == true
end

local function pad_down(b: string): boolean
	local inp = vise.input
	if inp == nil then
		return false
	end
	local ok, d = pcall(inp.pad_is_down, b)
	return ok and d == true
end

local function pose_pressed(): boolean
	return edge("pose", key_down("P") or pad_down("DPAD_RIGHT") or any_down(DPAD_RIGHT_READS))
end

-- "enter" (F / Triangle), "call" (H / D-pad left) or nil.
local function pressed(): string?
	local enter = edge("enter", control_down(INPUT_ENTER))
	local summon = edge("call", key_down("H") or pad_down("DPAD_LEFT") or any_down(DPAD_LEFT_READS))
	return if enter then "enter" elseif summon then "call" else nil
end


-- Tack: your horse wears the game's own saddle and our bridle with reins.
-- Saddle: the horse model's kit file (crm_horse_generic_m_00.#kit) has a saddled
-- outfit; its saddle_00 and blanket_00 items (joaat of the drawable names, variant
-- "base") go into a copy of the horse's outfit, which is loaded and put on the
-- way viDuty dresses people (VISE::_LOAD_OUTFIT_COLLECTION, the look request,
-- INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED). A copy the game won't make: the
-- saddled outfit's own list instead. Its pieces are only taken once the game has
-- loaded that outfit: VISE::_REQUEST_MODEL_OUTFIT asks for it first (live
-- 2026-12-19: without it both pieces were refused).
-- Bridle: the model horseride_tack (mods/stream/addon, built by
-- models/game_export.py on the game's bridle prop), pinned to the horse's
-- SKEL_Head bone; its vertices are already in that bone's frame (fitted live from
-- 73 face bones, models/head_fit.json). Horses come in sizes (live: 0.93 and
-- 1.05 of the model), so the bridle is built in SIZES; the horse's size is read
-- from its eyelid and lip-corner bones and the nearest one is used. TACK_AT moves
-- it (metres in the bone's frame: x along the face, y down, z left), tunable
-- live with vise.events.emit("horseride.tack", {x=.., y=.., z=..}).
local BASE = "44E21C90" -- the "base" variant
local SADDLE_ITEMS = { "0x" .. BASE .. "172CB6FA", "0x" .. BASE .. "5A2F603F" } -- saddle_00, blanket_00
local SADDLED = { -- the kit file's saddled outfit
	"0x" .. BASE .. "0672D028", "0x" .. BASE .. "5EBFBDFD", "0x" .. BASE .. "D279824A", "0x" .. BASE .. "CC7B3CA9",
	"0x" .. BASE .. "B024AB81", "0x" .. BASE .. "8A8E2FF1", "0x" .. BASE .. "172CB6FA", "0x" .. BASE .. "5A2F603F",
}
local EMPTY_LO = string.rep("\0", 8) -- an empty look starts with 8 zero bytes
-- The horse model's saddled outfit. MISC::_GET_KIT_ENTRIES_FOR_MODEL lists 5:
-- three coats the game picks (31979DC0, 3F4D392B, DC7E739B), D56D8A3A, and this
-- one, whose kit record holds the 8 saddled pieces. Applying its request to a
-- horse put it on live (2026-12-19).
local SADDLED_OUTFIT = 0xCC985005
local NO_REQUEST = string.rep("\0", 16)
local SIZES = { 88, 92, 96, 100, 104, 108, 112 } -- horseride_tack_<size>
local SIZE_REF = 0.7390 -- eyelid/lip-corner distances (below) of a horse of size 1.00, metres
local TACK = vise.mm3_64("horseride_tack_100")
local TACK_AT = { x = 0.0, y = 0.0, z = 0.0, rx = 0.0, ry = 0.0, rz = 0.0 }
local TACK_FIND_M = 4.0
local CALIB_BONES = { "FACIAL_L_LipCorner", "FACIAL_R_LipCorner", "FACIAL_L_EyelidUpper", "FACIAL_R_EyelidUpper",
	"SKEL_L_Ear1", "SKEL_R_Ear1", "FACIAL_C_Brow", "FACIAL_C_Jaw", "SKEL_Neck2" }

type Tack = {
	horse: string?, saddle: string, coll: number?, req: string?, polls: number, outfit: string?,
	bridle: string, obj: string?, bone: number, wait: number, asks: number, calibrated: boolean,
	scale: number,
}
local tk: Tack = { horse = nil, saddle = "none", coll = nil, req = nil, polls = 0, outfit = nil,
	bridle = "none", obj = nil, bone = -1, wait = 0, asks = 0, calibrated = false, scale = 1.0 }

local function release_coll()
	if tk.coll ~= nil then
		call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", tk.coll)
		tk.coll = nil
	end
	if tk.outfit ~= nil then
		call("MISC::_RELEASE_OUTFIT_REQUEST", "h->", tk.outfit)
		tk.outfit = nil
	end
end

-- A collection with the saddle in it, loading; false when the game refused.
local function saddle_coll(h: string, copy: boolean): boolean
	release_coll()
	local ok, c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if not ok or type(c) ~= "number" then
		return false
	end
	tk.coll = c
	local items = SADDLED
	if copy then
		local _, copied = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", h, c)
		if copied ~= true then
			log("saddle: the game didn't copy the horse's look")
			return false
		end
		items = SADDLE_ITEMS
	end
	for _, it in items do
		local _, put = call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, it)
		if put ~= true then
			log("saddle: item " .. it .. " refused")
			return false
		end
	end
	local _, taken = call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", c)
	if taken ~= true then
		log("saddle: the load was not taken")
		return false
	end
	return true
end

local function saddle_tick(h: string)
	if tk.saddle == "none" then
		local ok, req = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", HORSE, SADDLED_OUTFIT)
		if not ok or type(req) ~= "string" or req == NO_REQUEST then
			log("saddle: the game refused the saddled outfit")
			tk.saddle = "failed"
			return
		end
		tk.outfit, tk.saddle, tk.polls = req, "streaming", 0
		return
	end
	if tk.saddle == "streaming" then
		tk.polls += 1
		local _, l = call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", tk.outfit)
		if l ~= true then
			if tk.polls > 600 then
				log("saddle: the saddled outfit never streamed in")
				release_coll()
				tk.saddle = "failed"
			end
			return
		end
		-- Horses don't wear outfit collections (a copy of one is empty): the
		-- outfit request itself goes on the horse.
		local _, put = call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", h, tk.outfit, false)
		log(string.format("saddle: saddled outfit on after %d ticks, put on %s", tk.polls, tostring(put)))
		tk.saddle = if put == true then "on" else "failed"
		return
	end
	if tk.saddle ~= "loading" then
		return
	end
	tk.polls += 1
	if tk.req == nil then
		local ok, req = call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", tk.coll)
		if ok and type(req) == "string" and #req >= 12 and string.sub(req, 1, 8) ~= EMPTY_LO then
			tk.req = req
		end
	end
	local loaded = false
	if tk.req ~= nil then
		local _, l = call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", tk.req)
		loaded = l == true
	end
	if not loaded then
		if tk.polls > 600 then
			log("saddle: never loaded")
			release_coll()
			tk.saddle, tk.req = "failed", nil
		end
		return
	end
	local _, applied = call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", h, tk.req, false)
	log(string.format("saddle: loaded after %d ticks, put on %s", tk.polls, tostring(applied)))
	release_coll()
	tk.saddle, tk.req = if applied == true then "on" else "failed", nil
end

local function tack_pin(h: string)
	local o = tk.obj :: string
	call("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", o, h, tk.bone,
		TACK_AT.x, TACK_AT.y, TACK_AT.z, TACK_AT.rx, TACK_AT.ry, TACK_AT.rz, false, false, false, false, 2)
end

local reins_drop: () -> ()
local function tack_drop()
	if reins_drop ~= nil then
		reins_drop()
	end
	local o = tk.obj
	tk.obj = nil
	if o ~= nil and valid(o) then
		call("ENTITY::DETACH_ENTITY", "h,b,b->", o, false, false)
		call("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(o))
	end
end

-- Where the head bone's face points are in the bridle's own frame (logged once:
-- the numbers that place the bridle on the head).
local function tack_calibrate(h: string)
	local o = tk.obj :: string
	local ok, ox, oy, oz = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", o, 0.0, 0.0, 0.0)
	if not ok or type(ox) ~= "number" then
		return
	end
	local ax = {}
	for i, d in { { 1.0, 0.0, 0.0 }, { 0.0, 1.0, 0.0 }, { 0.0, 0.0, 1.0 } } do
		local _, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", o, d[1], d[2], d[3])
		if type(x) ~= "number" then
			return
		end
		ax[i] = { x - ox, y - oy, z - oz }
	end
	local parts = {}
	for _, name in CALIB_BONES do
		local b = bone_of(h, name)
		local x, y, z
		if b ~= nil then
			x, y, z = bone_at(h, b)
		end
		if x ~= nil and y ~= nil and z ~= nil then
			local d = { x - ox, y - oy, z - oz }
			local l = {}
			for i = 1, 3 do
				l[i] = d[1] * ax[i][1] + d[2] * ax[i][2] + d[3] * ax[i][3]
			end
			table.insert(parts, string.format("%s=%d(%.3f,%.3f,%.3f)", name, b :: number, l[1], l[2], l[3]))
		else
			table.insert(parts, name .. "=none")
		end
	end
	log(string.format("bridle frame: x(%.2f,%.2f,%.2f) y(%.2f,%.2f,%.2f) z(%.2f,%.2f,%.2f)",
		ax[1][1], ax[1][2], ax[1][3], ax[2][1], ax[2][2], ax[2][3], ax[3][1], ax[3][2], ax[3][3]))
	log("bridle calib: " .. table.concat(parts, " "))
	tk.calibrated = true
end

-- The horse's size against the model's: eyelid to lip corner on each side plus
-- eye to eye (nil when a bone is missing).
local function horse_size(h: string): number?
	local p = {}
	for i, name in { "FACIAL_L_EyelidUpper", "FACIAL_R_EyelidUpper", "FACIAL_L_LipCorner", "FACIAL_R_LipCorner" } do
		local b = bone_of(h, name)
		local x, y, z
		if b ~= nil then
			x, y, z = bone_at(h, b)
		end
		if x == nil then
			return nil
		end
		p[i] = { x, y, z }
	end
	local function d(a, b): number
		return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
	end
	return (d(p[1], p[3]) + d(p[2], p[4]) + d(p[1], p[2])) / SIZE_REF
end

local function bridle_tick(h: string, dt: number)
	if tk.bridle == "none" then
		local b = bone_of(h, "SKEL_Head")
		if b == nil then
			log("bridle: the horse has no SKEL_Head bone")
			tk.bridle = "failed"
			return
		end
		tk.bone = b
		local size = horse_size(h)
		local pick = 100
		if size ~= nil then
			for _, sz in SIZES do
				if math.abs(sz / 100 - size) < math.abs(pick / 100 - size) then
					pick = sz
				end
			end
		end
		TACK = vise.mm3_64(string.format("horseride_tack_%03d", pick))
		tk.scale = pick / 100
		log(string.format("bridle: horse size %s, bridle size %d", if size then string.format("%.3f", size) else "unknown", pick))
		local _, known = call("STREAMING::IS_MODEL_VALID", "u64->b", TACK)
		if known ~= true then
			log(string.format("bridle: the game doesn't know the model horseride_tack_%03d (mods/stream/addon missing?)", pick))
			tk.bridle = "failed"
			return
		end
		call("STREAMING::REQUEST_MODEL", "u64->", TACK)
		tk.bridle, tk.wait = "model", 0
		return
	end
	tk.wait += dt
	if tk.bridle == "model" then
		local _, loaded = call("STREAMING::HAS_MODEL_LOADED", "u64->b", TACK)
		if loaded == true then
			tk.bridle, tk.wait = "ask", 0
		elseif tk.wait > 20 then
			log("bridle: the model did not load")
			tk.bridle = "failed"
		end
	elseif tk.bridle == "ask" then
		local x, y, z = bone_at(h, tk.bone)
		if x == nil then
			return
		end
		local ok, r = call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", TACK, x, y, z, false)
		if ok and r ~= 0 then
			tk.asks += 1
			tk.bridle, tk.wait = "find", 0
		end
	elseif tk.bridle == "find" then
		local x, y, z = bone_at(h, tk.bone)
		if x == nil then
			return
		end
		for _, mission in { true, false } do
			local ok, o = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", x, y, z, TACK_FIND_M, TACK, 0, mission)
			if ok and valid(o) then
				tk.obj = o
				call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", o, false, false, false)
				tack_pin(h)
				tk.bridle, tk.wait = "on", 0
				log(string.format("bridle: on the head (bone %d)", tk.bone))
				return
			end
		end
		if tk.wait > 6 then
			if tk.asks >= 3 then
				log("bridle: the game made no bridle after 3 asks")
				tk.bridle = "failed"
			else
				tk.bridle = "ask"
			end
		end
	elseif tk.bridle == "on" then
		if tk.wait < 1.0 then
			return
		end
		tk.wait = 0
		local o = tk.obj
		if o == nil or not valid(o) then
			tk.obj, tk.bridle = nil, "ask"
			return
		end
		local _, on = call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", o, h)
		if on ~= true then
			tack_pin(h)
		elseif not tk.calibrated then
			tack_calibrate(h)
		end
	end
end

-- Live reins. Reins fixed to the head missed the rider's fists by up to 40 cm at a
-- gallop (live 2026-12-19), so the bridle has only the loops at its rings and each rein
-- is REIN_N round segments (mods/stream/addon/horseride_rein), pinned to the head bone
-- again every tick along a slightly sagging line from where the rein leaves its ring to
-- the fist, or to the saddle horn when nobody rides. A segment lies along its +x; the
-- attach turn (0, pitch, yaw) points it (no roll: the rein is round).
local REIN = vise.mm3_64("horseride_rein")
local REIN_SAG = 0.05
-- where each rein leaves its ring, head bone frame, a size 1.00 bridle (game_export.py)
local REIN_START = { L = { 0.3353, 0.0764, 0.0821 }, R = { 0.3352, 0.0764, -0.0831 } }
local REIN_SPOT_UP = 25.0 -- new segments are made this far over the horse, one at a time
local rider_bones: { [string]: number } = {}

function reins_drop()
	for _, o in rn.objs do
		if valid(o) then
			call("ENTITY::DETACH_ENTITY", "h,b,b->", o, false, false)
			call("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(o))
		end
	end
	rn.objs, rn.spots, rn.phase, rn.wait, rn.asks = {}, {}, "none", 0, 0
	table.clear(rider_bones)
end

local function rider_bone(p: string, name: string): number?
	local b = rider_bones[name]
	if b == nil then
		b = bone_of(p, name)
		if b ~= nil then
			rider_bones[name] = b
		end
	end
	return b
end

-- All segments asked for at once, each at its own spot high over the horse, and
-- each found at its spot (the same model everywhere, so the spot tells them apart).
local REIN_MAKE_BUDGET_S = 0.010 -- segments are made until this much of a tick is used (at least one)
local clock_now: () -> number = (vise.time :: any).clock
local function reins_make(h: string, dt: number)
	local want = CARROT_I
	if rn.phase == "none" or rn.phase == "ask" or rn.phase == "again" then
		local ok, hx, hy, hz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, false)
		if not ok or hx == nil then
			return
		end
		-- One segment asked for per tick: each VISE::_CREATE_OBJECT takes 11-25 ms on the game
		-- thread, all 15 in one tick froze the game for 250 ms when a horse came (probe
		-- 2026-12-19; user: "fix the lag when the horse spawns").
		if rn.phase ~= "ask" then
			rn.spots, rn.next, rn.phase = {}, 1, "ask"
		end
		local t0 = clock_now()
		repeat
			while rn.next <= want and rn.objs[rn.next] ~= nil do
				rn.next += 1
			end
			if rn.next > want then
				break
			end
			local i = rn.next
			local spot = { hx + i * 0.7, hy, hz + REIN_SPOT_UP }
			local ok2, r = call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", REIN, spot[1], spot[2], spot[3], false)
			if ok2 and r ~= 0 then
				rn.spots[i] = spot
			end
			rn.next += 1
		until clock_now() - t0 >= REIN_MAKE_BUDGET_S
		if rn.next <= want then
			return
		end
		rn.asks += 1
		rn.phase, rn.wait = "find", 0
		return
	end
	if rn.phase == "find" then
		rn.wait += dt
		local have = 0
		for i = 1, want do
			local spot = rn.spots[i]
			if rn.objs[i] == nil and spot ~= nil then
				for _, mission in { true, false } do
					local ok, o = call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", spot[1], spot[2], spot[3], 0.35, REIN, 0, mission)
					if ok and valid(o) then
						call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", o, false, false, false)
						rn.objs[i] = o
						rn.spots[i] = nil
						break
					end
				end
			end
			if rn.objs[i] ~= nil then
				have += 1
			end
		end
		if have >= want then
			rn.phase = "on"
			call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", rn.objs[CARROT_I], false)
			log(string.format("reins: %d segments made (and the hidden lead point)", have - 1))
		elseif rn.wait > 3.0 then
			if rn.asks >= 3 then
				log(string.format("reins: the game made only %d of %d segments", have, want))
				rn.phase = "failed"
			else
				rn.phase = "again"
			end
		end
	end
end

-- The point in the head bone's frame (o, ax: the bridle's origin and axes, world).
local function in_frame(o: { number }, ax: { { number } }, x: number, y: number, z: number): { number }
	local d = { x - o[1], y - o[2], z - o[3] }
	return {
		d[1] * ax[1][1] + d[2] * ax[1][2] + d[3] * ax[1][3],
		d[1] * ax[2][1] + d[2] * ax[2][2] + d[3] * ax[2][3],
		d[1] * ax[3][1] + d[2] * ax[3][2] + d[3] * ax[3][3],
	}
end

local function reins_place(h: string)
	local b = tk.obj :: string
	local ok, ox, oy, oz = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", b, 0.0, 0.0, 0.0)
	if not ok or ox == nil then
		return
	end
	local o = { ox, oy, oz }
	local ax = {}
	for i, d in { { 1.0, 0.0, 0.0 }, { 0.0, 1.0, 0.0 }, { 0.0, 0.0, 1.0 } } do
		local _, x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", b, d[1], d[2], d[3])
		if x == nil then
			return
		end
		ax[i] = { x - ox, y - oy, z - oz }
	end
	local down = { -ax[1][3], -ax[2][3], -ax[3][3] }
	local p = if st.phase == "riding" then me() else nil
	local horn = nil
	if p == nil then
		local x, y, z = bone_at(h, SEAT.bone)
		if x == nil then
			return
		end
		horn = in_frame(o, ax, x, y, z + 0.30)
	end
	local scale = tk.scale or 1.0
	for si, side in { "L", "R" } do
		local target = horn
		if p ~= nil then
			local hb, fb = rider_bone(p, "SKEL_" .. side .. "_Hand"), rider_bone(p, "SKEL_" .. side .. "_Finger21")
			if hb == nil or fb == nil then
				return
			end
			local hx, hy, hz = bone_at(p, hb)
			local fx, fy, fz = bone_at(p, fb)
			if hx == nil or fx == nil then
				return
			end
			target = in_frame(o, ax, hx + (fx - hx) * 0.55, hy + (fy - hy) * 0.55, hz + (fz - hz) * 0.55)
		elseif side == "R" then
			target = { (horn :: { number })[1], (horn :: { number })[2], (horn :: { number })[3] - 0.04 }
		end
		local t = target :: { number }
		local s0 = REIN_START[side]
		local a = { s0[1] * scale, s0[2] * scale, s0[3] * scale }
		local function at(u: number): { number }
			local sag = REIN_SAG * 4 * u * (1 - u)
			return {
				a[1] + (t[1] - a[1]) * u + down[1] * sag,
				a[2] + (t[2] - a[2]) * u + down[2] * sag,
				a[3] + (t[3] - a[3]) * u + down[3] * sag,
			}
		end
		local p0 = at(0)
		for i = 1, REIN_N do
			local p1 = at(i / REIN_N)
			local dx, dy, dz = p1[1] - p0[1], p1[2] - p0[2], p1[3] - p0[3]
			local len = math.sqrt(dx * dx + dy * dy + dz * dz)
			if len > 1e-4 then
				local pitch = -math.asin(math.clamp(dz / len, -1, 1))
				local yaw = math.atan2(dy, dx)
				local seg = rn.objs[(si - 1) * REIN_N + i]
				call("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", seg, h, tk.bone,
					p0[1], p0[2], p0[3], 0.0, pitch, yaw, false, false, false, false, 2)
			end
			p0 = p1
		end
	end
end

local function reins_tick(h: string, dt: number)
	if tk.bridle ~= "on" or tk.obj == nil then
		return
	end
	if rn.phase ~= "on" then
		if rn.phase ~= "failed" then
			reins_make(h, dt)
		end
		return
	end
	for _, o in rn.objs do
		if not valid(o) then
			reins_drop() -- the game took one: make them again
			return
		end
	end
	reins_place(h)
end

local function tack_tick(dt: number)
	local h = st.horse
	if h ~= tk.horse then
		tack_drop()
		release_coll()
		tk.horse, tk.saddle, tk.req, tk.bridle, tk.asks, tk.calibrated = h, "none", nil, "none", 0, false
	end
	if h == nil or not valid(h) then
		return
	end
	saddle_tick(h)
	bridle_tick(h, dt)
	reins_tick(h, dt)
end

if vise.events ~= nil then
pcall(vise.events.on, "horseride.tack", function(t: any)
	if type(t) ~= "table" then
		return
	end
	for _, k in { "x", "y", "z", "rx", "ry", "rz" } do
		if type(t[k]) == "number" then
			TACK_AT[k] = t[k]
		end
	end
	if t.calibrate then
		tk.calibrated = false
	end
	local h = st.horse
	if h ~= nil and tk.obj ~= nil and valid(tk.obj) then
		tack_pin(h)
	end
	log(string.format("bridle now x %.3f y %.3f z %.3f rot %.3f %.3f %.3f", TACK_AT.x, TACK_AT.y, TACK_AT.z, TACK_AT.rx, TACK_AT.ry, TACK_AT.rz))
end)
end

log("version " .. VERSION .. " loaded: F / Triangle by a horse gets on, H / D-pad left calls one")

local tick_body: (dt: number) -> ()
vise.on_tick(function(dt: number)
	if not PROF_ON then
		tick_body(dt)
		return
	end
	local t0 = prof_clock()
	tick_body(dt)
	local ms = (prof_clock() - t0) * 1000
	if ms > 4 or dt > 0.12 then
		vise.log(string.format("horseride: prof: tick %.1f ms, frame %.0f ms, phase %s, saddle %s, reins %s",
			ms, dt * 1000, st.phase, tk.saddle, rn.phase))
	end
end)
function tick_body(dt: number)
	clock += dt
	local p = me()
	if p == nil then
		return
	end
	if ped_type == nil then
		find_ped_type(p)
	end
	local press = pressed()
	if press ~= nil then
		action(p, press)
	end
	tack_tick(dt)
	if st.horse ~= nil and st.phase ~= "riding" then
		rider_ready() -- the get-on clip is loaded before F is pressed (0.9.0 skipped it the first time)
	end
	if st.phase == "load" then
		load_tick()
	elseif st.phase == "find" then
		find_tick()
	elseif st.phase == "riding" then
		if pose_pressed() then
			next_pose(p)
		end
		ride_tick(p, dt)
	elseif st.phase == "approach" or st.phase == "mounting" or st.phase == "dismounting" then
		move_tick(p)
	elseif st.phase == "idle" then
		local h = st.horse
		if h == nil or not valid(h) then
			st.phase = "none"
		end
	end
end

vise.on_unload(function()
	tack_drop()
	release_coll()
	local p = me()
	if p ~= nil and (st.phase == "riding" or st.phase == "mounting" or st.phase == "dismounting") then
		get_off(p, "the script stopped")
	end
end)
