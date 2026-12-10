# Marta B3 — accepted face identity / Meshy Matriarch's Resolve

**Decision date:** 2026-12-10. **Author decision:** [APPROVED — VISUAL IDENTITY ONLY].

The user reviewed front, three-quarter/profiles, rear photographs/renders of the **second Meshy test** and explicitly accepted this bust as Marta's likeness and hairstyle for future 3D character production. It replaces B1/B2 as the *artistic identity reference*, not as the engine asset. Existing PR #9 (procedural sculpt) and PR #10 (TripoSR/Shap-E) remain separate technical experiments.

## Exact master input to preserve

- Uploaded original archive filename: `Meshy_AI_Matriarch_s_Resolve_20261210_texture_fbx.zip`
- Archive size: **231864024 bytes**.
- Archive SHA-256: `4be35460cfe867df312f072d6d46ba42156dc36b9b153de77df30cf61c90bb47`
- Embedded FBX: `Meshy_AI_Matriarch_s_Resolve_20261210_texture.fbx` (218415036 bytes).
- FBX SHA-256: `23e1a840292738ad50884239c310bd0be0b4c6c0b168e5cdf427ffd803f16c61`
- PBR sidecar textures (same base stem): color, metallic, normal, roughness.
- Provenance: user-provided Meshy paid-subscription output; audit actual licensing/rights on publication.

**Important: this PR only records the decision and hashes. The FBX/textures have NOT yet been uploaded to GitHub.** The original ZIP was supplied in the conversation and must be placed in safe durable asset storage separately. Do not check this 218 MB FBX into normal Git (100 MB file limit). Use Git LFS with an appropriate quota / remote asset storage and verify the checksum after transfer; do not publish private concept art casually. Link the archived file's location and sha when done. Do not claim archive complete before storage is verified.

## Acceptance scope

- Approved: character identity, mature face, strong profile, gray-brown braided bun, restrained expression, scarf, collar, upper costume.
- Not yet approved/validated: topology, separated eyes/hair, face rig, animatability, materials after Godot import, full body, final painting style, use in Study3D.
- Nonnegotiable: the immutable B3 master is kept alongside any working Blender copies, without overwriting the original FBX.

## Next milestone

**B4 full body**: use the B3 bust as identity reference; generate full-length A-pose with multi-view front/left/back/right and costume matching Visual Style Bible. Accept the body and the face independently; if Meshy recreates a different face on the full-length model, retain the B3 head and evaluate Blender assembly/retopology only after B4 body QA. Do not treat regenerated face as automatically canonical.

Associated brief: [B4_FULLBODY_MESHY_BRIEF.md](B4_FULLBODY_MESHY_BRIEF.md).
