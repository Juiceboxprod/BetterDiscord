#!/usr/bin/env python3
"""Bundles the pure game modules with tests/*.spec.luau and runs them with the Luau CLI.

Usage: python3 tests/run.py [path-to-luau]   (default: `luau` on PATH, or $LUAU)
"""
import os
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LUAU = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("LUAU", "luau")

PRELUDE = """
local __factories, __cache = {}, {}
local __node
__node = function(path)
	return setmetatable({ __path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return __node(string.match(path, "^(.*)/[^/]+$") or "")
			end
			return __node(path == "" and key or path .. "/" .. key)
		end,
	})
end
local function require(node)
	local path = node.__path
	if __cache[path] == nil then
		assert(__factories[path], "missing module " .. path)
		__cache[path] = __factories[path](node)
	end
	return __cache[path]
end
"""


def main() -> int:
    chunks = [(ROOT / "tests/shims.luau").read_text(), PRELUDE]
    for folder in ("shared", "serverstorage", "server"):
        for file in sorted((ROOT / "src" / folder).rglob("*.luau")):
            if file.name.endswith((".server.luau", ".client.luau")):
                continue
            if folder == "server" and "game:GetService" in file.read_text():
                continue
            key = folder + "/" + file.relative_to(ROOT / "src" / folder).with_suffix("").as_posix()
            source = re.sub(r"^export type", "type", file.read_text(), flags=re.M).replace("--!strict", "")
            chunks.append(f'__factories["{key}"] = function(script)\n{source}\nend\n')
    chunks.append((ROOT / "tests/framework.luau").read_text())
    for spec in sorted((ROOT / "tests").glob("*.spec.luau")):
        chunks.append(f"do -- {spec.name}\n{spec.read_text()}\nend\n")
    chunks.append("finish()\n")

    with tempfile.TemporaryDirectory() as tmp:
        bundle = pathlib.Path(tmp) / "bundle.luau"
        bundle.write_text("".join(c if c.endswith("\n") else c + "\n" for c in chunks))
        return subprocess.run([LUAU, str(bundle)]).returncode


if __name__ == "__main__":
    sys.exit(main())
