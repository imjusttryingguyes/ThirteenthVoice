"""Derive *temporary* expressive dialogue portraits from the approved Meshy sheets.

These are not regenerated character faces. Portrait expression is conveyed by the
source's alternate face angle, crop, and restrained warm/cold colour grading.
For a final release, replace the variants with individually authored expressions.
"""
from PIL import Image, ImageEnhance, ImageFilter, ImageDraw
from pathlib import Path
import math

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'playtest/slice01/assets'
OUT.mkdir(parents=True, exist_ok=True)
H=ROOT/'docs/art/characters/heir/source/Meshy_AI_ChancellorSonCoolPalette.webp'
M=ROOT/'docs/art/characters/marta/source/Meshy_AI_HousekeeperMartaConcept.webp'

variants={
 'heir_alert': (H,(530,0,1095,480),1.00,0.99),
 'heir_reflective': (H,(805,495,1150,835),0.96,0.90),
 'heir_resolved': (H,(140,15,485,345),1.02,1.00),
 'marta_guarded': (M,(720,0,1150,525),1.00,0.97),
 'marta_tired': (M,(780,80,1152,570),0.94,0.88),
 'marta_stern': (M,(150,0,430,335),1.03,1.05),
}

def build():
 for name,(source,box,contrast,saturation) in variants.items():
  original=Image.open(source).convert('RGB')
  cut=original.crop(box)
  # Crop to 3:4 card, retaining the chosen pose and portrait face.
  card_w,card_h=300,400
  crop_ratio=cut.width/cut.height;want=card_w/card_h
  if crop_ratio>want:
   width=int(cut.height*want)
   left=(cut.width-width)//2
   cut=cut.crop((left,0,left+width,cut.height))
  else:
   height=int(cut.width/want)
   top=max(0,(cut.height-height)//4)
   cut=cut.crop((0,top,cut.width,top+height))
  cut=cut.resize((card_w,card_h),Image.Resampling.LANCZOS)
  cut=ImageEnhance.Contrast(cut).enhance(contrast)
  cut=ImageEnhance.Color(cut).enhance(saturation)
  rgba=cut.convert('RGBA')
  # Painted page vignette with irregular dry-brush margin and feathered edge.
  mask=Image.new('L',(card_w,card_h));pix=mask.load()
  for y in range(card_h):
   for x in range(card_w):
    dx=min(x,card_w-1-x);dy=min(y,card_h-1-y)
    edge=min(dx,dy)
    rustle=2.4*math.sin(x*.19+y*.22)+1.8*math.sin(x*.43-y*.15)
    pix[x,y]=int(max(0,min(255,(edge-rustle)*255/19)))
  mask=mask.filter(ImageFilter.GaussianBlur(1.8))
  rgba.putalpha(mask)
  rgba.save(OUT/f'{name}.webp','WEBP',lossless=True)
 print('Created',len(variants),'canonical-sheet portrait crops in',OUT)

if __name__=='__main__':build()
