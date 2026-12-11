import { chromium } from 'playwright';
import fs from 'node:fs/promises';

const browser=await chromium.launch({headless:true});
const page=await browser.newPage({viewport:{width:1536,height:824}});
const errors=[];
page.on('pageerror',e=>errors.push(String(e)));
page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
try{
 await page.goto('http://127.0.0.1:8771/playtest/b18/index.html',{waitUntil:'load'});
 await page.waitForFunction(()=>Object.keys(imgs).length===5,{timeout:20000});
 // Pixel regression: parchment was embedded as opaque alpha between Marta's arm and waist.
 const matte=await page.evaluate(()=>{
  function alphaAt(img,x,y){const c=document.createElement('canvas');c.width=img.width;c.height=img.height;
   const g=c.getContext('2d',{willReadFrequently:true});g.drawImage(img,0,0);return g.getImageData(x,y,1,1).data[3];}
  return {martaWaist:alphaAt(imgs.marta,90,320),martaWaistLower:alphaAt(imgs.marta,90,340),
   heirHairEdge:alphaAt(imgs.heir,145,1),martaFace:alphaAt(imgs.marta,160,120)};
 });
 if(matte.martaWaist>25||matte.martaWaistLower>25||matte.heirHairEdge>25||matte.martaFace<220)
  throw Error('Character alpha cleanup regressed: '+JSON.stringify(matte));
 await page.getByRole('button',{name:'Войти в кабинет'}).click();
 const before=await page.evaluate(()=>{
  const t=transform(),r=stage.getBoundingClientRect();
  return {wideCamera,hidden:pane.hidden,w:r.width,h:r.height,s:t.scale,ox:t.ox,oy:t.oy,
   desk:desk.w,martaH:height(marta.y,.94),heroH:height(hero.y),
   floor:walkable(hero.x,hero.y),window:walkable(530,530),sill:walkable(490,590),
   wall:walkable(320,300),shelf:walkable(1250,320),blockedDesk:walkable(822,850),
   deskNear:walkable(near.desk.x,near.desk.y),martaNear:walkable(near.marta.x,near.marta.y)};
 });
 if(!before.wideCamera||!before.hidden||!before.floor)throw Error('Room-first camera or start position invalid');
 if(before.desk!==415||before.heroH<580||before.martaH<530)throw Error('B18 scale regression');
 if(before.window||before.sill||before.wall||before.shelf||before.blockedDesk)throw Error('Wall/sill/furniture incorrectly walkable');
 if(!before.deskNear||!before.martaNear)throw Error('Interaction approach point blocked');
 if(before.ox < -1||before.oy< -1||before.ox+1448*before.s>before.w+1||before.oy+1086*before.s>before.h+1)
   throw Error('Entire approved room does not fit viewport');
 await fs.mkdir('build/screenshots',{recursive:true});
 await page.screenshot({path:'build/screenshots/b18-room-full-1536.png'});
 await page.getByRole('button',{name:'Камера: обзор'}).click();
 const zoom=await page.evaluate(()=>transform().scale);
 if(zoom<=before.s*1.12)throw Error('Optional close camera not working');
 await page.getByRole('button',{name:'Камера: крупная'}).click();
 // A click into a solid wall must resolve to a safe walkable floor point.
 await page.evaluate(()=>goTo({x:490,y:320}));
 await page.waitForTimeout(5000);
 const edge=await page.evaluate(()=>({hero:{x:hero.x,y:hero.y},onFloor:walkable(hero.x,hero.y)}));
 if(!edge.onFloor||edge.hero.y<665)throw Error('Pathfinder took hero onto windowsill/wall');
 await page.evaluate(()=>actOn('desk'));
 await page.getByRole('button',{name:'Открыть обычный ящик'}).waitFor({timeout:20000});
 await page.waitForTimeout(300);
 const dialog=await page.evaluate(()=>({open:!pane.hidden,scene:stage.getBoundingClientRect().width,app:app.getBoundingClientRect().width,t:transform()}));
 if(!dialog.open||dialog.scene>dialog.app*.83)throw Error('Right contextual panel failed');
 if(dialog.t.ox< -1||dialog.t.oy < -1)throw Error('Context camera unnecessarily crops the room');
 await page.screenshot({path:'build/screenshots/b18-desk-interaction.png'});
 await page.getByRole('button',{name:'Открыть обычный ящик'}).click();
 if(!await page.evaluate(()=>drawerOpen))throw Error('Regular drawer failed');
 await page.getByRole('button',{name:'Осмотреть поверхность'}).click();
 await page.getByRole('button',{name:'Сверить опись со следами'}).click();
 await page.getByRole('button',{name:'Проверить скрытое отделение'}).waitFor({timeout:1000});
 await page.getByRole('button',{name:'Отойти от стола'}).click();
 if(!await page.evaluate(()=>pane.hidden))throw Error('Panel failed to hide');
 await page.evaluate(()=>actOn('marta'));
 await page.getByRole('button',{name:'Что случилось во время обыска?'}).waitFor({timeout:20000});
 await page.screenshot({path:'build/screenshots/b18-marta-interaction.png'});
 await page.keyboard.press('Escape');
 if(!await page.evaluate(()=>pane.hidden))throw Error('Esc failed');
 await page.setViewportSize({width:1920,height:1080});await page.waitForTimeout(180);
 const big=await page.evaluate(()=>({t:transform(),r:stage.getBoundingClientRect()}));
 if(big.t.ox< -1||big.t.oy< -1||big.t.ox+1448*big.t.scale>big.r.width+1||big.t.oy+1086*big.t.scale>big.r.height+1)
  throw Error('Full-room camera crops 1920x1080');
 await page.screenshot({path:'build/screenshots/b18-room-full-1920.png'});
 await page.setViewportSize({width:390,height:844});await page.evaluate(()=>martaMenu());await page.waitForTimeout(150);
 await page.screenshot({path:'build/screenshots/b18-mobile-dialogue.png'});
 if(errors.length)throw Error('Browser errors: '+errors.join(' | '));
 console.log('B18 PASS: full-room camera, 415 desk, collision walkable floor, pathfinding, Marta, separate drawer/secret, mobile, no JS errors');
}finally{await browser.close()}
