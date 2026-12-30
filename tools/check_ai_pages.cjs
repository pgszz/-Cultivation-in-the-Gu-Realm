// Local browser smoke tests. Use Node 20+ with playwright-core and Chromium.
// node tools/check_ai_pages.cjs <generated index.html> [other reports...]
const { chromium } = require('playwright-core');
const assert = require('node:assert/strict');
const path = require('node:path');
const { fileURLToPath, pathToFileURL } = require('node:url');
const { existsSync, mkdirSync } = require('node:fs');

function verifyLinks(urls) {
  for(const href of new Set(urls)) {
    assert.equal(new URL(href).protocol,'file:');
    assert.ok(existsSync(fileURLToPath(href)),href);
  }
}

async function inspectDesk(page) {
  const data = await page.locator('#deskRecords').evaluate(el => JSON.parse(el.textContent));
  assert.equal(await page.locator('#topics button').count(),data.topics);
  assert.equal(await page.locator('#allSkills a').count(),Object.keys(data.skills).length);
  assert.equal(await page.locator('#reports a').count(),data.reviews.length);
  assert.equal(await page.locator('#presets button').count(),5);
  assert.ok(await page.locator('header img').evaluate(el=>el.naturalWidth>0));
  assert.ok((await page.textContent('#check')).includes('优化天气界面 --visual'));
  await page.fill('#ask','检查小窗口 <按钮> & 当前焦点');
  await page.click('#preview summary');
  assert.ok((await page.textContent('#brief')).includes('检查小窗口 <按钮> & 当前焦点'));
  assert.ok(!(await page.textContent('#check')).includes('小窗口'));
  await page.click('#copyBrief');
  await page.waitForFunction(()=>/已复制|已选中/.test(document.querySelector('#copyStatus').textContent));
  await page.click('#preview summary');
  await page.click('[data-topic="地图移动卡顿"]');
  assert.ok((await page.textContent('#checks')).includes('perfscenes'));
  await page.fill('#search','GuVfx');
  await page.press('#search','Enter');
  assert.equal(await page.textContent('#title'),'特效');
  await page.uncheck('#visual');
  assert.equal(await page.textContent('#check'),'python -X utf8 tools/ai.py check 特效 --report');
  await page.fill('#search','');
  await page.selectOption('#role','gudao-performance');
  assert.ok(await page.locator('#topics button').count()>0);
  await page.selectOption('#role','');
  await page.click('[data-topic="优化天气界面"]');
  assert.equal(await page.inputValue('#ask'),'检查小窗口 <按钮> & 当前焦点');
  await page.fill('#ask',data.catalog[0].example);
  const urls=await page.evaluate(()=>{
    const all=new Set();
    for(const b of document.querySelectorAll('button[data-topic]')){
      b.click();
      if(!document.querySelector('#check').textContent.endsWith(' --report'))throw Error('No report command');
      if(document.querySelector('#title').textContent!==b.dataset.topic)throw Error('Wrong topic');
      for (const a of document.querySelectorAll('a'))all.add(a.href);
    }
    return [...all];
  });
  verifyLinks(urls);
  console.log('Desk links', urls.length);
  await page.reload();
}

async function inspectReport(page) {
  const data = await page.locator('#records').evaluate(el => JSON.parse(el.textContent));
  const both = !!data.before;
  assert.equal(await page.locator('.batch').count(), both ? 2 : 1);
  await page.click('[data-page="logs"]');
  verifyLinks(await page.locator('#logs a').evaluateAll(files=>files.map(a=>a.href)));
  assert.equal(await page.locator('.row').count(), data.current.steps.length + (data.before?.steps.length || 0));
  assert.equal(await page.locator('.row .bad:first-child').count(),
    [data.current, data.before].filter(Boolean).flatMap(x=>x.steps).filter(s=>!s.passed).length);
  if (await page.locator('[data-page="perf"]').isVisible()) {
    await page.click('[data-page="perf"]');
    assert.ok(await page.locator('table tr').count());
  }
  const gallery = page.locator('[data-page="gallery"]');
  if (!await gallery.isVisible()) return;
  await gallery.click();
  const frames = page.locator('#frames img');
  await page.waitForFunction(()=>Array.from(document.querySelectorAll('#frames img')).every(i=>i.naturalWidth>0));
  const first = await page.textContent('#name');
  const n = await page.locator('#list button').count();
  if (n>1) {
    await page.click('#next');
    assert.notEqual(await page.textContent('#name'),first);
    await page.keyboard.press('ArrowLeft');
    assert.equal(await page.textContent('#name'),first);
  }
  await page.fill('#search','__no_such_scene__');
  assert.equal(await frames.count(),0);
  await page.fill('#search',first);
  assert.equal(await page.locator('#list button').count(),1);
  await page.fill('#search','');
  await frames.first().click();
  await page.waitForSelector('dialog[open]');
  await page.click('#large');
  assert.equal(await page.locator('#large.native').count(),1);
  await page.keyboard.press('Escape');
  if (both) {
    await page.check('#pairs');
    const matches = Object.keys(data.current.images).filter(k=>Object.hasOwn(data.before.images,k));
    assert.equal(await page.locator('#list button').count(),matches.length);
    if (matches.length && data.current.resolution !== data.before.resolution)
      assert.ok(await page.isDisabled('#wipe'));
    if (await page.isEnabled('#wipe')) {
      await page.click('#wipe');
      await page.focus('#split');
      await page.keyboard.press('ArrowRight');
      assert.equal(await page.locator('#frames').evaluate(el=>el.style.getPropertyValue('--split')),'51%');
      await page.click('#side');
    }
    await page.uncheck('#pairs');
  }
  // Decode every referenced image without keeping a grid of full-resolution frames in memory.
  const count = await page.evaluate(async()=>{
    const {current,before}=JSON.parse(document.querySelector('#records').textContent);
    const items=[...Object.values(current.images),...Object.values(before?.images||{})];
    for (const item of items) {
      const pic=new Image();pic.src=item.url;await pic.decode();
      if(pic.naturalWidth!==item.width || pic.naturalHeight!==item.height) throw Error(item.url);
    }
    return items.length;
  });
  console.log('PNG',count);
}

(async()=>{
  const files=process.argv.slice(2);
  if(!files.length)throw Error('Expected a generated AI workspace or report.');
  const browser=await chromium.launch({headless:true, executablePath:process.env.ATLAS_CHROMIUM});
  try {
    for (const file of files) {
      const page = await browser.newPage({viewport:{width:1440,height:920}, locale:'zh-CN'});
      const errors=[];
      page.on('pageerror',e=>errors.push(e.message));
      page.on('console',msg=>{if(msg.type()==='error')errors.push(msg.text())});
      await page.route('**/*',route=>{
        if (route.request().url().startsWith('file:'))return route.continue();
        errors.push(route.request().url());return route.abort();
      });
      await page.goto(pathToFileURL(path.resolve(file)).href);
      assert.deepEqual(errors,[]);
      if(await page.locator('#deskRecords').count()) await inspectDesk(page);
      else await inspectReport(page);
      for (const width of [1440,1280,960,768,390,320]) {
        await page.setViewportSize({width,height:width<600?840:900});
        const overflow=await page.evaluate(()=>document.documentElement.scrollWidth-innerWidth);
        assert.ok(overflow<=1, 'Width '+width+' overflow '+overflow);
        if(process.env.AI_SCREEN_DIR && [1440,390].includes(width)){
          mkdirSync(process.env.AI_SCREEN_DIR,{recursive:true});
          await page.screenshot({path:path.join(process.env.AI_SCREEN_DIR,path.basename(path.dirname(file))+'-'+width+'.png')});
        }
      }
      assert.deepEqual(errors,[]);
      console.log('PASS',file);
      await page.close();
    }
  } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exitCode=1});
