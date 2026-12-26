import ctypes as c
from pathlib import Path

import moderngl as gl


try:
    api = c.CDLL("libGL.so.1")
    egl = c.CDLL("libEGL.so.1")
except OSError as error:
    raise SystemExit(f"OpenGL 4.3 and EGL are required: {error}")

egl.eglGetProcAddress.restype = c.c_void_p
egl.eglCreateContext.restype = c.c_void_p


def extension(name, result, *args):
    addr = egl.eglGetProcAddress(name)
    if not addr:
        raise RuntimeError(f"OpenGL 4.3 requires EGL support for {name.decode()}")
    return c.CFUNCTYPE(result, *args)(addr)


def devices():
    query = extension(b"eglQueryDevicesEXT", c.c_uint, c.c_int, c.c_void_p, c.c_void_p)
    string = extension(b"eglQueryDeviceStringEXT", c.c_char_p, c.c_void_p, c.c_int)
    count = c.c_int()
    if not query(0, None, c.byref(count)):
        raise RuntimeError("Cannot list GPUs for OpenGL 4.3. Check your EGL driver.")
    handles = (c.c_void_p * count.value)()
    if not count.value or not query(count, handles, c.byref(count)):
        raise RuntimeError(
            "No EGL devices. Check your OpenGL 4.3 driver and GPU access."
        )
    for handle in handles[: count.value]:
        extensions = (string(handle, 0x3055) or b"").split()
        if b"EGL_MESA_device_software" in extensions:
            continue
        node = (
            string(handle, 0x3377)
            if b"EGL_EXT_device_drm_render_node" in extensions
            else None
        )
        yield handle, Path(node.decode()) if node else None


class Context:
    def __init__(self, device):
        display = extension(
            b"eglGetPlatformDisplayEXT", c.c_void_p, c.c_uint, c.c_void_p, c.c_void_p
        )
        self.display = d = c.c_void_p(display(0x313F, device, None))
        if not d or not egl.eglInitialize(d, None, None) or not egl.eglBindAPI(0x30A2):
            raise RuntimeError("cannot initialize EGL for OpenGL")
        config = c.c_void_p()
        attrs = (c.c_int * 5)(0x3033, 1, 0x3040, 8, 0x3038)
        if (
            not egl.eglChooseConfig(d, attrs, c.byref(config), 1, c.byref(c.c_int()))
            or not config
        ):
            raise RuntimeError("no OpenGL configuration")
        attrs = (c.c_int * 11)(
            0x3098, 4, 0x30FB, 3, 0x30FD, 1, 0x30FC, 4, 0x31BD, 0x31BF, 0x3038
        )
        self.handle = c.c_void_p(egl.eglCreateContext(d, config, None, attrs))
        if not self.handle or not egl.eglMakeCurrent(d, None, None, self.handle):
            raise RuntimeError("cannot create a robust OpenGL 4.3 context")
        flags = c.c_int()
        api.glGetIntegerv(0x821E, c.byref(flags))
        if not flags.value & 4:
            self.release()
            raise RuntimeError("driver lacks robust GL access")
        api.glDisable(0x809D)
        api.glDisable(0x8DB9)

    def load_opengl_function(self, name):
        return egl.eglGetProcAddress(name.encode()) or 0

    def release(self):
        egl.eglMakeCurrent(self.display, None, None, None)
        egl.eglDestroyContext(self.display, self.handle)


def device(requested):
    errors = []
    for handle, node in devices():
        if requested and requested.resolve() != node:
            continue
        try:
            ctx = gl.create_standalone_context(require=430, context=Context(handle))
            return ctx, node
        except (RuntimeError, ValueError, gl.Error) as error:
            errors.append(f"{node or 'EGL device'}: {error}")
    where = f" on {requested}" if requested else ""
    reason = "; ".join(errors) or "no matching EGL device"
    raise RuntimeError(
        f"No usable OpenGL 4.3 GPU{where}: {reason}. Check drivers and render node access."
    )


def check_context(loc):
    if api.glGetGraphicsResetStatus():
        raise RuntimeError(f"{loc}: GPU reset, stopped rendering")
