"""Запуск Lua-модулей проекта под Lua 5.1 (lupa) с заглушками Roblox.
Использование: python3 -I tests/harness.py <lua-тест>"""
import sys, os, lupa.lua51 as L

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIRS = {d: os.path.join(ROOT, 'src', d) for d in ('shared', 'server', 'client', 'client/Screens')}

PRELUDE = r'''
local files = ...
local loaded = {}
local function mkproxy(name, parent)
  local p = {__name = name, __parent = parent}
  return setmetatable(p, {__index = function(t, k)
    if k == "Parent" then return mkproxy("Parent", name) end
    if k == "WaitForChild" or k == "FindFirstChild" or k == "GetService" then return function(self, n) return mkproxy(n, name) end end
    return mkproxy(k, name)
  end})
end
script = mkproxy("script")
game = mkproxy("game")
ROOT = files("__root__")
local realRequire = require
function require(mod)
  if type(mod) == "table" and mod.__name then
    local name = mod.__name
    local key = tostring(mod.__parent == "Screens" and "Screens/" or "") .. name
    if loaded[key] ~= nil then return loaded[key] end
    local path = files(name, mod.__parent)
    if not path then error("module not found: " .. name) end
    local chunk, err = loadfile(path)
    if not chunk then error(err) end
    local r = chunk()
    loaded[key] = r
    return r
  end
  return realRequire(mod)
end
'''

def find(name, parent=None):
    if name == '__root__':
        return ROOT
    order = ['shared', 'server', 'client', 'client/Screens']
    if parent == 'Screens':
        order = ['client/Screens'] + order
    for d in order:
        p = os.path.join(DIRS[d], name + '.lua')
        if os.path.exists(p):
            return p
    return None

def main():
    lua = L.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(PRELUDE, find)
    code = open(sys.argv[1], encoding='utf-8').read()
    lua.execute(code)

if __name__ == '__main__':
    main()
