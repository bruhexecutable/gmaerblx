local DirtGrid = require("../src/shared/DirtGrid")
local seed = 1
local function random() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
local sizes = { {9.9,2.9}, {9.9,2.6}, {9.9,0.9}, {1,3.6}, {1,3.6}, {1,2.1}, {1,2.1} }
local grids, total, cells = {}, 0, 0
for _, s in sizes do
	local g = DirtGrid.new(s[1], s[2], 0.25)
	DirtGrid.generate(g, random)
	total += DirtGrid.total(g); cells += g.cols * g.rows
	table.insert(grids, g)
end
print("cells", cells, "total layers", math.floor(total))
-- encode/decode round trip
local g = grids[1]
local copy = DirtGrid.new(9.9, 2.9, 0.25)
DirtGrid.decode(copy, DirtGrid.encode(g))
for i = 1, g.cols * g.rows do assert(math.abs(copy.v[i] - g.v[i]) < 0.02) end
-- a player sweeping at starter and max stats
local function run(speed, radius)
	local seconds, removedAll = 0, 0
	for _, src in grids do
		local w = DirtGrid.new(src.width, src.height, 0.25)
		w.v = table.clone(src.v)
		local before = DirtGrid.total(w)
		local passes = 0
		while DirtGrid.total(w) > before * 0.02 and passes < 60 do
			passes += 1
			local y = radius * 0.6
			while y < w.height + radius * 0.6 do
				local x = 0
				while x < w.width do
					local nx = math.min(w.width, x + 4 * 0.05) -- 4 studs a second
					local removed = DirtGrid.scrub(w, x, math.min(y, w.height), nx, math.min(y, w.height), radius, speed * 0.05)
					assert(removed >= 0)
					removedAll += removed; seconds += 0.05; x = nx
				end
				y += radius * 1.2
			end
		end
		for i = 1, w.cols * w.rows do assert(w.v[i] >= 0) end
	end
	return seconds, removedAll / total
end
for _, s in { {"starter", 3.2, 0.75}, {"max", 7.0, 1.4} } do
	local seconds, frac = run(s[2], s[3])
	print(s[1], "seconds of scrubbing", math.floor(seconds), "fraction", math.floor(frac * 1000) / 1000)
end
