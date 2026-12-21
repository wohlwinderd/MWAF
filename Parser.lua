-- MWAF: Parser.lua
-- Turns pasted text into a list of { name, value } pairs. Accepted forms, one or
-- more per line (blank lines and comments starting with # or -- are skipped):
--   /console cameraDistanceMaxZoomFactor 2.6
--   /console set cameraDistanceMaxZoomFactor 2.6     (also /cvar name value)
--   /run SetCVar("nameplateMaxDistance", 41)          (also /script, C_CVar.SetCVar,
--                                                      several calls separated by ;)
--   SET groundEffectDist "500"                        (Config.wtf line)
--   weatherDensity 3                                  (bare "name value")
-- Pure Lua 5.1, no game API, so it is unit-tested in tests/run.lua.
local _, ns = ...
local P = {}
ns.Parser = P

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- Strip matching quotes; turn Lua booleans into "1"/"0".
local function cleanValue(v)
	v = trim(v or "")
	local q = v:match('^"(.*)"$') or v:match("^'(.*)'$")
	if q then v = q end
	if v == "true" then v = "1" elseif v == "false" then v = "0" end
	return v
end

local function validName(n)
	return type(n) == "string" and n:match("^[%a_][%w_]*$") ~= nil
end

-- Parses one line. Returns a list of {name, value} (possibly empty) and an error string or nil.
function P.ParseLine(line)
	local out = {}
	line = trim(line or "")
	if line == "" or line:sub(1, 1) == "#" or line:sub(1, 2) == "--" then return out end

	-- /run or /script with one or more SetCVar(...) calls
	local body = line:match("^/run%s+(.*)$") or line:match("^/script%s+(.*)$")
	if body or line:find("SetCVar%s*%(") then
		body = body or line
		local found = false
		for name, value in body:gmatch("SetCVar%s*%(%s*[\"']([%w_]+)[\"']%s*,%s*([^%)]-)%s*%)") do
			found = true
			out[#out + 1] = { name, cleanValue(value) }
		end
		if not found then return out, "no SetCVar(\"name\", value) call found" end
		return out
	end

	-- /console [set] name value   (also /cvar)
	local rest = line:match("^/console%s+(.*)$") or line:match("^/cvar%s+(.*)$")
	if not rest then
		-- Config.wtf: SET name "value"
		rest = line:match("^[Ss][Ee][Tt]%s+(.*)$") or line
	else
		rest = rest:gsub("^[Ss][Ee][Tt]%s+", "")
	end
	if line:sub(1, 1) == "/" and not line:match("^/console") and not line:match("^/cvar") then
		return out, "unsupported command"
	end
	local name, value = rest:match("^([%w_]+)%s+(.+)$")
	if not name then
		name = rest:match("^([%w_]+)$")
		if name then return out, "no value given for " .. name end
		return out, "could not read \"name value\""
	end
	if not validName(name) then return out, "bad CVar name" end
	out[1] = { name, cleanValue(value) }
	return out
end

-- Parses a whole block. Returns pairs (last value wins per CVar, order kept) and a list of
-- "line N: error" strings.
function P.Parse(text)
	local pairsOut, errors, index = {}, {}, {}
	local n = 0
	for line in ((text or "") .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		n = n + 1
		local items, err = P.ParseLine(line)
		if err then errors[#errors + 1] = "line " .. n .. ": " .. err end
		for _, it in ipairs(items) do
			local key = it[1]:lower()
			if index[key] then
				pairsOut[index[key]][2] = it[2]
			else
				pairsOut[#pairsOut + 1] = it
				index[key] = #pairsOut
			end
		end
	end
	return pairsOut, errors
end

-- Formats pairs back as /console lines (for showing a preset).
function P.Format(list)
	local t = {}
	for _, it in ipairs(list or {}) do t[#t + 1] = "/console " .. it[1] .. " " .. it[2] end
	return table.concat(t, "\n")
end
