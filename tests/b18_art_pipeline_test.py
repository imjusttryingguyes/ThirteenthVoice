"""B18: canonical source, editable mask and reproducible sprite export checks."""
from pathlib import Path
import hashlib
import unittest
from PIL import Image

ROOT=Path(__file__).resolve().parents[1]
SOURCES={
 'heir':('Meshy_AI_ChancellorSonCoolPalette.webp','b4441ee0724f1f97130b7ba104b4c4229d9ff992ac3d2a2fa291921d925a5fdc',(306,1000)),
 'marta':('Meshy_AI_HousekeeperMartaConcept.webp','e0c3429048aa4ca58b1b0b2dd4496534c84924d3971bb0cc25e4d14784cd51ab',(347,1000))
}
class TestB18Assets(unittest.TestCase):
 def test_sources_are_exact_canon(self):
  for name,(src,sha,size) in SOURCES.items():
   with self.subTest(name=name):
    b=(ROOT/'docs/art/characters'/name/'source'/src).read_bytes()
    self.assertEqual(hashlib.sha256(b).hexdigest(),sha)
 def test_masks_exports_and_transparency(self):
  for name,(_,__,size) in SOURCES.items():
   with self.subTest(name=name):
    root=ROOT/'docs/art/characters'/name
    mask=Image.open(root/'masks/mask_v002.png').convert('L')
    rgb=Image.open(root/'crop/fullfigure_rgb.png')
    out=Image.open(root/'exports'/f'{name}.png').convert('RGBA')
    webp=Image.open(root/'exports'/f'{name}.webp').convert('RGBA')
    self.assertEqual(mask.size,size);self.assertEqual(out.size,size)
    self.assertEqual(webp.size,size);self.assertEqual(rgb.size,size)
    self.assertEqual(mask.tobytes(),out.getchannel('A').tobytes())
    self.assertEqual(webp.getchannel('A').tobytes(),out.getchannel('A').tobytes())
    self.assertEqual(mask.getpixel((0,0)),0)
    self.assertEqual(mask.getpixel((size[0]//2,110)),255 if name=='marta' else 255)
    self.assertTrue((root/'qa/magenta.webp').stat().st_size>0)
    self.assertTrue((root/'qa/head_3x.png').stat().st_size>0)
 def test_heir_hair_speck_removed(self):
  # Regression: pale parchment pixels on the right side of heir's fringe.
  mask=Image.open(ROOT/'docs/art/characters/heir/masks/mask_v002.png').convert('L')
  for pixel in [(188,36),(189,40),(190,44),(190,49)]:
   with self.subTest(pixel=pixel):
    self.assertEqual(mask.getpixel(pixel),0)
  # The correction must not erase real hair or facial details.
  self.assertEqual(mask.getpixel((180,32)),255)
  self.assertEqual(mask.getpixel((140,110)),255)

 def test_marta_paper_gap_is_transparent(self):
  a=Image.open(ROOT/'docs/art/characters/marta/masks/mask_v002.png')
  self.assertLess(a.getpixel((90,320)),26)
  self.assertLess(a.getpixel((90,340)),26)

if __name__=='__main__':unittest.main()
