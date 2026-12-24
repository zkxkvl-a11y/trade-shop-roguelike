// Isolated saved BUY fixture: restart/cancel/failure/reload only, no full run.
const fs=require('node:fs');
const assert=require('node:assert/strict');
module.exports=async(browser,url,stage,setPage)=>{
 const page=await browser.newPage({viewport:{width:360,height:800},deviceScaleFactor:1});setPage(page);
 const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error'||/SCRIPT ERROR|Parse Error/.test(m.text()))errors.push(m.text())});
 const fixture=JSON.parse(fs.readFileSync('build/restart-save.json','utf8'));
 await page.addInitScript(data=>{
  if(!localStorage.getItem('hanmok_shop_v1'))localStorage.setItem('hanmok_shop_v1',JSON.stringify(data));
  const original=Storage.prototype.setItem;
  Storage.prototype.setItem=function(key,value){
   if(window.failNewGameSave&&key==='hanmok_shop_v1')throw new DOMException('Test save failure','QuotaExceededError');
   return original.call(this,key,value);
  };
 },fixture);
 const ready=async()=>{await page.bringToFront();await page.locator('#status').waitFor({state:'detached',timeout:60000});await page.waitForFunction(()=>document.querySelector('#canvas')?.dataset.hanmokUi);await page.waitForTimeout(200)};
 const saved=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 const ui=()=>page.evaluate(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi));
 const tap=async(predicate)=>{
  await page.waitForTimeout(200);let live=await ui(),b=live.buttons.find(predicate);assert(b,'PATCH10 button exists');
  const box=await page.locator('#canvas').boundingBox();
  for(let i=0;i<5;i++){
   const sc=live.scrolls.find(x=>x.name===b.scroll);
   if(!sc||(b.y-b.h/2>=sc.y&&b.y+b.h/2<=sc.y+sc.h))break;
   await page.mouse.move(box.x+(sc.x+sc.w/2)/live.canvas[0]*box.width,box.y+(sc.y+sc.h/2)/live.canvas[1]*box.height);
   await page.mouse.wheel(0,(b.y-sc.y-sc.h/2)/live.canvas[1]*box.height);await page.waitForTimeout(250);live=await ui();b=live.buttons.find(predicate);
  }
  await page.mouse.click(box.x+b.x/live.canvas[0]*box.width,box.y+b.y/live.canvas[1]*box.height);
  await page.waitForTimeout(250);
 };
 stage('p10 home restart cancel');await page.goto(url);await ready();
 const before=await saved();let live=await ui();assert(live.buttons.some(b=>b.name==='ContinueGame'));assert(live.buttons.some(b=>b.name==='NewGame'));
 await tap(b=>b.name==='NewGame');await page.screenshot({path:'build/screenshots/37-restart-confirm.png'});
 await tap(b=>b.name==='CancelNewGame');assert.deepEqual(await saved(),before);
 await tap(b=>b.name==='ContinueGame');await tap(b=>b.name.startsWith('Offer_'));const selected=(await ui()).selected;
 await tap(b=>b.text==='메뉴');await tap(b=>b.name==='MenuNewGame');await tap(b=>b.name==='CancelNewGame');
 assert((await ui()).buttons.some(b=>b.name==='MenuNewGame'));await tap(b=>b.name==='ResumeGame');assert.equal((await ui()).selected,selected);assert.deepEqual(await saved(),before);
 stage('p10 failed save preserves old run');
 await tap(b=>b.text==='메뉴');await tap(b=>b.name==='MenuNewGame');await page.evaluate(()=>window.failNewGameSave=true);
 await tap(b=>b.name==='ConfirmNewGame');assert.deepEqual(await saved(),before);
 assert((await ui()).labels.some(l=>l.text.includes('저장에 실패')));
 await page.screenshot({path:'build/screenshots/38-restart-save-failed.png'});
 await page.evaluate(()=>window.failNewGameSave=false);
 stage('p10 restart commit and restore');await tap(b=>b.name==='ConfirmNewGame');
 const after=await saved();assert.notEqual(after.run.id,before.run.id);assert.equal(after.run.phase,'INITIAL_SUPPORT');
 assert.equal(after.schema_version,7);assert.equal(after.run.support_offers.length,3);assert.deepEqual(after.settings,before.settings);
 assert.equal(after.profile.best,before.profile.best);assert(after.profile.discovered.every(x=>before.profile.discovered.includes(x)));
 assert.equal(after.profile.records.filter(r=>r.id===before.run.id).length,1);assert(after.profile.records[0].abandoned);
 assert.equal((await ui()).selected,'');await page.screenshot({path:'build/screenshots/39-new-support.png'});
 await page.reload();await ready();assert.deepEqual(await saved(),after,'reload preserves the new support draw and run');
 for(const [w,h] of [[320,568],[360,800],[412,915],[768,900]]){
  await page.setViewportSize({width:w,height:h});await page.waitForTimeout(300);live=await ui();
  for(const key of ['ContinueGame','NewGame']){
   const b=live.buttons.find(b=>b.name===key);assert(b);assert(b.y-b.h/2>=0&&b.y+b.h/2<=live.canvas[1]);
  }
  await page.screenshot({path:`build/screenshots/36-home-${w}x${h}.png`});
 }
 assert.deepEqual(errors,[],'restart browser errors');await page.close();
};
