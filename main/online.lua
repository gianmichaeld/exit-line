-- Online scores (opt-in, off by default). Used from game.script only: HTTP callbacks run in its
-- context, and replays are too big for a Defold message.
--
-- Service: https://github.com/gianmichaeld/exit-line-svc
--   POST /v1/players -> { id, token }  a random anonymous ID and its signed token
--   POST /v1/scores  { id, token, gen, level, score, app, name, replay } -> { rank, improved }
-- Leaderboards: https://scores.exit-line.net/v{gen}/{level}.json
--
-- The ID and token live only in this app's private save file. Scores that can't be sent yet wait
-- in a queue (the best per level), saved with them, and are retried later.
--
-- Tells the HUD:
--   "online"      { on = bool, name = "ABC" | nil, id = player id | nil }  (id lets the HUD find your row)
--   "online_rank" { level, status = "sending" | "ranked" | "unranked" | "queued" | "rejected", rank = n|nil }

local levelgen = require "main.levelgen"

local M = {}

local API = sys.get_config_string("exitline.api", "https://api.exit-line.net")
local SAVE_FILE = sys.get_save_file("exitline", "online")
local APP = sys.get_config_string("project.version", "0")
local HUD = "/hud#hud"
local RETRY_SECS = 60
local MAX_QUEUE = 20 -- each entry can hold a replay; keeps the save file small
local JSON_HEADERS = { ["Content-Type"] = "application/json" }
local HTTP_OPTIONS = { timeout = 15 } -- seconds; a hung request would block the queue

local state -- { on, name, id, token, queue = { [key] = { gen, level, score, app, replay } } }
local busy = false -- one request at a time
local retry_timer = nil
local last_level = nil -- the level whose clear screen may be waiting for a rank

local function save()
	sys.save(SAVE_FILE, { on = state.on, name = state.name, id = state.id, token = state.token, queue = state.queue })
end

local function tell_hud(id, data)
	msg.post(HUD, id, data)
end

local function decode(body)
	local ok, data = pcall(json.decode, body or "")
	return ok and type(data) == "table" and data or nil
end

-- Something stopped the queue: the latest score is waiting, not lost.
local function report_waiting()
	if last_level then tell_hud("online_rank", { level = last_level, status = "queued" }) end
end

-- On only with initials: the service requires them on every score.
local function active()
	return state.on and state.name ~= nil
end

local function notify()
	tell_hud("online", { on = active(), name = state.name, id = state.id })
end

local flush -- forward declaration

local function schedule_retry()
	if retry_timer then return end
	retry_timer = timer.delay(RETRY_SECS, false, function()
		retry_timer = nil
		flush()
	end)
end

local function register(after)
	busy = true
	http.request(API .. "/v1/players", "POST", function(_, _, res)
		busy = false
		local data = res.status == 201 and decode(res.response)
		if data and type(data.id) == "string" and type(data.token) == "string" then
			state.id, state.token = data.id, data.token
			save()
			notify()
			after()
		else
			report_waiting()
			schedule_retry() -- offline or rate-limited: try again later
		end
	end, JSON_HEADERS, "{}", HTTP_OPTIONS)
end

-- The queued score with the lowest level goes first (any order works; this one is stable).
local function next_item()
	local best_key, best
	for key, item in pairs(state.queue) do
		if not best or item.level < best.level then best_key, best = key, item end
	end
	return best_key, best
end

function flush()
	if busy or not active() then return end
	if not state.id then
		if next(state.queue) then register(flush) end
		return
	end
	local key, item = next_item()
	if not key then return end
	busy = true
	local body = json.encode({ id = state.id, token = state.token, gen = item.gen, level = item.level,
		score = item.score, app = item.app, name = state.name, replay = item.replay })
	http.request(API .. "/v1/scores", "POST", function(_, _, res)
		busy = false
		local data = decode(res.response)
		if res.status == 200 and data then
			state.queue[key] = nil
			save()
			if item.gen == levelgen.VERSION then
				tell_hud("online_rank", { level = item.level, status = data.rank and "ranked" or "unranked",
					rank = data.rank })
			end
			flush()
		elseif res.status == 401 then
			-- The service no longer accepts this token (its secret was reset): start over as a new player.
			state.id, state.token = nil, nil
			save()
			flush()
		elseif res.status == 400 or res.status == 413 then
			state.queue[key] = nil -- the service will never accept this one
			save()
			if item.gen == levelgen.VERSION then tell_hud("online_rank", { level = item.level, status = "rejected" }) end
			flush()
		else
			-- Offline, rate-limited or busy: keep it (and anything after it) and try again later.
			report_waiting()
			schedule_retry()
		end
	end, JSON_HEADERS, body, HTTP_OPTIONS)
end

function M.init()
	local data = sys.load(SAVE_FILE) or {}
	state = { on = data.on == true, name = data.name, id = data.id, token = data.token, queue = data.queue or {} }
	notify()
	flush()
end

function M.is_on()
	return active()
end

-- Turn online scores on with the player's initials: required, 2 or 3 letters A-Z (like old
-- arcade games). Without valid initials nothing changes.
function M.enable(name)
	if type(name) ~= "string" or not name:match("^[A-Z][A-Z][A-Z]?$") then return false end
	state.name = name
	state.on = true
	save()
	notify()
	flush()
end

function M.disable()
	state.on = false
	save()
	notify()
end

-- Queue a cleared level's score (kept only if it beats what's already queued for that level) and
-- try to send it. Scores below 1 are never ranked, so they aren't sent.
function M.submit(level, score, replay)
	if not active() or score < 1 then return end
	local key = levelgen.VERSION .. ":" .. level
	local queued = state.queue[key]
	if not queued or score > queued.score then
		state.queue[key] = { gen = levelgen.VERSION, level = level, score = score, app = APP, replay = replay }
		-- Bound the queue: drop the lowest-scoring entry if it grows too large.
		local count, low_key, low = 0, nil, nil
		for k, item in pairs(state.queue) do
			count = count + 1
			if not low or item.score < low.score then low_key, low = k, item end
		end
		if count > MAX_QUEUE then state.queue[low_key] = nil end
		save()
	end
	last_level = level
	tell_hud("online_rank", { level = level, status = "sending" })
	flush()
end

return M
