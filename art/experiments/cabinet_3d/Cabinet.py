import sys
searched = '--searched' in sys.argv
import bpy as b,random as R, math
from math import *
from mathutils import Vector
R.seed(13);u=R.uniform
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene;s.render.engine='CYCLES';s.cycles.samples=72;s.cycles.use_denoising=False;s.cycles.max_bounces=4
s.world=b.data.worlds.new('Dawn');s.world.color=(.24,.28,.36)
s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast'
def mat(name,h,emit=0):
 m=b.data.materials.new(name);m.use_nodes=True;n=m.node_tree.nodes;l=m.node_tree.links
 p=n.get('Principled BSDF');c=[(v/255)**2.2 for v in bytes.fromhex(h)]
 m.diffuse_color=(*c,1);p.inputs['Roughness'].default_value=.78
 if emit:
  p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=emit
 else:
  t=n.new('ShaderNodeTexNoise');t.inputs['Scale'].default_value=5;t.inputs['Detail'].default_value=6;t.inputs['Distortion'].default_value=.5
  v=n.new('ShaderNodeVectorMath');v.operation='MULTIPLY'
  v.inputs[1].default_value=(.36,1.8,4.9) if name in ['Chestnut','Walnut','Ebony','Vellum'] else (1.4,1.2,.52)
  l.new(n.new('ShaderNodeTexCoord').outputs['Object'],v.inputs[0]);l.new(v.outputs[0],t.inputs[0])
  a=n.new('ShaderNodeValToRGB');r=a.color_ramp;r.interpolation='CONSTANT';r.elements.remove(r.elements[1])
  for i,f in enumerate([.48,.74,.94,1.18,1.5]):
   e=r.elements.new(.32+i*.085) if i else r.elements[0];e.color=(*(k*f for k in c),1)
  l.new(t.outputs[0],a.inputs[0]);l.new(a.outputs[0],p.inputs[0])
  d=n.new('ShaderNodeBump');d.inputs['Distance'].default_value=.009;l.new(t.outputs[0],d.inputs['Height']);l.new(d.outputs[0],p.inputs['Normal'])
 return m
wall,stone,wood,oak,dark,gold,red,hem,paper,cream,ink,green,black,blue=[mat(*v.split()) for v in ['Lime 757773','Sandstone b39b80','Walnut 593328','Chestnut 875032','Ebony 321e20','Bronze c68a42','Velvet 722b31','Braid d4a056','Vellum d7b17c','Ivory ffe3ae','Sepia 643929','Malachite 254444','Iron 241d24','Slate 47505a']]
gold.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=.65
sky=mat('Mist','ffe3c0',3);fire=mat('Flame','ffbc52',9)
def group(name):
 global G
 G=b.data.collections.new(name);s.collection.children.link(G)
def mesh(M,v,f,pos=(0,0,0),be=0,rot=(0,0,0)):
 d=b.data.meshes.new(M.name);d.from_pydata(v,[],f);d.materials.append(M);o=b.data.objects.new(M.name,d);G.objects.link(o);o.location=pos;o.rotation_euler=rot
 if be:
  mod=o.modifiers.new('Edges','BEVEL');mod.width=be;mod.segments=1
 return o
def box(m,x,y,z,w,d,h,e=.005,a=0):
 return mesh(m,[(i*w/2,j*d/2,k*h/2) for k in [-1,1] for j in [-1,1] for i in [-1,1]],[(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)],(x,y,z),e,(0,0,a))
def lat(m,x,y,z,P,n=16):
 v=[(r*cos(i*tau/n),r*sin(i*tau/n),h) for h,r in P for i in range(n)]
 return mesh(m,v,[tuple(reversed(range(n))),tuple(range(len(v)-n,len(v)))]+[(j+i,j+(i+1)%n,j+n+(i+1)%n,j+n+i) for j in range(0,len(v)-n,n) for i in range(n)],(x,y,z))
def rod(m,A,B,r,q=None,n=8):
 V=Vector(B)-Vector(A);o=lat(m,*A,[(0,r),(V.length,q if q!=None else r)],n);o.rotation_euler=V.to_track_quat('Z','Y').to_euler();return o
def face(m,V):return mesh(m,V,[tuple(range(len(V)))])
def light(pos,power,size,color,target=None):
 d=b.data.lights.new('Light','AREA' if target else 'POINT');d.energy=power;d.color=color
 if target:d.shape='DISK';d.size=size
 else:d.shadow_soft_size=size
 o=b.data.objects.new('Light',d);G.objects.link(o);o.location=pos
 if target:o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
group('01 | Cabinet')
group('16 | Pit-sawn oak')
grain = R.Random(187)
linen_floor = mat("Worn oak","aa7a50")
boards = []
for i, color in enumerate(['765038','90603f','795039','84593e','895b39','996b4a']):
    m = mat('Oak board %02d' % i, color)
    for node in m.node_tree.nodes:
        if node.type == 'VECT_MATH':
            node.inputs[1].default_value = (.17, 5.6, 1)
        if node.type == 'TEX_NOISE':
            node.inputs['Distortion'].default_value = .29
        if node.type == 'BUMP':
            node.inputs['Distance'].default_value = .003
    boards.append(m)
widths = [grain.uniform(.26,.42) for _ in range(19)]
y0 = -3.75
for row, width in enumerate(widths):
    dy = 6.5 * width/sum(widths)
    y = y0 + dy/2
    y0 += dy
    x = -4
    joints = sorted(grain.sample([-2.7,-1.8,-.9,0,.9,1.8,2.7],2))
    if joints[1]-joints[0] < 1.6:
        joints.pop()
    for end in joints+[4]:
        z = grain.uniform(-.004,-.001)
        board = box(grain.choice(boards),(x+end)/2,y,z-.052,end-x-.009,dy-.009,.104,.006)
        board['floor_row'] = row
        for peg in (x+.054,end-.054):
            for side in (-1,1):
                lat(wood,peg,y+side*dy*.31,z,[(0,.011),(.001,.011)],8)
        for _ in range(6):
            px=grain.uniform(x+.03,end-.48)
            py=y+grain.uniform(-.41,.41)*dy
            face(grain.choice([wood,oak,linen_floor]),[(px,py,z+.0005),(px+grain.uniform(.12,.43),py+.004,z+.0005),(px+.055,py+.006,z+.0005)])
        x=end
group('01 | Structure')
box(dark,0,-.5,-.19,8.15,6.65,.23,.03)
for x,w in [(-3.45,1.1),(1.55,4.9)]:box(wall,x,2.68,2.3,w,.34,4.6)
for z,h in [(.45,.9),(4.25,.7)]:box(wall,-1.9,2.68,z,2,.34,h)
box(wall,-4.1,-.53,2.3,.22,6.75,4.6)
for z,h,m in [(.12,.24,wood),(.26,.04,oak),(4.35,.19,wood),(4.2,.06,oak),(4.55,.12,dark)]:
 box(m,0,2.48,z,8,.15,h)
 for i in ([-1,1] if z<1 else [-1]):box(m,i*3.96,-.6,z,.13,6.3,h)
for x in [-3.91,3.88,-.74]:
 box(wood,x,2.42,2.28,.17,.18,4.54)
 for z in [.34,4.08]:box(oak,x,2.4,z,.25,.24,.13)
group('02 | Window and city')
box(stone,-1.9,2.49,.91,2.32,.75,.13,.023)
for i in range(6):box(wood,-2.9+i*.4,2.71,2.4,.045,.1,3)
for i in range(7):box(wood,-1.9,2.71,.95+i*.49,2,.11,.043)
box(sky,-2,10,4,30,.1,17).visible_shadow=False
far=mat("Distance","b2aaa1",1.1);haze=mat("City","dbbea1",1.3)
for i in range(22):
 x=u(-7,3);y=u(5,9);z=u(.4,1.8)
 box(haze,x,y,z-2,.75,.76,4)
 lat(far,x,y,z,[(0,.65),(u(.4,1.9),.015)],4)
for x,z in [(-3.4,2.1),(-2.1,1.42)]:
 lat(haze,x,5,z, [(-4,.31),(0,.31),(.05,.37),(.14,.37)])
 lat(far,x,5,z+.14,[(0,.45),(.25,.3),(1.22,.02)])
 for j in range(3):box(far,x+(j-1)*.16,4.69,z-.2,.055,.04,.28)
def cloth(x,y,z,w,h,drift):
 def pt(i,j):
  a=i/40;t=j/16
  return (x+(a-.5)*w+drift*sin(t*2),y+.054*cos(10*pi*a+t),z-t*(h-.18*abs(a-.5)*2))
 mesh(red,[pt(i,j) for j in range(17) for i in range(41)],[(k,k+41,k+42,k+1) for k in range(656) if k%41!=40])
 for i in range(40):face(hem,[pt(i,16),pt(i+1,16),tuple(Vector(pt(i+1,16))-Vector((0,0,.08))),tuple(Vector(pt(i,16))-Vector((0,0,.08)))])
cloth(-2.77,2.28,4.2,.58,3.35,-.36);cloth(-.17,2.27,4.2,.85,2.52,0)
def tree(x,y,z,f):
 def p(i,j):return(x+i*f,y,z+j*f)
 rod(hem,p(0,0),p(0,1),.013*f)
 for j in [.2,.43,.66]:
  for i in [-1,1]:
   rod(hem,p(0,j),p(.26*i,j+.24),.012*f)
   for a in [.13,.26]:
    A=p(i*a,j+a*.92);rod(hem,A,p(i*(a+.035),j+a*.92+.073),.006*f,.035*f,4);rod(hem,p(i*(a+.035),j+a*.92+.073),p(i*(a+.09),j+a*.92+.15),.035*f,.001,4)
 rod(hem,p(0,.94),p(0,1.12),.066*f,0,5)
tree(-.17,2.19,2.1,.86)
group('03 | Branches')
lat(green,-2.25,2.26,.97,[(0,.11),(.28,.16),(.33,.074),(.42,.075),(.435,.092)])
for i in range(10):
 A=(-2.25,2.26,1.35);B=(-2.25+u(-.42,.42),2.24+u(-.12,.1),u(1.64,2.09));rod(wood,A,B,.012,.004)
 for j in range(4):
  P=Vector(A).lerp(Vector(B),u(.45,1));Q=P+Vector((u(-.1,.1),0,.083));rod(wood,P,Q,.004);lat(red,*Q,[(-.025,.006),(0,.025),(.036,.005)],7)
group('04 | Archive')
for x in [1.48,3.07]:
 box(dark,x,2.4,1.98,1.56,.12,3.96)
 for X in [x-.75,x+.75]:
  box(wood,X,2.14,2,.09,.56,4);box(oak,X,1.845,2,.045,.039,3.98)
 for z in [.13,1,1.58,2.16,2.74,3.32,3.92,4]:
  box(wood,x,2.12,z,1.58,.62,.078);box(oak,x,1.8,z,1.58,.05,.027)
  if z<1 or z>3.4:continue
  X=x-.68
  while X<x+.55:
   w=u(.075,.165);h=u(.31,.505);Y=u(1.82,1.96);M=R.choice([wood,oak,dark,green,blue,red])
   if searched and any(abs(z-level)<.01 and lo<X+w/2<hi for level,lo,hi in [
       (1,2.47,3.48),(1.58,.8,1.75),(2.16,1.36,2.01),(2.74,2.83,3.53),(1.58,3.28,3.76)]):
    for _ in range(3):R.choice([gold,oak])
    R.random()
    X+=w+.006
    continue
   box(M,X+w/2,Y+.17,z+.04+h/2,w,.34,h)
   for H in [.05,h-.06,h-.092]:box(R.choice([gold,oak]),X+w/2,Y-.004,z+.04+H,w,.009,.011,.001)
   if R.random()<.4:box(paper,X+w/2,Y-.005,z+h*.62,w*.7,.01,.042)
   X+=w+.006
 for X in [x-.35,x+.35]:
  if searched and X>3:
   box(dark,X,2.31,.56,.68,.04,.77)
   box(oak,X,2.08,.51,.66,.48,.04)
   for angle,offset in [(1.04,.34)]:
    box(oak,X+offset-.34*cos(angle),1.82-.34*sin(angle),.56,.68,.06,.77,.01,angle)
    box(wood,X+offset-.3*cos(angle),1.79-.34*sin(angle),.56,.55,.034,.62,.006,angle)
   continue
  box(oak,X,2.1,.56,.68,.53,.77);box(wood,X,1.82,.56,.56,.04,.64);rod(gold,(X,1.79,.6),(X,1.73,.6),.035)
group('05 | Chancellor')
for w,d,z,h,m in [(3.02,1.18,.88,.09,wood),(2.95,1.14,.81,.05,oak),(2.83,1.04,.75,.08,dark),(2.87,1.06,.08,.16,wood)]:
 box(m,.46,0,z,w,d,h,.014)
box(wood,.46,-.41,.42,2.76,.15,.65)
for x in [-.66,1.58]:
 box(wood,x,0,.44,.52,.94,.7)
 for j in range(3):
  box(oak,x,.48,.23+j*.21,.48,.06,.18);rod(gold,(x,.5,.23+j*.21),(x,.56,.23+j*.21),.028)
for x in [-.88,-.27,1.19,1.81]:
 box(oak,x,-.51,.43,.13,.095,.66)
 for z in [.15,.685]:box(wood,x,-.52,z,.18,.14,.08)
for r,m in [(.45,dark),(.49,oak),(.535,gold)]:
 for i in range(20):
  def arc(k):return(.46+r*cos(k*pi/20),-.505,.153+r*sin(k*pi/20))
  rod(m,arc(i),arc(i+1),.011 if m==gold else .031)
for x,w,m in [(-.18,.64,hem),(-.18,.57,red)]:
 box(m,x,0,.931 if m==hem else .939,w,1.21,.007)
 box(m,x,-.603 if m==hem else -.61,.627,w,.009,.61)
box(hem,-.18,-.619,.336,.58,.008,.03)
for i in range(30):rod(gold,(-.49+i*.021,-.603,.33),(-.49+i*.021,-.603,u(.25,.3)),.007)
tree(-.18,-.63,.425,.38)
group('Chair body')
box(wood,-.32,1.1,.5,.7,.62,.12);box(red,-.32,1.08,.59,.67,.56,.1,.04)
for x in [-.64,0]:
 for y in [.86,1.36]:
  lat(wood,x,y,0,[(0,.045),(.08,.055),(.14,.035),(.45,.05),(.5,.05)])
 lat(wood,x,1.36,.5,[(0,.042),(1.09,.047),(1.13,.071),(1.2,.025),(1.25,.059),(1.32,.002)])
box(wood,-.32,1.36,1.12,.63,.09,.99,.04);box(red,-.32,1.3,1.14,.54,.055,.85,.027)
for i in range(12):
 def crest(k):return(-.64+k*.64/12,1.36,1.6+.11*sin(k*pi/12))
 rod(wood,crest(i),crest(i+1),.064)
group('06 | Correspondence')
def book(x,y,z,w,h,a,m):
 for H in [0,h]:box(m,x,y,z+H+.009,w,.34,.018,.005,a)
 box(paper,x,y,z+.009+h/2,w-.03,.32,h,.004,a)
 box(m,x+w*.48*cos(a),y+w*.48*sin(a),z+.01+h/2,.04,.34,h,.007,a)
for x,y in [(-.59,-.05),(1.7,.21)]:
 for i in range(3):
  angle=u(-.3,.3)
  if not searched:book(x,y,.938+i*.12,.51,.102,angle*.42,[wood,green,oak][i])
for x,y,a in [(.53,.04,.21),(.77,-.14,-.17),(.5,-.25,-.24)]:
 z=.945-y*.035
 box(cream,x,y,z,.42,.51,.005,.001,a)
 for i in range(12):
  Y=.2-i*.029;box(ink,x-Y*sin(a),y+Y*cos(a),z+.003,u(.2,.36),.005,.001,0,a)
lat(red,.58,-.41,.963,[(0,.054),(.014,.057),(.02,.041)])
lat(black,1.02,-.21,.926,[(0,.09),(.11,.084),(.14,.045),(.165,.056)])
A=(1.02,-.21,1.075);B=(1.34,-.2,1.62);rod(gold,A,B,.009,.002)
for i in range(27):
 t=.22+i*.028;P=Vector(A).lerp(Vector(B),t)
 for j in [-1,1]:
  D=Vector((j*.89,0,-j*.46))*.057*sin((t-.22)*4)**.65+Vector((.029,0,.058))
  face(cream,[P,P+D,P+D+Vector((.009,0,.018)),P+Vector((.009,0,.018))])
lat(gold,1.51,-.3,.925,[(0,.14),(.032,.13),(.068,.045),(.14,.02),(.18,.055),(.22,.023),(.29,.025),(.32,.11),(.34,.105)])
lat(cream,1.51,-.3,1.26,[(0,.042),(.27,.038)])
lat(fire,1.51,-.3,1.53,[(0,.009),(.028,.019),(.094,0)])
light((1.51,-.3,1.59),22,.065,(1,.42,.12))
group('07 | Atlas')
box(paper,-3.43,2.46,2.17,.91,.021,1.25)
for i in range(9):
 X=u(-3.8,-3.16);Z=u(1.76,2.44)
 for j in range(7):
  A=(X,2.44,Z);X=max(-3.84,min(-3.04,X+u(-.1,.1)));Z+=.044;rod(blue if i<2 else ink,A,(X,2.44,Z),.008)
for i in range(8):
 a=i*pi/4;rod(red,(-3.22,2.43,1.78),(-3.22+.126*cos(a),2.43,1.78+.126*sin(a)),.016,0)
group('08 | Daylight')
light((-1.85,3.12,2.55),570,1.65,(1,.79,.55),(.2,-1,.3))
light((0,-3.3,3.6),132,4,(.85,.89,1),(0,0,1))
d=b.data.lights.new('Sun','SUN');d.energy=6;d.angle=.055;d.color=(1,.75,.46);o=b.data.objects.new('Sun',d);G.objects.link(o);o.rotation_euler=Vector((.82,-1,-.66)).to_track_quat('-Z','Y').to_euler()
def cam(name,pos,target,lens,ortho=0):
 d=b.data.cameras.new(name);d.lens=lens;o=b.data.objects.new(name,d);G.objects.link(o);o.location=pos;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
 if ortho:d.type='ORTHO';d.ortho_scale=ortho
 return o
C=cam('Story',(1.63,-5.48,2.08),(-.19,.5,1.45),42)
I=cam('Play',(4,-12,10),(0,-.35,1.94),42,14.8)
s.camera=C;s.render.resolution_x=1600;s.render.resolution_y=900;s.render.resolution_percentage=100
group('09 | West door')
for i in range(9):box(wood,-3.96,-1.7+i*.165,1.29,.09,.16,2.58)
for y in [-1.87,-.21]:
 box(oak,-3.91,y,1.37,.22,.18,2.74)
 for z in [.22,2.55]:box(wood,-3.9,y,z,.29,.26,.18)
for z in [.45,2.14,2.68]:box(wood if z>2.5 else black,-3.85,-1.04,z,.12,1.94 if z>2.5 else 1.42,.16 if z>2.5 else .075)
rod(gold,(-3.9,-1.54,1.13),(-3.72,-1.54,1.13),.059)
group('10 | Carpet')
for i,(m,k) in enumerate([(dark,0),(red,.06),(gold,.14),(red,.17),(hem,.3),(red,.33)]):
 box(m,.45,-.91,.005+i*.003,4.35-k,3.42-k,.003,0)
for i in range(24):
 x=-1.47+i*.166
 for y in [-2.36,.54]:box(hem,x,y,.024,.068,.068,.004,0,pi/4)
for i in range(84):
 x=-1.7+i*.052
 rod(paper,(x,-2.61,.007),(x,-2.72+u(-.02,.02),.006),.009)
# Второй проход. Сохраняем исходные камеры и масштаб.
R.seed(314)
brass=mat('Patina','916132')
leaf=mat('Gilding','e6b96c')
wine=mat('Lacquer','621d1f')
linen=mat('Flax','b48e69')
def ring(m,c,r,axis,width,steps=40):
    q=Vector(axis).to_track_quat('Z','Y')
    v=[]
    for i in range(steps):
        for j in range(6):
            h=r+width*cos(j*tau/6)
            v.append(q@Vector((h*cos(i*tau/steps),h*sin(i*tau/steps),width*sin(j*tau/6))))
    mesh(m,v,[(6*i+j,6*i+(j+1)%6,6*((i+1)%steps)+(j+1)%6,6*((i+1)%steps)+j) for i in range(steps) for j in range(6)],c)
def ball(m,p,r):
    lat(m,*p,[(r*sin(i*pi/8),max(.0001,r*cos(i*pi/8))) for i in range(-4,5)],12)
def path(m,points,r):
    for A,B in zip(points,points[1:]):rod(m,A,B,r)
group('12 | Oak panelling')
for i in range(11):
    y=-3.47+i*.56
    if -2<y<0:continue
    box(wood,-3.95,y,.65,.12,.56,1.25)
    box(oak,-3.88,y,.68,.04,.49,1.02)
    box(wood,-3.852,y,.68,.026,.43,.95)
    box(oak,-3.92,y,1.28,.24,.56,.08)
for i in range(9):
    x=-3.65+i*.51
    box(wood,x,2.44,.48,.508,.16,.89)
    box(oak,x,2.34,.48,.43,.07,.67)
    box(wood,x,2.3,.48,.38,.04,.61)
for z,m,h in [(1.02,wood,.07),(.89,oak,.1),(.81,brass,.019)]:
    box(m,-1.61,2.38,z,4.63,.21,h)
for x in [-3.8,-.72,.54]:
    for z,w,h in [(1.2,.2,.15),(1.3,.24,.06),(2.68,.2,2.7),(4,.29,.14),(4.12,.37,.11)]:
        box(wood,x,2.34,z,w,.26,h)
    for j in [-1,0,1]:rod(oak,(x+.052*j,2.2,1.37),(x+.052*j,2.2,3.94),.012)
# Стрельчатые переплёты
for x in [-2.7,-2.3,-1.9,-1.5,-1.1]:
    for side in [-1,1]:
        path(wood,[(x+side*.2*cos(i*pi/16),2.636,2.42+.43*sin(i*pi/16)) for i in range(9)],.015)
    ring(wood,(x,2.65,3.16),.176,(0,1,0),.019)
for X in [.79,2.26,3.79]:
    for z in [1,1.58,2.16,2.74,3.32,3.92]:
        box(oak,X,1.778,z,.144,.119,.094,.009)
        box(brass,X,1.772,z-.047,.124,.112,.012)
        box(wood,X,1.805,z-.286,.082,.08,.454)
        rod(oak,(X,1.751,z-.48),(X,1.751,z-.1),.018)
for z in [1,1.58,2.16,2.74,3.32]:
    box(brass,2.27,1.76,z+.019,3.17,.025,.009)
group('13 | Armillary')
x,y=-3.18,1.18
for dx in [-.37,.37]:
    for dy in [-.29,.29]:
        lat(wood,x+dx,y+dy,0,[(0,.057),(.09,.071),(.14,.037),(.52,.056),(.61,.082),(.66,.058),(.8,.066)])
for z,w,h,m in [(.24,.84,.05,wood),(.79,.94,.18,wood),(.89,1.03,.055,oak),(.93,1.05,.04,dark)]:
    box(m,x,y,z,w,w-.19,h)
lat(brass,x,y,.95,[(0,.26),(.04,.26),(.06,.21),(.1,.13),(.17,.065),(.22,.12)])
c=(x,y,1.58)
for ax,r,w in [((.3,1,.2),.442,.021),((0,0,1),.421,.015),((1,0,.45),.36,.012),((-.46,0,1),.367,.012),((-.47,.4,.8),.364,.01)]:
    ring(gold,c,r,ax,w,56)
ball(green,c,.133)
rod(gold,(x+.22,y,1.1),(x-.22,y,2.06),.013)
ball(leaf,(x-.22,y,2.06),.03)
for i in range(4):book(x,y,.264+i*.098,.43,.08,u(-.2,.2),[green,oak,red,dark][i])
group('Chair trim')
for i in range(13):
    for X in [-.561,-.079]:ball(brass,(X,1.267,.765+i*.061),.009)
for i in range(3):
    for j in range(4):
        ball(brass,(-.49+i*.142+.064*(j%2),1.26,.93+.156*j),.014)
for i in range(2):
    path(oak,[(-.64+k*.64/24,1.285,1.59+.118*sin(k*pi/24)-i*.034) for k in range(25)],.013)
ring(brass,(-.32,1.267,1.695),.054,(0,1,0),.008)
for i in [-1,1]:
    rod(gold,(-.32,1.26,1.657),(-.32+.04*i,1.26,1.713),.009,.001)
group('14 | Desk trim')
for X in [-.88,-.27,1.19,1.81]:
    for z in [.188,.65]:
        box(brass,X,-.526,z,.167,.147,.012)
    for dx in [-.032,0,.032]:rod(wood,(X+dx,-.56,.215),(X+dx,-.56,.625),.01)
for X in [-.58,1.5]:
    for r,m in [(.19,oak),(.159,brass)]:
        path(m,[(X+r*cos(i*pi/2),-.505,.418+r*sin(i*pi/2)) for i in range(5)],.011)
    ring(gold,(X,-.509,.418),.063,(0,1,0),.009)
box(brass,.462,-.592,.847,2.97,.014,.01)
for i in range(9):
    X=.17+i*.158
    box(gold,X,-.544,.747,.025,.012,.025,0).rotation_euler.y=.785
group('15 | Seal and letters')
ring(wine,(.58,-.41,.985),.041,(0,0,1),.005)
for i in [-1,1]:
    rod(wine,(.58,-.435,.986),(.58+.023*i,-.392,.986),.004)
lat(gold,1.253,-.384,.93,[(0,.049),(.026,.046),(.038,.022),(.058,.023)])
lat(wood,1.253,-.384,.986,[(0,.019),(.03,.022),(.112,.038),(.133,.022)])
for z in [1.02,1.095,1.21,1.243]:
    ring(gold,(1.02,-.21,z),.086 if z<1.04 else .044,(0,0,1),.005) if z<1.13 else ring(gold,(1.51,-.3,z),.032,(0,0,1),.006)
for i in range(7):
    a=i*2.4
    X=1.51+.038*cos(a);Y=-.3+.038*sin(a)
    rod(cream,(X,Y,1.524),(X,Y,1.52-u(.025,.12)),.009,.004)
for i in range(0 if searched else 3):
    A=Vector((-.69+i*.089,-.14,1.31+(i%2)*.048))
    D=Vector((-.086,.38,0))
    rod(paper,A,A+D,.046,n=18)
    rod(ink,A,A-D*.006,.023,n=18)
    for t in [.41,.45,.49]:ring(wine,A+D*t,.047,D,.006)
# Переплёты и следы использования на кромках
for o in list(b.data.collections['06 | Correspondence'].objects):
    if o.type=='MESH' and o.data.materials[0]==paper and o.name.startswith('Vellum') and o.location.z<1.28 and o.location.z>0.98:
        for _ in range(10):
            a=o.rotation_euler.z
            X,Y,Z=o.location
            box(linen,X+.161*sin(a),Y-.161*cos(a),Z+u(-.046,.046),u(.27,.44),.002,.0015,0,a)
for i in range(64):
    X=u(-.99,1.89)
    if -.54<X<.17:continue
    z=u(.898,.915)
    face(oak,[(X,-.591,z),(X+u(.012,.08),-.591,z+.002),(X,-.591,z+.004)])

# В комнате искали документы. Не добавляем имён и подсказок о тайнике.
if searched:
    from mathutils import Matrix
    def move_set(prefix, centre, offset, angle):
        pivot = Vector(centre)
        transform = Matrix.Translation(pivot+Vector(offset)) @ Matrix.Rotation(angle,4,'Z') @ Matrix.Translation(-pivot)
        for collection in s.collection.children:
            if collection.name.startswith(prefix):
                for obj in collection.objects:
                    obj.matrix_world = transform @ obj.matrix_world
    b.context.view_layer.update()
    move_set('Chair',(-.32,1.1,0),(-.98,.21,0),-.58)
    move_set('10 | Carpet',(.45,-.91,0),(.04,-.05,0),.084)
    group('17 | Searched archive')
    R.seed(812)
    # Гнутые листы с прерывистыми строками чернил
    def page(x,y,z,a,w=.265,h=.38,bend=.025):
        def point(i,j):
            return (x+w*i*cos(a)-h*j*sin(a), y+w*i*sin(a)+h*j*cos(a),
                    z+bend*(max(0,2*i)**4+max(0,-2*j)**6*.46))
        vs=[point(i/8-.5,j/8-.5) for j in range(9) for i in range(9)]
        mesh(R.choice([paper,cream,linen]),vs,[(k,k+1,k+10,k+9) for k in range(72) if k%9<8])
        for j in range(8):
            t=.35-j*.084
            for i in range(R.randint(2,3)):
                start=-.38+.245*i
                end=start+u(.11,.223)
                face(ink,[Vector(point(k,l))+Vector((0,0,.001)) for k,l in ((start,t),(end,t),(end,t+.009),(start,t+.009))])
    def tray(x,y,z,a):
        for dx,dy,h,w,d,t,m in [(0,0,.016,.61,.43,.032,wood),
            (0,-.22,.115,.67,.048,.23,oak),(0,.206,.105,.61,.026,.2,wood),
            (-.29,0,.11,.035,.4,.2,oak),(.29,0,.11,.035,.4,.2,oak)]:
            box(m,x+dx*cos(a)-dy*sin(a),y+dx*sin(a)+dy*cos(a),z+h,w,d,t,.006,a)
        rod(gold,(x+.24*sin(a),y-.24*cos(a),z+.12),(x+.29*sin(a),y-.29*cos(a),z+.12),.032)
        for i in range(3):page(x+i*.027,y,z+.037+.012*i,a+.14*i,.31,.24)
    tray(2.94,.71,0,.46)
    tray(-1.98,-.49,0,-.52)
    # Книги, снятые с полок, открытый том у шкафа
    for x,y,z,a,m in [(2.54,-.31,0,-.38,green),(2.52,-.32,.11,.21,red),
        (3.46,1.31,0,.27,oak),(1.25,-1.11,.024,-.44,green),
        (-.67,-1.44,.024,.18,oak),(-2.24,.32,0,-.44,red),
        (1.22,.31,.93,-.28,green),(-.68,.21,.93,.36,wood)]:
        book(x,y,z,.44,.092,a,m)
    for side in [-1,1]:
        for i in range(6):
            o=box(dark if not i else paper,3.06+side*.159,-1.21,.012+i*.01,.32,.44,.012,.003)
            o.rotation_euler.y=side*.023*i
        page(3.06+side*.159,-1.21,.084,0,.29,.403,.012)
    for x,y,z,count in [(2.07,1.27,0,6),(3.27,.08,0,4),(-1.95,-1.22,0,5),
            (.27,-1.29,.023,7),(1.69,-1.71,.023,4),(-.68,-2.13,.023,3),
            (2.95,-1.98,0,3),(-.25,.28,.974,4)]:
        for i in range(count):
            page(x+u(-.22,.22),y+u(-.21,.21),z+.003+i*.005,u(-2,2),bend=u(.01,.045))
    for i,(x,y,a) in enumerate([(-.72,-.28,-.4),(-.4,-.39,.42),(-.19,-.24,-.64),
            (.04,-.43,.19),(.33,.29,.43),(.89,-.28,-.28),(1.72,.16,.45),(1.61,.21,-.31)]):
        page(x,y,.951+.005*i,a,.32,.43,.042)
    for x,y,z,a in [(-.56,-.95,.072,.2),(1.94,.96,.048,-.6),(-.12,.06,1.032,.75)]:
        A=Vector((x,y,z));D=Vector((.4*cos(a),.4*sin(a),0))
        rod(paper,A,A+D,.047,n=16)
        rod(ink,A,A-D*.004,.024)
        ring(wine,A+D*.33,.048,D,.006)
    # Лист свисает с края столешницы
    for x in [-.45]:
        points=[(-.3,1.062),(-.49,1.044),(-.61,.993),(-.66,.958),(-.69,.88),(-.705,.69),(-.74,.635)]
        mesh(paper,[(x+side*.157+(y+.61)*.41,y,z+side*.026) for y,z in points for side in (-1,1)],[(k,k+2,k+3,k+1) for k in range(0,12,2)])
    for i in range(3):
        book(1.28,1.98,1.62+i*.115,.43,.093,u(-.23,.23),[red,oak,dark][i])

s.cycles.sample_clamp_indirect=3
s.render.filepath='//SearchedStory.png' if searched else '//Story.png'
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  area.spaces.active.region_3d.view_perspective='CAMERA';area.spaces.active.overlay.show_overlays=False;area.spaces.active.shading.color_type='MATERIAL'
s['condition']='searched' if searched else 'tidy'
s.name='01 Story'
b.ops.scene.new(type='FULL_COPY')
s=b.context.scene;s.name='02 Play'
s.camera=next(o for o in s.objects if o.name.startswith("Play"))
for o in s.objects:
 if o.location.y>4 and o.type=='MESH':o.visible_camera=False
group('11 | Window light')
box(sky,-1.9,2.88,2.4,2,.015,3).visible_shadow=False
s.world=s.world.copy();s.world.use_nodes=True
n=s.world.node_tree.nodes;l=s.world.node_tree.links
a=n.new('ShaderNodeMixRGB');a.inputs[1].default_value=(.24,.28,.36,1);a.inputs[2].default_value=(.019,.015,.024,1)
l.new(n.new('ShaderNodeLightPath').outputs[0],a.inputs[0]);l.new(a.outputs[0],n.get('Background').inputs[0])
s.render.filepath='//SearchedPlay.png' if searched else '//Play.png'
b.context.window.scene=b.data.scenes['01 Story']
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=b.path.abspath('//Searched.blend' if searched else '//Cabinet.blend'),compress=True)
