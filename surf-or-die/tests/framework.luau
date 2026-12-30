local passed, failed = 0, 0

local function test(name: string, body: () -> ())
	local ok, message = pcall(body)
	if ok then
		passed += 1
		print("  ok   " .. name)
	else
		failed += 1
		print("  FAIL " .. name .. "\n       " .. tostring(message))
	end
end

local function expect(condition: any, message: string)
	if not condition then
		error(message, 2)
	end
end

local function finish()
	print(`\n{passed} passed, {failed} failed`)
	if failed > 0 then
		error("tests failed", 0)
	end
end

local shared = __node("shared")
