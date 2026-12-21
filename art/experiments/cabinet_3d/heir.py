"""Оригинальный игровой силуэт наследника Варена. Сегменты с локальными осями для шага."""
import bpy as b, random
from math import *
from mathutils import Vector
from pathlib import Path
b.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).resolve().parent
random.seed(13)
def mat(name,color):
    m=b.data.materials.new(name)
    m.diffuse_color=(*(pow(i/255,2.2) for i in bytes.fromhex(color)),1)
    m.roughness=.9
    return m
coat,blue,edge,velvet,belt,boot,gold,white,skin,dusk,hair,lock,ink=[mat(*s.split()) for s in [
 'Peacock 2e4d52','Night 182f3c','Silk 487479','Wine 672e38','Saddle 75442e','Cordovan 3a2423','Gilt c6a062','Bone e6d4b1','Skin ca8766','Shade 995a45','Walnut 322024','Chestnut 52302a','Ink 18151b']]
def start(name,origin):
    global coords,faces,colors,pivot,label
    coords=[];faces=[];colors=[];pivot=Vector(origin);label=name
def finish():
    m=b.data.meshes.new(label);m.from_pydata(coords,[],faces)
    for color in dict.fromkeys(colors):m.materials.append(color)
    for f,c in zip(m.polygons,colors):f.material_index=m.materials.find(c.name)
    o=b.data.objects.new(label,m);o.location=pivot;b.context.collection.objects.link(o)
def rings(color,rows,n=16):
    base=len(coords)
    for x,y,z,w,d in rows:
        for j in range(n):
            a=tau*j/n
            coords.append(Vector((x+w*cos(a),y+d*sin(a),z))-pivot)
    end=len(coords)-n
    faces.extend([tuple(reversed(range(base,base+n))),tuple(range(end,end+n))]);colors.extend([color]*2)
    for k in range(base,end,n):
        for j in range(n):
            t=(j+1)%n
            faces.append((k+j,k+t,k+n+t,k+n+j));colors.append(color)
def ell(c,x,y,z,w,d,h,n=12):
    rings(c,[(x,y,z+h*sin(a*pi/8),w*cos(a*pi/8),d*cos(a*pi/8)) for a in [-3.95,-3,-2,-1,0,1,2,3,3.95]],n)
def line(c,a,bp,w,q=None):
    a=Vector(a);v=Vector(bp)-a;rot=v.to_track_quat('Z','Y')
    base=len(coords)
    for p,r in [(a,w),(a+v,q if q!=None else w)]:
        for i in range(6):coords.append(p+rot@Vector((r*cos(i*pi/3),r*sin(i*pi/3),0))-pivot)
    for i in range(6):
        j=(i+1)%6;faces.append((base+i,base+j,base+j+6,base+i+6));colors.append(c)
def body(c,rows):rings(c,[(0,0,z,w,d) for z,w,d in rows],24)
start('Varen',(0,0,0))
body(coat,[(.697,.249,.176),(.86,.217,.151),(1.02,.176,.122),(1.13,.161,.111),(1.32,.216,.14),(1.408,.227,.119),(1.45,.093,.08)])
for z,w,d,h,m in [(.707,.25,.177,.012,gold),(.73,.247,.174,.006,edge),(1.07,.178,.129,.066,boot),(1.11,.177,.126,.008,gold),(1.04,.184,.13,.008,belt)]:
    body(m,[(z-h/2,w,d),(z+h/2,w,d)])
for s in [-1,1]:
    for y in [-1,1]:
        line(edge,(s*.037,y*.177,.7),(s*.02,y*.126,1.07),.012)
        line(gold,(s*.022,y*.177,.7),(s*.009,y*.127,1.07),.004)
    line(edge,(0,-.147,1.32),(s*.103,-.108,1.422),.026)
    line(gold,(0,-.153,1.32),(s*.102,-.13,1.416),.006)
for i in range(6):ell(gold,0,-.126-i*.005,1.124+i*.037,.009,.008,.01)
ell(gold,0,-.133,1.07,.044,.01,.031)
ell(boot,0,-.142,1.07,.031,.008,.019)
ell(belt,-.174,-.085,.988,.069,.044,.081)
ell(boot,-.176,-.105,1.014,.065,.033,.035)
ell(gold,-.176,-.137,1.006,.011,.006,.011)
body(skin,[(1.403,.068,.071),(1.56,.065,.059)])
body(white,[(1.422,.109,.101),(1.497,.081,.079)])
body(blue,[(1.399,.152,.121),(1.466,.108,.103)])
body(gold,[(1.46,.113,.105),(1.468,.11,.104)])
# Короткая асимметричная пелерина с обтачкой и вышитой ветвью.
for i in range(26):
    a=-.67+i*.159
    x,y=cos(a),sin(a)
    pts=[(.122*x,.111*y,1.456),(.24*x,.15*y,1.406),(.295*x,.183*y,1.277+.046*x),(.295*x,.183*y,1.265+.046*x)]
    k=len(coords);coords.extend(Vector(p)-pivot for p in pts)
    if i:
        for h in range(3):
            faces.append((k+h-4,k+h-3,k+h+1,k+h));colors.append(gold if h==2 else velvet)
for side in [-1,1]:
    for i in range(3):
        line(gold,(0,.191,1.301+.023*i),(side*.025,.188,1.326+.023*i),.004)
line(gold,(0,.191,1.292),(0,.18,1.375),.004)
ell(gold,.154,-.117,1.39,.03,.018,.029)
finish()
start('Head',(0,0,1.491))
rings(skin,[(0,-.045,1.496,.043,.055),(0,-.028,1.537,.077,.084),(0,-.009,1.59,.089,.106),(0,.003,1.657,.095,.105),(0,.012,1.728,.083,.091),(0,.013,1.755,.042,.055)],20)
rings(skin,[(0,-.11,1.565,.017,.015),(0,-.122,1.579,.014,.019),(0,-.101,1.624,.01,.011)],8)
for s in [-1,1]:
    ell(skin,s*.092,.001,1.589,.018,.021,.034)
    ell(white,s*.04,-.105,1.611,.021,.005,.006)
    ell(ink,s*.038,-.111,1.612,.007,.003,.007)
    line(hair,(s*.017,-.112,1.627),(s*.065,-.091,1.639),.007,.004)
    line(dusk,(0,-.117,1.544),(s*.028,-.111,1.543),.003)
ell(hair,0,.028,1.674,.112,.113,.109,18)
ell(hair,0,.075,1.615,.097,.077,.096)
for i in range(28):
    a=i*tau/28
    x,y=cos(a),sin(a)
    low=1.575-.067*y+random.uniform(-.037,.022)
    rings(random.choice([hair,hair,lock]),[(.108*x-.022,.02+.135*y,low,.002,.003),(.098*x,.021+.115*y,(low+1.725)/2,.031,.034),(.076*x+.021,.011+.076*y,1.73,.04,.043),(.04*x+.01,.03+.05*y,1.775,.029,.032),(.015*x,.03+.025*y,1.79,.013,.013)],8)
finish()
for s,suffix in [(-1,'R'),(1,'L')]:
    x=.102*s
    start('Thigh'+suffix,(x,0,.87))
    rings(blue,[(x,0,.437,.066,.062),(x,0,.594,.082,.088),(x,0,.797,.104,.111),(x,0,.91,.092,.103)])
    finish()
    start('Shin'+suffix,(x,0,.456))
    rings(boot,[(x,0,.061,.062,.078),(x,0,.171,.05,.06),(x,.01,.342,.07,.074),(x,0,.468,.072,.076)])
    rings(belt,[(x,0,.391,.074,.078),(x,0,.442,.082,.086)])
    rings(boot,[(x,-.058,.023,.069,.136),(x,-.06,.069,.068,.139),(x,-.031,.108,.061,.105),(x,0,.144,.05,.061)])
    rings(ink,[(x,-.06,.002,.071,.14),(x,-.06,.027,.071,.14)])
    finish()
    x=.221*s
    start('Arm'+suffix,(x,0,1.35))
    rings(coat,[(x*1.15,-.079,.916,.043,.045),(x*1.2,-.039,1.005,.061,.059),(x*1.19,0,1.116,.063,.067),(x*1.1,0,1.249,.081,.084),(x,0,1.339,.085,.1),(x,0,1.401,.044,.056)])
    for z,y,m,r in [(.924,-.079,white,.054),(.956,-.067,blue,.062),(.985,-.053,gold,.062),(1.263,0,edge,.087)]:
        rings(m,[(x*(1.1 if z>1.2 else 1.17),y,z+h,r,r) for h in [0,.012 if m==gold else .028]])
    ell(skin,x*1.14,-.097,.871,.039,.045,.077)
    ell(skin,x*1.04,-.135,.886,.016,.02,.038)
    finish()
b.ops.wm.save_as_mainfile(filepath=str(root/'Varen.blend'),compress=True)
b.ops.export_scene.gltf(filepath=str(root/'game'/'varen.glb'),export_format='GLB')
