// libFuzzer harness for gfx's asset importer, gfxSceneImport() (gfx_scene.cpp).
// One source, built once per input format: -DGFX_FUZZ_EXT=".glb" | ".gltf" | ".obj" | ".hdr" | ".exr" | ".dds" | ".png".
// gfxSceneImport() reads from a path and dispatches on the file extension, so each input is written to a
// scratch file with the target's extension, imported into a fresh scene, and removed again.
#include "gfx_scene.h"

#include <cstdlib>
#include <string>
#include <unistd.h>

#ifndef GFX_FUZZ_EXT
#error "define GFX_FUZZ_EXT to the asset extension this target imports, e.g. -DGFX_FUZZ_EXT=\\\".glb\\\""
#endif

static void QuietMessages(char const *, GfxVerbosity) {}

extern "C" int LLVMFuzzerInitialize(int *, char ***)
{
    gfxMessageSetCallback(QuietMessages);   // importer errors are logged to stdout; keep runs quiet
    return 0;
}

extern "C" int LLVMFuzzerTestOneInput(uint8_t const *data, size_t size)
{
    char const *tmp = getenv("TMPDIR");
    std::string path = std::string(tmp != nullptr && *tmp ? tmp : "/tmp") + "/gfxfuzzXXXXXX" GFX_FUZZ_EXT;
    int fd = mkstemps(&path[0], (int)sizeof(GFX_FUZZ_EXT) - 1);
    if(fd < 0) return 0;
    size_t written = 0;
    while(written < size)
    {
        ssize_t n = write(fd, data + written, size - written);
        if(n <= 0) break;
        written += (size_t)n;
    }
    close(fd);

    GfxScene scene = gfxCreateScene();
    gfxSceneImport(scene, path.c_str());   // error results are expected for malformed input
    gfxDestroyScene(scene);
    unlink(path.c_str());
    return 0;
}
