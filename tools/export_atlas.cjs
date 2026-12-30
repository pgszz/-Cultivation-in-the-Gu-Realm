// Export the same maps as the local browser's download buttons.
const {chromium}=require('playwright-core');
const {pathToFileURL}=require('node:url'),path=require('node:path'),fs=require('node:fs');
const assert=require('node:assert/strict'),crypto=require('node:crypto');
const source=process.argv[2];
if(!source)throw Error('Usage: node tools/export_atlas.cjs <map.html> [output path] [0.5 | 1]');
const folder=path.resolve(process.argv[3]||path.dirname(source)),ratio=Number(process.argv[4]||1);
const size={world:[6400,5480],streets:[6400,5160],gallery:[6400,5680],
 north:[6400,3000],central:[6400,3320],south:[6400,5560],west:[2560,7480],east:[2560,7480],city:[2000,1400]};
const chartHash=()=>crypto.createHash('sha256').update(fs.readFileSync(source)).digest('hex');
const sha256=chartHash();
fs.mkdirSync(folder,{recursive:true});
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,headless:true});
 try{
  const page=await browser.newPage({viewport:{width:1440,height:900},locale:'zh-CN',acceptDownloads:true});
  const errors=[],requests=[];
  page.on('request',r=>{if(!/^(file|data|blob):/.test(r.url()))requests.push(r.url())});
  page.on('pageerror',e=>{errors.push(e.message);console.error(e.message)});
  page.on('console',msg=>{if(msg.type()==='error'){errors.push(msg.text());console.error(msg.text())}});
  await page.goto(pathToFileURL(path.resolve(source)).href);
  assert.deepEqual(errors,[]);
  await page.click('#guide');
  await page.selectOption('#plateSize',String(ratio));
  const reports={};
  for(const kind of Object.keys(size)){
   const ready=page.waitForEvent('download',{timeout:120000}).catch(()=>null);
   await page.click('button[data-plate="'+kind+'"]');
   await page.waitForFunction(()=>!atlasPrint.state.busy,null,{timeout:120000});
   assert.deepEqual(errors,[]);
   const report=await page.evaluate(()=>atlasPrint.state.report);
   const file=await ready;
   assert.ok(file&&report,await page.innerText('#plateResult'));
   const target=path.join(folder,file.suggestedFilename());
   await file.saveAs(target);
   const bytes=fs.readFileSync(target);
   assert.equal(bytes.subarray(0,8).toString('hex'),'89504e470d0a1a0a');
   assert.deepEqual([bytes.readUInt32BE(16),bytes.readUInt32BE(20)],size[kind].map(v=>v*ratio));
   assert.strictEqual(new Set(report.labels).size,{world:206,streets:130,gallery:203,north:21,central:27,south:99,west:29,east:30,city:6}[kind]);
   if(report.leaderConflicts)console.error('Crossings',kind,report.unresolved);
   if(kind==='world'){
    assert.equal(report.regionTitles,5);
    assert.equal(report.pictures,206);
    assert.equal(report.leaderConflicts,0);
    assert.deepEqual(report.unresolved,[]);
   }else if(kind==='streets'){
    assert.equal(report.districts.length,19);
    assert.equal(report.buildingOverlaps,0);
   }else if(kind==='city'){
    assert.equal(report.routes,30);
    assert.deepEqual(report.labels,await page.evaluate(()=>data.city.places.map(p=>p.id)));
   }else if(kind==='gallery'){
    assert.equal(report.pictures,203);
    assert.deepEqual(report.regions,{north:21,central:27,south:96,west:29,east:30});
    assert.deepEqual(report.labels,await page.evaluate(()=>gallerySites.map(p=>p.id)));
   }else{
    const area=await page.evaluate(k=>rr[k].bounds,kind);
    assert.deepEqual(report.area,area);
    assert.equal(report.leaderConflicts,0);
    assert.deepEqual(report.unresolved,[]);
    assert.equal(report.pictures,report.labels.length);
   }
   report.source_sha256=sha256;
   report.file=path.basename(target);
   report.bytes=bytes.length;
   report.sha256=crypto.createHash('sha256').update(bytes).digest('hex');
   reports[kind]=report;
   console.log({...report,labels:report.labels.length,districts:report.districts?.length});
  }
  assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);
  assert.equal(chartHash(),sha256);
  fs.writeFileSync(path.join(folder,'sheets.json'),JSON.stringify(reports,null,2)+'\n');
 }finally{await browser.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
