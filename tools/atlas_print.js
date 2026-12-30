// 单文件离线行图的高清输出。以导出的整数格、街景边界和完整货单为准。
const atlasPrint=(()=>{
 const ink='#092925',deep='#09211f',gold='#efd19a',bone='#fff1cc',jade='#9cdabe',muted='#b2c8b6';
 const song='"SimSun","Songti SC","Microsoft YaHei",serif';
 const kai='"KaiTi","STKaiti","Kaiti SC",serif';
 const sans='"Microsoft YaHei","PingFang SC",sans-serif';
 const num='"Georgia","Times New Roman",serif';
 const lines={world:'五域山河全图',streets:'五域街巷门牌',gallery:'五域地标图鉴',city:'商家城街图'};
 const heights={world:5480,streets:5160,gallery:5680,city:1400};
 const regionSheets={
  north:['北原山川图',5,'北部冰原与草场之间，王庭在中。南出甘草界壁，可循驿路到中洲。'],
  central:['中洲山河图',5,'天梯山居中，地渊在西。落天河向东入海，南北驿道穿过群山。'],
  south:['南疆三江图',5,'赤龙江、碧龙江与黄龙江在两处交汇。青茅山有三寨，商量山可进商家城。'],
  west:['西漠绿洲图',3.5,'沿商道找水源，在绿洲和井边补给。'],
  east:['东海航路图',3.5,'踏水行舟，靠岸收帆。沿北侧浮标绕过气海涡心。']
 };
 const widths={world:6400,streets:6400,gallery:6400,city:2000};
 for(const [key,[title,u]] of Object.entries(regionSheets)){
  lines[key]=title;
  widths[key]=u===5?6400:2560;
  heights[key]=rr[key].bounds[3]*u+760;
 }
 const state={busy:false,report:null};
 const names=siteRegions;
 const examples=['ge_camp','c_tianti','s_trade','w_shalang','e_sail'];
 const stroke='#aa9769';
 function graphics(canvas,ratio){
  const c=canvas.getContext('2d',{alpha:false});
  if(!c)throw Error('当前窗口不能创建画布');
  c.scale(ratio,ratio);c.lineJoin='round';c.lineCap='round';c.textBaseline='middle';
  c.imageSmoothingEnabled=true;c.imageSmoothingQuality='high';
  function block(x,y,w,h,fill,border=null,thickness=1,r=0){
   c.beginPath();c.roundRect(x,y,w,h,r);
   if(fill){c.fillStyle=fill;c.fill()}
   if(border){c.strokeStyle=border;c.lineWidth=thickness;c.stroke()}
  }
  function text(t,x,y,size,color=bone,font=sans,align='left',weight=400,max=Infinity){
   c.font=weight+' '+size+'px '+font;c.fillStyle=color;c.textAlign=align;
   if(isFinite(max))c.fillText(t,x,y,max);
   else c.fillText(t,x,y);
  }
  function path(list,color,width=1,dash=[],fill=false){
   c.beginPath();
   for(const [x,y] of list)c.lineTo(x,y);
   if(fill){c.closePath();c.fillStyle=color;c.fill()}
   else{c.setLineDash(dash);c.strokeStyle=color;c.lineWidth=width;c.stroke();c.setLineDash([])}
  }
  function circle(x,y,r,fill,border=null,width=2){
   c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fillStyle=fill;c.fill();
   if(border){c.strokeStyle=border;c.lineWidth=width;c.stroke()}
  }
  function artAt(image,x,y,width,height,shadow=0){
   const scale=Math.min(width/image.naturalWidth,height/image.naturalHeight);
   const a=image.naturalWidth*scale,b=image.naturalHeight*scale;
   if(shadow){c.save();c.shadowBlur=shadow;c.shadowColor='#0c241dd4';c.shadowOffsetY=3}
   c.drawImage(image,x-a/2,y-b/2,a,b);
   if(shadow)c.restore();
  }
  function compass(x,y){
   circle(x,y,59,deep,gold,2);
   const p=[[x,y-74],[x-12,y-12],[x-60,y],[x-12,y+12],[x,y+66],[x+12,y+12],[x+60,y],[x+12,y-12]];
   path(p,jade,1,[],true);
   path([p[1],p[0],p[7],[x,y+4]],gold,1,[],true);
   circle(x,y,9,ink,gold,2);text('北',x,y-95,32,gold,kai,'center',600);
  }
  function frame(width,height,title,subtitle){
   block(0,0,width,height,deep);
   block(29,29,width-58,height-58,null,stroke,3);
   block(41,41,width-82,height-82,null,'#897b53',1);
   for(const a of [0,1])for(const b of [0,1]){
    c.save();c.translate(a*width,b*height);c.scale(a?-1:1,b?-1:1);
    path([[25,122],[25,28],[141,28],[141,44],[80,44],[80,83],[44,83],[44,142],[63,142],[63,62],[108,62]],gold,4);
    c.restore();
   }
   block(156,92,134,134,'#a6432e','#f8ca8e',3,7);
   block(164,100,118,118,null,'#f8ca8e',2,3);
   for(const [i,t] of ['蛊','道','修','仙'].entries())text(t,196+(i%2)*54,133+Math.floor(i/2)*54,51,'#ffe7ba',kai,'center',600);
   text(title.split('').join(' '),338,138,106,gold,kai,'left',600);
   text(subtitle,343,224,33,muted,sans);
   const start=width*.283,gap=(width-480-start)/5;
   for(let i=0;i<5;i++){
    const region=rr[names[i]],sig=byId.get(examples[i]),x=start+gap*i;
    path([[x-35,96],[x-35,225]],'#466459',2);
    artAt(art[sig.icon],x+92,157,182,167,6);
    text(region.name,x+211,137,61,bone,kai,'left',600);
    text(region.wall,x+211,206,32,muted,song);
    circle(x+373,133,13,region.color,'#f0e3b46b',2);
   }
   compass(width-238,178);
   path([[130,279],[width-130,279]],stroke,2);
  }
  function mark(x,y,kind,r=11){
   if(kind==='town'){
    block(x-r,y-r,r*2,r*2,'#ffd88a',ink,4,2);
    block(x-r*.43,y-r*.43,r*.86,r*.86,ink,null,0,1);
   }else if(kind==='camp'){
    const diamond=[[x,y-r-2],[x+r+2,y],[x,y+r+2],[x-r-2,y],[x,y-r-2]];
    path(diamond,'#99fbd6',1,[],true);path(diamond,deep,4);
   }else circle(x,y,r*.74,'#fff2cb',deep,4);
  }
  return {c,block,text,path,circle,artAt,frame,mark,compass};
 }
 const inside=(b,r)=>b.x>=r.x&&b.y>=r.y&&b.x+b.w<=r.x+r.w&&b.y+b.h<=r.y+r.h;
 const intersects=(a,b,pad=0)=>a.x+a.w+pad>b.x&&b.x+b.w+pad>a.x&&a.y+a.h+pad>b.y&&b.y+b.h+pad>a.y;
 const centered=(x,y,w,h)=>({x:x-w/2,y:y-h/2,w,h});
 const fit=(a,b,r)=>Math.max(a,Math.min(b,r));
 const foot=(a,b)=>[fit(b.x,b.x+b.w,a.x),fit(b.y,b.y+b.h,a.y)];
 function through(a,tail,box,pad=0){
  let min=0,max=1;
  for(const [v,delta,lo,hi] of [[a.x,tail[0]-a.x,box.x-pad,box.x+box.w+pad],[a.y,tail[1]-a.y,box.y-pad,box.y+box.h+pad]]){
   if(Math.abs(delta)<.001){if(v<lo||v>hi)return false;continue}
   let t0=(lo-v)/delta,t1=(hi-v)/delta;
   if(t0>t1)[t0,t1]=[t1,t0];
   min=Math.max(min,t0);max=Math.min(max,t1);
   if(min>max)return false;
  }
  return true;
 }
 function crossing(a,ta,b,tb){
  const cross=(x,y,u,v)=>x*v-y*u;
  const x=ta[0]-a.x,y=ta[1]-a.y,u=tb[0]-b.x,v=tb[1]-b.y;
  const det=cross(x,y,u,v);
  if(Math.abs(det)<.001)return false;
  const k=cross(b.x-a.x,b.y-a.y,u,v)/det,l=cross(b.x-a.x,b.y-a.y,x,y)/det;
  return k>0&&k<1&&l>0&&l<1;
 }

// 每个图签都有落点。先排近邻多的地点，再为有余白的地点放插画。
 function letterpress(c,points,bounds,heads){
  const fixed=points.map(p=>({...centered(p.x,p.y,p.large?32:23,p.large?32:23),point:p})).concat(heads);
  for(const p of points){
   p.density=points.reduce((n,q)=>n+Math.exp(-((q.x-p.x)**2+(q.y-p.y)**2)/29000),0);
   if(p.density>=4.7&&!p.p.book&&!p.large)p.size=24;
   c.font=p.weight+' '+p.size+'px '+p.font;
   const inset=!p.large&&!p.p.book&&p.p.region==='south';
   p.height=p.size+(inset?15:22);
   p.inset=p.embedded?p.height:0;
   p.width=Math.ceil(c.measureText(p.title).width)+(inset?20:34)+p.inset;
   p.base=p.priority=p.density+(p.large ? .55 : 0);
  }
  let best=Infinity,layout=[],obstacles=[];
  for(let attempt=0;attempt<80;attempt++){
   const gutter=attempt<12?7:attempt<30?5:3;
   const arranged=[],items=fixed.slice(),retry=new Set();
   let cost=0;
   for(const p of points.slice().sort((a,b)=>b.priority-a.priority)){
    let win=null,score=Infinity;
    const w=p.width,h=p.height;
    const close=items.filter(b=>Math.abs(b.x+b.w/2-p.x)<w+b.w/2+550&&Math.abs(b.y+b.h/2-p.y)<h+b.h/2+400);
    const leaders=arranged.filter(k=>Math.abs(k.p.x-p.x)<1100&&Math.abs(k.p.y-p.y)<850);
    for(const r of [19,29,38,59,82,110,145,180,230,300,420]){
     if(score<r)break;
     const offsets=[[0,h/2+r],[w/2+r,0],[-w/2-r,0],[0,-h/2-r],
      [w*.38,h/2+r],[-w*.38,h/2+r],[w/2+r,h*.45],[-w/2-r,-h*.45]];
     for(let j=0;j<16;j++){
      const t=j*Math.PI/8;
      offsets.push([(r+w/2)*Math.cos(t),(r+h/2)*Math.sin(t)]);
     }
     for(let k=0;k<offsets.length;k++){
      const [dx,dy]=offsets[k],box=centered(Math.round(p.x+dx),Math.round(p.y+dy),w,h);
      if(!inside(box,bounds)||close.some(b=>intersects(b,box,gutter)))continue;
      const tail=foot(p,box),conflicts=[];
      const distance=Math.hypot(tail[0]-p.x,tail[1]-p.y);
      let s=distance+(k===0?0:k===1||k===2?6:k===3?20:12);
      if(s>=score)continue;
      for(const b of close){
       if(p===b.point)continue;
       if(through(p,tail,b,2)){s+=2000;conflicts.push(b.point||p)}
      }
      for(const other of leaders){
       if(through(other.p,other.tail,box,2)||crossing(p,tail,other.p,other.tail)){
        s+=2000;conflicts.push(other.p);
       }
      }
      if(s<score){score=s;win={box,tail,p,conflicts}}
     }
    }
    if(!win)throw Error('图签没有空位 · '+p.title);
    win.box.point=p;items.push(win.box);arranged.push(win);
    if(win.conflicts.length){
     retry.add(p);
     for(const other of win.conflicts)retry.add(other);
     cost+=win.conflicts.length;
    }
   }
   if(cost<best){layout=arranged;obstacles=items;best=cost}
   if(!cost)break;
   // 在拥挤区轮换排字顺序，保持每次在同一地表上都能复现。
   for(const [i,p] of points.entries()){
    const noise=Math.sin((i+1)*119.31+(attempt+1)*321.8);
    p.priority=p.base+noise*(attempt%4+1)+(retry.has(p)?2:0);
   }
  }
  for(const a of layout){
   if(!inside(a.box,bounds)||obstacles.some(b=>b!==a.box&&intersects(b,a.box,1)))throw Error('图签重叠 · '+a.p.title);
  }
  return {layout,obstacles,conflicts:best};
 }
 function addPlaces(g,report,points,bounds,heads,zoom=1){
  const {c,block,path,artAt,text,mark,circle}=g;
  // 能在坐标上方安放插画时保留大图，否则在图签左侧预留小图。每次排版都重新核对引线。
  let layout,conflicts,obstacles;
  for(let pass=0;pass<=points.length;pass++){
   ({layout,obstacles,conflicts}=letterpress(c,points,bounds,heads));
   let retry=false;
   for(const a of layout.slice().sort((a,b)=>Number(b.p.large)-Number(a.p.large)||Number(b.p.p.book)-Number(a.p.p.book))){
    if(a.p.embedded)continue;
    const {x,y,p,large}=a.p,pic=art[p.icon];
    const first=(large?190:important.has(p.id)?172:p.book?137:88)*zoom;
    for(const k of [1,.79,.6,.46]){
     const side=first*k,scale=side/Math.max(pic.naturalWidth,pic.naturalHeight);
     const pw=pic.naturalWidth*scale,ph=pic.naturalHeight*scale;
     if(side<55)break;
     const box={x:x-pw/2,y:y-ph-16,w:pw,h:ph};
     if(!inside(box,bounds)||obstacles.some(b=>(b.point!==a.p||b===a.box)&&intersects(b,box,5))||layout.some(z=>through(z.p,z.tail,box,2)))continue;
     obstacles.push(box);a.picture=box;break;
    }
    if(!a.picture){a.p.embedded=true;retry=true}
   }
   if(!retry)break;
  }
  report.leaderConflicts=conflicts;
  if(layout.some(a=>a.picture&&layout.some(b=>intersects(a.picture,b.box,1))))throw Error('插画压住地名');
  if(conflicts)throw Error('当前字体下图签引线相交，请切换至中文字体后重试');
  report.unresolved=layout.filter(a=>a.conflicts.length).map(a=>[a.p.title,...a.conflicts.map(b=>b.title)]);
  report.regionTitles=heads.length;
  report.labels=layout.map(item=>item.p.p.id);report.pictures=0;report.inlinePictures=0;
  for(const {picture:pic,p} of layout){
   if(!pic)continue;
   artAt(art[p.p.icon],pic.x+pic.w/2,pic.y+pic.h/2,pic.w,pic.h,7);report.pictures++;
  }
  for(const {p,tail} of layout){
   path([[p.x,p.y],tail],'#11271feb',6);path([[p.x,p.y],tail],bone,2);
  }
  for(const {p,box} of layout){
   const {x,y,w,h}=box;
   const color=!p.p.book?jade:p.large?'#f8df9e':'#fbefcc';
   const rim=!p.p.book?(p.large?jade:'#84b7a2'):p.large?gold:'#cab37f';
   block(x,y,w,h,!p.p.book?'#123732f1':p.large?'#102721f7':'#0d2d27eb',rim,p.large?3:1.5,5);
   if(p.inset){
    artAt(art[p.p.icon],x+h/2+3,y+h/2,h-5,h-5);report.pictures++;report.inlinePictures++;
   }
   text(p.title,x+(w+p.inset)/2,y+h/2+1,p.size,color,p.font,'center',p.weight);
   mark(p.x,p.y,p.large?'town':p.p.kind==='camp'?'camp':'stop',p.large?14:11);
   if(p.large&&p.p.kind==='camp')circle(p.x+15,p.y-14,6,'#86f2c4',deep,2);
  }
 }
 function world(g,report){
  const {c,path,block,text,circle,artAt,mark,frame}=g;
  const width=6400,height=5480,U=2.5,X=160,Y=340;
  const pos=(x,y)=>[X+(x-left)*U,Y+(y-northEdge)*U];
  const bounds={x:X+9,y:Y+9,w:W*U-18,h:H*U-18};
  frame(width,height,lines.world,'青茅山前期　 ·　 五域地表与山川商路　 /　卷一');
  block(X-9,Y-9,W*U+18,H*U+18,null,gold,3);
  c.drawImage(bg,X,Y,W*U,H*U);
  block(X,Y,W*U,H*U,'#08282520');
  for(let i=-1000;i<left+W;i+=100){
   const x=pos(i,0)[0],major=i%200===0;
   for(const y of [Y,Y+H*U]){
    const sign=y===Y?-1:1;
    path([[x,y],[x,y+(major?18:10)*sign]],gold,major?2:1);
    if(major)text(i,x,y+34*sign,26,gold,num,'center');
   }
  }
  for(let j=-1300;j<northEdge+H;j+=100){
   const y=pos(0,j)[1],major=j%200===0;
   for(const x of [X,X+W*U]){
    const sign=x===X?-1:1;
    path([[x,y],[x+(major?18:10)*sign,y]],gold,major?2:1);
    if(major)text(j,x+59*sign,y,26,gold,num,'center');
   }
  }
  for(const id of names){
   const [x,y,w,h]=rr[id].bounds,[a,b]=pos(x,y);
   block(a+4,b+4,w*U-8,h*U-8,null,'#192e2780',8);
   block(a+4,b+4,w*U-8,h*U-8,null,rr[id].color,3);
  }
  for(const line of data.land){
   const pts=line.map(q=>pos(...q));
   path(pts,'#3d3022ad',9);path(pts,'#ffdb8ce5',4.5);
  }
  for(const lane of data.sea){
   const pts=lane.map(q=>pos(...q));
   path(pts,'#17383185',7,[14,14]);path(pts,'#e0fcf5e7',4,[14,14]);
  }
  const villages=[['house:home','青茅山 · 古月山寨'],['house:bai','白家寨'],['house:xiong','熊家寨']].map(([id,name])=>({...byId.get(id),name,book:true,clanLabel:true}));
  const points=data.sites.concat(villages).map(p=>{
   const [x,y]=pos(p.x+.5,p.y+.5),large=city(p)||!!p.clanLabel;
   return {p,x,y,large,title:p.name,weight:large?700:p.book?600:500,font:large?kai:p.book?song:sans,size:large?39:p.book?32:27};
  });
  const heads=[];
  for(const key of names){
   const [x,y,w,h]=rr[key].bounds;
   const [sx,sy]=pos(x,y);let score=-Infinity,pick=null;
   for(let yi=1;yi<=17;yi++)for(let xi=1;xi<=19;xi++){
    const ax=sx+159+(w*U-318)*xi/20,ay=sy+108+(h*U-216)*yi/18;
    const temp=centered(ax,ay,286,144);
    const nearest=Math.min(...points.map(p=>Math.hypot((p.x-ax)*.77,(p.y-ay)*1.12)));
    const merit=Math.min(350,nearest)-Math.hypot(xi-10,yi-9)*19;
    if(merit>score&&nearest>153){score=merit;pick=temp}
   }
   if(!pick)throw Error(rr[key].name+'缺少图签空位');
   heads.push(pick);
   const cx=pick.x+pick.w/2,cy=pick.y+pick.h/2;
   block(pick.x,pick.y,pick.w,pick.h,'#092c28f2',gold,3,8);
   block(pick.x+8,pick.y+8,pick.w-16,pick.h-16,null,'#a8b387',1.5,5);
   text(rr[key].name.split('').join(' '),cx,cy-21,67,gold,kai,'center',600);
   text(rr[key].wall,cx,cy+38,30,bone,song,'center',600);
  }
  addPlaces(g,report,points,bounds,heads);
  const base=5265;
  for(const [x,kind,t] of [[188,'town','街市及三寨'],[673,'camp','补给营地'],[1110,'stop','踏查点']]){
   mark(x,base,kind,16);text(t,x+46,base,38,bone);
  }
  path([[1495,base],[1612,base]],gold,6);text('商路',1650,base,38);
  path([[1900,base],[2020,base]],jade,5,[15,14]);text('航线',2060,base,38);
  block(2380,base-29,266,59,ink,gold,2,6);text('有原著依据',2513,base,34,bone,song,'center',600);
  block(2700,base-29,266,59,'#123732',jade,2,6);text('游戏地点',2833,base,31,jade,sans,'center');
  text('地表  2,432 × 1,920 格　　 203 处踏查点　　 28 处补给营地',3210,base,37,gold,sans,'left',500);
  path([[5600,base+17],[6100,base+17]],gold,4);
  for(let i=0;i<=4;i++)path([[5600+125*i,base+7],[5600+125*i,base+26]],gold,3);
  text('200 格',5850,base-22,32,gold,sans,'center');
  path([[160,5340],[6240,5340]],stroke,1.5);
  text('杏色图签有地名、势力或地理关系依据，青色为游戏地点。坐标、道路、街区及未明方位由游戏安排。',161,5391,32,muted);
  text('上北下南　 ·　 界壁可步行穿越　 ·　 东海入水行舟，靠岸收帆',6235,5391,32,muted,sans,'right');
 }

 // 分域图沿用地表格心和同一套图签约束，跨界路段只在域内的部分着墨。
 function regional(g,report,key){
  const {c,path,block,text,circle,artAt,compass,mark}=g;
  const [title,u,description]=regionSheets[key];
  const region=rr[key],[originX,originY,cols,rows]=region.bounds;
  const width=widths[key],height=heights[key],X=(width-u*cols)/2,Y=350;
  const bottom=Y+u*rows,right=X+u*cols,narrow=width<3000;
  const pos=(x,y)=>[X+(x-originX)*u,Y+(y-originY)*u];
  const sites=gallerySites.filter(s=>s.region===key);
  const towns=sites.filter(city),camps=sites.filter(p=>p.kind==='camp');
  const head=names.indexOf(key);
  report.area=region.bounds;report.camps=camps.length;report.towns=towns.length;
  block(0,0,width,height,deep);
  block(30,30,width-60,height-60,null,stroke,3);block(42,42,width-84,height-84,null,stroke);
  for(const x of [42,width-96])for(const y of [42,height-96]){
   block(x,y,54,54,'#254338',stroke,2);block(x+13,y+13,28,28,deep,gold,2);
  }
  block(X,86,118,162,'#903d2d',gold,2.5,6);
  block(X+8,94,102,146,null,'#f0b57a',2,4);
  text('分',X+59,134,59,bone,kai,'center',600);text('一二三四五'[head],X+59,207,59,bone,kai,'center',600);
  text(title.split('').join(' '),X+167,139,96,gold,kai,'left',600);
  text('蛊道修仙　 /　 青茅山前期　 ·　 '+region.wall,X+175,232,33,muted,song);
  const line=sites.length+' 处踏查点　 ·　 '+towns.length+' 处街市'+(key==='south'?'及三寨':'')+'　 ·　 '+camps.length+' 处营地';
  text(line,X+1050,123,39,bone,sans,'left',500,narrow?890:1330);
  text(description,X+1050,217,32,muted,sans,'left',400,narrow?935:2650);
  if(!narrow){
   const sample=towns.concat(sites.filter(p=>important.has(p.id)&&!city(p))).slice(0,3);
   for(const [i,p] of sample.entries()){
    const x=width-2360+598*i;
    path([[x,98],[x,232]],'#47614e',2);
    artAt(art[p.icon],x+125,166,180,170,7);
    text(short(p),x+249,144,46,bone,kai,'left',600,314);
    text(coord(p),x+249,208,32,jade,num);
   }
  }
  compass(width-(narrow?201:440),180);
  path([[X,284],[right,284]],stroke,2);
  block(X-7,Y-7,cols*u+14,rows*u+14,null,gold,3);
  c.drawImage(bg,originX-left,originY-northEdge,cols,rows,X,Y,cols*u,rows*u);
  block(X,Y,cols*u,rows*u,'#0727201c',region.color,4);
  c.save();c.beginPath();c.rect(X,Y,cols*u,rows*u);c.clip();
  for(const pathList of [data.land,data.sea]){
   const sea=pathList===data.sea;
   for(const points of pathList){
    const trace=points.map(q=>pos(...q));
    path(trace,sea?'#0e282db0':'#2b2119b8',sea?9:12,sea?[21,13]:[]);
    path(trace,sea?'#e5fffa':'#ffe2a0',sea?5:6,sea?[21,13]:[]);
   }
  }
  c.restore();
  for(let x=Math.ceil(originX/50)*50;x<originX+cols;x+=50){
   const a=pos(x,originY)[0],major=x%100===0;
   if(a<X+28||a>right-28)continue;
   for(const [y,dir] of [[Y,-1],[bottom,1]]){
    path([[a,y],[a,y+(major?19:10)*dir]],gold,2);
    if(major)text(x,a,y+40*dir,30,gold,num,'center');
   }
  }
  for(let y=Math.ceil(originY/50)*50;y<originY+rows;y+=50){
   const a=pos(originX,y)[1],major=y%100===0;
   if(a<Y+25||a>bottom-25)continue;
   for(const [x,dir] of [[X,-1],[right,1]]){
    path([[x,a],[x+(major?19:10)*dir,a]],gold,2);
    if(major)text(y,x+61*dir,a,28,gold,num,'center');
   }
  }
  const entries=sites.slice();
  if(key==='south')for(const [id,name] of [['house:home','青茅山 · 古月山寨'],['house:bai','白家寨'],['house:xiong','熊家寨']]){
   entries.push({...byId.get(id),name,book:true,clanLabel:true});
  }
  const points=entries.map(p=>{
   const [x,y]=pos(p.x+.5,p.y+.5),large=city(p)||!!p.clanLabel;
   return {p,x,y,large,title:p.name,weight:large?700:p.book?600:500,font:large?kai:p.book?song:sans,
    size:large?49:p.book?40:34};
  });
  addPlaces(g,report,points,{x:X+10,y:Y+10,w:cols*u-20,h:rows*u-20},[],1.4);
  const ly=bottom+120;
  for(const [offset,style,label] of [[25,'town',key==='south'?'街市及三寨':'街市'],[381,'camp','补给营地'],[714,'stop','踏查点']]){
   mark(X+offset,ly,style,16);text(label,X+offset+42,ly,35,bone);
  }
  path([[X+1010,ly],[X+1096,ly]],gold,6);text('商路',X+1130,ly,35);
  if(key==='east'||key==='central'){
   path([[X+1320,ly],[X+1420,ly]],jade,6,[15,14]);text('航线',X+1450,ly,35);
  }
  const scale=100*u;
  path([[right-scale,ly+16],[right,ly+16]],gold,4);
  for(let i=0;i<=4;i++)path([[right-scale*i/4,ly+6],[right-scale*i/4,ly+29]],gold,3);
  text('100 格',right-scale/2,ly-20,32,gold,sans,'center');
  if(!narrow){
   text('五域地表　 /　 横向 '+cols+' 格　 ×　 纵向 '+rows+' 格',right-770,ly,36,muted,sans,'right');
  }
  path([[X,ly+73],[right,ly+73]],stroke,2);
  text('杏色图签有地名、势力或地理关系依据，青色为游戏地点。坐标、道路和街区由游戏安排。',X,ly+137,32,muted,sans,'left',400,right-X);
  text('上北下南　 ·　 标尺按地表格数换算　 ·　 到达后按 E 踏查或进门',X,ly+211,34,gold,sans,'left',500,right-X);
 }
 function streetSheet(g,report){
  const {c,path,block,text,circle,artAt,frame}=g;
  const CW=1496,CH=878,M=32,L=160,T=330,head=89,MW=963,MH=CH-head-14;
  const order=['ge_camp','yueya','tianchuan','c_yuanyang','c_dijun','c_feishuang','c_wude','guyue','bai','xiong','s_trade','w_han','w_shalang','w_baoyue','w_juling','e_lantern','e_xia','e_sail','e_village'];
  if(order.length!==streets.length||order.some(id=>!data.streets[id]))throw Error('街区与行图的地表版本不同');
  const names={guyue:'古月山寨',bai:'白家寨',xiong:'熊家寨'};
  const number=(i)=>String(i).padStart(2,'0');
  const name=(id)=>names[id]||byId.get(id).name;
  const positions=id=>data.buildings.filter(p=>p.clan===id);
  const fill=(p)=>p.hidden?'#e6ada2':p.service==='医治'?'#a4e4c6':p.service==='交易'?'#ffe09c':'#eadfc1';
  frame(6400,5160,lines.streets,'地表近景　 ·　 三寨与行旅街市　 /　卷二');
  function badge(x,y,i,size=19,color=gold){
   circle(x,y,size,color,deep,3.4);
   text(i,x,y+1,size*1.29,deep,sans,'center',700);
  }
  function header(x,y,i,label,hint){
   block(x,y,CW,CH,'#102e29',stroke,2,9);
   block(x+11,y+12,105,63,i?'#2b5043':'#833b2c',null,0,4);
   text(i?number(i):'引',x+63,y+45,40,gold,i?num:kai,'center',600);
   text(label,x+152,y+48,47,gold,kai,'left',700);
   text(hint,x+CW-35,y+47,28,muted,sans,'right',400,545);
   path([[x+15,y+head-5],[x+CW-15,y+head-5]],stroke,1.5);
  }
  header(L,T,0,'五域街巷索引','19 处聚落　·　130 个入口');
  const unit=(MW-18)/W,ax=L+20,ay=T+head+14;
  c.drawImage(bg,ax,ay,W*unit,H*unit);
  block(ax,ay,W*unit,H*unit,'#10271f54',stroke,1);
  const overview=[];
  for(const [i,id] of order.entries()){
   const bounds=data.streets[id].bounds;
   const x=ax+(bounds[0]+bounds[2]/2-left)*unit,y=ay+(bounds[1]+bounds[3]/2-northEdge)*unit;
   let px=x,py=y;
   if(overview.some(o=>Math.hypot(px-o[0],py-o[1])<39)){
    const v=[1,-1].find(k=>overview.every(o=>Math.hypot(x+k*26-o[0],y+k*16-o[1])>=40));
    if(!v)throw Error('街巷索引编号相交 · '+id);
    px+=v*26;py+=v*16;
    path([[px,py],[x,y]],deep,5);path([[px,py],[x,y]],gold,2);
    circle(x,y,5,gold,deep);
   }
   overview.push([px,py]);badge(px,py,number(i+1),17);
  }
  const tx=L+MW+47;
  for(const [i,row] of [['01 – 03','北原'],['04 – 07','中洲'],['08 – 11','南疆'],['12 – 15','西漠'],['16 – 19','东海']].entries()){
   const y=T+155+i*67;
   text(row[1],tx,y,37,gold,kai,'left',600);text(row[0],tx+414,y,34,bone,num,'right');
   path([[tx,y+34],[tx+414,y+34]],'#476454',1);
  }
  text('门前坐标',tx,T+544,34,gold,sans,'left',600);
  for(const [i,s] of ['编号对应右列门牌。','古月两处洞口须先揭雾。','进屋后靠近住民按 E。'].entries())text(s,tx,T+610+i*55,30,bone,sans,'left',400,411);
  report.districts=order.slice();report.labels=[];report.buildingOverlaps=0;
  for(let index=1;index<=order.length;index++){
   const id=order[index-1],doors=positions(id),row=Math.floor(index/4),col=index%4;
   const x=L+col*(CW+M),y=T+row*(CH+M);
   const street=data.streets[id],region=rr[doors[0].region];
   const tag=region.name+'　·　'+name(id);
   const [ox,oy,dx,dy]=street.bounds;
   const anchor=byId.get(id);
   const hint=anchor?'街心　'+coord(anchor):'青茅山　·　'+doors.length+' 个入口';
   header(x,y,index,tag,hint);
   const mx=x+13,my=y+head;
   const margin=doors.length>4?4:7;
   const xmin=Math.min(...doors.map(p=>p.x))+.5-margin,xmax=Math.max(...doors.map(p=>p.x))+.5+margin;
   const ymin=Math.min(...doors.map(p=>p.y))+.5-7.3,ymax=Math.max(...doors.map(p=>p.y))+.5+margin;
   const sc=Math.max(MW/dx,MH/dy,Math.min(MW/(xmax-xmin),MH/(ymax-ymin)));
   const gx=fit(ox,ox+dx-MW/sc,(xmin+xmax-MW/sc)/2);
   const gy=fit(oy,oy+dy-MH/sc,(ymin+ymax-MH/sc)/2);
   c.save();c.beginPath();c.rect(mx,my,MW,MH);c.clip();
   c.drawImage(street.img,mx+(ox-gx)*sc,my+(oy-gy)*sc,dx*sc,dy*sc);
   block(mx,my,MW,MH,'#09231d24');
   const marks=doors.map((door,i)=>{
    const img=art[door.icon],dim=Math.min(182,sc*4.8);
    const px=mx+(door.x+.5-gx)*sc,py=my+(door.y+.5-gy)*sc;
    const factor=dim/Math.max(img.naturalWidth,img.naturalHeight);
    const w=img.naturalWidth*factor,h=img.naturalHeight*factor;
    const box={x:px-w/2,y:py-h-6,w,h:h+35};
    if(!inside(box,{x:mx,y:my,w:MW,h:MH}))throw Error('门牌超出街景 · '+door.name);
    report.labels.push(door.id);
    return {i,img,px,py,box,w,h,door};
   });
   for(const m of marks){
    for(const z of marks)if(z!==m&&intersects(m.box,z.box,1))report.buildingOverlaps++;
    artAt(m.img,m.px,m.py-6-m.h/2,m.w,m.h,7);
   }
   for(const m of marks)badge(m.px,m.py+8,m.i+1,21,fill(m.door));
   c.restore();block(mx,my,MW,MH,null,'#b2a775',2,2);
   const lineX=mx+MW+33,span=CW-MW-78,rh=(MH-18)/doors.length;
   for(const [i,p] of doors.entries()){
    const mid=my+8+rh*(i+.5),small=doors.length>4;
    badge(lineX+19,mid,i+1,20,fill(p));
    let label=p.name;
    if(!small&&id!=='e_village')label=short(p);
    if(!small){
     text(label.replace(' · ','　'),lineX+63,mid-56,id==='e_village'?35:42,bone,kai,'left',700,span-239);
     const picture=art[p.counter>=0?p.counter:p.icon];
     artAt(picture,lineX+span-82,mid-24,152,123,5);
    }else text(label,lineX+59,mid-16,30,bone,sans,'left',500,span-66);
    const service=p.hidden?'需揭雾':p.service;
    text(service,lineX+(small?59:64),mid+(small?20:5),small?23:29,fill(p));
    text(coord(p),lineX+(small?span:64),mid+(small?20:61),small?25:29,muted,sans,small?'right':'left');
    if(!small&&p.supplies.length)text('补给 '+p.supplies.length+' 种',lineX+span,mid+61,25,muted,sans,'right');
    if(i+1<doors.length)path([[lineX,mid+rh/2],[lineX+span,mid+rh/2]],'#46695b',1.4);
   }
  }
  text('在行图选择「建筑入口」搜门牌，选「驿站」查街坊，或选「补给店铺」查物资。标记门前后，沿金色指引前往。',L,4954,38,gold,sans);
  text('上北下南　 ·　 坐标指向门前可交互格',6240,4954,36,bone,sans,'right');
  path([[160,5015],[6240,5015]],stroke,1.5);
  text('各图按街区范围单独缩放。补给种类取自初始店铺，实际营业状态以角色存档为准。商家城从商量山另入，不在街巷入口中重复计算。',L,5071,31,muted,sans);
 }
 function gallerySheet(g,report){
  const {block,text,path,circle,artAt,frame}=g;
  const x0=160,cols=8,cellW=760,cellH=176;
  const notes={
   north:['北上','沿松涛隘过界，到风柳滩后可继续前往葛家营地。'],
   central:['入海','沿落天河向东，到白鹭津过苍水界壁，踏入东海即可行舟。'],
   west:['东行','可由宝月绿洲沿山道往地渊，或从驼铃井去九幽山脉。'],
   east:['靠岸','入水行舟，上岸收帆。绕开气海涡心。']
  };
  let y=308;
  report.labels=[];report.regions={};report.pictures=0;
  const seen=new Set();
  frame(6400,heights.gallery,lines.gallery,'青茅山前期　 ·　 203 处踏查点　 /　卷三');
  for(const id of names){
   const list=gallerySites.filter(p=>p.region===id);
   const group=rr[id],rows=Math.ceil(list.length/cols);
   const tally=f=>list.filter(f).length;
   report.regions[id]=list.length;
   block(x0,y,6080,75,'#1b3b33','#57745c',1.5,5);
   block(x0,y,12,75,group.color);
   text(group.name.split('').join(' '),x0+44,y+39,51,gold,kai,'left',600);
   text(group.wall,x0+252,y+40,35,bone,song);
   text(group.text,x0+554,y+39,31,muted,sans,'left',400,3320);
   const summary=[list.length+' 处踏查点',tally(p=>p.book)+' 处有原著依据',tally(p=>!p.book)+' 处游戏地点',tally(city)+' 处街市',tally(p=>p.kind==='camp')+' 处营地'];
   text(summary.join('　 ·　'),6220,y+40,31,bone,sans,'right',500,2050);
   y+=82;
   for(const [i,p] of list.entries()){
    const col=i%cols,row=Math.floor(i/cols);
    const x=x0+cellW*col,t=y+cellH*row;
    const pic=art[p.icon];
    if(!pic?.naturalWidth||seen.has(p.icon))throw Error('地标图缺失或重用 · '+p.name);
    report.labels.push(p.id);seen.add(p.icon);
    if(row%2===0)block(x,t,cellW,cellH,'#102d29');
    if(col)path([[x,t+15],[x,t+cellH-15]],'#375448',2);
    artAt(pic,x+100,t+87,151,147,5);report.pictures++;
    const color=p.book?bone:jade;
    text(p.name,x+199,t+43,45,color,kai,'left',600,500);
    text(coord(p),x+201,t+99,36,'#e8e2c1',num);
    text(provenance(p),x+201,t+144,28,p.book?'#dbc28f':'#93ccb9',sans);
    if(p.book_name&&p.book_name!==p.name)text('所据 · '+p.book_name,x+362,t+144,27,muted,song,'left',400,367);
    const badge=kind(p);
    const colorKey=city(p)?gold:p.kind==='camp'?jade:muted;
    if(city(p)||p.kind==='camp')circle(x+710,t+94,8,colorKey);
    text(badge,x+676,t+96,31,colorKey,sans,'right',500,234);
   }
   const spare=rows*cols-list.length;
   if(spare>=2&&notes[id]){
    const x=x0+(cols-spare)*cellW+40,t=y+(rows-1)*cellH+cellH/2;
    path([[x,t-50],[x,t+50]],stroke,3);
    text(notes[id][0],x+36,t,41,gold,kai,'left',600);
    text(notes[id][1],x+175,t,31,muted,sans,'left',400,spare*cellW-270);
   }
   y+=rows*cellH;
  }
  if(y>5485)throw Error('图鉴超出画幅');
  path([[x0,5511],[6240,5511]],stroke,2);
  text('各域地标从北往南排，纵坐标相同时从西往东排。用地名在五域全图搜索，可查路线和出处。',x0,5578,32,bone,sans,'left',400,3060);
  text('关系有据指正文提及的地理关系。推演航点、精确坐标、借地名设计的街区和物产均属游戏安排。',6240,5578,31,muted,sans,'right',400,2810);
 }

 // 保存当前行路的独立图幅。先固定起终点与路格，避免下载期间的地图操作改变行程。
 function paper(width,height){
  const canvas=document.createElement('canvas');
  canvas.width=width;canvas.height=height;
  const g=graphics(canvas,1);
  g.block(0,0,width,height,deep);
  g.block(19,19,width-38,height-38,null,stroke,2);
  g.block(27,27,width-54,height-54,null,'#645f45');
  return {canvas,...g};
 }
 async function illustratedCity(){
  const a=$('cityFrom').value,b=$('cityTo').value;
  const trip=data.city.routes.find(r=>r.from===a&&r.to===b);
  if(!trip)throw Error('请先选城内两处不同的门牌');
  const [start,end]=[a,b].map(id=>data.city.places.find(p=>p.id===id));
  const pic=cityPicture();await pic.decode();
  const {canvas,c,block,text,path,circle}=paper(2100,1720);
  text('商 家 城',62,91,70,gold,kai,'left',600);
  text('商量山　/　外城商区',445,95,34,muted,song);
  text(start.name+'　→　'+end.name,2045,90,54,bone,kai,'right',600,1040);
  c.save();c.translate(50,160);c.drawImage(pic,0,0);
  block(0,0,2000,1400,null,gold,3);
  path(trip.points,'#382515',16);path(trip.points,'#ffe38c',9);
  circle(start.x,start.y,15,'#8afad0',deep,6);circle(end.x,end.y,22,'#503220','#ffe38c',7);
  c.restore();
  text('青点起步　·　沿金线行走　·　到门前按 E',58,1626,34,jade,sans,'left',500,920);
  text(end.name+'　·　'+end.service,2040,1626,37,gold,sans,'right',500,985);
  return {canvas,file:'商家城-'+start.name+'至'+end.name,report:{kind:'guide',from:a,to:b,points:trip.points}};
 }
 function planTrip(cells,a,b){
  if(!cells.length||!a||!b)throw Error('请选好地表行程');
  const stops=routeStops(cells,a,b);
  const points=cells.map(position),steps=cells.length-1;
  const first=points[0],last=points[steps];
  const leftmost=Math.min(...points.map(p=>p[0])),top=Math.min(...points.map(p=>p[1]));
  const right=Math.max(...points.map(p=>p[0])),bottom=Math.max(...points.map(p=>p[1]));
  const dx=right-leftmost+8,dy=bottom-top+8;
  // 纵向行程若停靠过密，改用全幅图和下方多列索引，不压缩右栏的图像和文字。
  const side=dy>1.8*dx&&dy>64&&stops.length>=5&&H*(1392-212)/dx>=166*stops.length+154;
  const wide=2400,X=76,Y=272,w=side?1392:2248;
  const ideal=side?Math.max(1830,Math.min(3320,stops.length*286+952,Math.round(w*dy/dx)),166*stops.length+154):fit(1400,2130,Math.round(1780*dy/dx));
  const h=Math.min(ideal,Math.floor(H*(w-212)/dx));
  const unit=Math.min(59,(w-212)/dx,(h-202)/dy);
  const base=side?Y+142:Y+h+152;
  const tall=side?Y+h+164:base+Math.ceil(stops.length/3)*158+154;
  const locator=side&&h>stops.length*174+897;
  let ox=(leftmost+right-w/unit)/2,oy=(top+bottom-h/unit)/2;
  // 同一街区内的短行程使用实景街面。仅在全程和所有门外落脚点都能放进街图时取用。
  const hood=streets.find(s=>{
   const [x,y,cols,rows]=s.bounds;
   return leftmost>=x+3&&top>=y+3&&right<x+cols-3&&bottom<y+rows-3&&cols*unit>=w&&rows*unit>=h;
  });
  if(hood){
   const [x,y,cols,rows]=hood.bounds;
   ox=fit(x,x+cols-w/unit,ox);oy=fit(y,y+rows-h/unit,oy);
  }else{
   ox=w/unit<=W?fit(left,left+W-w/unit,ox):left+(W-w/unit)/2;
   oy=h/unit<=H?fit(northEdge,northEdge+H-h/unit,oy):northEdge+(H-h/unit)/2;
  }
  const at=(x,y)=>[X+(x-ox)*unit,Y+(y-oy)*unit];
  const project=p=>at(p.x+.5,p.y+.5);
  const trace=points.map(p=>at(...p));
  // 路线密集处将编号移到一旁，以细引线指回实际落脚点。
  const markBounds={x:X+10,y:Y+10,w:w-20,h:h-20};
  const markers=stops.map(([k,p],i)=>({p,i,k,xy:project(p)}));
  const badges=[];
  for(const m of markers){
   const [x,y]=m.xy;
   let score=Infinity,center=null;
   for(const r of [0,60,92,133,174,218,267,320,390,460,540,624,735,862]){
    if(score<r)break;
    for(let k=0;k<(r?24:1);k++){
     const u=x+r*Math.cos(k*Math.PI/12),v=y+r*Math.sin(k*Math.PI/12);
     if(!inside(centered(u,v,66,66),markBounds)||badges.some(b=>Math.hypot(b.x-u,b.y-v)<70))continue;
     if(markers.some(t=>t!==m&&Math.hypot(t.xy[0]-u,t.xy[1]-v)<37))continue;
     const extra=r&&trace.some(q=>Math.abs(q[0]-u)<38&&Math.abs(q[1]-v)<38)?210:0;
     if(r+extra<score){score=r+extra;center={x:u,y:v,m}}
    }
   }
   if(!center)throw Error('沿途编号过于密集，试试分段保存');
   badges.push(center);
  }
  const rowH=side?(h-130-(locator?796:0))/stops.length:158;
  return {stops,points,steps,first,last,side,wide,X,Y,w,h,unit,base,tall,locator,hood,at,project,trace,markers,badges,rowH};
 }
 async function illustratedTrip(){
  const cells=route.slice(),a=depart,b=arrive;
  const {stops,points,steps,first,last,side,wide,X,Y,w,h,unit,base,tall,locator,hood,at,project,trace,markers,badges,rowH}=planTrip(cells,a,b);
  const from=displayName(a),to=displayName(b);
  await Promise.all([bg,...stops.map(([,p])=>art[p.icon]),...(hood?[hood.img]:[])].map(pic=>pic.decode()));
  const {canvas,c,block,text,path,circle,artAt,compass}=paper(wide,tall);
  block(75,69,139,144,'#a0422f','#f6c989',2.5,5);
  for(const [i,t] of ['五','域','行','图'].entries())text(t,114+(i%2)*60,107+Math.floor(i/2)*65,52,'#ffe6bc',kai,'center',600);
  text(from+'　→　'+to,268,113,73,gold,kai,'left',600,1560);
  text(rr[a.region].name+'　'+coord(a)+'　　至　　'+rr[b.region].name+'　'+coord(b),271,203,37,bone,sans,'left',400,1390);
  text(steps.toLocaleString('zh-CN')+' 格',2074,116,61,bone,sans,'right',600,342);
  text('四邻路格里程',2074,198,32,muted,sans,'right');
  compass(2229,161);
  c.save();c.beginPath();c.rect(X,Y,w,h);c.clip();
  const [xx,yy]=at(left,northEdge);
  block(X,Y,w,h,'#123430');
  c.drawImage(bg,xx,yy,W*unit,H*unit);
  if(hood){
   const [x,y,cols,rows]=hood.bounds,[sx,sy]=at(x,y);
   c.drawImage(hood.img,sx,sy,cols*unit,rows*unit);
   for(const p of data.buildings){
    if(data.streets[p.clan]!==hood)continue;
    const [x,y]=project(p),d=Math.min(185,unit*4.4);
    artAt(art[p.icon],x,y-6-d/2,d,d,9);
   }
  }else{
   for(const r of Object.values(rr)){
    const [x,y,cols,rows]=r.bounds,[xx,yy]=at(x,y);
    block(xx,yy,cols*unit,rows*unit,null,r.color,4);
   }
   for(const collection of [data.land,data.sea]){
    const water=collection===data.sea;
    for(const line of collection){
     const vertices=line.map(v=>at(...v));
     path(vertices,water?'#dffff8bf':'#ffda97af',unit>3?4.5:2.5,water?[13,10]:[]);
    }
   }
  }
  block(X,Y,w,h,'#09272546');
  path(trace,'#10231fe8',20);path(trace,'#ffdd72',10);
  const shade=p=>p===a?'#9ff8cf':p===b?'#ffc494':p.kind==='camp'?jade:bone;
  for(const {m,x,y} of badges){
   const start=m.xy;
   if(Math.hypot(start[0]-x,start[1]-y)<1)continue;
   path([start,[x,y]],deep,8);path([start,[x,y]],shade(m.p),4);circle(...start,9,shade(m.p),deep,4);
  }
  for(const {m,x,y} of badges){
   circle(x,y,30,shade(m.p),deep,5);
   text(String(m.i+1),x,y+1,34,deep,sans,'center',700,50);
  }
  c.restore();block(X,Y,w,h,null,gold,3);
  const tx=side?X+w+50:X,colWidth=side?wide-X-tx:736;
  text('沿 路 停 靠',tx,side?Y+53:base-73,51,gold,kai,'left',600);
  text(side?'自起点累计':'标号按先后排列　·　里程自起点累计　·　游戏内按 M 查地名',wide-X,side?Y+55:base-70,32,muted,sans,'right',400,side?440:1570);
  for(const {p,i,k} of markers){
   const x=side?tx:tx+(i%3)*756,y=base+(side?i:Math.floor(i/3))*rowH,col=shade(p);
   const middle=y+(rowH-12)/2,extra=side&&rowH>=212,space=extra?66:61;
   block(x,y,colWidth,rowH-12,'#14362f','#4d6956',2,5);
   circle(x+48,middle,28,col);
   text(String(i+1),x+48,middle+1,31,deep,sans,'center',700,48);
   artAt(art[p.icon],x+153,middle,extra?148:130,Math.min(151,rowH-34),4);
   text(displayName(p),x+239,middle-(extra?space:31),44,col,kai,'left',600,colWidth-378);
   const tag=p===a&&p===b?'起终点':p===a?'起点':p===b?'终点':p.kind==='camp'?'营地':city(p)?'街市':rr[p.region].name;
   text(tag,x+colWidth-26,middle-(extra?space:30),29,col,sans,'right',500,108);
   text(coord(p),x+241,middle+(extra?0:31),32,bone,sans,'left',400,272);
   text(k.toLocaleString('zh-CN')+' 格',x+colWidth-27,middle+(extra?0:31),32,gold,sans,'right',500,178);
   if(extra){
    const leg=i?'较上一标号 '+(k-stops[i-1][0])+' 格':'从这里出发';
    text(leg,x+241,middle+space,28,muted,sans,'left',400,307);
    text(kind(p),x+colWidth-27,middle+space,27,jade,sans,'right',400,220);
   }
  }
  if(locator){
   const scale=colWidth/W,locY=Y+h-H*scale;
   text('五域方位',tx,locY-60,39,gold,kai,'left',600);
   text('金线为本段行程',tx+colWidth,locY-60,28,muted,sans,'right');
   c.drawImage(bg,tx,locY,colWidth,H*scale);
   block(tx,locY,colWidth,H*scale,'#09262350',stroke,3);
   const loc=points.map(([x,y])=>[tx+(x-left)*scale,locY+(y-northEdge)*scale]);
   path(loc,deep,12);path(loc,'#ffdc83',6);
   circle(...loc[0],12,shade(a),deep,3);circle(...loc.at(-1),12,shade(b),deep,3);
  }
  text('五域地表　·　初始商路与浮标　·　实际斜行距离可能更短',X,tall-87,32,muted);
  text('地标在路线三格内，坐标指向可踏查处或门前',wide-X,tall-87,32,gold,sans,'right');
  return {canvas,file:'行程-'+from+'至'+to,report:{kind:'trip',from:a.id,to:b.id,steps,street:!!hood,vertical:side,locator,labels:stops.map(s=>s[1].id),start:first,end:last}};
 }
 async function encode(canvas){
  const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/png'));
  canvas.width=1;canvas.height=1;
  if(!blob)throw Error('浏览器无法保存该分辨率，请改用轻量尺寸');
  return blob;
 }
 function save(blob,file){
  const a=document.createElement('a'),url=URL.createObjectURL(blob);
  a.href=url;a.download=file+'.png';a.click();
  setTimeout(()=>URL.revokeObjectURL(url),60000);
 }
 async function saveRoute(type,make){
  const note=$(type+'Result'),control=$(type+'Print');
  if(control.disabled)return;
  control.disabled=true;state.route=null;
  try{
   note.textContent='正在生成图片…';
   const {canvas,file,report}=await make();
   state.route={...report,width:canvas.width,height:canvas.height};
   const blob=await encode(canvas);
   save(blob,file);
   note.textContent='已生成行路图，请查看浏览器下载。';
  }catch(err){note.textContent='未能保存。'+err.message;console.error(err)}
  finally{control.disabled=false}
 }
 $('tripPrint').onclick=()=>saveRoute('trip',illustratedTrip);
 $('cityPrint').onclick=()=>saveRoute('city',illustratedCity);

 async function render(kind,ratio=1){
  if(!Object.hasOwn(lines,kind)||![1,.5].includes(ratio))throw Error('无效的行图输出参数');
  await Promise.all([bg,...art,...streets.map(s=>s.img)].map(pic=>pic.decode()));
  await document.fonts.ready;
  const canvas=document.createElement('canvas');
  const report={kind,width:widths[kind]*ratio,height:heights[kind]*ratio};
  canvas.width=report.width;canvas.height=report.height;
  const g=graphics(canvas,ratio);
  if(kind==='city'){
   const pic=cityPicture();await pic.decode();
   if(pic.naturalWidth!==2000||pic.naturalHeight!==1400)throw Error('商家城图幅与街区坐标不一致');
   g.c.drawImage(pic,0,0);
   report.labels=data.city.places.map(p=>p.id);report.routes=data.city.routes.length;
  }else if(kind==='world')world(g,report);
  else if(kind==='streets')streetSheet(g,report);
  else if(kind==='gallery')gallerySheet(g,report);
  else regional(g,report,kind);
  const labels=new Set(report.labels),expected=kind==='city'?data.city.places:kind==='streets'?data.buildings:data.sites.filter(p=>!regionSheets[kind]||p.region===kind);
  if(labels.size!==report.labels.length||!expected.every(p=>labels.has(p.id)))throw Error('有重复或遗漏的地名，请检查导出数据');
  return {blob:await encode(canvas),report};
 }
 async function download(kind){
  if(state.busy)return;
  const note=$('plateResult');
  state.busy=true;state.report=null;
  const controls=[...$('plates').querySelectorAll('button,select')];
  for(const el of controls)el.disabled=true;
  try{
   note.textContent='正在排印'+lines[kind]+'…';
   await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
   const ratio=Number($('plateSize').value);
   const {blob,report}=await render(kind,ratio);
   state.report=report;
   save(blob,lines[kind]);
   note.textContent='已生成 '+report.width+' × '+report.height+' 像素，请查看浏览器下载。';
  }catch(err){note.textContent='导出未完成。'+err.message;console.error(err)}
  finally{state.busy=false;for(const el of controls)el.disabled=false}
 }
 for(const el of $('plates').querySelectorAll('[data-plate]'))el.onclick=()=>download(el.dataset.plate);
 if(innerWidth<720)$('plateSize').value='0.5';
 return {state,render,planTrip};
})();
