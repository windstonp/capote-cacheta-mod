"""Roda os testes Lua do núcleo puro fora do jogo (lupa, Lua 5.4).

Uso, na raiz do mod:  python3 tests/run.py [test_x test_y ...]
"""
import glob
import os
import sys

import lupa.lua54 as lua54

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
sys.stdout.reconfigure(encoding="utf-8", errors="replace")

wanted = set(sys.argv[1:])
files = sorted(glob.glob("tests/test_*.lua"))
if wanted:
    files = [f for f in files if os.path.splitext(os.path.basename(f))[0] in wanted]

total = failed = 0
for path in files:
    name = os.path.basename(path)
    lua = lua54.LuaRuntime(encoding="utf-8", unpack_returned_tuples=True)
    lua.execute('package.path = "Scripts/?.lua;tests/?.lua;" .. package.path')
    protect = lua.eval(
        "function(fn, ...) local ok, err = xpcall(fn, function(e) return tostring(e) end, ...)"
        " return ok, err end"
    )
    ok, err = protect(lua.globals().dofile, path.replace("\\", "/"))
    if not ok:
        total += 1
        failed += 1
        print(f"FALHOU {name}::<carregar>: {err}")
        continue
    tests = lua.eval('require("t")._tests')
    for i in range(1, len(tests) + 1):
        case = tests[i]
        total += 1
        ok, err = protect(case.fn)
        if ok:
            print(f"ok  {name}::{case.name}")
        else:
            failed += 1
            print(f"FALHOU {name}::{case.name}: {err}")

if failed:
    print(f"FALHOU {failed} de {total}")
    sys.exit(1)
print(f"OK {total} testes")
