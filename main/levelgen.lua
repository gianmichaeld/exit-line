-- Level generation and board rules (pure Lua, no engine calls).
--
-- The board is one cube. Each of its 6 faces is an N x N grid of cells. An
-- arrow is a path of adjacent cells on a single face (tail ... head) plus a
-- direction: the way its head points. Tapped, an arrow slides head-first
-- along its own path and then straight on in its direction. It leaves the
-- cube when it reaches the face's edge (every edge is an exit), unless another
-- arrow's cell lies on the straight line from its head to that edge.
--
-- Faces never interact, so each face is generated on its own.
--
-- Solvability by construction: arrows are placed one at a time, and a new
-- arrow's head line must not cross any arrow placed before it. Removing the
-- arrows in reverse placement order then always works: when an arrow goes,
-- only arrows placed before it remain, and its line is clear of all of them.

local M = {}

-- Generator version. Raise it whenever a change makes any level number produce a different
-- board: online leaderboards are kept per version (scores.exit-line.net/v{VERSION}/{level}.json),
-- so old scores aren't compared with a different puzzle.
M.VERSION = 1

-- In-face directions: 1 = +u, 2 = -u, 3 = +v, 4 = -v
M.DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- Face frames (u x v = normal, so geometry built in u/v winds outward).
M.FACES = {
	{ n = { 1, 0, 0 }, u = { 0, 1, 0 }, v = { 0, 0, 1 } },
	{ n = { -1, 0, 0 }, u = { 0, -1, 0 }, v = { 0, 0, 1 } },
	{ n = { 0, 1, 0 }, u = { 0, 0, 1 }, v = { 1, 0, 0 } },
	{ n = { 0, -1, 0 }, u = { 0, 0, -1 }, v = { 1, 0, 0 } },
	{ n = { 0, 0, 1 }, u = { 1, 0, 0 }, v = { 0, 1, 0 } },
	{ n = { 0, 0, -1 }, u = { -1, 0, 0 }, v = { 0, 1, 0 } },
}

function M.key(i, j)
	return i * 32 + j
end

local function inside(n, i, j)
	return i >= 1 and j >= 1 and i <= n and j <= n
end

-- Distance (in cells) from (i, j) to the first occupied cell along dir, or nil if clear to the edge.
function M.blocker_distance(occ, n, i, j, dir)
	local d = M.DIRS[dir]
	local k = 1
	while true do
		local a, b = i + d[1] * k, j + d[2] * k
		if not inside(n, a, b) then return nil end
		if occ[M.key(a, b)] then return k end
		k = k + 1
	end
end

-- Deterministic PRNG (Park-Miller) so a level number gives the same board everywhere.
local function make_rng(seed)
	local state = seed % 2147483647
	if state <= 0 then state = state + 2147483646 end
	return function(n)
		state = (state * 16807) % 2147483647
		local r = (state - 1) / 2147483646
		if n then return math.floor(r * n) + 1 end
		return r
	end
end

-- True if cell (i, j) lies on arrow a's head line (ahead of its head, up to the edge).
local function on_ray(a, i, j)
	local h = a.cells[#a.cells]
	local d = M.DIRS[a.dir]
	local di, dj = i - h[1], j - h[2]
	if d[1] ~= 0 then return dj == 0 and di * d[1] >= 1 end
	return di == 0 and dj * d[2] >= 1
end

-- Rule: the head points the same way as the link into it. So a one-cell
-- arrow can only gain a tail directly behind its head; longer arrows can grow
-- their tail from any side (except onto their own head line).
local function can_take_tail(a, i, j)
	local t = a.cells[1]
	if math.abs(t[1] - i) + math.abs(t[2] - j) ~= 1 or on_ray(a, i, j) then return false end
	if #a.cells == 1 then
		local d = M.DIRS[a.dir]
		return i == t[1] - d[1] and j == t[2] - d[2]
	end
	return true
end

-- Lowest removal rank among arrows whose head line crosses (i, j), or +inf.
local function min_rank_crossing(arrows, i, j)
	local r = math.huge
	for _, a in ipairs(arrows) do
		if not a.dead and a.rank < r and on_ray(a, i, j) then r = a.rank end
	end
	return r
end

-- Highest removal rank among arrows with a cell on the line from (i, j) in dir, or -inf.
local function max_rank_on_line(arrows, occ, n, i, j, dir)
	local d = M.DIRS[dir]
	local r = -math.huge
	local k = 1
	while inside(n, i + d[1] * k, j + d[2] * k) do
		local idx = occ[M.key(i + d[1] * k, j + d[2] * k)]
		if idx and arrows[idx].rank > r then r = arrows[idx].rank end
		k = k + 1
	end
	return r
end

-- A removal rank strictly between lo and hi.
local function pick_rank(lo, hi)
	if lo == -math.huge and hi == math.huge then return 0 end
	if lo == -math.huge then return hi - 1 end
	if hi == math.huge then return lo + 1 end
	return (lo + hi) / 2
end

-- Phase 2: fill empty cells without breaking solvability. Every arrow has a
-- removal rank (lower leaves first; removing in rank order always works). A
-- cell may join arrow A only if no lower-ranked arrow's head line crosses it.
local function fill_gaps(rand, n, arrows, occ, filled, target)
	local changed = true
	while changed and filled < target do
		changed = false
		for i = 1, n do
			for j = 1, n do
				local kk = M.key(i, j)
				if not occ[kk] and filled < target then
					local placed = false
					-- 1) Extend an arrow's head forward into the cell (its line only gets shorter).
					for idx, a in ipairs(arrows) do
						local h, d = a.cells[#a.cells], M.DIRS[a.dir]
						if h[1] + d[1] == i and h[2] + d[2] == j and min_rank_crossing(arrows, i, j) >= a.rank then
							a.cells[#a.cells + 1] = { i, j }
							occ[kk], placed = idx, true
							break
						end
					end
					-- 2) Extend an arrow's tail into the cell.
					if not placed then
						for idx, a in ipairs(arrows) do
							if can_take_tail(a, i, j) and min_rank_crossing(arrows, i, j) >= a.rank then
								table.insert(a.cells, 1, { i, j })
								occ[kk], placed = idx, true
								break
							end
						end
					end
					-- 3) Start a new one-cell arrow, slotted into the removal order between
					--    the arrows on its line (must leave first) and the arrows whose
					--    lines cross it (must leave after).
					if not placed then
						local first = rand(4)
						for s = 0, 3 do
							local dir = (first + s - 1) % 4 + 1
							local lo = max_rank_on_line(arrows, occ, n, i, j, dir)
							local hi = min_rank_crossing(arrows, i, j)
							if lo < hi then
								arrows[#arrows + 1] = { cells = { { i, j } }, dir = dir, rank = pick_rank(lo, hi) }
								occ[kk], placed = #arrows, true
								break
							end
						end
					end
					if placed then
						filled = filled + 1
						changed = true
					end
				end
			end
		end
	end
	return filled
end

-- Phase 3: enforce "every arrow is 2+ cells" (a lone arrowhead looks orphaned).
-- Each one is either merged into a neighbour (that arrow's head or tail grows
-- into the cell) or takes the tail cell of a neighbour 3+ cells long. Taking a
-- tail cell never changes that arrow's head line, so it stays safe.
local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function absorb(n, arrows, occ, xi)
	local c = arrows[xi].cells[1]
	local i, j = c[1], c[2]
	arrows[xi].dead = true -- ignore the one-cell arrow itself in the checks
	local crossing = min_rank_crossing(arrows, i, j)
	for idx, a in ipairs(arrows) do
		if idx ~= xi and not a.dead and crossing >= a.rank then
			local h, d, t = a.cells[#a.cells], M.DIRS[a.dir], a.cells[1]
			local grow_head = h[1] + d[1] == i and h[2] + d[2] == j
			local grow_tail = not grow_head and can_take_tail(a, i, j)
			if grow_head then
				a.cells[#a.cells + 1] = { i, j }
			elseif grow_tail then
				table.insert(a.cells, 1, { i, j })
			end
			if grow_head or grow_tail then
				occ[M.key(i, j)] = idx
				return true
			end
		end
	end
	arrows[xi].dead = nil
	return false
end

local function steal_tail(n, arrows, occ, xi)
	local x = arrows[xi]
	local c = x.cells[1]
	x.dead = true -- ignore x's current head line while choosing its new one
	for _, nb in ipairs(NEIGHBOURS) do
		local ti, tj = c[1] + nb[1], c[2] + nb[2]
		local bi = inside(n, ti, tj) and occ[M.key(ti, tj)]
		local b = bi and arrows[bi]
		if b and bi ~= xi and #b.cells >= 3 and b.cells[1][1] == ti and b.cells[1][2] == tj then
			-- New two-cell arrow: tail (ti, tj) -> head c. Its head must point along
			-- that link, i.e. away from the tail.
			local dir
			for k, d in ipairs(M.DIRS) do
				if d[1] == -nb[1] and d[2] == -nb[2] then dir = k end
			end
			local hi = math.min(min_rank_crossing(arrows, c[1], c[2]), min_rank_crossing(arrows, ti, tj))
			local lo = max_rank_on_line(arrows, occ, n, c[1], c[2], dir)
			if lo < hi then
				table.remove(b.cells, 1)
				x.cells = { { ti, tj }, { c[1], c[2] } }
				x.dir, x.rank, x.dead = dir, pick_rank(lo, hi), nil
				occ[M.key(ti, tj)] = xi
				return true
			end
		end
	end
	x.dead = nil
	return false
end

local function fix_singletons(n, arrows, occ)
	local changed = true
	while changed do
		changed = false
		for xi, x in ipairs(arrows) do
			if not x.dead and #x.cells == 1 and (absorb(n, arrows, occ, xi) or steal_tail(n, arrows, occ, xi)) then
				changed = true
			end
		end
	end
	-- Rule: every arrow is longer than one cell. Any one-cell arrow left is
	-- deleted and its cell stays empty (removing an arrow never breaks solvability).
	local alive, dropped = {}, 0
	for _, a in ipairs(arrows) do
		if not a.dead then
			if #a.cells > 1 then
				alive[#alive + 1] = a
			else
				occ[M.key(a.cells[1][1], a.cells[1][2])] = nil
				dropped = dropped + 1
			end
		end
	end
	return alive, dropped
end

local function generate_face(rand, n, max_len, complexity, density)
	local occ, arrows = {}, {} -- occ: cell key -> arrow index
	local target = math.floor(n * n * density + 0.5)
	local filled = 0

	-- Phase 1: random arrows. Each new arrow's head line must be clear of every
	-- arrow placed so far, so newer arrows leave first (lower rank).
	for _ = 1, 150 * n * n do
		if filled >= math.min(target, math.floor(n * n * 0.97)) then break end
		local hi, hj, dir = rand(n), rand(n), rand(4)
		local d = M.DIRS[dir]
		local bi, bj = hi - d[1], hj - d[2]
		if not occ[M.key(hi, hj)] and inside(n, bi, bj) and not occ[M.key(bi, bj)]
			and not M.blocker_distance(occ, n, hi, hj, dir) then
			-- Cells on the head line can't hold this arrow's own body.
			local on_line = {}
			local k = 1
			while inside(n, hi + d[1] * k, hj + d[2] * k) do
				on_line[M.key(hi + d[1] * k, hj + d[2] * k)] = true
				k = k + 1
			end

			-- Grow the body backwards from the head with a random walk.
			local path = { { hi, hj }, { bi, bj } }
			local used = { [M.key(hi, hj)] = true, [M.key(bi, bj)] = true }
			-- Target length 2 .. max_len. r^(1/complexity) is uniform at 1.0 and
			-- leans toward long lines above 1, short lines below 1.
			local want = 2 + math.floor((max_len - 1) * rand() ^ (1 / complexity))
			if want > max_len then want = max_len end
			local step = { -d[1], -d[2] }
			while #path < want do
				local ci, cj = path[#path][1], path[#path][2]
				local options = {}
				for _, nd in ipairs(M.DIRS) do
					local a, b = ci + nd[1], cj + nd[2]
					local kk = M.key(a, b)
					if not (nd[1] == -step[1] and nd[2] == -step[2]) and inside(n, a, b)
						and not occ[kk] and not used[kk] and not on_line[kk] then
						options[#options + 1] = nd
						if nd[1] == step[1] and nd[2] == step[2] then
							options[#options + 1] = nd -- favour straight runs
						end
					end
				end
				if #options == 0 then break end
				step = options[rand(#options)]
				local a, b = ci + step[1], cj + step[2]
				path[#path + 1] = { a, b }
				used[M.key(a, b)] = true
			end

			-- Store tail -> head.
			local cells = {}
			for m = #path, 1, -1 do cells[#cells + 1] = path[m] end
			arrows[#arrows + 1] = { cells = cells, dir = dir, rank = -#arrows }
			for _, c in ipairs(cells) do occ[M.key(c[1], c[2])] = #arrows end
			filled = filled + #cells
		end
	end

	-- Phase 2: close the remaining gaps up to the density target.
	filled = fill_gaps(rand, n, arrows, occ, filled, target)
	local dropped
	arrows, dropped = fix_singletons(n, arrows, occ)
	return arrows, filled - dropped, target
end

-- complexity (float, default 1.0): higher means more, longer lines. It scales
-- the longest allowed line and skews lengths toward that maximum.
-- density (float 0..1, default 0.97): share of cells covered by lines. 1.0
-- aims to fill every cell; a face is regenerated (up to 12 times) when it falls
-- short. Arrows are always 2+ cells, which takes priority over density.
-- Returns { n = N, faces = { [1..6] = { {cells = {{i,j},...}, dir = d}, ... } },
--           filled = cells covered, cells = total cells }
function M.generate(level, complexity, density)
	complexity = math.max(0.1, complexity or 1.0)
	density = math.max(0.1, math.min(1.0, density or 0.97))
	local rand = make_rng(level * 7919 + 104729)
	local n = math.min(12, 10 + math.floor((level - 1) / 3))
	local base_len = 6 + math.floor(level / 2)
	local max_len = math.max(2, math.min(2 * n, math.floor(base_len * complexity + 0.5)))
	local faces, total = {}, 0
	for f = 1, 6 do
		-- Keep the attempt that covers the most cells.
		local best, best_filled
		for _ = 1, 12 do
			local arrows, filled, target = generate_face(rand, n, max_len, complexity, density)
			if not best or filled > best_filled then best, best_filled = arrows, filled end
			if filled >= target then break end
		end
		faces[f] = best
		total = total + best_filled
	end
	return { n = n, faces = faces, filled = total, cells = 6 * n * n }
end

-- Check the shape rules: every arrow is 2+ adjacent cells and its head points
-- the same way as the link into it. Returns true, or false and a reason.
function M.check_rules(board)
	for f = 1, 6 do
		for _, a in ipairs(board.faces[f]) do
			local c = a.cells
			if #c < 2 then return false, "one-cell arrow on face " .. f end
			for m = 2, #c do
				if math.abs(c[m][1] - c[m - 1][1]) + math.abs(c[m][2] - c[m - 1][2]) ~= 1 then
					return false, "gap in arrow on face " .. f
				end
			end
			local d = M.DIRS[a.dir]
			if c[#c][1] - c[#c - 1][1] ~= d[1] or c[#c][2] - c[#c - 1][2] ~= d[2] then
				return false, "head turned against its last link on face " .. f
			end
		end
	end
	return true
end

-- Check: repeatedly remove any free arrow; true if every face empties.
function M.is_solvable(board)
	for f = 1, 6 do
		local arrows = board.faces[f]
		local occ, left = {}, #arrows
		for idx, a in ipairs(arrows) do
			for _, c in ipairs(a.cells) do occ[M.key(c[1], c[2])] = idx end
		end
		local gone = {}
		local progress = true
		while left > 0 and progress do
			progress = false
			for idx, a in ipairs(arrows) do
				local h = a.cells[#a.cells]
				if not gone[idx] and not M.blocker_distance(occ, board.n, h[1], h[2], a.dir) then
					gone[idx] = true
					for _, c in ipairs(a.cells) do occ[M.key(c[1], c[2])] = nil end
					left = left - 1
					progress = true
				end
			end
		end
		if left > 0 then return false end
	end
	return true
end

return M
