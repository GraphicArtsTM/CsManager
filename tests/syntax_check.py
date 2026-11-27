"""Проверка синтаксиса всех .lua файлов (компиляция без выполнения)."""
import os, sys, lupa.lua51 as L
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
lua = L.LuaRuntime()
check = lua.eval('function(code, name) local f, err = loadstring(code, name) return err end')
bad = 0
n = 0
for d, _, files in os.walk(os.path.join(ROOT, 'src')):
    for f in sorted(files):
        if f.endswith('.lua'):
            p = os.path.join(d, f)
            n += 1
            err = check(open(p, encoding='utf-8').read(), '@' + os.path.relpath(p, ROOT))
            if err:
                bad += 1
                print('ERROR', err)
print(f'{n} files, {bad} errors')
sys.exit(1 if bad else 0)
