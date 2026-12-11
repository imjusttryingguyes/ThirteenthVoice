#!/usr/bin/env python3
"""Reproducible Mask -> PNG/WebP exports. Does not modify the artwork or mask.

Run from the repository root: python scripts/art/export_character.py --character heir
Requires Pillow, numpy and OpenCV; see scripts/art/requirements.txt.
"""
import argparse, json, hashlib
from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[2]
CANON=ROOT/'docs/art/characters'
SETS={'heir':('Meshy_AI_ChancellorSonCoolPalette.webp','heir'),
      'marta':('Meshy_AI_HousekeeperMartaConcept.webp','marta')}

def composite(sprite, background):
    layer=Image.new('RGBA', sprite.size, background)
    layer.alpha_composite(sprite)
    return layer.convert('RGB')

def run(character):
    original_name, output_name = SETS[character]
    base=CANON/character
    raw=Image.open(base/'source'/original_name).convert('RGB')
    config=json.loads((base/'crop'/'transform.json').read_text('utf8'))
    width,height=config['output_size']
    a=config['source_scale'];dx,dy=config['source_offset']
    src=np.array(raw)
    # inverse-map: each output pixel samples exactly the source sheet in the original color space.
    mat=np.array([[a,0,dx],[0,a,dy]],dtype=np.float32)
    crop=cv2.warpAffine(src,mat,(width,height),flags=cv2.INTER_CUBIC|cv2.WARP_INVERSE_MAP,
        borderMode=cv2.BORDER_REPLICATE)
    Image.fromarray(crop,'RGB').save(base/'crop'/'fullfigure_rgb.png',optimize=True)
    mask=Image.open(base/'masks'/'mask_v002.png').convert('L')
    if mask.size!=(width,height):
        raise ValueError(f'{character} mask {mask.size} != crop {(width,height)}')
    alpha=np.array(mask,dtype=np.uint8)
    # Keep the exact final mask and source RGB, never key beige color out of costume/skin.
    out=np.dstack((crop,alpha))
    # Pixel colors come strictly from the original concept sheet.
    # This export does not try to guess a matte from RGB hues: the editable
    # mask is the source of truth. If beige persists, edit mask_v002.png.
    sprite=Image.fromarray(out,'RGBA')
    (base/'exports').mkdir(parents=True,exist_ok=True)
    sprite.save(base/'exports'/f'{output_name}.png',optimize=True)
    sprite.save(base/'exports'/f'{output_name}.webp',format='WEBP',lossless=True,method=6,exact=True)
    qa=base/'qa';qa.mkdir(exist_ok=True)
    for label,color in [('black','#11171b'),('white','#f6f0e6'),('magenta','#ff00cb')]:
        composite(sprite,color).save(qa/f'{label}.webp',format='WEBP',quality=93,method=6)
    # Zoom from raw sprite to expose bad parchment pixels at crown and arms.
    for label,region in [('head',(0,0,width,min(180,height))),('feet',(0,max(0,height-250),width,height))]:
        crop2=sprite.crop(region)
        layer=Image.new('RGBA',crop2.size,'#ff00cb');layer.alpha_composite(crop2)
        layer.resize((crop2.width*3,crop2.height*3),Image.Resampling.NEAREST).convert('RGB').save(qa/f'{label}_3x.png',optimize=True)
    return {
      'character':character,'mask':str(base/'masks'/'mask_v002.png'),
      'source_sha256':hashlib.sha256((base/'source'/original_name).read_bytes()).hexdigest(),
      'output_png_sha256':hashlib.sha256((base/'exports'/f'{output_name}.png').read_bytes()).hexdigest(),
      'output_webp_sha256':hashlib.sha256((base/'exports'/f'{output_name}.webp').read_bytes()).hexdigest(),
      'foreground_pixels':int((alpha>128).sum()),'dims':[width,height]
    }

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--character',choices=['heir','marta','all'],default='all');args=parser.parse_args()
    for name in SETS if args.character=='all' else [args.character]:
        print(json.dumps(run(name),ensure_ascii=False,indent=2))
