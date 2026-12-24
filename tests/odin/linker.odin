package linker

import "base:runtime"

import sd "../.."

@(export, link_name = "odin_main")
main :: proc "c" (argc: i32, argv: [^]cstring) -> i32 {
    sd.init(argc, argv)
    defer sd.deinit()
    context = runtime.default_context()

    assert(sd.got.result.success != 0)
    assert(sd.got.fns.dlopen != nil)
    assert(sd.got.fns.dlsym != nil)
    assert(sd.got.fns.dlclose != nil)
    assert(sd.got.fns.dlerror != nil)

    libc := sd.got.fns.dlopen("libc.so.6", sd.RTLD_NOW)
    assert(libc != nil)
    assert(sd.got.fns.dlsym(libc, "printf") != nil)

    assert(sd.got.fns.dlsym(libc, "blah") == nil)
    error := sd.got.fns.dlerror()
    assert(error != nil && len(error) != 0)
    assert(sd.got.fns.dlerror() == nil)

    assert(sd.got.fns.dlopen("blah.so", sd.RTLD_NOW) == nil)
    assert(sd.got.fns.dlerror() != nil)

    return 0
}
