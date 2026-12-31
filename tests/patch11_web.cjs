// Three isolated saved transactions; no complete run or balancing simulation.
const fs=require('node:fs');
const assert=require('node:assert/strict');
module.exports=async(browser,url,stage,setPage)=>{
 const page=await browser.newPage({viewport:{width:360,height:800},deviceScaleFactor:1,hasTouch:true});setPage(page);
 const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error'||/SCRIPT ERROR|Parse Error/.test(m.text()))errors.push(m.text())});
 const saved=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 const ui=()=>page.evaluate(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi));
 const ready=async()=>{await page.bringToFront();await page.locator('#status').waitFor({state:'detached',timeout:60000});await page.waitForFunction(()=>document.querySelector('#canvas')?.dataset.hanmokInputReady==='1');await page.waitForTimeout(150)};
 const tap=async(predicate,commit=false)=>{
  await page.waitForTimeout(100);let live=await ui(),b=live.buttons.find(predicate);assert(b,'PATCH11 target exists');
  const box=await page.locator('#canvas').boundingBox();
  for(let i=0;i<6;i++){
   const sc=live.scrolls.find(s=>s.name===b.scroll);
   if(!sc||(b.y-b.h/2>=sc.y&&b.y+b.h/2<=sc.y+sc.h))break;
   await page.mouse.move(box.x+(sc.x+sc.w/2)/live.canvas[0]*box.width,box.y+(sc.y+sc.h/2)/live.canvas[1]*box.height);
   await page.mouse.wheel(0,(b.y-sc.y-sc.h/2)/live.canvas[1]*box.height);await page.waitForTimeout(200);live=await ui();b=live.buttons.find(predicate);
  }
  const before=await saved();await page.touchscreen.tap(box.x+b.x/live.canvas[0]*box.width,box.y+b.y/live.canvas[1]*box.height);
  if(commit)await page.waitForFunction(seq=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.action_seq===seq+1,before.run.action_seq);
  else await page.waitForTimeout(200);
 };
 await page.goto(url);await ready();
 for(const kind of ['sword','salvage','ledger']){
  stage('p11 '+kind+' layout and growth');
  const fixture=JSON.parse(fs.readFileSync('build/patch11-'+kind+'-save.json','utf8'));
  await page.evaluate(data=>{localStorage.setItem('hanmok_shop_v1',JSON.stringify(data));localStorage.removeItem('hanmok_shop_v1_backup')},fixture);
  await page.reload();await ready();await tap(b=>b.name==='ContinueGame');
  const id={sword:'regulars_sword',salvage:'fire_arrow',ledger:'training_bow'}[kind];
  if(kind!=='ledger')assert(!(await ui()).labels.some(x=>x.text.includes('이번 거래 수령')));
  await tap(b=>b.name==='Offer_'+id);
  for(const [w,h] of [[320,568],[360,800],[412,915],[768,900]]){
   await page.setViewportSize({width:w,height:h});await page.waitForTimeout(200);const live=await ui();
   const summary=live.buttons.find(b=>b.name==='SelectionSummary');assert(summary.y-summary.h/2>=0&&summary.y+summary.h/2<=live.canvas[1]);
   const list=live.scrolls.find(s=>s.name==='MainScroll');
   assert(live.buttons.filter(b=>b.name.startsWith('Offer_')&&b.y-b.h/2>=list.y-1&&b.y+b.h/2<=list.y+list.h+1).length>=2,'p11 two full cards '+kind+' '+w);
   const labels=live.labels.map(x=>x.text).join('\n');
   assert(!/좋아함|취향저격|직전 거래 손님|환산/.test(labels));
   if(kind==='salvage')assert(labels.includes('회수 쇠뇌 중첩 3→4')&&labels.includes('훈련활'));
   if(kind==='ledger')assert(labels.includes('장부 2→3')&&labels.includes('250→82'));
   await page.screenshot({path:`build/screenshots/40-${kind}-${w}x${h}.png`});
  }
  await page.setViewportSize({width:360,height:800});await page.waitForTimeout(200);
  await tap(b=>b.name==='SelectionSummary');let live=await ui();
  const modalScroll=live.scrolls.find(s=>s.name!=='MainScroll');assert(modalScroll,'scrollable details');
  const box=await page.locator('#canvas').boundingBox();await page.mouse.move(box.width/2,box.height*.55);await page.mouse.wheel(0,800);await page.waitForTimeout(200);
  await page.screenshot({path:`build/screenshots/41-${kind}-detail.png`});
  await tap(b=>b.text==='닫기');assert.deepEqual(await saved(),fixture,'inspection pure');
  const before=await saved();await tap(b=>b.text===(kind==='ledger'?'매입 확정':'판매 확정'),true);const after=await saved();
  assert.equal(after.run.action_seq,before.run.action_seq+1);
  if(kind==='sword'){assert.equal(after.run.stacks.regulars_sword,5);assert.equal(after.run.inventory.regulars_sword,1);assert.equal(after.run.cash-before.run.cash,after.run.last_sale.total)}
  if(kind==='salvage'){
   assert.equal(after.run.stacks.salvage_crossbow,4);assert(!after.run.inventory.fire_arrow);
   const rows=after.run.last_sale.effect_trace.rows;
   assert(rows.some(r=>r.kind==='addend'&&r.target==='training_bow'&&r.amount===-160));
   assert(rows.some(r=>r.kind==='growth'&&r.target==='salvage_crossbow'&&r.amount===1));
  }
  if(kind==='ledger'){
   assert.equal(after.run.stacks.merchant_ledger,3);assert.equal(after.run.item_runtime.merchant_ledger.remainder,82);
   assert.equal(before.run.cash-after.run.cash,132);assert.equal(after.run.stacks.growth_staff,8);
  }
  if(kind==='sword'){
   await page.reload();await ready();assert.deepEqual(await saved(),after,'reload during/after effect cannot repeat growth');
  }else{
   await page.mouse.click(180,400);await page.waitForFunction(()=>document.querySelector('#canvas').dataset.hanmokInputReady==='1');
   assert.deepEqual(await saved(),after,'skip cannot replay transaction');
   await page.reload();await ready();assert.deepEqual(await saved(),after,'saved growth reload exact');
  }
 }
 assert.deepEqual(errors,[],'new item runtime browser errors');await page.close();
};
