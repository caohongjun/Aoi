#include "AoiRig.h"
#include <stdlib.h>
#include <string.h>
#ifdef AOI_CUBISM
#include <Live2DCubismCore.h>
#else
#define PURISM_CORE_IMPLEMENTATION
#include "../ThirdParty/Purism/PurismCoreBundle.h"
#endif

struct AoiRig {
    void *mocBytes, *modelBytes;
    csmModel *model;
};

const char *aoiRuntime(void) {
#ifdef AOI_CUBISM
    return "Live2D Cubism Core";
#else
    return "Purism Core";
#endif
}

void aoiDestroy(AoiRig *rig) {
    if (!rig) return;
    free(rig->modelBytes);
    free(rig->mocBytes);
    free(rig);
}

AoiRig *aoiCreate(const void *bytes, size_t length) {
    if (!bytes || length < 2048 || length > UINT32_MAX || memcmp(bytes, "MOC3", 4)) return NULL;
    AoiRig *r = calloc(1, sizeof(*r));
    if (!r) return NULL;
    if (posix_memalign(&r->mocBytes, 64, length)) goto fail;
    memcpy(r->mocBytes, bytes, length);
    if (!csmHasMocConsistency(r->mocBytes, (unsigned)length)) goto fail;
    csmMoc *moc = csmReviveMocInPlace(r->mocBytes, (unsigned)length);
    if (!moc) goto fail;
    unsigned size = csmGetSizeofModel(moc);
    if (!size || posix_memalign(&r->modelBytes, 64, size)) goto fail;
    r->model = csmInitializeModelInPlace(moc, r->modelBytes, size);
    if (!r->model) goto fail;
    aoiUpdate(r);
    return r;
fail:
    aoiDestroy(r);
    return NULL;
}

int aoiParameter(const AoiRig *r, const char *name) {
    const char **ids = csmGetParameterIds(r->model);
    for (int i=0; i<csmGetParameterCount(r->model); ++i)
        if (!strcmp(ids[i], name)) return i;
    return -1;
}

void aoiSet(AoiRig *r, int i, float value) {
    if (i < 0 || i >= csmGetParameterCount(r->model)) return;
    float lo = csmGetParameterMinimumValues(r->model)[i];
    float hi = csmGetParameterMaximumValues(r->model)[i];
    csmGetParameterValues(r->model)[i] = value < lo ? lo : (value > hi ? hi : value);
}

void aoiUpdate(AoiRig *r) {
    csmResetDrawableDynamicFlags(r->model);
    csmUpdateModel(r->model);
}

int aoiMeshCount(const AoiRig *r) { return csmGetDrawableCount(r->model); }

AoiMesh aoiMesh(const AoiRig *r, int i) {
    if (i < 0 || i >= aoiMeshCount(r)) return (AoiMesh){0};
    const csmModel *m = r->model;
    return (AoiMesh){
        .positions = (const float *)csmGetDrawableVertexPositions(m)[i],
        .uv = (const float *)csmGetDrawableVertexUvs(m)[i],
        .indices = csmGetDrawableIndices(m)[i],
        .vertexCount = csmGetDrawableVertexCounts(m)[i],
        .indexCount = csmGetDrawableIndexCounts(m)[i],
        .texture = csmGetDrawableTextureIndices(m)[i],
        .order = csmGetDrawableDrawOrders(m)[i],
        .opacity = csmGetDrawableOpacities(m)[i]
    };
}
