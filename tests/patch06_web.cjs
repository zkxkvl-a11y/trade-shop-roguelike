const fs=require('node:fs');
const assert=require('node:assert/strict');
module.exports=async(browser,url,stage,current)=>{
 const p=await browser.newPage({viewport:{width:360,height:800},hasTouch:true,isMobile:true,deviceScaleFactor:1});
 current(p);await p.bringToFront();const errors=[];
 p.on('pageerror',e=>errors.push(String(e)));p.on('console',m=>{if(m.type()==='error'||/SCRIPT ERROR|Parse Error/.test(m.text()))errors.push(m.text())});
 const ready=async()=>{await p.locator('#status').waitFor({state:'detached',timeout:60000});await p.waitForFunction(()=>document.querySelector('#canvas')?.dataset.hanmokInputReady==='1'&&document.querySelector('#canvas')?.dataset.hanmokUi);await p.waitForTimeout(150)};
 const ui=()=>p.evaluate(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi));
 const saved=()=>p.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 const cdp=await p.context().newCDPSession(p);
 const swipe=async(sc,dy)=>{
  const g=await ui(),box=await p.locator('#canvas').boundingBox();
  const x=box.x+(sc.x+sc.w*.5)/g.canvas[0]*box.width,y=box.y+(sc.y+sc.h*.72)/g.canvas[1]*box.height;
  await cdp.send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y,id:0}]});
  for(let i=1;i<=8;i++){
   await cdp.send('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x,y:y+dy*i/8,id:0}]});await p.waitForTimeout(20);
  }
  await cdp.send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});await p.waitForTimeout(260);
 };
 const tap=async(predicate)=>{
  let g=await ui(),b=g.buttons.find(predicate);assert(b,'Touch target exists');
  for(let i=0;i<8;i++){
   const sc=g.scrolls.find(x=>x.name===b.scroll);
   if(!sc || (b.y>sc.y+10 && b.y<sc.y+sc.h-10))break;
   const box=await p.locator('#canvas').boundingBox();
   await swipe(sc,Math.max(-sc.h*.45,Math.min(sc.h*.45,(sc.y+sc.h*.5-b.y)))/g.canvas[1]*box.height);
   g=await ui();b=g.buttons.find(predicate);assert(b,'Touch target retained');
  }
  const box=await p.locator('#canvas').boundingBox();
  await p.touchscreen.tap(box.x+b.x/g.canvas[0]*box.width,box.y+b.y/g.canvas[1]*box.height);await p.waitForTimeout(250);
 };
 const load=async(file)=>{
  const data=JSON.parse(fs.readFileSync(file,'utf8'));
  await p.evaluate(d=>{localStorage.setItem('hanmok_shop_v1',JSON.stringify(d));localStorage.removeItem('hanmok_shop_v1_backup')},data);
  await p.reload();await ready();await tap(b=>b.text.startsWith('이어 하기'));return data;
 };
 await p.goto(url);await ready();
 for(const [w,h] of [[320,568],[360,800],[412,915],[768,900]]){
  stage('p6 touch '+w+'x'+h);await p.setViewportSize({width:w,height:h});await load('build/synergy-save.json');
  await tap(b=>b.name==='InventoryAnchor');
  let g=await ui(),sc=g.scrolls.find(x=>x.name==='InventoryScroll');assert(sc,'Inventory opened by touch');
  const before=await saved(),value=sc.value,selected=g.selected;
  await swipe(sc,-Math.min(150,h*.22));g=await ui();sc=g.scrolls.find(x=>x.name==='InventoryScroll');
  assert(sc&&sc.value>value,'Real touch drag moves inventory on '+w);assert.equal(g.selected,selected,'drag not selection');assert.deepEqual(await saved(),before,'drag no economy mutation');
  const original=sc.value;
  const visible=g.buttons.find(b=>b.name.startsWith('Inventory_')&&b.y>sc.y+10&&b.y<sc.y+sc.h-10);
  assert(visible,'Item reachable');await tap(b=>b.name===visible.name);await tap(b=>b.text==='보유 목록으로');
  g=await ui();sc=g.scrolls.find(x=>x.name==='InventoryScroll');assert(Math.abs(sc.value-original)<3,'detail return preserves scroll');
  // Last item reachable through gestures, not programmatic scroll assignment.
  for(let i=0;i<14&&sc.value<sc.max-2;i++){await swipe(sc,-Math.min(230,h*.32));g=await ui();sc=g.scrolls.find(x=>x.name==='InventoryScroll')}
  assert(sc.max-sc.value<=2,'last inventory item reachable');
  assert(g.buttons.some(b=>b.text==='닫기'&&b.y<g.canvas[1]),'fixed footer visible');
  await p.screenshot({path:`build/screenshots/26-inventory-touch-${w}x${h}.png`});
  await tap(b=>b.name==='ManagementTab_synergy');g=await ui();sc=g.scrolls.find(x=>x.name==='SynergyScroll');assert(sc,'synergy tab opens');
  await swipe(sc,-120);assert((await ui()).scrolls[0].value>0,'synergy scroll');
  assert.deepEqual(await saved(),before,'inspection immutable');await tap(b=>b.text==='닫기');
 }
 stage('p6 support touch');const support=await load('build/support-save.json');
 let g=await ui(),sc=g.scrolls.find(x=>x.name==='SupportScroll');assert(sc,'support list');const oldSelected=g.support;
 await swipe(sc,-180);assert.equal((await ui()).support,oldSelected,'support drag not selection');assert.deepEqual(await saved(),support,'support drag not commit');
 stage('p6 growth transaction');await p.setViewportSize({width:360,height:800});const base=await load('build/synergy-save.json');
 await tap(b=>b.name==='Offer_pebble_charm');await tap(b=>b.text==='판매 확정');
 await p.waitForFunction(seq=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.action_seq===seq+1,base.run.action_seq);await ready();
 const after=await saved();assert.equal(after.run.stacks.pearl_staff,7,'one gem trade one new stack');assert.equal(after.run.action_seq,base.run.action_seq+1,'one touch one transaction');
 await p.reload();await ready();assert.deepEqual(await saved(),after,'growth restored once');
 await tap(b=>b.text.startsWith('이어 하기'));await tap(b=>b.name==='InventoryAnchor');await tap(b=>b.name==='ManagementTab_synergy');
 await tap(b=>b.name==='Build_pearl_staff');await tap(b=>b.name==='PinGoal');
 const pinned=await saved();assert.equal(pinned.run.goal_item,'pearl_staff');assert.equal(pinned.run.action_seq,after.run.action_seq);assert.equal(pinned.run.rng_state,after.run.rng_state);
 await p.screenshot({path:'build/screenshots/27-synergy-detail.png'});
 await p.reload();await ready();assert.equal((await saved()).run.goal_item,'pearl_staff','goal restored');
 assert.deepEqual(errors,[],'touch browser runtime errors');await p.close();
};
