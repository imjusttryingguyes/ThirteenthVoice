# Marta B4 — full-body Meshy 7.5 experiment

**Status:** [WORKING EXPERIMENT — NOT YET APPROVED], 2026-12-10.

## Input

Generate a full-body character in **Image to 3D / Meshy 7.5 / Multi-view**, from four individually cropped, mutually consistent images with **the same full-body proportions and A-pose**. Front as primary, the other slots Left, Back and Right. These images have been prepared in the conversation as `Marta_B4_FullBody_Meshy_v01.zip` and handed to the user **outside the repository**. The package has a `README_RU.md`, `B4_MESHY_TZ_RU.md` and an `01_UPLOAD_TO_MESHY/` folder. It must be copied into the actual Codex art workspace manually as needed; do not falsely assume it exists in this repository.

**Do not upload the full character sheet as one Multi-view input**, and do not mix a B3 bust-only shot with a B4 full-length shot in one Multi-view set. Remove the backdrop consistently across the views if Meshy offers it. The generated image series is only a working interpretation of the approved B3 identity, not an exact geometrical transfer.

## Requirements

A mature stern housekeeper from the Varen household. Her face/hairstyle must match [B3_APPROVED_MESHY_BUST.md](B3_APPROVED_MESHY_BUST.md). Gray-brown complex braided bun, silver framing locks, heavy-lidded watchful eyes, narrow lips, strong jaw/cheekbones; dark layered plum gown, cream ruffled collar/cuffs, burgundy scarf, worn patched cream linen apron with front straps and rear crossing, rugged brown ankle boots. Full body visible from hair to soles, slight A-pose and arms separated from skirt. No weapons, armor, pedestal or background as mesh; metal keys can be authored separately after the costume.

First pass: **High Detail + Multi-view + Standard geometry**, texture optional/off for structural evaluation, A-Pose if offered. For final visual candidate, consider textured and/or Ultra 2K after passing the clay/structural review. Multi-view and Smart Topology are mutually exclusive in Meshy; optimize after generation, not simultaneously. Verify current Meshy UI and credit cost before calling.

## Review gate

Produce front, both 3/4, both 90° profiles, back, close-up face, untextured/clay, and an approximate game isometric view. Verify detached hands, wrists, arms, two boot soles, clean apron/straps, practical anatomy, skirt layering, silhouette from rear, no fused limbs or torn geometry.

Assess **head and body separately**. B3 *visual* approval does not automatically extend to B4 face. If B4 body is good but its face is different, propose a Blender head replacement/assembly plan (neck join, proportions, retopology, UV/material transfer, skinning), but **do not overwrite B3 or automatically claim rig readiness**.

Keep B4 in its own experimental directory and PR. Preserve original Meshy archive+maps, model/version/options/credits, editable `.blend`, `.glb`, provenance, screenshots and QA report once generated. Do not replace the game model in `main` before author accepts the full character.
