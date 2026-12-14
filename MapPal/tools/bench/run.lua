local dir = arg[1]
dofile(dir .. "/tests/mock.lua")
NS = {}
for l in io.lines(dir .. "/MapPal.toc") do
	l = l:gsub("\r", "")
	if l:match("%S") and not l:match("^#") then
		local f = assert(loadfile(dir .. "/" .. l)); f("MapPal", NS)
	end
end
out = print
dofile(arg[2])
