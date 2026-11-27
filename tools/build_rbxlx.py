#!/usr/bin/env python3
"""Сборка места Roblox (.rbxlx) из папки src без Rojo.

Структура (как в default.project.json):
  src/shared  -> ReplicatedStorage.Shared
  src/server  -> ServerScriptService.Server
  src/client  -> StarterPlayer.StarterPlayerScripts.Client
*.server.lua -> Script, *.client.lua -> LocalScript, *.lua -> ModuleScript

Использование: python3 tools/build_rbxlx.py [выходной_файл]
"""
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_ref = [0]


def ref():
    _ref[0] += 1
    return 'RBX%08X' % _ref[0]


def cdata(text):
    return '<![CDATA[' + text.replace(']]>', ']]]]><![CDATA[>') + ']]>'


def item(cls, name, props='', children=''):
    return ('<Item class="%s" referent="%s"><Properties><string name="Name">%s</string>%s</Properties>%s</Item>'
            % (cls, ref(), escape(name), props, children))


def script_item(path):
    fname = os.path.basename(path)
    if fname.endswith('.server.lua'):
        cls, name = 'Script', fname[:-len('.server.lua')]
    elif fname.endswith('.client.lua'):
        cls, name = 'LocalScript', fname[:-len('.client.lua')]
    else:
        cls, name = 'ModuleScript', fname[:-len('.lua')]
    with open(path, encoding='utf-8') as f:
        src = f.read()
    props = '<ProtectedString name="Source">%s</ProtectedString>' % cdata(src)
    if cls != 'ModuleScript':
        props += '<bool name="Disabled">false</bool>'
    return item(cls, name, props)


def folder(path, name):
    children = []
    for entry in sorted(os.listdir(path)):
        full = os.path.join(path, entry)
        if os.path.isdir(full):
            children.append(folder(full, entry))
        elif entry.endswith('.lua'):
            children.append(script_item(full))
    return item('Folder', name, '', ''.join(children))


def build(out):
    src = os.path.join(ROOT, 'src')
    shared = folder(os.path.join(src, 'shared'), 'Shared')
    server = folder(os.path.join(src, 'server'), 'Server')
    client = folder(os.path.join(src, 'client'), 'Client')
    lighting_props = ('<Color3 name="Ambient"><R>0.5</R><G>0.5</G><B>0.5</B></Color3>'
                      '<float name="Brightness">2</float>')
    parts = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
        item('Workspace', 'Workspace'),
        item('Lighting', 'Lighting', lighting_props),
        item('Players', 'Players', '<bool name="CharacterAutoLoads">false</bool>'),
        item('ReplicatedStorage', 'ReplicatedStorage', '', shared),
        item('ServerScriptService', 'ServerScriptService', '', server),
        item('StarterPlayer', 'StarterPlayer', '',
             item('StarterPlayerScripts', 'StarterPlayerScripts', '', client)),
        item('StarterGui', 'StarterGui'),
        '</roblox>',
    ]
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, 'w', encoding='utf-8') as f:
        f.write('\n'.join(parts))
    return out


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'build', 'CsManager.rbxlx')
    path = build(out)
    print('Собрано:', path, '(%d КБ)' % (os.path.getsize(path) // 1024))
