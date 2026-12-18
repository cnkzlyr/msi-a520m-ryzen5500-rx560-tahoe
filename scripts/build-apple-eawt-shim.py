#!/usr/bin/env python3
"""
Generates com.apple.eawt compatibility shim JAR for Havelsan UYAP Editor on JDK 14+ macOS.
Bridges legacy com.apple.eawt.Application.setOpenFileHandler(com.apple.eawt.OpenFilesHandler)
directly to JDK 14's real native Cocoa _AppEventHandler.openFilesDispatcher so Finder
double-click (odoc AppleEvent) opens .udf / .usf files natively instead of an empty document!
"""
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
    def imethodref(self, cls, name, desc):
        return self._add(11, struct.pack('>HH', self.cls(cls), self.nat(name, desc)))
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

# 1. com/apple/eawt/AppEvent
c_appevent = build_class('com/apple/eawt/AppEvent', methods=[(0x0001, '<init>', '()V', init_super('java/lang/Object'))])

# 2. com/apple/eawt/AppEvent$OpenFilesEvent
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

# 3. com/apple/eawt/OpenFilesHandler (interface)
c_ofh = build_class(
    'com/apple/eawt/OpenFilesHandler',
    access=0x0601,
    methods=[(0x0401, 'openFiles', '(Lcom/apple/eawt/AppEvent$OpenFilesEvent;)V', None)],
)

# 4. com/apple/eawt/Application$Bridge implements java/awt/desktop/OpenFilesHandler
def br_init(cp):
    mr = cp.methodref('java/lang/Object', '<init>', '()V')
    fr = cp.fieldref('com/apple/eawt/Application$Bridge', 'h', 'Lcom/apple/eawt/OpenFilesHandler;')
    return (2, 2, bytes([0x2A, 0xB7]) + struct.pack('>H', mr) + bytes([0x2A, 0x2B, 0xB5]) + struct.pack('>H', fr) + bytes([0xB1]))

def br_openFiles(cp):
    fr = cp.fieldref('com/apple/eawt/Application$Bridge', 'h', 'Lcom/apple/eawt/OpenFilesHandler;')
    cls_ofe = cp.cls('com/apple/eawt/AppEvent$OpenFilesEvent')
    m_getFiles = cp.methodref('java/awt/desktop/OpenFilesEvent', 'getFiles', '()Ljava/util/List;')
    m_ofe_init = cp.methodref('com/apple/eawt/AppEvent$OpenFilesEvent', '<init>', '(Ljava/util/List;)V')
    im_of = cp.imethodref('com/apple/eawt/OpenFilesHandler', 'openFiles', '(Lcom/apple/eawt/AppEvent$OpenFilesEvent;)V')
    bc = (
        bytes([0x2A, 0xB4]) + struct.pack('>H', fr) +
        bytes([0xBB]) + struct.pack('>H', cls_ofe) +
        bytes([0x59, 0x2B, 0xB6]) + struct.pack('>H', m_getFiles) +
        bytes([0xB7]) + struct.pack('>H', m_ofe_init) +
        bytes([0xB9]) + struct.pack('>H', im_of) + bytes([2, 0, 0xB1])
    )
    return (4, 2, bc)

c_bridge = build_class(
    'com/apple/eawt/Application$Bridge',
    interfaces=('java/awt/desktop/OpenFilesHandler',),
    fields=[(0x0012, 'h', 'Lcom/apple/eawt/OpenFilesHandler;')],
    methods=[
        (0x0001, '<init>', '(Lcom/apple/eawt/OpenFilesHandler;)V', br_init),
        (0x0001, 'openFiles', '(Ljava/awt/desktop/OpenFilesEvent;)V', br_openFiles),
    ],
)

# 5. com/apple/eawt/Application (wired to real nativeInitializeApplicationDelegate + _AppEventHandler)
def app_clinit(cp):
    # Toolkit.getDefaultToolkit(); nativeInitializeApplicationDelegate(); sApplication = new Application();
    m_tk = cp.methodref('java/awt/Toolkit', 'getDefaultToolkit', '()Ljava/awt/Toolkit;')
    m_nat = cp.methodref('com/apple/eawt/Application', 'nativeInitializeApplicationDelegate', '()V')
    cls_app = cp.cls('com/apple/eawt/Application')
    m_init = cp.methodref('com/apple/eawt/Application', '<init>', '()V')
    f_sa = cp.fieldref('com/apple/eawt/Application', 'sApplication', 'Lcom/apple/eawt/Application;')
    bc = (
        bytes([0xB8]) + struct.pack('>H', m_tk) + bytes([0x57]) +
        bytes([0xB8]) + struct.pack('>H', m_nat) +
        bytes([0xBB]) + struct.pack('>H', cls_app) +
        bytes([0x59, 0xB7]) + struct.pack('>H', m_init) +
        bytes([0xB3]) + struct.pack('>H', f_sa) +
        bytes([0xB1])
    )
    return (2, 0, bc)

def app_get(cp):
    f_sa = cp.fieldref('com/apple/eawt/Application', 'sApplication', 'Lcom/apple/eawt/Application;')
    return (1, 0, bytes([0xB2]) + struct.pack('>H', f_sa) + bytes([0xB0]))

def app_set_ofh_legacy(cp):
    # _AppEventHandler.getInstance().openFilesDispatcher.setHandler(new Application$Bridge(h));
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    f_disp = cp.fieldref('com/apple/eawt/_AppEventHandler', 'openFilesDispatcher', 'Lcom/apple/eawt/_AppEventHandler$_OpenFileDispatcher;')
    cls_br = cp.cls('com/apple/eawt/Application$Bridge')
    m_br_init = cp.methodref('com/apple/eawt/Application$Bridge', '<init>', '(Lcom/apple/eawt/OpenFilesHandler;)V')
    m_set = cp.methodref('com/apple/eawt/_AppEventHandler$_QueuingAppEventDispatcher', 'setHandler', '(Ljava/lang/Object;)V')
    bc = (
        bytes([0xB8]) + struct.pack('>H', m_eh) +
        bytes([0xB4]) + struct.pack('>H', f_disp) +
        bytes([0xBB]) + struct.pack('>H', cls_br) +
        bytes([0x59, 0x2B, 0xB7]) + struct.pack('>H', m_br_init) +
        bytes([0xB6]) + struct.pack('>H', m_set) +
        bytes([0xB1])
    )
    return (4, 2, bc)

def app_set_ofh_std(cp):
    # _AppEventHandler.getInstance().openFilesDispatcher.setHandler(h);
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    f_disp = cp.fieldref('com/apple/eawt/_AppEventHandler', 'openFilesDispatcher', 'Lcom/apple/eawt/_AppEventHandler$_OpenFileDispatcher;')
    m_set = cp.methodref('com/apple/eawt/_AppEventHandler$_QueuingAppEventDispatcher', 'setHandler', '(Ljava/lang/Object;)V')
    bc = (
        bytes([0xB8]) + struct.pack('>H', m_eh) +
        bytes([0xB4]) + struct.pack('>H', f_disp) +
        bytes([0x2B, 0xB6]) + struct.pack('>H', m_set) +
        bytes([0xB1])
    )
    return (2, 2, bc)

def app_set_quit(cp):
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    f_disp = cp.fieldref('com/apple/eawt/_AppEventHandler', 'quitDispatcher', 'Lcom/apple/eawt/_AppEventHandler$_QuitDispatcher;')
    m_set = cp.methodref('com/apple/eawt/_AppEventHandler$_AppEventDispatcher', 'setHandler', '(Ljava/lang/Object;)V')
    bc = bytes([0xB8]) + struct.pack('>H', m_eh) + bytes([0xB4]) + struct.pack('>H', f_disp) + bytes([0x2B, 0xB6]) + struct.pack('>H', m_set) + bytes([0xB1])
    return (2, 2, bc)

def app_set_about(cp):
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    f_disp = cp.fieldref('com/apple/eawt/_AppEventHandler', 'aboutDispatcher', 'Lcom/apple/eawt/_AppEventHandler$_AboutDispatcher;')
    m_set = cp.methodref('com/apple/eawt/_AppEventHandler$_AppEventDispatcher', 'setHandler', '(Ljava/lang/Object;)V')
    bc = bytes([0xB8]) + struct.pack('>H', m_eh) + bytes([0xB4]) + struct.pack('>H', f_disp) + bytes([0x2B, 0xB6]) + struct.pack('>H', m_set) + bytes([0xB1])
    return (2, 2, bc)

def app_set_prefs(cp):
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    f_disp = cp.fieldref('com/apple/eawt/_AppEventHandler', 'preferencesDispatcher', 'Lcom/apple/eawt/_AppEventHandler$_PreferencesDispatcher;')
    m_set = cp.methodref('com/apple/eawt/_AppEventHandler$_AppEventDispatcher', 'setHandler', '(Ljava/lang/Object;)V')
    bc = bytes([0xB8]) + struct.pack('>H', m_eh) + bytes([0xB4]) + struct.pack('>H', f_disp) + bytes([0x2B, 0xB6]) + struct.pack('>H', m_set) + bytes([0xB1])
    return (2, 2, bc)

def app_add_listener(cp):
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    m_add = cp.methodref('com/apple/eawt/_AppEventHandler', 'addListener', '(Ljava/awt/desktop/SystemEventListener;)V')
    bc = bytes([0xB8]) + struct.pack('>H', m_eh) + bytes([0x2B, 0xB6]) + struct.pack('>H', m_add) + bytes([0xB1])
    return (2, 2, bc)

def app_rm_listener(cp):
    m_eh = cp.methodref('com/apple/eawt/_AppEventHandler', 'getInstance', '()Lcom/apple/eawt/_AppEventHandler;')
    m_rm = cp.methodref('com/apple/eawt/_AppEventHandler', 'removeListener', '(Ljava/awt/desktop/SystemEventListener;)V')
    bc = bytes([0xB8]) + struct.pack('>H', m_eh) + bytes([0x2B, 0xB6]) + struct.pack('>H', m_rm) + bytes([0xB1])
    return (2, 2, bc)

c_app = build_class(
    'com/apple/eawt/Application',
    fields=[(0x0008, 'sApplication', 'Lcom/apple/eawt/Application;')],
    methods=[
        (0x0008, '<clinit>', '()V', app_clinit),
        (0x0001, '<init>', '()V', init_super('java/lang/Object')),
        (0x010A, 'nativeInitializeApplicationDelegate', '()V', None), # private static native
        (0x0009, 'getApplication', '()Lcom/apple/eawt/Application;', app_get),
        (0x0001, 'setOpenFileHandler', '(Lcom/apple/eawt/OpenFilesHandler;)V', app_set_ofh_legacy),
        (0x0001, 'setOpenFileHandler', '(Ljava/awt/desktop/OpenFilesHandler;)V', app_set_ofh_std),
        (0x0001, 'setAboutHandler', '(Ljava/awt/desktop/AboutHandler;)V', app_set_about),
        (0x0001, 'setPreferencesHandler', '(Ljava/awt/desktop/PreferencesHandler;)V', app_set_prefs),
        (0x0001, 'setQuitHandler', '(Ljava/awt/desktop/QuitHandler;)V', app_set_quit),
        (0x0001, 'addAppEventListener', '(Ljava/awt/desktop/SystemEventListener;)V', app_add_listener),
        (0x0001, 'removeAppEventListener', '(Ljava/awt/desktop/SystemEventListener;)V', app_rm_listener),
        (0x0001, 'setDockIconImage', '(Ljava/awt/Image;)V', noop_void(2)),
        (0x0001, 'getDockIconImage', '()Ljava/awt/Image;', null_ret(1)),
        (0x0001, 'setDockIconBadge', '(Ljava/lang/String;)V', noop_void(2)),
        (0x0001, 'setDefaultMenuBar', '(Ljavax/swing/JMenuBar;)V', noop_void(2)),
    ],
)

targets = sys.argv[1:] or ['apple-eawt-shim.jar']
for dest in targets:
    with zipfile.ZipFile(dest, 'w') as z:
        z.writestr('com/apple/eawt/AppEvent.class', c_appevent)
        z.writestr('com/apple/eawt/AppEvent$OpenFilesEvent.class', c_ofe)
        z.writestr('com/apple/eawt/OpenFilesHandler.class', c_ofh)
        z.writestr('com/apple/eawt/Application$Bridge.class', c_bridge)
        z.writestr('com/apple/eawt/Application.class', c_app)
    print(f"OK: {dest}")
