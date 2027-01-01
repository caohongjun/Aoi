#ifndef AOI_RIG_H
#define AOI_RIG_H
#include <stddef.h>
#include <stdint.h>

// Own the aligned Cubism allocations together. All returned pointers are borrowed.
typedef struct AoiRig AoiRig;
typedef struct {
    const float *positions;
    const float *uv;
    const uint16_t *indices;
    int vertexCount, indexCount, texture, order;
    float opacity;
} AoiMesh;
AoiRig *aoiCreate(const void *bytes, size_t length);
void aoiDestroy(AoiRig *rig);
int aoiMeshCount(const AoiRig *rig);
AoiMesh aoiMesh(const AoiRig *rig, int index);
int aoiParameter(const AoiRig *rig, const char *name);
void aoiSet(AoiRig *rig, int index, float value);
void aoiUpdate(AoiRig *rig);
const char *aoiRuntime(void);
#endif
