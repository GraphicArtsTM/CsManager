"""Поиск необъявленных глобальных переменных (опечатки, забытые local)."""
import os, sys
from luaparser import ast, astnodes as N

ALLOWED = set('''
print warn error assert type tostring tonumber pairs ipairs next select unpack pcall xpcall require setmetatable getmetatable
rawget rawset rawequal math string table os coroutine bit32 utf8 debug tick time wait delay spawn task
game workspace script Instance Enum Color3 Font ColorSequence ColorSequenceKeypoint NumberSequenceKeypoint UDim UDim2 Vector2 Vector3 CFrame TweenInfo NumberSequence
typeof loadstring _G
'''.split())

class Checker:
    def __init__(self, path):
        self.path = path
        self.scopes = [set()]
        self.issues = []
    def declared(self, name):
        return any(name in s for s in self.scopes)
    def push(self, names=()):
        self.scopes.append(set(names))
    def pop(self):
        self.scopes.pop()
    def add(self, name):
        self.scopes[-1].add(name)
    def ref(self, node):
        name = node.id
        if not self.declared(name) and name not in ALLOWED:
            line = getattr(node, 'line', None) or (node.first_token.line if getattr(node, 'first_token', None) else '?')
            self.issues.append((name, line))
    def names_of(self, args):
        out = []
        for a in args:
            if isinstance(a, N.Name):
                out.append(a.id)
        return out
    def block(self, body, names=()):
        self.push(names)
        stmts = body.body if isinstance(body, N.Block) else body
        for s in stmts:
            self.visit(s)
        self.pop()
    def visit(self, n):
        if n is None or not isinstance(n, (N.Node, list)):
            return
        if isinstance(n, list):
            for x in n:
                self.visit(x)
            return
        t = type(n)
        if t is N.Chunk:
            self.block(n.body)
        elif t is N.Block:
            self.block(n)
        elif t is N.Name:
            self.ref(n)
        elif t is N.LocalAssign:
            self.visit(n.values)
            for tg in n.targets:
                if isinstance(tg, N.Name):
                    self.add(tg.id)
        elif t is N.Assign:
            self.visit(n.values)
            for tg in n.targets:
                if isinstance(tg, N.Name):
                    if not self.declared(tg.id) and tg.id not in ALLOWED:
                        self.issues.append(('ASSIGN ' + tg.id, getattr(tg, 'line', '?')))
                else:
                    self.visit(tg)
        elif t is N.LocalFunction:
            self.add(n.name.id)
            self.block(n.body, self.names_of(n.args))
        elif t is N.Function:
            # function a.b.c() / function name()
            if isinstance(n.name, N.Name):
                if not self.declared(n.name.id):
                    self.issues.append(('GLOBAL FUNCTION ' + n.name.id, getattr(n.name, 'line', '?')))
            else:
                self.visit(n.name)
            self.block(n.body, self.names_of(n.args))
        elif t is N.Method:
            self.visit(n.source)
            self.block(n.body, self.names_of(n.args) + ['self'])
        elif t is N.AnonymousFunction:
            self.block(n.body, self.names_of(n.args))
        elif t is N.Index:
            self.visit(n.value)
            if n.notation != N.IndexNotation.DOT:
                self.visit(n.idx)
        elif t is N.Invoke:
            self.visit(n.source)
            self.visit(n.args)
        elif t is N.Call:
            self.visit(n.func)
            self.visit(n.args)
        elif t is N.Fornum:
            self.visit(n.start); self.visit(n.stop); self.visit(n.step)
            self.block(n.body, [n.target.id])
        elif t is N.Forin:
            self.visit(n.iter)
            self.block(n.body, self.names_of(n.targets))
        elif t is N.While:
            self.visit(n.test); self.block(n.body)
        elif t is N.Repeat:
            self.push(); 
            for s in n.body.body: self.visit(s)
            self.visit(n.test); self.pop()
        elif t in (N.If, N.ElseIf):
            self.visit(n.test); self.block(n.body)
            if n.orelse is not None:
                if isinstance(n.orelse, N.Block):
                    self.block(n.orelse)
                else:
                    self.visit(n.orelse)
        elif t is N.Do:
            self.block(n.body)
        elif t is N.Table:
            for f in n.fields:
                if isinstance(f, N.Field):
                    if getattr(f, 'between_brackets', False):
                        self.visit(f.key)
                    self.visit(f.value)
                else:
                    self.visit(f)
        elif t is N.Field:
            self.visit(f.value)
        else:
            for k, v in vars(n).items():
                if k.startswith('_') or k in ('line', 'first_token', 'last_token', 'comments', 'start_char', 'stop_char', 'wrapped'):
                    continue
                if isinstance(v, (N.Node, list)):
                    self.visit(v)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
total = 0
for d, _, files in os.walk(os.path.join(ROOT, 'src')):
    for f in sorted(files):
        if f.endswith('.lua'):
            p = os.path.join(d, f)
            try:
                tree = ast.parse(open(p, encoding='utf-8').read())
            except Exception as e:
                print('PARSE FAIL', p, e); continue
            c = Checker(p)
            c.visit(tree)
            seen = set()
            for name, line in c.issues:
                if (name, line) in seen: continue
                seen.add((name, line))
                total += 1
                print(f'{os.path.relpath(p, ROOT)}:{line}: {name}')
print('issues:', total)
