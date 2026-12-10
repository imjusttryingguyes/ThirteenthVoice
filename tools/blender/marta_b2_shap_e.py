"""Run a second local image-to-mesh method using the released Shap-E model."""

import argparse
import os
import time
from pathlib import Path

import torch
import trimesh
from PIL import Image
from skimage.measure import marching_cubes


class CpuIsosurface(torch.nn.Module):
    """Extract the decoder's predicted signed distance field on CPU."""

    def forward(self, field, minimum, size):
        from diffusers.pipelines.shap_e.renderer import MeshDecoderOutput

        vertices, faces, _, _ = marching_cubes(field.float().cpu().numpy(), level=0.0)
        scale = size / (torch.tensor(field.shape, dtype=torch.float32) - 1)
        return MeshDecoderOutput(
            verts=torch.from_numpy(vertices.copy()) * scale + minimum,
            faces=torch.from_numpy(faces.copy()).long(),
            vertex_channels=None,
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("weights", type=Path)
    parser.add_argument("conditioning_image", type=Path)
    parser.add_argument("raw_glb", type=Path)
    parser.add_argument("--steps", type=int, default=16)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--threads", type=int, default=8)
    args = parser.parse_args()

    os.environ["HF_HUB_OFFLINE"] = "1"
    from diffusers import HeunDiscreteScheduler, PriorTransformer, ShapEImg2ImgPipeline
    from diffusers.pipelines.shap_e.renderer import ShapERenderer
    from transformers import CLIPImageProcessor, CLIPVisionModel

    torch.set_num_threads(args.threads)
    torch.set_num_interop_threads(1)
    start = time.perf_counter()
    options = dict(variant="fp16", use_safetensors=True, local_files_only=True)
    pipe = ShapEImg2ImgPipeline(
        prior=PriorTransformer.from_pretrained(
            args.weights / "prior", torch_dtype=torch.float32, **options
        ),
        image_encoder=CLIPVisionModel.from_pretrained(
            args.weights / "image_encoder", dtype=torch.float32, **options
        ),
        image_processor=CLIPImageProcessor.from_pretrained(
            args.weights / "image_processor", local_files_only=True
        ),
        scheduler=HeunDiscreteScheduler.from_pretrained(
            args.weights / "scheduler", local_files_only=True
        ),
        shap_e_renderer=ShapERenderer.from_pretrained(
            args.weights / "renderer", torch_dtype=torch.float32, **options
        ),
    )
    # The FP16 release does not include the old renderer's case-table buffers.
    # Extract the learned SDF with the CPU marching-cubes kernel instead.
    pipe.shap_e_renderer.mesh_decoder = CpuIsosurface()
    print(f"Loaded Shap-E weights in {time.perf_counter() - start:.1f} s.", flush=True)
    with Image.open(args.conditioning_image) as source, torch.inference_mode():
        result = pipe(
            source.convert("RGB"),
            num_inference_steps=args.steps,
            guidance_scale=4.0,
            generator=torch.Generator("cpu").manual_seed(args.seed),
            output_type="mesh",
        ).images[0]

    colors = torch.stack([result.vertex_channels[c] for c in ("R", "G", "B")], dim=-1)
    mesh = trimesh.Trimesh(
        vertices=result.verts.cpu().numpy(),
        faces=result.faces.cpu().numpy(),
        vertex_colors=colors.cpu().numpy(),
    )
    if not len(mesh.faces):
        raise RuntimeError("Shap-E returned an empty surface.")
    mesh.fix_normals(multibody=True)
    # Shap-E's mesh is Z-up. The GLB coordinate convention is Y-up.
    mesh.apply_transform(trimesh.transformations.rotation_matrix(-torch.pi / 2, (1, 0, 0)))
    args.raw_glb.parent.mkdir(parents=True, exist_ok=True)
    mesh.export(args.raw_glb)
    print(
        f"{len(mesh.vertices)} vertices, {len(mesh.faces)} triangles; "
        f"{time.perf_counter() - start:.1f} s total through export.",
        flush=True,
    )


if __name__ == "__main__":
    main()
