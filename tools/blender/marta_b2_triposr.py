"""Run the published TripoSR weights locally on Marta's private concept sheet."""

import argparse
import os
import sys
import time
from pathlib import Path
from types import ModuleType

from PIL import Image, ImageDraw, ImageFilter, ImageOps


# Silhouette traced on the large, strict portrait in the 1199 × 1312 sheet.
# These points select the existing pixels. Keep the sheet and output image private.
PORTRAIT = [
    (124, 91), (126, 67), (143, 52), (169, 44), (194, 40), (227, 24),
    (258, 22), (273, 14), (286, 19), (292, 32), (294, 47), (306, 54),
    (326, 47), (350, 44), (371, 51), (393, 63), (407, 78), (415, 91),
    (438, 96), (457, 107), (471, 126), (475, 141), (484, 145), (489, 161),
    (493, 183), (493, 213), (485, 237), (495, 252), (499, 264), (498, 278),
    (490, 293), (488, 312), (474, 337), (473, 351), (486, 362), (492, 377),
    (489, 398), (479, 413), (459, 439), (454, 458), (471, 488), (451, 465),
    (444, 448), (448, 424), (458, 405), (465, 385), (459, 367), (450, 353),
    (450, 332), (445, 321), (442, 346), (431, 371), (425, 393), (413, 412),
    (394, 426), (380, 431), (368, 453), (353, 466), (344, 482), (339, 502),
    (79, 502), (82, 485), (91, 475), (108, 467), (125, 468), (138, 451),
    (148, 425), (126, 434), (98, 441), (66, 436), (45, 422), (28, 408),
    (16, 385), (10, 365), (8, 340), (4, 318), (5, 290), (14, 262),
    (26, 239), (35, 215), (25, 206), (24, 185), (30, 160), (46, 143),
    (61, 120), (82, 106), (101, 98),
]


def prepare_portrait(concept, output, soften_paint):
    sheet = ImageOps.exif_transpose(Image.open(concept)).convert("RGB")
    if sheet.size != (1199, 1312):
        raise ValueError(f"Expected the 1199 × 1312 Marta concept sheet, got {sheet.size}")
    portrait = sheet.crop((0, 0, 506, 507))
    if soften_paint:
        # Suppress short paint strokes before inference. Keep the same source,
        # framing, silhouette and expression for the conditioning comparison.
        portrait = portrait.filter(ImageFilter.MedianFilter(7)).filter(
            ImageFilter.GaussianBlur(1.5)
        )
    portrait = portrait.convert("RGBA")
    mask = Image.new("L", portrait.size)
    ImageDraw.Draw(mask).polygon(PORTRAIT, fill=255)
    portrait.putalpha(mask.filter(ImageFilter.GaussianBlur(0.9)))
    portrait = portrait.crop(mask.getbbox())
    portrait.thumbnail((435, 435), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", (512, 512), (127, 127, 127))
    offset = tuple((512 - dimension) // 2 for dimension in portrait.size)
    canvas.paste(portrait, offset, portrait.getchannel("A"))
    output.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(output)


def generate(source, weights, image_path, output, resolution, threads):
    # Use local, pinned model files. The upstream tokenizer requests only the
    # DINO configuration through the hub; the trained weights are in model.ckpt.
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TORCH_FORCE_WEIGHTS_ONLY_LOAD"] = "1"
    sys.path.insert(0, str(source.resolve()))

    import torch
    from skimage.measure import marching_cubes

    def marching_cubes_cpu(field, threshold):
        vertices, faces, _, _ = marching_cubes(field.numpy(), level=threshold)
        # Match the axis order consumed by the upstream isosurface helper.
        return torch.from_numpy(vertices[:, ::-1].copy()), torch.from_numpy(faces.copy()).long()

    # Swap the optional CUDA surface kernel for CPU isosurface extraction.
    # Segmentation is already done by the explicit portrait mask.
    mcubes = ModuleType("torchmcubes")
    mcubes.marching_cubes = marching_cubes_cpu
    sys.modules["torchmcubes"] = mcubes
    sys.modules["rembg"] = ModuleType("rembg")

    from tsr.models.tokenizers import image as tokenizer
    from tsr.system import TSR
    from tsr.utils import to_gradio_3d_orientation

    dino_config = (weights / "dino_config.json").resolve()
    if not dino_config.is_file():
        raise FileNotFoundError(dino_config)
    tokenizer.hf_hub_download = lambda repo_id, filename: str(dino_config)
    torch.set_num_threads(threads)
    torch.set_num_interop_threads(1)
    start = time.perf_counter()
    model = TSR.from_pretrained(str(weights), config_name="config.yaml", weight_name="model.ckpt")
    model.eval()
    model.renderer.set_chunk_size(8192)
    print(f"Loaded weights in {time.perf_counter() - start:.1f} s.", flush=True)
    with Image.open(image_path) as input_image, torch.inference_mode():
        scene_codes = model([input_image.convert("RGB")], device="cpu")
        print(f"Encoded image in {time.perf_counter() - start:.1f} s (elapsed).", flush=True)
        mesh = model.extract_mesh(scene_codes, has_vertex_color=True, resolution=resolution)[0]
    if not len(mesh.faces):
        raise RuntimeError("The model returned an empty surface.")
    # Ensure a consistent exterior after changing the isosurface kernel.
    mesh.fix_normals(multibody=True)
    to_gradio_3d_orientation(mesh)
    output.parent.mkdir(parents=True, exist_ok=True)
    mesh.export(output)
    print(
        f"{len(mesh.vertices)} vertices, {len(mesh.faces)} triangles; "
        f"{time.perf_counter() - start:.1f} s total through export.",
        flush=True,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    prepare = commands.add_parser("prepare")
    prepare.add_argument("concept", type=Path)
    prepare.add_argument("conditioning_image", type=Path)
    prepare.add_argument("--soften-paint", action="store_true")
    infer = commands.add_parser("generate")
    infer.add_argument("source", type=Path)
    infer.add_argument("weights", type=Path)
    infer.add_argument("conditioning_image", type=Path)
    infer.add_argument("raw_glb", type=Path)
    infer.add_argument("--resolution", type=int, default=192)
    infer.add_argument("--threads", type=int, default=8)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare_portrait(args.concept, args.conditioning_image, args.soften_paint)
    else:
        generate(
            args.source, args.weights, args.conditioning_image, args.raw_glb,
            args.resolution, args.threads,
        )


if __name__ == "__main__":
    main()
