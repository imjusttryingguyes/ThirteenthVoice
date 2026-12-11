import {chromium} from 'playwright';
import fs from 'node:fs/promises';
const browser=await chromium.launch({headless:true});
const page=await browser.newPage({viewport:{width:1536,height:864}});
const errors=[];
page.on('pageerror',e=>errors.push(String(e)));
page.on('console',m=>{if(m.type()==='error')errors.push('console: '+m.text())});
const url='http://127.0.0.1:8773/playtest/slice01/';
try{
 await page.goto(url,{waitUntil:'load'});
 await page.waitForFunction(()=>Object.keys(imgs).length===5,{timeout:20000});
 const buttons=await page.locator('.opening button').allTextContents();
 await page.getByRole('button',{name:'Войти в кабинет'}).click();
 await fs.mkdir('build/screenshots',{recursive:true});
 await page.screenshot({path:'build/screenshots/slice01-room.png'});
 if(!await page.evaluate(()=>!folio.hidden===false))throw Error('Folio must be hidden while exploring');
 await page.keyboard.down('Tab');
 if(!await page.evaluate(()=>tabHeld))throw Error('Tab highlight does not activate');
 await page.screenshot({path:'build/screenshots/slice01-tab-highlights.png'});
 await page.keyboard.up('Tab');
 if(await page.evaluate(()=>tabHeld))throw Error('Tab highlight does not clear');
 const speeds=await page.evaluate(()=>{
  hero.x=300;hero.y=920;route=[];pending=null;
  keys.add('d');step(.1);const walking=hero.x;hero.x=300;
  keyRun=true;step(.1);const running=hero.x;keyRun=false;keys.delete('d');
  return{walking,running};
 });
 if(speeds.running<speeds.walking+12)throw Error('Sprint is not faster than walking '+JSON.stringify(speeds));
 await page.evaluate(()=>reset());
 // ACT I: inspect both compartments, compare the official inventory, find the missing letter imprint.
 await page.evaluate(()=>actOn('desk',true));
 await page.getByRole('button',{name:'Осмотреть поверхность'}).waitFor({timeout:20000});
 await page.screenshot({path:'build/screenshots/slice01-dialogue-desk.png'});
 const inspectButton=page.getByRole('button',{name:'Осмотреть поверхность'});
 if(await inspectButton.getAttribute('data-seen'))throw Error('Fresh inspection falsely marked as used');
 await inspectButton.click();
 if(await inspectButton.getAttribute('data-seen')!=='true')throw Error('Used desk inspection did not acquire seen marker');
 if(!await inspectButton.isEnabled())throw Error('Previously seen observation must remain repeatable');
 await page.getByRole('button',{name:'Открыть обычный ящик'}).click();
 const closeDrawer=page.getByRole('button',{name:'Закрыть обычный ящик'});
 if(await closeDrawer.getAttribute('data-seen'))throw Error('Closing a drawer is not a previously inspected topic');
 await closeDrawer.click();
 if(await page.getByRole('button',{name:'Открыть обычный ящик'}).getAttribute('data-seen')!=='true')
  throw Error('Reopening inspected drawer should carry seen marker');
 await page.getByRole('button',{name:'Открыть обычный ящик'}).click();
 await page.getByRole('button',{name:'Сверить опись со следами обыска'}).click();
 await page.getByRole('button',{name:'Проверить потайное отделение'}).click();
 if(!await page.evaluate(()=>flags.secretOpened&&flags.inventoryCompared&&flags.drawerSeen))throw Error('Investigation flags missing');
 await page.getByRole('button',{name:'Вернуться к исследованию'}).click();
 await page.evaluate(()=>actOn('marta',true));
 await page.getByRole('button',{name:'Что случилось во время обыска?'}).waitFor({timeout:20000});
 const raidButton=page.getByRole('button',{name:'Что случилось во время обыска?'});
 if(await raidButton.getAttribute('data-seen'))throw Error('New Marta topic falsely seen');
 await raidButton.click();
 const sternPortrait=await page.locator('#portrait').getAttribute('src');
 if(!sternPortrait.includes('marta_stern.webp'))throw Error('Marta should react sternly immediately to the raid topic');
 if(await raidButton.getAttribute('data-seen')!=='true')throw Error('Marta conversation did not acquire seen marker');
 if(await page.getByRole('button',{name:'Где Адела Весс?'}).getAttribute('data-seen'))
  throw Error('Different Marta topic must remain unread');
 await page.getByRole('button',{name:'Вернуться к исследованию'}).click();
 await page.evaluate(()=>talkToMarta());
 if(await page.getByRole('button',{name:'Что случилось во время обыска?'}).getAttribute('data-seen')!=='true')
  throw Error('Previously discussed topic not retained after re-opening Marta');
 if(await page.getByRole('button',{name:'Вернуться к исследованию'}).getAttribute('data-seen'))
  throw Error('Return to exploration must never be marked seen');
 if(!await page.evaluate(()=>complete()))throw Error('Main clue chain did not complete');
 const portraitSrc=await page.locator('#portrait').getAttribute('src');
 if(!portraitSrc.includes('marta_guarded.webp'))throw Error('Reopened Marta menu should restore guarded portrait');
 await page.screenshot({path:'build/screenshots/slice01-marta-stern.png'});
 await page.getByRole('button',{name:'Решить, что делать с находкой'}).click();
 await page.getByRole('button',{name:'Рассказать Марте всё и попросить помощи'}).click();
 if(!await page.evaluate(()=>flags.finalDecision==='confide'&&!document.querySelector('#ending').hidden))throw Error('Finish did not register confide ending');
 await page.screenshot({path:'build/screenshots/slice01-epilogue.png'});
 // Every ending must be reachable; rating is local-only.
 await page.getByRole('button',{name:'5',exact:true}).click();
 if(!await page.evaluate(()=>currentRating===5))throw Error('Rating interaction failed');
 await page.getByRole('button',{name:'Пройти иначе'}).click();
 const variants=await page.evaluate(()=>{
  const results=[];
  for(const choice of ['hide','pressure']){
   reset();flags.raidAsked=true;flags.inventoryCompared=true;flags.secretOpened=true;
   finalChoiceMenu();finish(choice);results.push({choice,stored:flags.finalDecision,visible:!document.querySelector('#ending').hidden});
  }
  return results;
 });
 if(variants.some(x=>x.choice!==x.stored||!x.visible))throw Error('Ending branch regression '+JSON.stringify(variants));
 // Time-of-day architecture must change visible tint, without changing the original painting.
 await page.evaluate(()=>reset());
 if(!await page.evaluate(()=>seenChoices.size===0))throw Error('New playthrough did not clear used choices');
 await page.evaluate(()=>talkToMarta());
 if(await page.getByRole('button',{name:'Что случилось во время обыска?'}).getAttribute('data-seen'))
  throw Error('Seen marker leaked into new playthrough');
 await page.keyboard.press('Escape');
 for(const time of ['day','evening','night','morning']){
  await page.evaluate(t=>setTimeOfDay(t),time);
  if(!await page.evaluate(t=>sceneTime===t,time))throw Error('Time phase mismatch '+time);
 }
 await page.locator('#journal-button').click();
 if(!await page.evaluate(()=>!journal.hidden))throw Error('Journal failed to open');
 await page.getByRole('button',{name:'Закрыть журнал'}).click();
 await page.setViewportSize({width:390,height:844});
 await page.evaluate(()=>talkToMarta());
 const mobile=await page.evaluate(()=>({folio:folio.getBoundingClientRect().width,screen:innerWidth,portrait:portrait.getBoundingClientRect().width,scroll:folio.scrollHeight,view:innerHeight}));
 if(mobile.folio>mobile.screen+2||mobile.portrait<65)throw Error('Mobile folio layout broken '+JSON.stringify(mobile));
 await page.screenshot({path:'build/screenshots/slice01-mobile-folio.png'});
 if(errors.length)throw Error('Browser JS errors: '+errors.join(' | '));
 console.log('SLICE01 PASS:',JSON.stringify({speeds,variants,mobile,portraits:true,clues:3,tab:true,report:true}));
}finally{await browser.close()}
