"""Exécute un script Lua dans un vrai Lua 5.1 (module lupa) : python3 lupa_run.py script.lua arguments..."""
import sys

from lupa import lua51

runtime = lua51.LuaRuntime(encoding="utf-8")
run = runtime.eval("function(path, ...) return assert(loadfile(path))(...) end")
run(*sys.argv[1:])
