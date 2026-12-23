-- Pure dirt maths, shared by server (the truth) and client (the picture).
-- Each cell holds how many layers of dirt are left: 0 clean, 1 dust, 2 stain, 3 gunk.
local DirtGrid = {}

export type Grid = {
	cols: number,
	rows: number,
	width: number,
	height: number,
	v: { number },
}

function DirtGrid.new(width: number, height: number, cell: number): Grid
	local cols = math.max(1, math.floor(width / cell + 0.5))
	local rows = math.max(1, math.floor(height / cell + 0.5))
	local v = table.create(cols * rows, 0)
	return { cols = cols, rows = rows, width = width, height = height, v = v }
end

-- random() must return numbers in [0, 1)
function DirtGrid.generate(grid: Grid, random: () -> number, light: boolean?)
	for i = 1, grid.cols * grid.rows do
		grid.v[i] = 1
	end
	local area = grid.width * grid.height
	if light then
		area = 0 -- dust only, for the very first piece
	end
	local function blobs(layers: number, count: number, minR: number, maxR: number)
		for _ = 1, count do
			local cx, cy = random() * grid.width, random() * grid.height
			local r = minR + random() * (maxR - minR)
			for row = 1, grid.rows do
				for col = 1, grid.cols do
					local x = (col - 0.5) / grid.cols * grid.width
					local y = (row - 0.5) / grid.rows * grid.height
					if (x - cx) ^ 2 + (y - cy) ^ 2 < r * r then
						local i = (row - 1) * grid.cols + col
						grid.v[i] = math.max(grid.v[i], layers)
					end
				end
			end
		end
	end
	blobs(2, math.ceil(area / 5), 0.3, 0.8)
	blobs(3, math.ceil(area / 14), 0.2, 0.5)
end

function DirtGrid.total(grid: Grid): number
	local sum = 0
	for i = 1, grid.cols * grid.rows do
		sum += grid.v[i]
	end
	return sum
end

-- Scrub along a line (studs from the top-left corner). Returns layers removed
-- and the indices of the cells that changed.
function DirtGrid.scrub(grid: Grid, x1: number, y1: number, x2: number, y2: number, radius: number, amount: number): (number, { number })
	local removed = 0
	local changed = {}
	local cw, ch = grid.width / grid.cols, grid.height / grid.rows
	local c0 = math.max(1, math.floor((math.min(x1, x2) - radius) / cw) + 1)
	local c1 = math.min(grid.cols, math.ceil((math.max(x1, x2) + radius) / cw))
	local r0 = math.max(1, math.floor((math.min(y1, y2) - radius) / ch) + 1)
	local r1 = math.min(grid.rows, math.ceil((math.max(y1, y2) + radius) / ch))
	local dx, dy = x2 - x1, y2 - y1
	local len2 = dx * dx + dy * dy
	for row = r0, r1 do
		for col = c0, c1 do
			local i = (row - 1) * grid.cols + col
			local old = grid.v[i]
			if old > 0 then
				local px, py = (col - 0.5) * cw, (row - 0.5) * ch
				local t = 0
				if len2 > 0 then
					t = math.clamp(((px - x1) * dx + (py - y1) * dy) / len2, 0, 1)
				end
				local d = math.sqrt((px - x1 - dx * t) ^ 2 + (py - y1 - dy * t) ^ 2)
				if d < radius then
					local strength = math.min(1, (radius - d) / (radius * 0.35))
					local new = old - amount * strength
					if new < 0.1 then
						new = 0
					end
					grid.v[i] = new
					removed += old - new
					table.insert(changed, i)
				end
			end
		end
	end
	return removed, changed
end

function DirtGrid.clear(grid: Grid): number
	local removed = 0
	for i = 1, grid.cols * grid.rows do
		removed += grid.v[i]
		grid.v[i] = 0
	end
	return removed
end

function DirtGrid.encode(grid: Grid): buffer
	local b = buffer.create(grid.cols * grid.rows)
	for i = 1, grid.cols * grid.rows do
		buffer.writeu8(b, i - 1, math.ceil(grid.v[i] * 80))
	end
	return b
end

function DirtGrid.decode(grid: Grid, b: buffer)
	for i = 1, math.min(grid.cols * grid.rows, buffer.len(b)) do
		grid.v[i] = buffer.readu8(b, i - 1) / 80
	end
end

return DirtGrid
