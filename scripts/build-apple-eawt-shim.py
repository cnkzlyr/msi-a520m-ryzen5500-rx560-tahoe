#!/usr/bin/env python3
"""Generates com.apple.eawt compatibility shim JAR for Havelsan UYAP Editor on JDK 14+ macOS."""
import struct, sys, zipfile

class CP:
    def __init__(self):
        self.entries, self.cache = [], {}
    def _add(self, tag, payload):
        key = (tag, payload)
        if key in self.cache:
            return self.cache[key]
        self.entries.append(bytes([tag]) + payload)
        idx = len(self.entries)
        self.cache[key] = idx
        return idx
    def utf8(self, s):
        b = s.encode('utf-8')
        return self._add(1, struct.pack('>H', len(b)) + b)
    def cls(self, name):
        return self._add(7, struct.pack('>H', self.utf8(name)))
    def nat(self, name, desc):
        return self._add(12, struct.pack('>HH', self.utf8(name), self.utf8(desc)))
    def fieldref(self, cls, name, desc):
        return self._add(9, struct.pack('>HH', self.cls(cls), self.nat(name, desc)))
    def methodref(self, cls, name, desc):
        return self._add(10, struct.pack('>HH', self.cls(cls), self.nat(name, desc)))
    def encode(self):
        return struct.pack('>H', len(self.entries) + 1) + b''.join(self.entries)

def build_class(name, super_name='java/lang/Object', interfaces=(), access=0x0021, fields=(), methods=()):
    cp = CP()
    this_idx, super_idx = cp.cls(name), cp.cls(super_name)
    iface_idxs = [cp.cls(i) for i in interfaces]
    code_utf8 = cp.utf8('Code')
    f_bytes = bytearray()
    for facc, fname, fdesc in fields:
        f_bytes += struct.pack('>HHHH', facc, cp.utf8(fname), cp.utf8(fdesc), 0)
    m_bytes = bytearray()
    for macc, mname, mdesc, code_fn in methods:
        n_idx, d_idx = cp.utf8(mname), cp.utf8(mdesc)
        if code_fn is None:
            m_bytes += struct.pack('>HHHH', macc, n_idx, d_idx, 0)
        else:
            max_stack, max_locals, bc = code_fn(cp)
            code_attr = struct.pack('>HHI', max_stack, max_locals, len(bc)) + bc + struct.pack('>HH', 0, 0)
            m_bytes += struct.pack('>HHHHHI', macc, n_idx, d_idx, 1, code_utf8, len(code_attr)) + code_attr
    out = bytearray(struct.pack('>IHH', 0xCAFEBABE, 0, 52))
    out += cp.encode()
    out += struct.pack('>HHHH', access, this_idx, super_idx, len(iface_idxs))
    for i in iface_idxs:
        out += struct.pack('>H', i)
    out += struct.pack('>H', len(fields)) + f_bytes
    out += struct.pack('>H', len(methods)) + m_bytes
    out += struct.pack('>H', 0)
    return bytes(out)

def init_super(super_name):
    def fn(cp):
        mr = cp.methodref(super_name, '<init>', '()V')
        return (1, 1, bytes([0x2A, 0xB7]) + struct.pack('>H', mr) + bytes([0xB1]))
    return fn

noop_void = lambda n: (lambda cp: (0, n, bytes([0xB1])))
null_ret = lambda n: (lambda cp: (1, n, bytes([0x01, 0xB0])))

c_appevent = build_class('com/apple/eawt/AppEvent', methods=[(0x0001, '<init>', '()V', init_super('java/lang/Object'))])

def ofe_init(cp):
    mr = cp.methodref('com/apple/eawt/AppEvent', '<init>', '()V')
    fr = cp.fieldref('com/apple/eawt/AppEvent$OpenFilesEvent', 'files', 'Ljava/util/List;')
    return (2, 2, bytes([0x2A, 0xB7]) + struct.pack('>H', mr) + bytes([0x2A, 0x2B, 0xB5]) + struct.pack('>H', fr) + bytes([0xB1]))

def ofe_getFiles(cp):
    fr = cp.fieldref('com/apple/eawt/AppEvent$OpenFilesEvent', 'files', 'Ljava/util/List;')
    return (1, 1, bytes([0x2A, 0xB4]) + struct.pack('>H', fr) + bytes([0xB0]))

c_ofe = build_class(
    'com/apple/eawt/AppEvent$OpenFilesEvent',
    super_name='com/apple/eawt/AppEvent',
    fields=[(0x0012, 'files', 'Ljava/util/List;')],
    methods=[
        (0x0001, '<init>', '(Ljava/util/List;)V', ofe_init),
        (0x0001, 'getFiles', '()Ljava/util/List;', ofe_getFiles),
    ],
)
c_ofh = build_class('com/apple/eawt/OpenFilesHandler', access=0x0601, methods=[(0x0401, 'openFiles', '(Lcom/apple/eawt/AppEvent$OpenFilesEvent;)V', None)])

def app_get(cp):
    cls_app = cp.cls('com/apple/eawt/Application')
    m_init = cp.methodref('com/apple/eawt/Application', '<init>', '()V')
    return (2, 0, bytes([0xBB]) + struct.pack('>H', cls_app) + bytes([0x59, 0xB7]) + struct.pack('>H', m_init) + bytes([0xB0]))

c_app = build_class(
    'com/apple/eawt/Application',
    methods=[
        (0x0001, '<init>', '()V', init_super('java/lang/Object')),
        (0x0009, 'getApplication', '()Lcom/apple/eawt/Application;', app_get),
        (0x0001, 'setOpenFileHandler', '(Lcom/apple/eawt/OpenFilesHandler;)V', noop_void(2)),
        (0x0001, 'setOpenFileHandler', '(Ljava/awt/desktop/OpenFilesHandler;)V', noop_void(2)),
        (0x0001, 'setDockIconImage', '(Ljava/awt/Image;)V', noop_void(2)),
        (0x0001, 'getDockIconImage', '()Ljava/awt/Image;', null_ret(1)),
        (0x0001, 'setDockIconBadge', '(Ljava/lang/String;)V', noop_void(2)),
        (0x0001, 'setAboutHandler', '(Ljava/awt/desktop/AboutHandler;)V', noop_void(2)),
        (0x0001, 'setPreferencesHandler', '(Ljava/awt/desktop/PreferencesHandler;)V', noop_void(2)),
        (0x0001, 'setQuitHandler', '(Ljava/awt/desktop/QuitHandler;)V', noop_void(2)),
        (0x0001, 'setDefaultMenuBar', '(Ljavax/swing/JMenuBar;)V', noop_void(2)),
    ],
)

targets = sys.argv[1:] or ['apple-eawt-shim.jar']
for dest in targets:
    with zipfile.ZipFile(dest, 'w') as z:
        z.writestr('com/apple/eawt/AppEvent.class', c_appevent)
        z.writestr('com/apple/eawt/AppEvent$OpenFilesEvent.class', c_ofe)
        z.writestr('com/apple/eawt/OpenFilesHandler.class', c_ofh)
        z.writestr('com/apple/eawt/Application.class', c_app)
    print(f"OK: {dest}")
