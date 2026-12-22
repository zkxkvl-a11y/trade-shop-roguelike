// One sale and one purchase only. Static screenshots are not automated full runs.
const { chromium } = require('playwright');
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const geometry = JSON.parse(fs.readFileSync('build/layout_geometry.json','utf8'));
const baseUrl=process.env.SMOKE_BASE_URL || 'http://127.0.0.1:8765/';
const server=process.env.SMOKE_BASE_URL ? null : spawn('python3',['-m','http.server','8765','--directory','build/web'],{stdio:'ignore'});
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 const page=await browser.newPage({viewport:{width:360,height:800},deviceScaleFactor:1});
 const errors=[];
 page.on('pageerror',e=>errors.push(String(e)));
 page.on('console',m=>{if(m.type()==='error' || /SCRIPT ERROR|Parse Error/.test(m.text()))errors.push(m.text())});
 fs.mkdirSync('build/screenshots',{recursive:true});
 const ready=async()=>{await page.locator('#status').waitFor({state:'detached',timeout:60000});await page.screenshot({path:'build/screenshots/current.png'})};
 const saved=()=>page.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 const click=async(phase,predicate,size='360x800')=>{
  const f=geometry[size][phase]; const target=f.buttons.find(predicate); assert(target,'UI target '+phase);
  const box=await page.locator('#canvas').boundingBox();
  await page.mouse.click(box.x+target.x/f.canvas[0]*box.width,box.y+target.y/f.canvas[1]*box.height);
  await page.waitForTimeout(850);
 };
 const versionResponse=await page.request.get(new URL('version.json',baseUrl).href);
 assert.equal(versionResponse.status(),200,'deployed version must be reachable');
 const deployedVersion=await versionResponse.json();
 if(process.env.EXPECTED_COMMIT) assert.equal(deployedVersion.commit,process.env.EXPECTED_COMMIT,'public commit must match verified main');
 await page.goto(baseUrl);await ready();
 await page.screenshot({path:'build/screenshots/01-home-360x800.png'});
 await click('HOME',b=>b.text==='가게 열기');
 await page.waitForFunction(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')||'null')?.run.phase==='INITIAL_SUPPORT');
 await page.screenshot({path:'build/screenshots/02-support-360x800.png'});
 await click('INITIAL_SUPPORT',b=>b.name.startsWith('Support_'));
 await page.waitForFunction(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.phase==='SELL');
 const before=await saved();
 await page.screenshot({path:'build/screenshots/03-sell-360x800.png'});
 await click('SELL',b=>b.name.startsWith('Offer_'));
 await page.screenshot({path:'build/screenshots/03-selected-sale.png'});
 await click('SELL',b=>b.text==='판매 확정');
 await page.waitForFunction(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.phase==='BUY');
 const afterSale=await saved();
 assert.equal(afterSale.run.cash-before.run.cash,afterSale.run.last_sale.total);
 assert.equal(afterSale.run.action_seq,before.run.action_seq+1);
 await page.screenshot({path:'build/screenshots/04-buy-360x800.png'});
 await click('BUY',b=>b.name.startsWith('Offer_'));
 await page.screenshot({path:'build/screenshots/04-selected-buy.png'});
 await click('BUY_SELECTED',b=>b.name==='SelectionSummary');
 await page.screenshot({path:'build/screenshots/04-buy-details.png'});
 await page.setViewportSize({width:320,height:568});
 await page.screenshot({path:'build/screenshots/04-details-folded.png'});
 await click('ITEM_DETAIL',b=>b.text==='닫기','320x568');
 await page.setViewportSize({width:360,height:800});
 await page.screenshot({path:'build/screenshots/04-selection-preserved.png'});
 assert.deepEqual(await saved(),afterSale,'inspection and resize do not change game state');
 await click('BUY',b=>b.text.startsWith('보유·조합'));
 await page.screenshot({path:'build/screenshots/04-inventory.png'});
 await click('INVENTORY',b=>b.text==='닫기');
 await page.reload();await ready();
 assert.deepEqual(await saved(),afterSale,'reload must preserve candidates, RNG, cash and stacks');
 await click('HOME',b=>b.text==='가게 열기'); // The Continue button occupies the same row.
 await page.screenshot({path:'build/screenshots/05-restored-buy.png'});
 // One purchase, or an explicit skip if no offered item is affordable.
 const index=afterSale.run.buy_offers.findIndex(id=>{
  const items=JSON.parse(fs.readFileSync('data/items.json','utf8'));
  return items.find(x=>x.id===id).buy<=afterSale.run.cash;
 });
 if(index>=0){
  const buttons=geometry['360x800'].BUY.buttons.filter(b=>b.name.startsWith('Offer_'));
  await click('BUY',b=>b===buttons[index]);
  await click('BUY',b=>b.text==='매입 확정');
 }else{await click('BUY',b=>b.text==='매입 없이 다음 손님')}
 await page.waitForFunction(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')).run.customer_index===1);
 const afterBuy=await saved();assert.equal(afterBuy.run.phase,'SELL');
 await page.reload();await ready();assert.deepEqual(await saved(),afterBuy,'purchase transition restore');
 await click('HOME',b=>b.text==='가게 열기');
 // Display the same saved state at supported widths; no further decisions.
 for(const [width,height] of [[320,568],[412,915],[768,900]]){
  await page.setViewportSize({width,height});
  await page.screenshot({path:`build/screenshots/06-layout-${width}x${height}.png`});
 }
 assert.deepEqual(errors,[],'Web runtime errors');
 // Load one old saved state; do not play additional transactions.
 const legacy=JSON.parse(fs.readFileSync('build/legacy-save.json','utf8'));
 const legacyPage=await browser.newPage({viewport:{width:360,height:800},deviceScaleFactor:1});
 const legacyErrors=[];legacyPage.on('pageerror',e=>legacyErrors.push(String(e)));
 legacyPage.on('console',m=>{if(m.type()==='error' || /SCRIPT ERROR|Parse Error/.test(m.text()))legacyErrors.push(m.text())});
 await legacyPage.goto(baseUrl);
 await legacyPage.locator('#status').waitFor({state:'detached',timeout:60000});
 await legacyPage.evaluate(old=>{localStorage.setItem('hanmok_shop_v1',JSON.stringify(old));localStorage.removeItem('hanmok_shop_v1_backup')},legacy);
 await legacyPage.reload();await legacyPage.locator('#status').waitFor({state:'detached',timeout:60000});
 const migrated=await legacyPage.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1')));
 assert.equal(migrated.schema_version,2);assert.equal(migrated.run.ledger.partial,true);
 for(const key of ['cash','phase','day','customer_index','inventory','stacks','sale_offers','buy_offers','rng_state','action_seq','supports','schedule','stats'])assert.deepEqual(migrated.run[key],legacy.run[key],'legacy field '+key);
 assert.deepEqual(await legacyPage.evaluate(()=>JSON.parse(localStorage.getItem('hanmok_shop_v1_backup'))),legacy,'original v1 backup retained');
 await legacyPage.screenshot({path:'build/screenshots/07-legacy-continued.png'});
 assert.deepEqual(legacyErrors,[],'migration runtime errors');
 await legacyPage.close();
 fs.writeFileSync('build/web-smoke.json',JSON.stringify({status:'pass',url:baseUrl,commit:deployedVersion.commit,legacyRestored:true,inspectionPreserved:true,transactions:2,cashAfterSale:afterSale.run.cash,customerIndex:afterBuy.run.customer_index,restored:true,errors},null,2));
 console.log('WEB_SMOKE_PASS:',baseUrl,deployedVersion.commit,'first sale/purchase, reloads, detail/fold/inventory, v1 migration, four viewports');
 await browser.close();server?.kill();
})().catch(e=>{console.error(e);server?.kill();process.exit(1)});
