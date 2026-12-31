// Independent cases: contract completion, fifth-sale failure, and display sale.
const fs=require('node:fs');
const assert=require('node:assert/strict');
module.exports=async(browser,url,stage,setPage)=>{
 const page=await browser.newPage({viewport:{width:360,height:800},deviceScaleFactor:1,hasTouch:true});setPage(page);
 const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error'||/SCRIPT ERROR|Parse Error/.test(m.text()))errors.push(m.text())});
 const saved=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 const ui=()=>page.evaluate(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi));
 const ready=async()=>{await page.bringToFront();await page.locator('#status').waitFor({state:'detached',timeout:60000});await page.waitForFunction(()=>document.querySelector('#canvas')?.dataset.hanmokInputReady==='1');await page.waitForTimeout(150)};
 const tap=async(predicate,commit=false)=>{
  await ready();let live=await ui(),b=live.buttons.find(predicate);assert(b,'PATCH12 target exists');
  const box=await page.locator('#canvas').boundingBox();
  for(let i=0;i<8;i++){
   const sc=live.scrolls.find(s=>s.name===b.scroll);
   if(!sc||(b.y-b.h/2>=sc.y&&b.y+b.h/2<=sc.y+sc.h))break;
   await page.mouse.move(box.x+(sc.x+sc.w/2)/live.canvas[0]*box.width,box.y+(sc.y+sc.h/2)/live.canvas[1]*box.height);
   await page.mouse.wheel(0,(b.y-sc.y-sc.h/2)/live.canvas[1]*box.height);await page.waitForTimeout(200);live=await ui();b=live.buttons.find(predicate);
  }
  const before=await saved();await page.touchscreen.tap(box.x+b.x/live.canvas[0]*box.width,box.y+b.y/live.canvas[1]*box.height);
  if(commit)await page.waitForFunction(seq=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.action_seq===seq+1,before.run.action_seq);
  else await page.waitForTimeout(160);
 };
 const load=async kind=>{
  const fixture=JSON.parse(fs.readFileSync('build/patch12-'+kind+'.json','utf8'));
  await page.evaluate(data=>{localStorage.setItem('hanmok_shop_v1',JSON.stringify(data));localStorage.removeItem('hanmok_shop_v1_backup')},fixture);
  await page.reload();await ready();await tap(b=>b.name==='ContinueGame');return fixture;
 };
 await page.goto(url);await ready();
 stage('p12 contract accept and restore');
 let original=await load('offered');await tap(b=>b.name==='BusinessContracts');await tap(b=>b.name==='Contract_repeat_goods');
 for(const [w,h] of [[320,568],[360,800],[412,915],[768,900]]){
  await page.setViewportSize({width:w,height:h});await page.waitForTimeout(250);
  const live=await ui(),accept=live.buttons.find(b=>b.name==='AcceptContract');
  assert(accept&&accept.y-accept.h/2>=0&&accept.y+accept.h/2<=live.canvas[1],'contract confirm visible');
  assert(!/좋아함|취향저격|이번 거래 수령/.test(live.labels.map(x=>x.text).join('\n')));
  await page.screenshot({path:`build/screenshots/50-contract-${w}x${h}.png`});
 }
 assert.deepEqual(await saved(),original,'contract inspection pure');
 await page.setViewportSize({width:360,height:800});await page.waitForTimeout(200);
 await tap(b=>b.name==='AcceptContract',true);let accepted=await saved();
 assert.equal(accepted.run.cash,original.run.cash-120);assert.equal(accepted.run.business_contracts['2'].escrow,120);
 await page.reload();await ready();assert.deepEqual(await saved(),accepted,'deposit restore exact');
 for(const kind of ['complete','deadline','display']){
  stage('p12 '+kind+' transaction');original=await load(kind);
  let id=kind==='complete'?'regulars_sword':'wood_shield';
  if(kind==='display'){
   await tap(b=>b.name==='FeaturedDisplay');await tap(b=>b.name==='Feature_regulars_sword');
   assert(!(await ui()).labels.some(x=>/이번 거래 수령|좋아함|취향저격/.test(x.text)));
   await page.screenshot({path:'build/screenshots/51-display-selector.png'});
   await tap(b=>b.name==='ConfirmFeatured',true);let featured=await saved();
   assert.equal(featured.run.cash,original.run.cash-80);assert.equal(featured.run.sale_offers[2],'regulars_sword');
   await page.reload();await ready();assert.deepEqual(await saved(),featured,'pinned candidate restored');
   await tap(b=>b.name==='ContinueGame');await tap(b=>b.text.startsWith('재입고 ')&&!b.disabled,true);
   assert.equal((await saved()).run.sale_offers[2],'regulars_sword');id='regulars_sword';
  }
  await tap(b=>b.name==='Offer_'+id);
  for(const [w,h] of [[320,568],[360,800],[412,915],[768,900]]){
   await page.setViewportSize({width:w,height:h});await page.waitForTimeout(250);const live=await ui();
   const list=live.scrolls.find(s=>s.name==='MainScroll');
   assert(live.buttons.filter(b=>b.name.startsWith('Offer_')&&b.y-b.h/2>=list.y-1&&b.y+b.h/2<=list.y+list.h+1).length>=2,'two cards '+kind+' '+w);
   const summary=live.buttons.find(b=>b.name==='SelectionSummary');assert(summary.y+summary.h/2<=live.canvas[1]);
   await page.screenshot({path:`build/screenshots/52-${kind}-${w}x${h}.png`});
  }
  await page.setViewportSize({width:360,height:800});await page.waitForTimeout(200);
  const before=await saved();await tap(b=>b.name==='ConfirmTrade',true);const after=await saved();
  assert.equal(after.run.action_seq,before.run.action_seq+1);
  const c=after.run.business_contracts['2'];
  if(kind==='complete'){
   assert.equal(c.status,'completed');assert.equal(after.run.cash-before.run.cash,after.run.last_sale.total+570);
   assert.equal(after.run.business_stats.reward_earned,450);assert.equal(after.run.stacks.regulars_sword,1);
  }else if(kind==='deadline'){
   assert.equal(c.status,'failed');assert.equal(after.run.cash-before.run.cash,after.run.last_sale.total);
   assert.equal(after.run.business_stats.deposit_forfeited,120);
  }else{
   assert.equal(after.run.business_display.item,'');assert.equal(after.run.business_display.left,0);
   assert.equal(after.run.business_stats.display_spent,80);
  }
  await page.reload();await ready();assert.deepEqual(await saved(),after,'committed business restore exact');
 }
 assert.deepEqual(errors,[],'business browser errors');await page.close();
};
