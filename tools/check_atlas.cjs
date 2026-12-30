const { chromium }=require('playwright-core');
const {pathToFileURL}=require('url');
const path=require('path'),assert=require('node:assert/strict');
const fs=require('node:fs'),crypto=require('node:crypto');
// Run with playwright-core and an installed Chromium. Screenshots are optional.
if(!process.argv[2])throw Error('Usage: node tools/check_atlas.cjs <map.html> [screenshot directory] [--all-routes]');
const exe=process.env.ATLAS_CHROMIUM;
const full=process.argv.includes('--all-routes');
const output=process.argv[3]==='--all-routes'?undefined:process.argv[3];
if(output)fs.mkdirSync(output,{recursive:true});
(async()=>{
 const browser=await chromium.launch({headless:true,executablePath:exe});
 try{
 const errors=[],external=[];
 const page=await browser.newPage({viewport:{width:1440,height:900},locale:'zh-CN',acceptDownloads:true});
 page.on('pageerror',error=>{console.error(error.message);errors.push(error.message)});
 page.on('console',msg=>{if(msg.type()==='error')errors.push(msg.text())});
 page.on('request',req=>{if(!/^(file|data|blob):/.test(req.url()))external.push(req.url())});
 const url=pathToFileURL(path.resolve(process.argv[2])).href;
 const chartHash=()=>crypto.createHash('sha256').update(fs.readFileSync(process.argv[2])).digest('hex');
 const sha256=chartHash(),widths=[1440,1280,1024,960,800,720,430,375,320];
 const cap=async(id)=>{if(!output)return;await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(()=>done()))));await page.screenshot({path:path.join(output,'check_'+id+'.png'),fullPage:true})};
 await page.goto(url);
 console.log('loaded',await page.evaluate(()=>[typeof bg,document.title,document.querySelectorAll('#list button').length]),errors.slice(0,2)); if(errors.length)throw Error(errors[0]);
 await page.waitForFunction(()=>typeof bg==='object'&&bg.naturalWidth===2432&&art.every(i=>i.naturalHeight>0)&&streets.every(s=>s.img.naturalWidth>0),{},{timeout:10000});
 await cap('overview');
 const count=()=>page.locator('#list button[data-id]').count();
 assert.equal(await count(),379);
 assert.deepEqual(await page.evaluate(()=>[W,H,art.length,streets.length,places.length,data.records.length,data.land.length,data.sea.length]),[2432,1920,372,19,333,46,85,15]);
 const checkWidth=async()=>{const sizes=await page.evaluate(()=>[document.documentElement.clientWidth,document.documentElement.scrollWidth,$('stage').scrollWidth,$('stage').clientWidth,$('list').scrollWidth,$('list').clientWidth]);console.log('screen',sizes);assert.equal(sizes[0],sizes[1]);assert.equal(sizes[2],sizes[3]);assert.equal(sizes[4],sizes[5])};
 await checkWidth();
 const checkGallery=async(width,all=false)=>{
  await page.click('#showGallery');
  await page.selectOption('#galleryRegion','');
  await page.selectOption('#galleryKind','all');
  await page.fill('#galleryQuery','');
  const hasFit=()=>page.evaluate(()=>['gallery','galleryCards','galleryFilters','galleryPages'].every(id=>$(id).scrollWidth<=$(id).clientWidth)&&
   [...$('galleryCards').children].every(b=>b.scrollWidth<=b.clientWidth&&b.querySelector('img')?.naturalWidth>0));
  assert.ok(await hasFit(),'gallery overflow at '+width);
  assert.match(await page.innerText('#galleryCount'),/203 处.*1 \/ 9 页/);
  if([320,960,1440].includes(width))await cap('gallery_'+width);
  if(all){
   const ids=[];
   for(let i=0;i<9;i++){
    ids.push(...await page.locator('#galleryCards button').evaluateAll(nodes=>nodes.map(n=>n.dataset.id)));
    if(i!==8)await page.click('#galleryNext');
   }
   assert.equal(new Set(ids).size,203);
   assert.deepEqual(ids,await page.evaluate(()=>gallerySites.map(p=>p.id)));
   assert.ok(await page.locator('#galleryNext').isDisabled());
   await page.click('#galleryPrev');assert.match(await page.innerText('#galleryCount'),/8 \/ 9 页/);
   for(const [r,n] of Object.entries({north:21,south:96,west:29,east:30,central:27})){
    await page.selectOption('#galleryRegion',r);
    assert.ok((await page.innerText('#galleryCount')).startsWith(n+' 处'));
   }
   await page.selectOption('#galleryRegion','');
   for(const [type,n] of Object.entries({book:118,game:85,town:17,camp:28,timber:32,rubble:38,lookout:104,all:203})){
    await page.selectOption('#galleryKind',type);
    assert.ok((await page.innerText('#galleryCount')).startsWith(n+' 处'));
   }
   await page.fill('#galleryQuery','虚构不存在地点');
   assert.equal(await page.locator('#galleryCards button').count(),0);
   await page.fill('#galleryQuery','东海夏家');
   assert.equal(await page.locator('#galleryCards [data-id="e_xia"]').count(),1);
  }
  await page.selectOption('#galleryRegion','east');
  await page.fill('#galleryQuery','归帆埠');
  await page.press('#galleryQuery','Enter');
  assert.equal(await page.innerText('#title'),'归帆埠');
  assert.ok(!await page.locator('#gallery').isVisible());
  assert.ok(await page.evaluate(()=>selected.id==='e_sail'&&zoom>2));
  await page.click('#fit');
 };
 await checkGallery(1440,true);
 const checkPainting=async(width,key,n)=>{
  await page.click('#showPainting');
  await page.waitForFunction(()=>document.querySelector('#painting img').naturalWidth===1536);
  const fits=await page.evaluate(()=>{
   const r=$('painting').getBoundingClientRect();
   const rects=[...$('painting').querySelectorAll('button')].map(b=>b.getBoundingClientRect());
   return rects.length===5&&rects.every((p,i)=>p.left>=r.left&&p.right<=r.right&&p.top>=r.top&&p.bottom<=r.bottom
    &&rects.every((q,j)=>i===j||p.right<q.left||q.right<p.left||p.bottom<q.top||q.bottom<p.top));
  });
  assert.ok(fits,'region controls overlap at '+width);
  if([320,960,1440].includes(width))await cap('painting_'+width);
  await page.locator('#painting button[data-key="'+key+'"]').click();
  assert.ok(!await page.locator('#album').isVisible());
  assert.equal(await count(),n);
  await page.click('#fit');
 };
 for(const [region,total] of Object.entries({east:62,west:53,south:163,north:39,central:62})){
  await checkPainting(1440,region,total);
 }
 await page.waitForFunction(()=>pins.filter(pin=>isRecord(pin.p)).length===4,null,{timeout:4500});
 for(const name of ['青茅山','白骨山','三叉山','黄龙江']){
  await page.waitForFunction(n=>pins.some(pin=>pin.p.name===n),name);
  const point=await page.evaluate(n=>{
   const target=pins.find(pin=>pin.p.name===n);
   const r=map.getBoundingClientRect();
   return {x:r.x+target.x+target.w/2,y:r.y+target.y+target.h/2};
  },name);
  await page.mouse.click(point.x,point.y);
  assert.equal(await page.locator('#title').innerText(),name);
  assert.ok(await page.locator('#links button').count()>=3);
  await page.click('#fit');
 }
 const downloads=[];
 const routeImage=async(type,name)=>{
  const [file]=await Promise.all([page.waitForEvent('download',{timeout:15000}),page.click('#'+type+'Print')]);
  const info=await page.evaluate(()=>atlasPrint.state.route);
  const bytes=fs.readFileSync(await file.path());
  assert.match(file.suggestedFilename(),/\.png$/);
  assert.equal(bytes.subarray(0,8).toString('hex'),'89504e470d0a1a0a');
  assert.equal(bytes.readUInt32BE(16),info.width);assert.equal(bytes.readUInt32BE(20),info.height);
  if(type==='trip'){
   const view=await page.evaluate(()=>({a:depart.id,b:arrive.id,n:route.length-1,via:routeStops(route,depart,arrive).map(s=>s[1].id)}));
   assert.deepEqual([info.from,info.to,info.steps,info.labels],[view.a,view.b,view.n,view.via]);
   assert.equal(info.width,2400);assert.equal(new Set(view.via).size,view.via.length);
  }else{
   assert.deepEqual([info.from,info.to,info.width,info.height],['inn','market',2100,1720]);
   assert.deepEqual(info.points,await page.evaluate(()=>data.city.routes.find(p=>p.from==='inn'&&p.to==='market').points));
  }
  if(output)await file.saveAs(path.join(output,name+'.png'));
  downloads.push({...info,name,bytes:bytes.length,sha256:crypto.createHash('sha256').update(bytes).digest('hex')});
  return info;
 };
 await page.click('#sample');
 await cap('route');
 const first=await page.locator('#pathText').innerText();
 await page.click('#showGallery');
 await page.fill('#galleryQuery','');await page.selectOption('#galleryRegion','west');
 await page.locator('#galleryCards button').first().click();
 assert.ok(await page.evaluate(()=>selected.region==='west'&&route.length>0));
 assert.equal(await page.innerText('#pathText'),first);
 console.log('route',first);
 assert.match(first,/竹楼居所.*归帆埠.*格/);
 await page.click('#via');assert.ok(await page.locator('#viaList button').count()>3);
 const journey=await routeImage('trip','trip_first');
 assert.deepEqual([journey.from,journey.to,journey.steps],['house:home','e_sail',1254]);
 await page.locator('#viaList button').nth(1).click();assert.ok(!await page.locator('#itinerary').isVisible());
 await page.click('#fitPath');
 await page.click('#swap');assert.match(await page.locator('#pathText').innerText(),/归帆埠.*竹楼居所/);
 await page.click('#clear');
 for(const [filter,total] of Object.entries({visit:333,record:46,town:17,camp:28,house:130,tea:19,atelier:19,post:19,supplies:58,timber:32,rubble:38,lookout:104,game:85,book:164,all:379})){
  await page.selectOption('#filter',filter);
  const n=await count();console.log(filter,n);assert.equal(n,total);
 }
 for(const [region,n] of Object.entries({east:62,west:53,north:39,south:163,central:62})){
  await page.click('nav button[data-key="'+region+'"]');assert.equal(await count(),n);
 }
 await page.click('#fit');
 const checkStock=async(width)=>{
  await page.selectOption('#filter','supplies');
  for(const [q,n] of Object.entries({'绷带':56,'木料':14,'碎石':11,'碎石髓':19,'青竹酒':37,'炭蜜':19,'日烬炭蜜':19,'寒露':19,'冰晶寒露':19,'月兰花瓣':17})){
   await page.fill('#query',q);assert.equal(await count(),n,q);
   assert.ok(await page.evaluate(term=>[...offers.values()].every(x=>productName(x)===term),q),q);
  }
  await page.click('#list button[data-id="house:road_e_sail_shop"]');
  await page.waitForFunction(()=>!dirty&&selected?.id==='house:road_e_sail_shop');
  if(width===1440){
   assert.match(await page.locator('#mapHint').innerText(),/淡色屋舍/);
   assert.deepEqual(await page.evaluate(()=>[...new Set(pins.filter(p=>p.p.kind==='house').map(p=>p.p.id))]),['house:road_e_sail_shop']);
   assert.ok(await page.evaluate(()=>{
    const item=$('list').querySelector('.selected').getBoundingClientRect(),box=$('list').getBoundingClientRect();
    return item.top>=box.top-1&&item.bottom<=box.bottom+1;
   }),'selected shop should be visible with its details open');
   await cap('port_offer');
  }
  assert.match(await page.locator('#supplyText').innerText(),/月兰花瓣 ×10 · 1 元石/);
  await page.click('#openSupplies');
  assert.equal(await page.locator('#prices li').count(),1);
  assert.match(await page.locator('#stockTitle').innerText(),/归帆埠.*鱼市/);
  await page.fill('#stockQuery','');assert.equal(await page.locator('#prices li').count(),120);
  assert.ok(await page.evaluate(()=>$('stockDialog').scrollWidth===$('stockDialog').clientWidth&&$('prices').scrollWidth===$('prices').clientWidth));
  if([1440,960,320].includes(width))await cap('stock_'+width);
  await page.fill('#stockQuery','碎石');
  assert.match(await page.locator('#prices').innerText(),/没有找到/);
  await page.fill('#stockQuery','碎石髓');
  assert.match(await page.locator('#prices').innerText(),/崩石蛊/);
  await page.click('#stockDialog form button');
  await page.click('#fit');
 };
 await checkStock(1440);
 const checkCoordinates=async width=>{
  await page.click('#fit');
  await page.fill('#query','（８３９，３３２）');
  await page.press('#query','Enter');
  assert.equal(await count(),333);
  assert.equal(await page.locator('#list button').first().getAttribute('data-id'),'e_sail');
  assert.match(await page.locator('#list .distance').first().innerText(),/同一格/);
  assert.ok(await page.evaluate(()=>lookup.region==='east'&&zoom>3&&!selected));
  await page.selectOption('#filter','camp');assert.equal(await count(),28);
  await page.selectOption('#filter','supplies');
  await page.fill('#query','839，332 月兰花瓣');await page.click('#locate');
  assert.equal(await count(),17);
  assert.ok(await page.evaluate(()=>{
   const d=p=>Math.hypot(p.x-839,p.y-332);
   return results[0].id==='house:road_e_sail_shop'&&results.every((p,i)=>!i||d(results[i-1])<=d(p));
  }));
  await page.locator('#list button').first().click();
  assert.match(await page.innerText('#supplyText'),/月兰花瓣 ×10 · 1 元石/);
  await checkWidth();
  assert.ok(await page.evaluate(()=>$('locate').clientWidth>=$('locate').scrollWidth&&$('list').clientHeight>=60));
  if([1440,960,800,320].includes(width))await cap('nearby_'+width);
  assert.ok(await page.evaluate(()=>{
   const body=document.querySelector('.details-body');
   return body.scrollHeight<=body.clientHeight+1;
  }),'nearby shop links clipped at width '+width);
  await page.click('#openSupplies');assert.equal(await page.locator('#prices li').count(),1);
  assert.equal(await page.inputValue('#stockQuery'),'月兰花瓣');
  await page.click('#stockDialog form button');
  await page.click('#fit');
  if([1440,960,320].includes(width)){
   await page.click('#sample');
   const held=await page.innerText('#pathText');
   for(const coord of ['−1024，−1344','1407 -1344','(-1024,575)','1407、575','0,0','-630, -277']){
    await page.fill('#query',coord);await page.press('#query','Enter');
    assert.ok(await page.evaluate(()=>{
     const [x,y]=xy(lookup.x+.5,lookup.y+.5);
     return x>=20&&x<=w-20&&y>=20&&y<=h-20&&[$('compass'),$('tools')].every(el=>
      x+20<el.offsetLeft||x-20>el.offsetLeft+el.offsetWidth||y+20<el.offsetTop||y-20>el.offsetTop+el.offsetHeight);
    }),'obscured search marker '+coord+' on '+width);
    assert.equal(await page.innerText('#pathText'),held);
   }
   assert.equal(await page.locator('#list button').first().getAttribute('data-id'),'w_shalang');
   for(const text of ['-1025,0','0,576','1408,575','1407,-1345']){
    await page.fill('#query',text);await page.press('#query','Enter');
    assert.equal(await count(),0);assert.ok(await page.isDisabled('#locate'));
    assert.match(await page.innerText('#none'),/横坐标.*纵坐标/);
   }
   await page.click('#clear');await page.click('#fit');
   assert.ok(await page.evaluate(()=>!lookup&&$('locate').hidden&&zoom===1));
  }
 };
 await checkCoordinates(1440);
 const find=async(term,id)=>{
  await page.fill('#query',term);await page.press('#query','Enter');
  assert.equal(await page.evaluate(()=>selected?.id),id,term);
 };
 const checkCity=async width=>{
  await page.click('#fit');
  await find('赌石坊','shangliang');
  await page.click('#viewCity');
  await page.waitForFunction(()=>$('cityPlot').querySelector('img').naturalWidth===2000);
  assert.equal(await page.locator('#cityPlot button').count(),6);
  assert.equal(await page.locator('#cityFrom').inputValue(),'gate');
  assert.equal(await page.locator('#cityTo').inputValue(),'stones');
  assert.equal(await page.evaluate(()=>new Set([...places,...data.city.places].map(p=>p.icon)).size),339);
  assert.equal(await page.evaluate(()=>data.city.routes.length),30);
  assert.ok(await page.evaluate(()=>$('cityDialog').clientWidth===$('cityDialog').scrollWidth));
  await page.selectOption('#cityFrom','inn');
  await page.click('#cityPlot [data-id="market"]');
  assert.match(await page.locator('#cityInfo').innerText(),/百货商楼.*行路补给/);
  if([320,960,1440].includes(width))await cap('city_'+width);
  if(width===1440){
   await routeImage('city','city_directions');
   for(const pair of await page.evaluate(()=>data.city.routes.map(r=>[r.from,r.to,r.points.map(p=>p.join(',')).join(' ')]))){
    await page.selectOption('#cityFrom',pair[0]);
    await page.click('#cityPlot [data-id="'+pair[1]+'"]');
    assert.equal(await page.locator('#cityPlot polyline').last().getAttribute('points'),pair[2]);
   }
  }
  await page.click('#cityDialog form button');
  assert.ok(!await page.locator('#cityDialog').isVisible());
  await page.click('#fit');
 };
 await checkCity(1440);
 const related=()=>page.locator('#links button').evaluateAll(buttons=>buttons.map(b=>b.dataset.id));
 await find('万龙坞','record:central/dragon');
 assert.deepEqual(await related(),['c_longhu']);
 assert.ok(!await page.locator('#from').isVisible());
 assert.ok(!await page.locator('#to').isVisible());
 await cap('dragon');
 await page.locator('#links button').first().click();
 assert.equal(await page.locator('#title').innerText(),'龙湖');
 assert.ok((await related()).includes('record:central/dragon'));
 assert.ok(await page.locator('#from').isVisible());
 await page.click('#from');await find('藏龙窟','record:central/canglong');
 assert.deepEqual(await related(),[]);
 assert.match(await page.locator('#links').innerText(),/暂无公开地表位置/);
 assert.ok(!await page.locator('#to').isVisible());
 await find('青茅山','record:south/qingmao');
 assert.deepEqual((await related()).filter(id=>id.startsWith('house:')),['house:home','house:bai','house:xiong']);
 await page.locator('#links button[data-id="house:bai"]').click();await page.click('#to');
 assert.match(await page.locator('#pathText').innerText(),/龙湖.*白家寨会客楼.*格/);
 await page.click('#clear');
 await find('白家','record:south/clan:bai');
 assert.ok((await related()).includes('record:south/qingmao'));
 await find('百家','record:south/clan:bai_hundred');
 assert.deepEqual(await related(),['record:south/baigu']);
 await find('东海夏家','e_xia');await find('南疆夏家','record:south/clan:xia');
 await find('照影海域','e_mirror');
 assert.match(await page.locator('#source').innerText(),/地表航点为游戏推演/);
 await find('巨石缝隙','house:flower_cave');
 assert.match(await page.locator('#fact').innerText(),/游戏内需先发现洞口/);
 await page.fill('#query','地名不存在');assert.equal(await count(),0);
 await page.locator('#list button').click();assert.equal(await count(),379);
 await find('阿箬','house:road_guyue_post');
 assert.match(await page.innerText('#districtInfo'),/林正青.*篾匠/s);
 assert.equal(await page.locator('#districtInfo li').count(),4);
 assert.equal(await page.evaluate(()=>data.buildings.flatMap(b=>b.neighbours||[]).length),76);
 await cap('local_post');
 await find('青竹作坊','house:road_guyue_atelier');
 assert.match(await page.innerText('#districtInfo'),/猎获/);
 await find('青茅茶楼','house:road_guyue_tea');
 assert.match(await page.innerText('#districtInfo'),/体力/);
 await find('归帆埠','e_sail');
 assert.equal(await page.locator('#title').innerText(),'归帆埠');
 assert.equal(await page.locator('#links button').count(),6);
 await cap('port');
 await page.locator('#links button').filter({hasText:'草药屋'}).click();
 await page.click('#from');
 await page.fill('#query','沙狼城香料铺');await page.press('#query','Enter');
 await page.click('#to');await cap('door');
 await page.click('#via');
 const coast=await routeImage('trip','trip_coast');
 assert.equal(coast.steps,2446);
 await page.click('#itinerary form .gold');
 console.log(await page.locator('#pathText').innerText());
 const routes=await page.evaluate(()=>{
  const pathChecks=places.map(p=>pathfind(p,byId.get('c_bell')));
  return [pathChecks.length,pathChecks.every((r,i)=>r.length&&r[0]===pointId(places[i])&&r.at(-1)===pointId(byId.get('c_bell'))&&r.every((pt,j)=>net[pt>>3]&(1<<(pt&7))&&(!j||[1,W].includes(Math.abs(pt-r[j-1]))))),Math.max(...pathChecks.map(r=>r.length))];
 });
 console.log('BFS',routes);assert.equal(routes[0],333);assert.equal(routes[1],true);
 await page.click('#fit');await page.click('#clear');
 for(const [from,to,name] of [['shangliang','ge_camp','trip_north'],['e_sail','e_horn','trip_sea']]){
  await page.evaluate(([x,y])=>plotRoute(byId.get(x),byId.get(y)),[from,to]);
  await page.click('#via');
  const distant=await routeImage('trip',name);
  assert.ok(distant.steps>1000&&!distant.street);
  assert.equal(distant.steps, name==='trip_north'?1979:2130);
  if(name==='trip_sea')assert.ok(distant.vertical&&distant.locator);
  await page.click('#itinerary form .gold');
 }
 for(const [to,name] of [['house:road_e_sail_inn','trip_street'],['house:road_e_sail_shop','trip_same']]){
  await page.evaluate(id=>plotRoute(byId.get('house:road_e_sail_shop'),byId.get(id)),to);
  await page.click('#via');
  const local=await routeImage('trip',name);
  assert.ok(local.street);
  assert.equal(local.steps===0,name==='trip_same');
  await page.click('#itinerary form .gold');
 }
 await page.click('#fit');await page.click('#clear');
 const map=await page.locator('#map').boundingBox(),x=map.x+map.width/2,y=map.y+map.height/2;
 await page.mouse.move(x,y);await page.mouse.wheel(0,-15);await page.waitForFunction(()=>zoom>1);
 await page.mouse.down();await page.mouse.move(x+70,y-64,{steps:5});await page.mouse.up();
 assert.notDeepEqual(await page.evaluate(()=>[cx,cy]),[192,-384]);
 await page.click('#fit');await page.click('#roads');assert.equal(await page.locator('#roads').isChecked(),false);
 const [px,py]=await page.evaluate(()=>{const p=byId.get('w_shalang');return xy(p.x+.5,p.y+.5)});
 await page.mouse.click(map.x+px,map.y+py);assert.match(await page.locator('#title').innerText(),/沙狼城/);
 await page.click('#guide');assert.ok(await page.locator('#help').isVisible());await page.keyboard.press('Escape');
 await page.click('#fit');await page.click('#roads');
 await page.keyboard.press('/');
 assert.ok(await page.evaluate(()=>document.activeElement===$('query')));
 await find('沙狼城','w_shalang');
 await page.keyboard.press('Tab');
 await page.locator('#guide').focus();
 await page.keyboard.press('Escape');
 assert.ok(await page.evaluate(()=>selected===null));
 const level=await page.evaluate(()=>zoom);
 await page.keyboard.press('=');
 assert.ok((await page.evaluate(()=>zoom))>level);
 await page.keyboard.press('-');
 await page.click('#fit');
 for (const width of widths.slice(1)){
  await page.setViewportSize({width,height:width>1000?720:width>720?540:844});
  await page.click('#fit');await checkWidth();
  await checkPainting(width,'central',62);
  await checkGallery(width);
  await checkStock(width);
  await checkCoordinates(width);
  await checkCity(width);
  if(width===1280||width===960||width===375)await cap('size_'+width);
  await page.click('#sample');await checkWidth();
  if(width===960||width===375||width===320)await cap('size_route_'+width);
  await page.click('#clear');
  await find('青茅山','record:south/qingmao');await checkWidth();
  await page.locator('#links button[data-id="house:home"]').click();await checkWidth();
  if(width===320||width===960)await cap('street_'+width);
 }
 await page.setViewportSize({width:390,height:844});
 const cdp=await page.context().newCDPSession(page);
 await cdp.send('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:3});
 await page.click('#fit');
 await page.locator('#map').scrollIntoViewIfNeeded();
 const area=await page.locator('#map').boundingBox();
 const fingers=async(type,span=0)=>cdp.send('Input.dispatchTouchEvent',{type,touchPoints:span>0?[-1,1].map((sign,id)=>({x:area.x+area.width/2+sign*span,y:area.y+area.height/2,id})):[]});
 await fingers('touchStart',32);
 for(const n of [42,56,68,82,96])await fingers('touchMove',n);
 await fingers('touchEnd');
 assert.ok(await page.evaluate(()=>zoom>2.7&&zoom<3.3&&selected===null&&touches.size===0));
 await cap('pinch');
 await cdp.detach();
 const paths={pairs:0,steps:0,stops:0,portrait:0,street:0,local:0,longest:0,maxStops:0};
 if(full){
  // One BFS per start. Only measure geometry here, the seven representative PNGs above use actual downloads.
  for(let start=0;start<333;start+=23){
   const batch=await page.evaluate(first=>{
    const res={pairs:0,steps:0,stops:0,portrait:0,street:0,local:0,longest:0,maxStops:0};
    for(const a of places.slice(first,first+23)){
     const read=routeTree(a);
     for(const b of places){
      try{
       const cells=read(b);
       if(cells[0]!==pointId(a)||cells.at(-1)!==pointId(b))throw Error('missing endpoint');
       for(let j=0;j<cells.length;j++){
        const p=cells[j];
        if(!(net[p>>3]&(1<<(p&7))))throw Error('off the road');
        if(!j)continue;
        const prev=cells[j-1],delta=Math.abs(p-prev);
        if(delta!==W&&(delta!==1||Math.floor(p/W)!==Math.floor(prev/W)))throw Error('non-adjacent steps');
       }
       const plan=atlasPrint.planTrip(cells,a,b),marks=plan.markers;
       if(plan.rowH<145||plan.tall>14000||plan.h<400||plan.badges.length!==marks.length)throw Error('sheet extent '+[plan.h,plan.tall,plan.rowH]);
       if(marks[0].p!==a||(a!==b&&marks.at(-1).p!==b))throw Error('unlabelled end');
       for(const [i,m] of marks.entries()){
        if(m.xy[0]<plan.X||m.xy[0]>plan.X+plan.w||m.xy[1]<plan.Y||m.xy[1]>plan.Y+plan.h)throw Error('stop outside sheet');
        if(i&&m.k<marks[i-1].k)throw Error('itinerary out of order');
        const [x,y]=position(cells[m.k]);
        if(Math.hypot(x-(m.p.x+.5),y-(m.p.y+.5))>3)throw Error('stop too far away');
        const u=plan.badges[i];
        if(u.m!==m||u.x<plan.X+31||u.x>plan.X+plan.w-31||u.y<plan.Y+31||u.y>plan.Y+plan.h-31)throw Error('clipped index');
        for(let j=0;j<i;j++){
         const z=plan.badges[j];
         if(Math.hypot(u.x-z.x,u.y-z.y)<65)throw Error('overlapping indices');
        }
       }
       res.pairs++;res.stops+=marks.length;res.steps+=plan.steps;
       if(plan.side)res.portrait++;if(plan.hood)res.street++;if(a===b)res.local++;
       res.longest=Math.max(res.longest,plan.steps);res.maxStops=Math.max(res.maxStops,marks.length);
      }catch(err){throw Error(a.id+' to '+b.id+' · '+err.message)}
     }
    }
    return res;
   },start);
   for(const k of Object.keys(batch))paths[k]=k==='longest'||k==='maxStops'?Math.max(paths[k],batch[k]):paths[k]+batch[k];
   console.log('ALL ROUTES',paths.pairs,'of',333*333);
  }
  assert.equal(paths.pairs,333*333);assert.equal(paths.local,333);
  assert.ok(paths.portrait>0&&paths.street>0&&paths.longest>=2500);console.log(paths);
 }
 assert.deepEqual(errors,[]);assert.deepEqual(external,[]);
 assert.equal(chartHash(),sha256);
 if(output)fs.writeFileSync(path.join(output,'browser.json'),JSON.stringify({
  sha256,browser:browser.version(),widths,coordinates:widths,pinch:390,entries:379,gallery:203,routes:routes[0],downloads,paths,
  external:external.length,errors:errors.length,passed:true
 },null,2)+'\n');
 console.log('PASS desktop, mobile, gallery, routes, references, search, filters, drag/zoom, no network or errors');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
