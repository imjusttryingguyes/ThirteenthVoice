'use strict';
// VERTICAL SLICE 01 · one room, one NPC, a clue chain and an irreversible choice.
// Approved painting & character sprites stay identical to B18. All art decisions are in Git.
const W=1448,H=1086;
const files={room:'../b11/assets/study.webp',closed:'../b11/assets/desk_closed.webp',opened:'../b11/assets/desk_open.webp',marta:'assets/marta.webp',heir:'assets/heir.webp'};
const imgs={};
const app=document.querySelector('#app'),stage=document.querySelector('#stage'),canvas=document.querySelector('#game');
const ctx=canvas.getContext('2d',{alpha:false});
const folio=document.querySelector('#folio'),choicesNode=document.querySelector('#choices'),journal=document.querySelector('#journal');
const dialogTitle=document.querySelector('#dialog-title'),dialogSubtitle=document.querySelector('#dialog-subtitle'),dialogText=document.querySelector('#dialog-text');
const portrait=document.querySelector('#portrait'),speakerLabel=document.querySelector('#speaker-label'),moodLabel=document.querySelector('#mood-label');
const hero={x:575,y:920,facing:1},marta={x:1022,y:755},desk={x:822,y:876,w:415};
const floorOutline=[[28,795],[182,744],[310,724],[500,698],[675,680],[845,691],[1055,675],[1250,681],[1413,718],[1433,1034],[1284,1060],[160,1058],[32,1030]];
const deskPoly=[[623,766],[787,729],[1004,767],[1044,846],[1035,925],[650,933],[610,852]];
const near={marta:{x:1150,y:840},desk:{x:826,y:970},shelves:{x:1175,y:846},window:{x:400,y:780},map:{x:230,y:800}};
const FEET_RADIUS=13;
let started=false,route=[],pending=null,open=false,drawerOpen=false,hover=null,last=performance.now(),walkPhase=0,wideCamera=true;
let runningTo=false,keyRun=false,tabHeld=false,highlightPinned=false,lastClickAt=0,sceneTime='morning',idleT=0,motionSpeed=0;
let dust=[];
let playStart=0,currentRating=null,finishReason=null;
const flags={martaSpoken:false,raidAsked:false,adelaAsked:false,fatherAsked:false,deskSeen:false,drawerSeen:false,inventoryCompared:false,secretOpened:false,shelfSeen:false,mapSeen:false,windowSeen:false,finalDecision:null};
const hotspotDefs=[
 {id:'marta',label:'Марта',x:1022,y:460,rx:112,ry:295,glow:[1022,490,120,300],near:near.marta,important:true},
 {id:'desk',label:'Стол Эдрика',x:820,y:720,rx:217,ry:180,glow:[820,688,210,155],near:near.desk,important:true},
 {id:'shelves',label:'Книжные шкафы',x:1212,y:305,rx:220,ry:245,glow:[1210,325,215,240],near:near.shelves,important:false},
 {id:'window',label:'Окно',x:335,y:320,rx:235,ry:238,glow:[335,300,210,210],near:near.window,important:false},
 {id:'map',label:'Карта на стене',x:118,y:390,rx:116,ry:198,glow:[120,386,110,180],near:near.map,important:false}
];
const localState={speaker:'',mood:''};
// Selection history is UI-only, separate from world knowledge and one-time actions.
// Keyed by stable interaction context + action ID, never by changing Russian labels.
const seenChoices=new Set();
function choiceVisitKey(context,id){return context+':'+id}

const timeLighting={
 morning:{label:'утро',colour:'#f7d8a1',alpha:.065},
 day:{label:'день',colour:'#f7e6bc',alpha:.035},
 evening:{label:'вечер',colour:'#b66d46',alpha:.23},
 night:{label:'ночь',colour:'#223b62',alpha:.48}
};
function resetFlags(){for(const k of Object.keys(flags))flags[k]=k==='finalDecision'?null:false}
function within(x,y,vs){let ok=false;for(let i=0,j=vs.length-1;i<vs.length;j=i++){const a=vs[i],b=vs[j];if((a[1]>y)!=(b[1]>y) && x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0])ok=!ok}return ok}
function isFloorPoint(x,y){
 if(x<32||x>1416||y<665||y>1048)return false;
 if(!within(x,y,floorOutline)||within(x,y,deskPoly))return false;
 // Avoid walking through the stationary NPC herself (nearby dialogue spot remains reachable).
 return Math.hypot((x-marta.x)*.95,(y-marta.y)*1.0)>58;
}
function walkable(x,y){
 if(!isFloorPoint(x,y))return false;
 // A contact patch under the boots, rather than a mathematical point, prevents climbing edges.
 for(const [dx,dy] of [[-FEET_RADIUS,0],[FEET_RADIUS,0],[0,-FEET_RADIUS],[0,FEET_RADIUS]])
  if(!isFloorPoint(x+dx,y+dy))return false;
 return true;
}
function canTraverse(a,b){
 const length=Math.hypot(a.x-b.x,a.y-b.y),n=Math.max(1,Math.ceil(length/10));
 for(let i=1;i<=n;i++)if(!walkable(a.x+(b.x-a.x)*i/n,a.y+(b.y-a.y)*i/n))return false;
 return true;
}
const GRID=34;function cell(p){return[Math.max(0,Math.min(42,Math.floor(p.x/GRID))),Math.max(0,Math.min(31,Math.floor(p.y/GRID)))]}function middle(c){return{x:c[0]*GRID+GRID/2,y:c[1]*GRID+GRID/2}}const hash=c=>c.join(',');
function closest(c){if(walkable(middle(c).x,middle(c).y))return c;let best=null,d=Infinity;for(let y=0;y<32;y++)for(let x=0;x<43;x++){let p=middle([x,y]);if(!walkable(p.x,p.y))continue;let dist=(x-c[0])**2+(y-c[1])**2;if(dist<d){d=dist;best=[x,y]}}return best}
function pathfind(a,b){let start=closest(cell(a)),end=closest(cell(b));if(!start||!end)return[];let q=[start],prev=new Map([[hash(start),null]]);const dirs=[[1,0],[-1,0],[0,1],[0,-1],[1,1],[1,-1],[-1,1],[-1,-1]];let z=0;while(z<q.length){let p=q[z++];if(hash(p)===hash(end))break;for(const d of dirs){let n=[p[0]+d[0],p[1]+d[1]],m=middle(n),k=hash(n);if(n[0]<0||n[0]>42||n[1]<0||n[1]>31||prev.has(k)||!walkable(m.x,m.y))continue;if(d[0]&&d[1]){let p1=middle([n[0],p[1]]),p2=middle([p[0],n[1]]);if(!walkable(p1.x,p1.y)||!walkable(p2.x,p2.y))continue}if(!canTraverse(middle(p),m))continue;prev.set(k,p);q.push(n)}}if(!prev.has(hash(end)))return[];let path=[],n=end;while(hash(n)!==hash(start)){path.push(middle(n));n=prev.get(hash(n))}return path.reverse()}
function goTo(p,cb){
 route=pathfind(hero,p);pending=cb||null;
 if(route.length===0&&pending){
  // Interactions still require a valid nearby reachable position, not a teleport.
  if(Math.hypot(hero.x-p.x,hero.y-p.y)<GRID*1.5){let c=pending;pending=null;c()}
  else pending=null;
 }
}
// Camera never crops approved room in the default mode; dialogue compresses the
// viewport without changing the scene/world coordinates.
function height(y,physical=1){const z=Math.max(0,Math.min(1,(y-520)/500));return 600*(.94+.12*z)*physical}
function transform(){const r=stage.getBoundingClientRect();if(wideCamera){const scale=Math.min(r.width/W,r.height/H);return{scale,ox:(r.width-W*scale)/2,oy:(r.height-H*scale)/2}}
 const scale=Math.max(r.width/W,r.height/H),dx=W*scale-r.width,dy=H*scale-r.height;
 return{scale,ox:Math.max(-dx,Math.min(0,r.width*.5-hero.x*scale)),oy:Math.max(-dy,Math.min(0,r.height*.69-hero.y*scale))};}
function fromClient(x,y){const r=stage.getBoundingClientRect(),t=transform();return{x:(x-r.left-t.ox)/t.scale,y:(y-r.top-t.oy)/t.scale};}
function hotspotAt(p){return hotspotDefs.find(h=>Math.pow((p.x-h.x)/h.rx,2)+Math.pow((p.y-h.y)/h.ry,2)<1)?.id||null}
function clueCount(){return Number(flags.raidAsked)+Number(flags.inventoryCompared)+Number(flags.secretOpened)}
function complete(){return !!(flags.raidAsked&&flags.inventoryCompared&&flags.secretOpened)}
function refreshHUD(){const n=clueCount();document.querySelector('#clue-counter').textContent=`${n}/3`;
 document.querySelector('#objective').textContent=flags.finalDecision?'Решение принято':complete()?'Решить, что делать с находкой':flags.secretOpened?'Узнать, что видела Марта':flags.inventoryCompared?'Проверить скрытое отделение':flags.drawerSeen?'Сопоставить бумаги и следы':flags.deskSeen?'Осмотреть ящики и поговорить с Мартой':'Найти следы ночного обыска';}
function flag(name){flags[name]=true;refreshHUD();if(!journal.hidden)drawJournal()}
function setSpeaker(who,mood){localState.speaker=who;localState.mood=mood;
 const portraits={
  marta:{guarded:['marta_guarded.webp','Настороженная'],stern:['marta_stern.webp','Строгая'],tired:['marta_tired.webp','Уставшая']},
  heir:{alert:['heir_alert.webp','Настороженный'],reflective:['heir_reflective.webp','Раздумье'],resolved:['heir_resolved.webp','Решимость']}
 };
 const actor=portraits[who],v=actor?.[mood]||actor?.[Object.keys(actor)[0]];
 const isPerson=!!v;
 const src=isPerson?`assets/${v[0]}`:`assets/heir_reflective.webp`;
 portrait.src=src;portrait.alt=isPerson?(who==='marta'?'Марта':'Сын канцлера')+' — '+v[1]:'Образ наблюдателя';
 speakerLabel.textContent=who==='marta'?'Марта':who==='heir'?'Сын канцлера':'Запись';
 moodLabel.textContent=isPerson?v[1]:'Наблюдение';
 document.querySelector('#portrait-ornament').textContent=who==='marta'?'✢':who==='heir'?'✦':'❦';
 // Re-trigger painterly fade when emotional state changes.
 portrait.style.animation='none';void portrait.offsetWidth;portrait.style.animation='portrait-appear .34s ease both';
}
function showFolio({title,subtitle='',speaker='heir',mood='reflective',text='',options=[],context='general'}){
 open=true;app.classList.add('interacting');folio.hidden=false;journal.hidden=true;
 dialogTitle.textContent=title;dialogSubtitle.textContent=subtitle;dialogText.textContent=text;setSpeaker(speaker,mood);
 choicesNode.replaceChildren();options.forEach((o,i)=>{
  const b=document.createElement('button'),id=o.id||`choice-${i}`;
  const track=!o.leave&&o.track!==false;
  const key=choiceVisitKey(context,id),seen=track&&seenChoices.has(key);
  b.type='button';b.textContent=o.label;b.dataset.action=id;
  b.setAttribute('aria-label',o.label);
  if(o.leave)b.classList.add('leave');
  if(seen){
    b.classList.add('is-seen');b.dataset.seen='true';
    const notice=context==='marta'?'Уже обсуждали':'Уже осмотрено';
    b.setAttribute('aria-description',notice);
    const mark=document.createElement('span');mark.className='choice-status';mark.textContent='✓ '+notice;
    mark.setAttribute('aria-hidden','true');b.append(mark);
  }
  b.onclick=()=>{if(track)seenChoices.add(key);o.run?.()};
  choicesNode.append(b);
});
 // Restore text scrolling when a different topic is chosen.
 folio.querySelector('.text-column').scrollTop=0;
}
function closeFolio(){open=false;folio.hidden=true;app.classList.remove('interacting');choicesNode.replaceChildren()}
const leave={label:'Вернуться к исследованию',id:'leave',leave:true,run:closeFolio};
function talkToMarta(text=null,mood='guarded'){
 flag('martaSpoken');
 const opts=[
 {id:'raid',label:'Что случилось во время обыска?',run:()=>{flag('raidAsked');talkToMarta('«Пришли ночью. Потребовали ключи, перевернули кабинет. Никто не сказал, что искали. Перед королевской печатью мои ключи ничего не стоят».','stern')}},
 {id:'adela',label:'Где Адела Весс?',run:()=>{flag('adelaAsked');talkToMarta('«Ушла ещё до рассвета. С дорожной сумкой, будто знала, что назад не вернётся. Сказала только: уладить дела вашего отца».','tired')}},
 {id:'father',label:'Каким отец был дома?',run:()=>{flag('fatherAsked');talkToMarta('«Он мог не замечать людей неделями. Но когда кухарка заболела, вызвал лучшего лекаря и оплатил лечение. А наутро забыл спросить, как она».','tired')}
 }];
 if(flags.secretOpened){opts.push({id:'letter',label:'В тайнике пропало письмо. Вы что-нибудь знаете?',run:()=>talkToMarta('«В тот ящик я никогда не заглядывала. Эдрик не любил чужих рук рядом с его бумагами. Но вчера один из обыскивающих знал, куда смотреть. Этого я не забуду».','stern')})}
 if(complete())opts.push({id:'decision',label:'Решить, что делать с находкой',track:false,run:finalChoiceMenu});
 opts.push(leave);
 showFolio({context:'marta',title:'Марта',subtitle:'Экономка дома Варенов',speaker:'marta',mood,text:text|| (flags.martaSpoken&&flags.raidAsked?'Марта сводит брови. «Вы хотели ещё о чём-то спросить?»':'Марта ровняет края бумаг и поднимает глаза.\n«Вы рано вернулись. Я думала, сегодня вам будет не до кабинета».'),options:opts});
}
function deskMenu(text=null){
 const opts=[{id:'inspect',label:'Осмотреть поверхность',run:()=>{flag('deskSeen');deskMenu('Под рукой — вмятины от тяжёлых предметов и свежие царапины. Кто-то двигал ящики, но, кажется, не нашёл всего.')}}];
 opts.push({id:drawerOpen?'drawer-close':'drawer',track:!drawerOpen,label:drawerOpen?'Закрыть обычный ящик':'Открыть обычный ящик',run:()=>{drawerOpen=!drawerOpen;if(drawerOpen)flag('drawerSeen');deskMenu(drawerOpen?'Внутри обычного ящика осталась официальная опись. Она перечисляет три вскрытых хранилища. На её полях — пометки чужой рукой. Это не тайник.':'Обычный ящик закрывается с глухим щелчком.')}});
 if(flags.drawerSeen&&flags.deskSeen)opts.push({id:'compare',label:'Сверить опись со следами обыска',run:()=>{flag('inventoryCompared');deskMenu('В описи значатся три вскрытых хранилища, но следы говорят о большем. Один ящик обошли в официальном отчёте.')}});
 if(flags.inventoryCompared)opts.push({id:'secret',label:flags.secretOpened?'Ещё раз заглянуть в тайник':'Проверить потайное отделение',run:()=>{flag('secretOpened');deskMenu('Под боковой кромкой — знакомая пружина. За створкой пусто. На более светлом дереве ясно виден прямоугольник: здесь лежал конверт. Его забрали. Кто-то знал о тайнике до обыска.')}});
 opts.push(leave);
 showFolio({context:'desk',title:'Стол Эдрика',subtitle:'Записи · печати · повреждённые ящики',speaker:'heir',mood:'reflective',text:text||'Здесь прежде не было ни одного листа не на своём месте. Теперь стол словно пытается скрыть, что делали с ним ночью.',options:opts});
}
function shelvesMenu(text=null){
 flag('shelfSeen');
 showFolio({context:'shelves',title:'Книжные шкафы',subtitle:'Не всё на своих полках',speaker:'heir',mood:'reflective',text:text||'Книжные ряды выглядят почти нетронутыми. Но внизу зияет пустота шириной с тонкий шкаф. В официальной описи о нём ни слова.',options:[{id:'shelf-note',label:'Запомнить отсутствие шкафа',run:()=>shelvesMenu('Ты проводишь рукой по пыльному полу. Доски здесь светлее — шкаф перенесли недавно. Ещё одна деталь, которой нет в отчёте.')},leave]});
}
function mapMenu(){flag('mapSeen');showFolio({context:'map',title:'Карта и бумаги',subtitle:'Наметки на границе владений',speaker:'heir',mood:'alert',text:'Пальцем отец вёл по этой карте линии, о которых никогда не говорил за ужином. Сегодня они похожи на пути, по которым ему уже не дадут пройти.',options:[leave]});}
function windowMenu(){flag('windowSeen');showFolio({context:'window',title:'Окно',subtitle:'Холодный сад за стеклом',speaker:'heir',mood:'reflective',text:'За стеклом — голые кусты и мокрые дорожки. Издалека доносится похоронный колокол: столицу постепенно заставляют привыкать к отсутствию короля.',options:[leave]});}
function finalChoiceMenu(){
 if(!complete())return talkToMarta('«Вы ещё не знаете достаточно, чтобы решить, кому верить».','stern');
 showFolio({context:'final',title:'Кому принадлежит правда?',subtitle:'Решение необратимо для этого эпизода',speaker:'heir',mood:'resolved',text:'Письмо исчезло из тайника, который должен был быть известен немногим. Марта видела обыск. Опись говорит не всю правду.\n\nЧто ты сделаешь с этой находкой?',options:[
 {id:'confide',label:'Рассказать Марте всё и попросить помощи',run:()=>finish('confide')},
 {id:'hide',label:'Скрыть находку до лучших времён',run:()=>finish('hide')},
 {id:'pressure',label:'Потребовать от Марты назвать виновного',run:()=>finish('pressure')},
 {id:'back',label:'Я пока не готов решать',leave:true,run:()=>talkToMarta(null,'guarded')}]});
}
const endings={
 confide:{title:'Доверие',trust:'+2',text:'Марта выслушивает тебя молча, снимает с пояса связку ключей и кладёт её на стол. «Я знаю этот дом. Если кто-то вошёл туда, куда не должен был, мы это выясним вместе». Ты уходишь без письма, но больше не один.'},
 hide:{title:'Секрет',trust:'−1',text:'Ты складываешь опись и возвращаешь бумаги на место. Марта смотрит слишком пристально, чтобы поверить в твоё спокойствие. У тебя есть зацепка — и ни одного человека, которому ты решился её доверить.'},
 pressure:{title:'Повиновение',trust:'−3',text:'«В этом доме я не называла людей виновными без доказательств», — отвечает Марта. Она подтверждает время обыска, но отходит от стола. Власть твоего имени ещё действует. Доверие — уже нет.'}
};
function finish(decision){flag('finalDecision');flags.finalDecision=decision;closeFolio();finishReason=endings[decision];const elapsed=Math.max(1,Math.round((performance.now()-playStart)/60000));
 document.querySelector('#ending-narrative').textContent=finishReason.text;
 document.querySelector('#ending-details').textContent=`Решение: ${finishReason.title} · Доверие Марты: ${finishReason.trust} · Улики: ${clueCount()}/3 · Осмотрено дополнительных объектов: ${Number(flags.shelfSeen)+Number(flags.mapSeen)+Number(flags.windowSeen)} · Время прохождения: ~${elapsed} мин.`;
 document.querySelector('#ending').hidden=false;}
function actOn(who,run=false){closeFolio();journal.hidden=true;runningTo=run;goTo(near[who],()=>{
  if(who==='marta')talkToMarta();else if(who==='desk')deskMenu();else if(who==='shelves')shelvesMenu();else if(who==='window')windowMenu();else if(who==='map')mapMenu();
 });}
function drawJournal(){const items=[];
 if(flags.raidAsked)items.push('Ночной обыск проводился под королевской печатью. Марта не знает, что именно искали.');
 if(flags.drawerSeen)items.push('В обычном ящике лежит официальная опись трёх вскрытых хранилищ.');
 if(flags.inventoryCompared)items.push('Опись не совпадает со следами: есть неучтённое отделение.');
 if(flags.secretOpened)items.push('Потайной ящик пуст. На дне остался светлый след исчезнувшего конверта.');
 if(flags.adelaAsked)items.push('Адела Весс ушла до рассвета, сказав, что уладит дела Эдрика.');
 if(flags.shelfSeen)items.push('Один книжный шкаф отсутствует в описи; на полу заметен его недавний след.');
 const root=document.querySelector('#journal-body');root.replaceChildren();
 const h=document.createElement('h3');h.textContent='Цель';root.append(h);const p=document.createElement('p');p.textContent=document.querySelector('#objective').textContent;root.append(p);
 const h2=document.createElement('h3');h2.textContent='Подтверждённое';root.append(h2);const ul=document.createElement('ul');
 if(!items.length){const li=document.createElement('li');li.textContent='Пока лишь последствия ночного обыска.';ul.append(li)}
 else items.forEach(t=>{const li=document.createElement('li');li.textContent=t;ul.append(li)});
 root.append(ul);const note=document.createElement('p');note.textContent='Наблюдения — ещё не доказательства. Не превращай предположение в факт.';root.append(note);
}
function toggleJournal(){if(open)closeFolio();journal.hidden=!journal.hidden;if(!journal.hidden)drawJournal()}
function setTimeOfDay(name){sceneTime=name;document.querySelector('#light-button').textContent=`Свет: ${timeLighting[name].label}`;}
function nextLighting(){const phases=Object.keys(timeLighting);setTimeOfDay(phases[(phases.indexOf(sceneTime)+1)%phases.length])}
function reset(){hero.x=575;hero.y=920;hero.facing=1;route=[];pending=null;runningTo=false;drawerOpen=false;hover=null;dust=[];resetFlags();seenChoices.clear();closeFolio();journal.hidden=true;document.querySelector('#ending').hidden=true;playStart=performance.now();currentRating=null;setTimeOfDay('morning');refreshHUD();}
const keys=new Set();
window.addEventListener('keydown',e=>{
 if(['Tab','ArrowUp','ArrowDown','ArrowLeft','ArrowRight',' '].includes(e.key)&&started&&!open){e.preventDefault()}
 if(e.key==='Tab'&&started&&!open){tabHeld=true;document.querySelector('#tab-hint').hidden=false;return}
 if(e.key==='Escape'){closeFolio();journal.hidden=true;return}
 if(e.key.toLowerCase()==='j'&&started&&!open){toggleJournal();return}
 if(e.key.toLowerCase()==='h'&&started&&!open){highlightPinned=!highlightPinned;return}
 if(['Shift','ShiftLeft','ShiftRight'].includes(e.key))keyRun=true;
 keys.add(e.key.toLowerCase());
});
window.addEventListener('keyup',e=>{keys.delete(e.key.toLowerCase());if(e.key==='Tab'){tabHeld=false;document.querySelector('#tab-hint').hidden=true}if(e.key==='Shift')keyRun=false});
window.addEventListener('blur',()=>{keys.clear();keyRun=false;tabHeld=false;document.querySelector('#tab-hint').hidden=true});
canvas.addEventListener('pointermove',e=>{if(!started)return;hover=hotspotAt(fromClient(e.clientX,e.clientY));canvas.style.cursor=hover?'pointer':'crosshair'});
canvas.addEventListener('pointerleave',()=>{hover=null});
canvas.addEventListener('pointerdown',e=>{if(!started||flags.finalDecision)return;const p=fromClient(e.clientX,e.clientY);const who=hotspotAt(p),now=performance.now();const run=now-lastClickAt<330||keyRun;lastClickAt=now;
 if(who)actOn(who,run);else{closeFolio();journal.hidden=true;runningTo=run;goTo(p)}
});
function step(dt){if(!started||flags.finalDecision)return;idleT+=dt;
 const dx=Number(keys.has('d')||keys.has('arrowright'))-Number(keys.has('a')||keys.has('arrowleft'));
 const dy=Number(keys.has('s')||keys.has('arrowdown'))-Number(keys.has('w')||keys.has('arrowup'));
 let vx=0,vy=0;
 if(dx||dy){if(open)closeFolio();if(!journal.hidden)journal.hidden=true;route=[];pending=null;runningTo=false;const m=Math.hypot(dx,dy);vx=dx/m;vy=dy/m}
 else if(route.length){const p=route[0],dist=Math.hypot(p.x-hero.x,p.y-hero.y);if(dist<8){route.shift();if(!route.length&&pending){const cb=pending;pending=null;cb()}return}vx=(p.x-hero.x)/dist;vy=(p.y-hero.y)/dist}
 if(vx||vy){const running=keyRun||runningTo;const speed=running?435:225;const x=hero.x+vx*speed*dt,y=hero.y+vy*speed*dt;
  if(canTraverse(hero,{x,y})){hero.x=x;hero.y=y}else if(canTraverse(hero,{x,y:hero.y})){hero.x=x;route=[]}else if(canTraverse(hero,{x:hero.x,y})){hero.y=y;route=[]}else{route=[];pending=null}
  hero.facing=vx<-.05?-1:vx>.05?1:hero.facing;
  walkPhase+=dt*(running?16:10);motionSpeed=running?1.65:1;
  if(running&&Math.random()<dt*9){dust.push({x:hero.x+(Math.random()-.5)*24,y:hero.y+1,r:2+Math.random()*4,life:.65})}
 }else motionSpeed*=Math.max(0,1-dt*7);
 dust.forEach(p=>{p.y-=dt*9;p.life-=dt});dust=dust.filter(p=>p.life>0);
}
function drawSprite(img,x,foot,h,mirror=false,bob=0,tilt=0){if(!img)return;const w=h*img.width/img.height;ctx.save();ctx.translate(x,foot);ctx.rotate(tilt);if(mirror)ctx.scale(-1,1);ctx.drawImage(img,-w/2,-h+bob,w,h);ctx.restore()}
function shadow(x,y,h){ctx.save();ctx.fillStyle='rgba(19,18,14,.34)';ctx.beginPath();ctx.ellipse(x,y+3,h*.16,h*.042,0,0,Math.PI*2);ctx.fill();ctx.restore()}
function lightingOverlay(){const l=timeLighting[sceneTime];ctx.save();ctx.globalAlpha=l.alpha;ctx.fillStyle=l.colour;ctx.fillRect(0,0,W,H);if(sceneTime==='evening'||sceneTime==='night'){
  const beam=ctx.createLinearGradient(0,0,680,940);beam.addColorStop(0,sceneTime==='night'?'#a7bdd5':'#ffcc82');beam.addColorStop(.65,'rgba(255,255,255,0)');ctx.globalAlpha=sceneTime==='night'?.15:.2;ctx.fillStyle=beam;ctx.fillRect(0,0,850,990)
 }ctx.restore()}
function drawHotspot(h,active){const [x,y,rx,ry]=h.glow;ctx.save();const intensity=active?.9:.7;ctx.lineWidth=active?4:2.5;ctx.strokeStyle=active?'#f7e8a5':'#e8d49bd1';ctx.shadowColor='#f8d88b';ctx.shadowBlur=active?20:10;ctx.setLineDash(active?[]:[9,7]);ctx.beginPath();ctx.ellipse(x,y,rx,ry,-.04,0,Math.PI*2);ctx.stroke();ctx.setLineDash([]);ctx.shadowBlur=0;
 const text=h.label;ctx.font='bold 23px Georgia';const width=ctx.measureText(text).width+28;
 const tx=Math.min(W-width-10,Math.max(12,x-width/2)),ty=Math.max(35,y-ry-22);
 ctx.fillStyle='#273027ed';ctx.fillRect(tx,ty-26,width,35);ctx.strokeStyle='#d6c08e';ctx.lineWidth=1.2;ctx.strokeRect(tx,ty-26,width,35);ctx.fillStyle='#fff1cb';ctx.fillText(text,tx+14,ty-2);ctx.restore()}
function render(){const r=stage.getBoundingClientRect();if(!r.width||!r.height||!imgs.room)return;
 const dpr=Math.min(devicePixelRatio||1,1.65),cw=Math.round(r.width*dpr),ch=Math.round(r.height*dpr);if(canvas.width!==cw||canvas.height!==ch){canvas.width=cw;canvas.height=ch}
 const t=transform();ctx.setTransform(dpr,0,0,dpr,0,0);ctx.fillStyle='#242722';ctx.fillRect(0,0,r.width,r.height);
 if(wideCamera&&(t.ox>0||t.oy>0)){ctx.save();ctx.filter='blur(30px) brightness(.46)';ctx.drawImage(imgs.room,-45,-45,r.width+90,r.height+90);ctx.restore()}
 ctx.translate(t.ox,t.oy);ctx.scale(t.scale,t.scale);ctx.drawImage(imgs.room,0,0,W,H);
 const actors=[
  {d:marta.y,render(){const h=height(marta.y,.94);const breath=Math.sin(idleT*1.45)*2.2;shadow(marta.x,marta.y,h);drawSprite(imgs.marta,marta.x,marta.y,h,false,breath,Math.sin(idleT*.6)*.003)}},
  {d:desk.y,render(){const im=drawerOpen?imgs.opened:imgs.closed;ctx.drawImage(im,desk.x-desk.w/2,desk.y-desk.w*im.height/im.width,desk.w,desk.w*im.height/im.width)}},
  {d:hero.y,render(){const h=height(hero.y),sway=Math.sin(walkPhase)*.009*motionSpeed,bob=motionSpeed?Math.abs(Math.sin(walkPhase))*5*motionSpeed:Math.sin(idleT*1.9)*1.5;shadow(hero.x,hero.y,h);drawSprite(imgs.heir,hero.x,hero.y,h,hero.facing<0,bob,sway)}}
 ];actors.sort((a,b)=>a.d-b.d).forEach(a=>a.render());
 dust.forEach(p=>{ctx.save();ctx.globalAlpha=p.life*.27;ctx.fillStyle='#bba889';ctx.beginPath();ctx.arc(p.x,p.y,p.r,0,Math.PI*2);ctx.fill();ctx.restore()});
 lightingOverlay();
 hotspotDefs.forEach(h=>{if(started&&(tabHeld||highlightPinned||hover===h.id))drawHotspot(h,hover===h.id)});
 ctx.setTransform(1,0,0,1,0,0);
}
function tick(now){const dt=Math.min(.045,(now-last)/1000);last=now;step(dt);render();requestAnimationFrame(tick)}
function beginGame(){started=true;document.querySelector('#opening').hidden=true;reset()}
document.querySelector('#close-folio').onclick=closeFolio;
document.querySelector('#journal-button').onclick=toggleJournal;document.querySelector('#close-journal').onclick=()=>journal.hidden=true;
document.querySelector('#reset-button').onclick=reset;
document.querySelector('#light-button').onclick=nextLighting;
document.querySelector('#restart-ending').onclick=reset;
document.querySelector('#rating').addEventListener('click',e=>{const b=e.target.closest('button[data-rating]');if(!b)return;currentRating=Number(b.dataset.rating);document.querySelectorAll('#rating button').forEach(btn=>btn.classList.toggle('selected',btn===b))});
document.querySelector('#copy-report').onclick=async()=>{
 const text=`Тринадцатый голос — вертикальный срез 01\nРешение: ${finishReason?.title}\nУлики: ${clueCount()}/3\nДополнительные объекты: ${Number(flags.shelfSeen)+Number(flags.mapSeen)+Number(flags.windowSeen)}\nОценка интереса: ${currentRating??'не выставлена'}/5`;
 try{await navigator.clipboard.writeText(text);document.querySelector('#copy-message').textContent='Отчёт скопирован — можно прислать его в чат.'}
 catch{document.querySelector('#copy-message').textContent=text;}
};
Promise.all(Object.entries(files).map(([key,src])=>new Promise((resolve,reject)=>{
 const img=new Image();img.onload=()=>{imgs[key]=img;resolve()};img.onerror=()=>reject(new Error('Не загрузился ресурс: '+src));img.src=src;
}))).then(()=>{const button=document.querySelector('#begin');button.disabled=false;button.textContent='Войти в кабинет';button.onclick=beginGame;requestAnimationFrame(tick)}).catch(e=>{
 const box=document.querySelector('.opening-book');const p=document.createElement('p');p.textContent='Ошибка загрузки иллюстраций: '+e.message+'. Для публичной версии все изображения должны быть на одной странице Pages.';box.append(p);
});
