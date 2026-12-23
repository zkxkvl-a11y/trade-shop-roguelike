// One fixed variant sale and one fixed BUY purchase. No multi-day playthrough.
const fs=require('node:fs');
const assert=require('node:assert/strict');
module.exports=async(browser,url,stage,setPage)=>{
 const page=await browser.newPage({viewport:{width:360,height:800},deviceScaleFactor:1});setPage(page);
 const errors=[];page.on('pageerror',e=>errors.push(String(e)));
 page.on('console',m=>{if(m.type()==='error'||/SCRIPT ERROR|Parse Error/.test(m.text()))errors.push(m.text())});
 const fixture=JSON.parse(fs.readFileSync('build/visit-save.json','utf8'));
 await page.addInitScript(data=>{if(!localStorage.getItem('hanmok_shop_v1'))localStorage.setItem('hanmok_shop_v1',JSON.stringify(data))},fixture);
 const ready=async()=>{await page.bringToFront();await page.locator('#status').waitFor({state:'detached',timeout:60000});await page.waitForFunction(()=>document.querySelector('#canvas')?.dataset.hanmokUi)};
 const saved=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 const ui=()=>page.evaluate(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi));
 const click=async(predicate,commit=false)=>{
  await page.waitForTimeout(150);
  let live=await ui(),button=live.buttons.find(predicate);assert(button,'live PATCH08 button');
  const box=await page.locator('#canvas').boundingBox();
  for(let i=0;i<5;i++){
   const sc=live.scrolls.find(x=>x.name===button.scroll);
   if(!sc||(button.y>sc.y+10&&button.y<sc.y+sc.h-10))break;
   await page.mouse.move(box.x+(sc.x+sc.w/2)/live.canvas[0]*box.width,box.y+(sc.y+sc.h/2)/live.canvas[1]*box.height);
   await page.mouse.wheel(0,(button.y-sc.y-sc.h/2)/live.canvas[1]*box.height);
   await page.waitForTimeout(200);live=await ui();button=live.buttons.find(predicate);
  }
  const seq=(await saved()).run.action_seq;
  await page.mouse.click(box.x+button.x/live.canvas[0]*box.width,box.y+button.y/live.canvas[1]*box.height);
  if(commit)await page.waitForFunction(seq=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.action_seq===seq+1,seq,{timeout:10000});
  await page.waitForFunction(()=>document.querySelector('#canvas')?.dataset.hanmokInputReady==='1',null,{timeout:10000});
  await page.waitForTimeout(150);
 };
 const enter=()=>click(b=>b.text.startsWith('이어 하기'));
 stage('p8 saved variant request');await page.goto(url);await ready();await enter();
 await page.waitForFunction(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi).labels.some(x=>x.name==='CustomerSpeech'));
 let live=await ui();const request=live.labels.find(x=>x.name==='CustomerSpeech').text;
 assert(request.includes('화살'));assert.equal((await saved()).run.demand_rules_version,2);
 assert(!live.labels.some(x=>x.text.startsWith('이번 거래 수령')));
 await page.screenshot({path:'build/screenshots/30-variant-request.png'});
 const before=await saved();await click(b=>b.name==='Offer_fire_arrow');
 await page.waitForFunction(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi).labels.some(x=>x.text==='이번 거래 수령 1,120G'));
 live=await ui();assert(live.labels.some(x=>x.text==='이번 거래 수령 1,120G'));
 assert(live.labels.some(x=>x.text.includes('훈련활')&&x.text.includes('160→0G')),'selected sale exposes lost bow addend');assert.deepEqual(await saved(),before);
 await page.screenshot({path:'build/screenshots/31-variant-selected.png'});
 await click(b=>b.text==='판매 확정',true);
 const receipt=await saved();assert.equal(receipt.run.cash-before.run.cash,1120);assert.equal(receipt.run.inventory.fire_arrow,undefined);
 assert.equal(receipt.run.last_sale.need_id,'hunter_v1');assert.equal(receipt.run.last_sale.perfect,true);
 const expectedReaction=JSON.parse(fs.readFileSync('data/customer_dialogues.json','utf8')).hunter.needs.hunter_v1.reactions.perfect;
 await page.waitForFunction(text=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi).labels.some(x=>x.name==='CustomerSpeech'&&x.text===text),expectedReaction);
 const reaction=(await ui()).labels.find(x=>x.name==='CustomerSpeech').text;assert(reaction.includes('화살'));
 await page.reload();await ready();assert.deepEqual(await saved(),receipt);await enter();
 assert.equal((await ui()).labels.find(x=>x.name==='CustomerSpeech').text,reaction);
 await page.screenshot({path:'build/screenshots/32-variant-reaction-restored.png'});
 stage('p8 ownership BUY');
 const buyFixture=JSON.parse(fs.readFileSync('build/visit-buy-save.json','utf8'));
 await page.evaluate(data=>localStorage.setItem('hanmok_shop_v1',JSON.stringify(data)),buyFixture);
 await page.reload();await ready();await enter();await click(b=>b.name==='Offer_fire_arrow');
 for(const [w,h] of [[320,568],[360,800],[412,915],[768,900]]){
  await page.setViewportSize({width:w,height:h});await page.waitForTimeout(250);live=await ui();
  const summary=live.buttons.find(b=>b.name==='SelectionSummary');assert(summary.y-summary.h/2>=0&&summary.y+summary.h/2<=live.canvas[1]);
  assert(live.labels.some(x=>x.text.includes('보유 가산 0→160G')));
  assert(!live.labels.some(x=>x.text.includes('직전 거래 손님')||x.text.includes('환산')));
  await page.screenshot({path:`build/screenshots/33-ownership-${w}x${h}.png`});
 }
 await page.setViewportSize({width:360,height:800});await page.waitForTimeout(200);
 await click(b=>b.name==='SelectionSummary');live=await ui();assert(live.labels.some(x=>x.text.includes('손님 배율 적용 전')));
 await click(b=>b.text==='닫기');const beforeBuy=await saved();
 await click(b=>b.text==='매입 확정',true);const bought=await saved();
 assert.equal(bought.run.cash,beforeBuy.run.cash-220);assert.equal(bought.run.inventory.fire_arrow,1);
 assert.equal(bought.run.customer_index,1);assert.equal(bought.run.visit_plan[1].need_id,'guard_v2');
 await page.waitForFunction(()=>JSON.parse(document.querySelector('#canvas').dataset.hanmokUi).labels.some(x=>x.name==='CustomerSpeech'&&x.text.includes('마실')));
 assert((await ui()).labels.find(x=>x.name==='CustomerSpeech').text.includes('마실'));
 stage('p8 legacy schema5 BUY');
 const old=JSON.parse(fs.readFileSync('build/legacy-v5-save.json','utf8'));
 await page.evaluate(data=>localStorage.setItem('hanmok_shop_v1',JSON.stringify(data)),old);
 await page.reload();await ready();const migrated=await saved();
 assert.equal(migrated.schema_version,6);assert.equal(migrated.run.demand_rules_version,1);
 for(const key of ['cash','inventory','stacks','sale_offers','buy_offers','rng_state','last_sale','action_seq'])assert.deepEqual(migrated.run[key],old.run[key]);
 await enter();assert((await ui()).labels.some(x=>x.name==='CustomerSpeech'&&x.text==='이것도 사냥에 쓰겠어.'));
 assert.deepEqual(errors,[],'PATCH08 runtime errors');await page.close();
};
