/* Adapt the approved light design. Exact type and genuine screenshots are
 * composed deterministically; the AI-generated app rendering is never used. */
const fs=require('fs'), path=require('path');
const runtime='C:/Users/emils/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules';
const sharp=require(path.join(runtime,'sharp'));
const {createCanvas,loadImage,GlobalFonts}=require(path.join(runtime,'@napi-rs/canvas'));
const root=path.resolve(__dirname,'..'), out=path.join(root,'branding/store-assets-v2');
const old=path.join(root,'branding/store-assets');
const copy=JSON.parse(fs.readFileSync(path.join(out,'campaign-copy.json'),'utf8'));
GlobalFonts.registerFromPath('C:/dev/flutter/bin/cache/artifacts/material_fonts/roboto-black.ttf','Clean Display');
GlobalFonts.registerFromPath('C:/dev/flutter/bin/cache/artifacts/material_fonts/roboto-regular.ttf','Clean Text');
const BG='#F6F5F2', INK='#101012', ORANGE='#FF8C00';
const manifest=[], typography=[];
function mkdir(p){fs.mkdirSync(p,{recursive:true});}
function text(ctx,str,x,y,size,family,maxWidth,color=INK){
  ctx.font=`${size}px "${family}"`;
  while(ctx.measureText(str).width>maxWidth){size-=0.5;ctx.font=`${size}px "${family}"`;if(size<18)throw Error('Unreadable text: '+str);}
  ctx.fillStyle=color;ctx.fillText(str,x,y);
  return {text:str,size,width:ctx.measureText(str).width,maxWidth};
}
function brand(ctx,x,y,size){
  ctx.font=`${size}px "Clean Display"`;ctx.fillStyle=INK;ctx.fillText('EMOM',x,y);
  ctx.beginPath();ctx.arc(x+ctx.measureText('EMOM').width+14,y-7,6,0,Math.PI*2);ctx.fillStyle=ORANGE;ctx.fill();
}
function rounded(ctx,x,y,w,h,r){ctx.beginPath();ctx.roundRect(x,y,w,h,r);}
async function save(canvas,dest,entry){
  mkdir(path.dirname(dest));await sharp(canvas.toBuffer('image/png')).removeAlpha().png({compressionLevel:9}).toFile(dest);
  manifest.push({...entry,path:path.relative(out,dest).replaceAll('\\','/'),width:canvas.width,height:canvas.height});
}
async function deviceFrame(){
  const art=path.join(out,'en-US/iphone-6.5/generated-layout.png');
  const cropped=await sharp(art).extract({left:106,top:500,width:642,height:1300}).ensureAlpha().png().toBuffer();
  const mask=Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="642" height="1300"><rect width="642" height="1300" rx="110" fill="white"/></svg>');
  const dest=path.join(out,'source/phone-frame.png');mkdir(path.dirname(dest));
  await sharp(cropped).composite([{input:mask,blend:'dest-in'}]).png().toFile(dest);
  return loadImage(dest);
}
async function screenshot(locale,slide,store,isPad=false){
  const profile=isPad?'ios-ipad':store==='app-store'?'ios-phone':'android-phone';
  const originals={'01-timer':'Screenshot_20261005-220715.png','03-history':'Screenshot_20261005-220647.png','05-goals':'Screenshot_20261005-221132.png'};
  if(locale==='de-DE'&&store==='google-play'&&originals[slide.id]){
    const buffer=await sharp(path.join(root,'branding/screenshots',originals[slide.id])).extract({left:0,top:132,width:1080,height:2196}).png().toBuffer();
    return {image:await loadImage(buffer),source:'Provided Android screenshot, only system bars cropped'};
  }
  const source=path.join(old,`source/captures/${profile}/${copy[locale].code}/${slide.id}.png`);
  return {image:await loadImage(source),source:`Flutter widget capture: ${profile}/${copy[locale].code}`};
}
function drawPhone(ctx,frame,screen,x,y,width){
  const factor=width/642,height=1300*factor;
  ctx.save();ctx.shadowColor='rgba(0,0,0,0.13)';ctx.shadowBlur=20*factor;ctx.shadowOffsetY=18*factor;
  ctx.drawImage(frame,x,y,width,height);ctx.restore();
  const sx=x+32*factor,sy=y+31*factor,sw=578*factor,sh=1251*factor;
  ctx.save();rounded(ctx,sx,sy,sw,sh,58*factor);ctx.clip();
  ctx.fillStyle='#050505';ctx.fillRect(sx,sy,sw,sh);
  const s=Math.min(sw/screen.width,sh/screen.height),w=screen.width*s,h=screen.height*s;
  ctx.drawImage(screen,sx+(sw-w)/2,sy+(sh-h)/2,w,h);ctx.restore();
}
function drawTablet(ctx,screen,x,y,w,h){
  ctx.save();ctx.shadowColor='rgba(0,0,0,0.15)';ctx.shadowBlur=22;ctx.shadowOffsetY=14;
  rounded(ctx,x-12,y-12,w+24,h+24,30);ctx.fillStyle='#161618';ctx.fill();ctx.restore();
  rounded(ctx,x-12,y-12,w+24,h+24,30);ctx.lineWidth=2;ctx.strokeStyle='#4B4B4E';ctx.stroke();
  ctx.save();rounded(ctx,x,y,w,h,20);ctx.clip();ctx.drawImage(screen,x,y,w,h);ctx.restore();
}
async function marketing(locale,slide,store,kind,width,height,frame){
  const isPad=kind==='ipad-13', capture=await screenshot(locale,slide,store,isPad);
  const canvas=createCanvas(width,height),ctx=canvas.getContext('2d'),scale=width/853,H=height/scale;
  ctx.scale(scale,scale);ctx.fillStyle=BG;ctx.fillRect(0,0,853,H);
  const metrics=[];
  brand(ctx,64,isPad?83:109,isPad?44:54);
  const baseline=isPad?170:250,step=isPad?88:111;
  let fontSize=isPad?88:116;
  // Both lines always share one font size, even with long localized wording.
  ctx.font=`${fontSize}px "Clean Display"`;
  while(slide.headline.some(s=>ctx.measureText(s).width>725)){fontSize-=0.5;ctx.font=`${fontSize}px "Clean Display"`;}
  slide.headline.forEach((s,i)=>metrics.push(text(ctx,s,64,baseline+i*step,fontSize,'Clean Display',725)));
  const subY=isPad?315:445;
  metrics.push(text(ctx,slide.sub,64,subY,isPad?28:36,'Clean Text',725));
  if(isPad){
    const y=370,available=H-y-55,r=capture.image.width/capture.image.height;
    const h=Math.min(available,720/r),w=h*r;drawTablet(ctx,capture.image,(853-w)/2,y,w,h);
  }else{
    const y=500,available=H-y-44,w=Math.min(642,available*642/1300);
    drawPhone(ctx,frame,capture.image,(853-w)/2,y,w);
  }
  const dest=path.join(out,store,locale,kind,slide.id+'.png');
  await save(canvas,dest,{locale,store,kind,slide:slide.id,alt:slide.alt,source:capture.source});
  typography.push({locale,kind,slide:slide.id,metrics});
}
async function feature(locale,frame){
  const l=copy[locale],canvas=createCanvas(1024,500),ctx=canvas.getContext('2d');
  ctx.fillStyle=BG;ctx.fillRect(0,0,1024,500);brand(ctx,50,78,39);
  let size=73;ctx.font=`${size}px "Clean Display"`;
  while(l.feature.some(s=>ctx.measureText(s).width>650)){size-=0.5;ctx.font=`${size}px "Clean Display"`;}
  l.feature.forEach((s,i)=>text(ctx,s,50,207+i*82,size,'Clean Display',650));
  text(ctx,l.feature_sub,50,348,27,'Clean Text',650);
  text(ctx,l.quiet,50,445,19,'Clean Text',650,'#56565B');
  const capture=await screenshot(locale,l.slides[0],'google-play');drawPhone(ctx,frame,capture.image,749,40,220);
  await save(canvas,path.join(out,'google-play',locale,'feature-graphic-1024x500.png'),{locale,store:'google-play',kind:'feature-graphic',alt:l.feature.join(' ')+' '+l.feature_sub,source:capture.source});
}
async function tablet(locale,slide,width,height,kind){
  // Google recommends genuine tablet UI without added marketing text.
  const source=path.join(old,'google-play',locale,kind,slide.id+'.png'),dest=path.join(out,'google-play',locale,kind,slide.id+'.png');
  mkdir(path.dirname(dest));fs.copyFileSync(source,dest);
  manifest.push({locale,store:'google-play',kind,slide:slide.id,path:path.relative(out,dest).replaceAll('\\','/'),width,height,alt:slide.alt,source:'Flutter android-tablet capture; no added marketing text'});
}
async function contact(locale){
  const canvas=createCanvas(1380,2010),ctx=canvas.getContext('2d');ctx.fillStyle=BG;ctx.fillRect(0,0,1380,2010);
  text(ctx,'EMOM / '+copy[locale].language,30,53,30,'Clean Display',1320);
  for(let i=0;i<6;i++){
    const p=path.join(out,'app-store',locale,'iphone-6.5',copy[locale].slides[i].id+'.png');
    ctx.drawImage(await loadImage(p),30+(i%3)*450,85+Math.floor(i/3)*940,420,909);
  }
  mkdir(path.join(out,'previews'));await sharp(canvas.toBuffer('image/png')).removeAlpha().png().toFile(path.join(out,'previews',locale+'.png'));
}
async function languageOverview(){
  const canvas=createCanvas(2120,1000),ctx=canvas.getContext('2d');ctx.fillStyle=BG;ctx.fillRect(0,0,2120,1000);
  const locales=Object.keys(copy);
  for(let i=0;i<locales.length;i++){
    const locale=locales[i];text(ctx,copy[locale].language,25+i*420,40,23,'Clean Display',390);
    ctx.drawImage(await loadImage(path.join(out,'app-store',locale,'iphone-6.5/01-timer.png')),25+i*420,68,390,844);
  }
  await sharp(canvas.toBuffer('image/png')).removeAlpha().png().toFile(path.join(out,'previews/all-languages.png'));
}
function gallery(){
  const data=JSON.stringify(copy).replaceAll('<','\\u003c');
  const html=`<!doctype html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>EMOM · Neues Store-Design</title><style>*{box-sizing:border-box}body{margin:0;background:${BG};color:${INK};font-family:Arial,sans-serif}main{max-width:1480px;padding:48px 32px;margin:auto}header{display:flex;justify-content:space-between;align-items:center;gap:32px}h1{font-size:42px;letter-spacing:-2px;margin:0}.dot{color:${ORANGE}}p{color:#606065;line-height:1.6}.controls{display:flex;gap:12px;flex-wrap:wrap}select{background:#fff;color:${INK};padding:14px;border:1px solid #ddd;border-radius:10px;font-size:15px}.grid{display:grid;grid-template-columns:repeat(6,1fr);gap:18px}figure{margin:0}img{width:100%;display:block}figure img{border-radius:9px;box-shadow:0 2px 16px #00000009}figcaption{font-size:13px;color:#666;line-height:1.5;padding:12px 0}a{color:#303034;text-underline-offset:4px}h2{margin:45px 0 22px;font-size:28px;letter-spacing:-.6px}.feature{max-width:740px}.feature a{display:block;margin-top:12px}.note{margin-top:44px;border-top:1px solid #ddd;padding-top:20px;font-size:13px}.links{display:flex;gap:25px;margin:25px 0 0}@media(max-width:1100px){.grid{grid-template-columns:repeat(3,1fr)}header{display:block}.controls{margin-top:25px}}@media(max-width:600px){main{padding:28px 18px}.grid{grid-template-columns:repeat(2,1fr)}h1{font-size:34px}.controls{display:grid}h2{margin-top:30px}}</style><main><header><div><h1>EMOM<span class="dot">.</span></h1><p>Das neue Store-Design · 6 Motive · 5 Sprachen</p></div><div class="controls"><select id="locale"></select><select id="format"><option value="app-store|iphone-6.5">App Store · iPhone 6,5″</option><option value="app-store|iphone-6.9">App Store · iPhone 6,9″</option><option value="app-store|ipad-13">App Store · iPad 13″</option><option value="google-play|phone">Google Play · Smartphone</option><option value="google-play|tablet-7">Google Play · Tablet 7″</option><option value="google-play|tablet-10">Google Play · Tablet 10″</option></select></div></header><div id="content"></div><div class="note">iPhone- und iPad-Ansichten stammen aus dem App-Code mit iOS-Plattformeinstellungen und Ersatzschriften unter Windows. Die Prüfung auf echten Apple-Geräten steht noch aus. Der schwarze Geräterahmen dient der Gestaltung. <a href="README.md">Upload-Anleitung und Quellen</a></div><p class="links"><a href="common/google-play-icon-512.png">Play-Store-Icon</a><a href="common/app-store-icon-1024.png">App-Store-Icon</a><a href="previews/all-languages.png">Alle Sprachen im Überblick</a></p></main><script>const copy=${data};const locale=document.querySelector('#locale'),format=document.querySelector('#format'),content=document.querySelector('#content');Object.entries(copy).forEach(([key,value])=>{const option=document.createElement('option');option.value=key;option.textContent=value.language;locale.append(option)});const esc=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('"','&quot;');function show(){const l=copy[locale.value],[store,kind]=format.value.split('|');content.innerHTML='<h2>'+esc(l.language)+'</h2><div class="grid">'+l.slides.map(slide=>{const p=store+'/'+locale.value+'/'+kind+'/'+slide.id+'.png';return '<figure><a href="'+p+'" target="_blank"><img src="'+p+'" alt="'+esc(slide.alt)+'"></a><figcaption>'+esc(slide.headline.join(' '))+'</figcaption></figure>'}).join('')+'</div><h2>Google Play · Feature Graphic</h2><div class="feature"><img src="google-play/'+locale.value+'/feature-graphic-1024x500.png" alt="'+esc(l.feature.join(' '))+'"><a download href="google-play/'+locale.value+'/feature-graphic-1024x500.png">PNG herunterladen · 1024 × 500</a></div>'}locale.onchange=show;format.onchange=show;show();</script></html>`;
  fs.writeFileSync(path.join(out,'VORSCHAU.html'),html);
}
async function main(){
  const frame=await deviceFrame();
  if(process.argv.includes('--sample')){
    for(const locale of Object.keys(copy))for(const slide of copy[locale].slides)await marketing(locale,slide,'app-store','iphone-6.5',1242,2688,frame);
    for(const locale of Object.keys(copy))await contact(locale);
    await marketing('en-US',copy['en-US'].slides[0],'app-store','ipad-13',2064,2752,frame);
    await marketing('de-DE',copy['de-DE'].slides[0],'google-play','phone',1080,1920,frame);
    await feature('fr-FR',frame);await languageOverview();console.log('Sample ready: 30 phone images, tablet, Android and feature.');return;
  }
  for(const [locale,l] of Object.entries(copy)){
    for(const slide of l.slides){
      await marketing(locale,slide,'google-play','phone',1080,1920,frame);
      await marketing(locale,slide,'app-store','iphone-6.9',1320,2868,frame);
      await marketing(locale,slide,'app-store','iphone-6.5',1242,2688,frame);
      await marketing(locale,slide,'app-store','ipad-13',2064,2752,frame);
      await tablet(locale,slide,1080,1920,'tablet-7');await tablet(locale,slide,2160,3840,'tablet-10');
    }
    await feature(locale,frame);await contact(locale);console.log('Exported '+locale+': 37 store images');
  }
  mkdir(path.join(out,'common'));
  for(const [store,file,size] of [['google-play','google-play-icon-512.png',512],['app-store','app-store-icon-1024.png',1024]]){
    fs.copyFileSync(path.join(old,'common',file),path.join(out,'common',file));manifest.push({store,kind:'icon',path:'common/'+file,width:size,height:size,source:'Original app icon'});
  }
  for(const m of manifest){
    const p=path.join(out,m.path),meta=await sharp(p).metadata();m.bytes=fs.statSync(p).size;
    if(meta.width!==m.width||meta.height!==m.height)throw Error('Dimensions: '+m.path);
    if((m.kind!=='icon'||m.store==='app-store')&&meta.hasAlpha)throw Error('Alpha: '+m.path);
    if(m.bytes>8*1024*1024)throw Error('File size: '+m.path);
    if(m.store==='google-play'&&m.kind==='icon'&&m.bytes>1024*1024)throw Error('Icon size');
    if(m.alt&&Array.from(m.alt).length>140)throw Error('Alt text length: '+m.path);
  }
  if(manifest.length!==187)throw Error('Missing assets');
  fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify({generated_on:'2026-10-06',design:'Approved light editorial v2',total_store_images:manifest.length,assets:manifest},null,2));
  fs.writeFileSync(path.join(out,'source/typography-checks.json'),JSON.stringify(typography,null,2));
  await languageOverview();gallery();console.log('Validated 187 images: dimensions, alpha, file size and alt text.');
}
main().catch(e=>{console.error(e);process.exit(1)});
