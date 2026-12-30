// Functional oracle for gfx's asset importer: imports the known files in mayhem/test-data/ and prints what the
// importer produced (counts, names, values). mayhem/test.sh diffs this output against mayhem/test-data/expected.txt.
#include "gfx_scene.h"

#include <cstdio>
#include <string>

static void Report(char const *label, GfxScene scene, GfxResult result)
{
    printf("%s: result=%d meshes=%u mesh_instances=%u materials=%u images=%u\n", label, (int)result,
           gfxSceneGetObjectCount<GfxMesh>(scene), gfxSceneGetObjectCount<GfxMeshInstance>(scene),
           gfxSceneGetObjectCount<GfxMaterial>(scene), gfxSceneGetObjectCount<GfxImage>(scene));
    GfxMesh const *meshes = gfxSceneGetObjects<GfxMesh>(scene);
    for(uint32_t i = 0; i < gfxSceneGetObjectCount<GfxMesh>(scene); ++i)
    {
        GfxMesh const &m = meshes[i];
        printf("  mesh %u: vertices=%zu indices=%zu bounds=(%g,%g,%g)-(%g,%g,%g)\n", i, m.vertices.size(), m.indices.size(),
               m.bounds_min.x, m.bounds_min.y, m.bounds_min.z, m.bounds_max.x, m.bounds_max.y, m.bounds_max.z);
    }
    GfxMaterial const *mats = gfxSceneGetObjects<GfxMaterial>(scene);
    for(uint32_t i = 0; i < gfxSceneGetObjectCount<GfxMaterial>(scene); ++i)
    {
        GfxMaterial const &m = mats[i];
        GfxMetadata const &md = gfxSceneGetObjectMetadata<GfxMaterial>(scene, gfxSceneGetObjectHandle<GfxMaterial>(scene, i));
        printf("  material %u: name='%s' albedo=(%g,%g,%g,%g) roughness=%g metallicity=%g\n", i, md.getObjectName(),
               m.albedo.x, m.albedo.y, m.albedo.z, m.albedo.w, m.roughness, m.metallicity);
    }
    GfxImage const *imgs = gfxSceneGetObjects<GfxImage>(scene);
    for(uint32_t i = 0; i < gfxSceneGetObjectCount<GfxImage>(scene); ++i)
        printf("  image %u: %ux%u channels=%u bytes_per_channel=%u data=%zu\n", i, imgs[i].width, imgs[i].height,
               imgs[i].channel_count, imgs[i].bytes_per_channel, imgs[i].data.size());
}

int main(int argc, char **argv)
{
    if(argc != 2) { fprintf(stderr, "usage: %s <test-data dir>\n", argv[0]); return 2; }
    gfxMessageSetCallback([](char const *, GfxVerbosity) {});
    std::string const dir = argv[1];
    for(char const *file : { "tri.obj", "tri.glb", "tri.gltf", "px.hdr", "missing.glb", "tri.xyz" })
    {
        GfxScene scene = gfxCreateScene();
        GfxResult const result = gfxSceneImport(scene, (dir + "/" + file).c_str());
        Report(file, scene, result);
        gfxDestroyScene(scene);
    }
    return 0;
}
