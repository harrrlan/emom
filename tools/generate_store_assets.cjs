/* Artwork is generated with the built-in image tool. This export script lays
 * out exact localized typography and unaltered app captures at store sizes. */
const fs = require('fs');
const path = require('path');
const runtime = process.env.EMOM_NODE_MODULES || 'C:/Users/emils/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules';
const sharp = require(path.join(runtime, 'sharp'));
const { createCanvas, loadImage, GlobalFonts } = require(path.join(runtime, '@napi-rs/canvas'));
const root = path.resolve(__dirname, '..');
const out = path.join(root, 'branding/store-assets');
const copy = JSON.parse(fs.readFileSync(path.join(out, 'campaign-copy.json'), 'utf8'));
const fonts = process.env.EMOM_FONT_ROOT || 'C:/dev/flutter/bin/cache/artifacts/material_fonts';
GlobalFonts.registerFromPath(path.join(fonts,'robotocondensed-bold.ttf'), 'Campaign Display');
GlobalFonts.registerFromPath(path.join(fonts,'robotocondensed-bolditalic.ttf'), 'Campaign Brand');
GlobalFonts.registerFromPath(path.join(fonts,'roboto-regular.ttf'), 'Campaign Text');
GlobalFonts.registerFromPath(path.join(fonts,'roboto-bold.ttf'), 'Campaign Bold');
const ORANGE = '#FF8C00', WHITE='#FAFAFA', GRAY='#B4B4BD';
const manifest = [];
function mkdir(p){fs.mkdirSync(p,{recursive:true});}
function text(ctx, str, x,y,size,family,color,maxWidth){
  ctx.font=`${size}px "${family}"`;
  while(maxWidth && ctx.measureText(str).width>maxWidth && size>10){size--;ctx.font=`${size}px "${family}"`;}
  ctx.fillStyle=color;ctx.fillText(str,x,y);
  if(maxWidth && ctx.measureText(str).width>maxWidth)throw Error('Text exceeds canvas: '+str);
}
function tracking(ctx, str,x,y,size,spacing,color){
  ctx.font=`${size}px "Campaign Bold"`;ctx.fillStyle=color;
  for(const c of str){ctx.fillText(c,x,y);x+=ctx.measureText(c).width+spacing;}
}
function cover(ctx,img,w,h){const s=Math.max(w/img.width,h/img.height);ctx.drawImage(img,(w-img.width*s)/2,(h-img.height*s)/2,img.width*s,img.height*s);}
function rounded(ctx,x,y,w,h,r){ctx.beginPath();ctx.roundRect(x,y,w,h,r);}
async function write(canvas,dest,entry){
  mkdir(path.dirname(dest));
  await sharp(canvas.toBuffer('image/png')).removeAlpha().png({compressionLevel:9}).toFile(dest);
  manifest.push({...entry,path:path.relative(out,dest).replaceAll('\\','/'),width:canvas.width,height:canvas.height});
}
async function originalCapture(slide){
  const names={'01-timer':'Screenshot_20261005-220715.png','03-history':'Screenshot_20261005-220647.png','05-goals':'Screenshot_20261005-221132.png'};
  if(!names[slide])return null;
  // Remove only the personal Android status bar and bottom system gesture bar.
  return sharp(path.join(root,'branding/screenshots',names[slide])).extract({left:0,top:132,width:1080,height:2196}).png().toBuffer();
}
async function marketing(locale,slide,store,sizeName,width,height,art){
  const l=copy[locale], isPad=sizeName==='ipad-13';
  const profile=isPad?'ios-ipad':store==='app-store'?'ios-phone':'android-phone';
  let source=path.join(out,`source/captures/${profile}/${l.code}/${slide.id}.png`);
  const original=store==='google-play' && locale==='de-DE' ? await originalCapture(slide.id):null;
  const screen=await loadImage(original || source);
  const canvas=createCanvas(width,height),ctx=canvas.getContext('2d');
  const scale=width/1080, H=height/scale;ctx.scale(scale,scale);
  ctx.fillStyle='#09090B';ctx.fillRect(0,0,1080,H);cover(ctx,art,1080,H);
  const shade=ctx.createLinearGradient(0,0,0,H);
  shade.addColorStop(0,'rgba(9,9,11,0.30)');shade.addColorStop(0.55,'rgba(9,9,11,0.22)');shade.addColorStop(1,'rgba(9,9,11,0.05)');
  ctx.fillStyle=shade;ctx.fillRect(0,0,1080,H);
  text(ctx,'EMOM',72,78,42,'Campaign Brand',ORANGE);
  text(ctx,slide.id.slice(0,2)+' / 06',898,75,20,'Campaign Text','#888891');
  ctx.fillStyle=ORANGE;ctx.fillRect(72,109,38,4);
  tracking(ctx,slide.label,72,153,19,2,GRAY);
  const headlineSize=isPad?78:98;
  const lineHeight=isPad?86:106;
  const firstBaseline=isPad?245:262;
  slide.headline.forEach((s,i)=>text(ctx,s,72,firstBaseline+i*lineHeight,headlineSize,'Campaign Display',i===1?ORANGE:WHITE,936));
  const subY=firstBaseline+lineHeight+64;
  text(ctx,slide.sub,72,subY,isPad?27:29,'Campaign Text',GRAY,936);
  const frameY=isPad?430:495;
  const screenH=H-frameY-90;
  const screenW=Math.min(isPad?730:860,screenH*screen.width/screen.height);
  const actualH=screenW*screen.height/screen.width;
  const frameX=(1080-screenW)/2;
  ctx.save();ctx.shadowColor='rgba(0,0,0,0.85)';ctx.shadowBlur=50;ctx.shadowOffsetY=18;
  rounded(ctx,frameX-12,frameY-12,screenW+24,actualH+24,36);
  ctx.fillStyle='#202023';ctx.fill();ctx.restore();
  ctx.save();rounded(ctx,frameX,frameY,screenW,actualH,25);ctx.clip();ctx.drawImage(screen,frameX,frameY,screenW,actualH);ctx.restore();
  rounded(ctx,frameX-12,frameY-12,screenW+24,actualH+24,36);
  ctx.lineWidth=1.5;ctx.strokeStyle='#5A4A39';ctx.stroke();
  text(ctx,slide.id==='06-focus'?l.quiet:'EMOM · Every Minute on the Minute',72,H-30,19,'Campaign Text',GRAY,936);
  const dest=path.join(out,store,locale,sizeName,slide.id+'.png');
  await write(canvas,dest,{locale,store,kind:sizeName,slide:slide.id,alt:slide.alt,source:original?'provided Android screenshot (system bars cropped)':`Flutter widget capture: ${profile}`});
}
async function feature(locale,art){
  const l=copy[locale],canvas=createCanvas(1024,500),ctx=canvas.getContext('2d');cover(ctx,art,1024,500);
  const grad=ctx.createLinearGradient(0,0,780,0);grad.addColorStop(0,'rgba(9,9,11,0.46)');grad.addColorStop(1,'rgba(9,9,11,0)');
  ctx.fillStyle=grad;ctx.fillRect(0,0,1024,500);
  tracking(ctx,l.slides[0].label,64,95,15,2,GRAY);
  text(ctx,l.feature[0],64,194,66,'Campaign Display',WHITE,660);
  text(ctx,l.feature[1],64,273,66,'Campaign Display',ORANGE,660);
  text(ctx,l.feature_sub,64,341,24,'Campaign Text',WHITE,660);
  await write(canvas,path.join(out,'google-play',locale,'feature-graphic-1024x500.png'),{locale,store:'google-play',kind:'feature-graphic',alt:l.feature.join(' ')+' '+l.feature_sub});
}
async function tablet(locale,slide,width,height,sizeName){
  const source=path.join(out,`source/captures/android-tablet/${copy[locale].code}/${slide.id}.png`);
  const dest=path.join(out,'google-play',locale,sizeName,slide.id+'.png');mkdir(path.dirname(dest));
  await sharp(source).resize(width,height).removeAlpha().png({compressionLevel:9}).toFile(dest);
  manifest.push({locale,store:'google-play',kind:sizeName,slide:slide.id,path:path.relative(out,dest).replaceAll('\\','/'),width,height,alt:slide.alt,source:'Flutter widget capture: android-tablet; no external marketing copy'});
}
async function contact(locale){
  const paths=copy[locale].slides.map(s=>path.join(out,'google-play',locale,'phone',s.id+'.png'));
  const width=1380,height=1770,canvas=createCanvas(width,height),ctx=canvas.getContext('2d');
  ctx.fillStyle='#09090B';ctx.fillRect(0,0,width,height);
  text(ctx,'EMOM  /  '+copy[locale].language,30,55,30,'Campaign Bold',WHITE);
  for(let i=0;i<6;i++){const img=await loadImage(paths[i]);ctx.drawImage(img,30+(i%3)*450,85+Math.floor(i/3)*835,420,747);}
  const dest=path.join(out,'previews',locale+'.png');mkdir(path.dirname(dest));
  await sharp(canvas.toBuffer('image/png')).removeAlpha().png().toFile(dest);
}
function gallery(){
  const escape=s=>s.replaceAll('&','&amp;').replaceAll('"','&quot;').replaceAll('<','&lt;');
  const grouped=Object.entries(copy).map(([locale,l])=>`<section data-locale="${locale}"><h2>${escape(l.language)}</h2><div class="feature"><img loading="lazy" src="google-play/${locale}/feature-graphic-1024x500.png" alt="${escape(l.feature.join(' '))}"><a download href="google-play/${locale}/feature-graphic-1024x500.png">Feature Graphic · 1024 × 500</a></div><div class="grid">${l.slides.map(s=>`<figure><a class="shot" target="_blank" href="google-play/${locale}/phone/${s.id}.png"><img loading="lazy" src="google-play/${locale}/phone/${s.id}.png" alt="${escape(s.alt)}"></a><figcaption>${escape(s.headline.join(' '))}</figcaption></figure>`).join('')}</div><p class="links"><a href="google-play/${locale}/phone/01-timer.png">Google Play · Telefon</a><a href="app-store/${locale}/iphone-6.9/01-timer.png">App Store · iPhone 6,9″</a><a href="app-store/${locale}/iphone-6.5/01-timer.png">iPhone 6,5″</a><a href="app-store/${locale}/ipad-13/01-timer.png">iPad 13″</a></p></section>`).join('');
  const html=`<!doctype html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>EMOM · Store-Bilder</title><style>*{box-sizing:border-box}body{margin:0;background:#09090b;color:#fafafa;font-family:Arial,sans-serif}main{max-width:1440px;margin:auto;padding:40px}header{display:flex;align-items:center;justify-content:space-between;gap:20px;margin-bottom:32px}h1{font-size:42px;margin:0;color:#ff8c00}p{color:#aaaab3;line-height:1.6}select{padding:14px;background:#18181b;color:white;border:1px solid #444;border-radius:12px}h2{font-size:28px;margin-top:50px}section{border-top:1px solid #333}.grid{display:grid;grid-template-columns:repeat(6,1fr);gap:16px}figure{margin:0}img{display:block;width:100%;border-radius:12px}.shot{display:block;transition:transform .2s}.shot:hover{transform:translateY(-5px)}figcaption{font-size:13px;line-height:1.5;margin:10px 0 20px;color:#bbb}.feature{max-width:660px;margin:20px 0 30px}.feature a{display:block;margin-top:10px}a{color:#ff8c00;text-decoration:none}.links{display:flex;gap:24px;flex-wrap:wrap}.note{border:1px solid #41301d;background:#19130d;padding:20px;border-radius:12px;font-size:14px}footer{padding-top:35px;color:#888}@media(max-width:1000px){.grid{grid-template-columns:repeat(3,1fr)}}@media(max-width:600px){main{padding:20px}.grid{grid-template-columns:repeat(2,1fr)}header{display:block}select{margin-top:20px}h1{font-size:32px}}</style><main><header><div><h1>EMOM / Store-Bilder</h1><p>6 Motive. 5 Sprachen. Google Play und App Store.</p></div><select id="language"><option value="all">Alle Sprachen</option>${Object.entries(copy).map(([locale,l])=>`<option value="${locale}">${escape(l.language)}</option>`).join('')}</select></header><p>Ein Bild anklicken, um die volle Auflösung zu öffnen. Alle Upload-Dateien sind nach Store, Sprache und Gerätegröße sortiert.</p><div class="note">Die iPhone- und iPad-Motive basieren auf lokal gerenderten Flutter-App-Ansichten mit iOS-Plattformeinstellungen. Auf diesem Windows-Rechner werden iOS-Systemschriften durch Roboto ersetzt. Für eine visuell native iOS-Version können diese Aufnahmen auf einem iPhone/iPad oder Mac ersetzt und die Motive unverändert erneut exportiert werden.</div>${grouped}<footer>EMOM · Kampagne 2026 · Keine erfundenen App-Funktionen oder KI-generierten App-Oberflächen.</footer></main><script>document.querySelector('#language').onchange=e=>document.querySelectorAll('section').forEach(s=>s.hidden=e.target.value!=='all'&&e.target.value!==s.dataset.locale)</script></html>`;
  fs.writeFileSync(path.join(out,'VORSCHAU.html'),html,'utf8');
}
async function main(){
  const art=await loadImage(path.join(out,'source/art/atomic-timer-background.png'));
  const wide=await loadImage(path.join(out,'source/art/atomic-timer-landscape.png'));
  if(process.argv.includes('--features-only')){
    const saved=JSON.parse(fs.readFileSync(path.join(out,'manifest.json'),'utf8'));
    for(const locale of Object.keys(copy))await feature(locale,wide);
    for(const entry of manifest){entry.bytes=fs.statSync(path.join(out,entry.path)).size;const i=saved.assets.findIndex(a=>a.path===entry.path);saved.assets[i]=entry;}
    fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify(saved,null,2));
    console.log('Updated all five localized feature graphics.');
    return;
  }
  for(const [locale,l] of Object.entries(copy)){
    for(const slide of l.slides){
      await marketing(locale,slide,'google-play','phone',1080,1920,art);
      await marketing(locale,slide,'app-store','iphone-6.9',1320,2868,art);
      await marketing(locale,slide,'app-store','iphone-6.5',1242,2688,art);
      await marketing(locale,slide,'app-store','ipad-13',2064,2752,art);
      await tablet(locale,slide,1080,1920,'tablet-7');
      await tablet(locale,slide,2160,3840,'tablet-10');
    }
    await feature(locale,wide);await contact(locale);
    console.log('Exported '+locale+': 37 store images');
  }
  mkdir(path.join(out,'common'));
  const playIcon=path.join(out,'common/google-play-icon-512.png');
  await sharp(path.join(root,'assets/icons/foreground.png')).resize(512,512).ensureAlpha().png().toFile(playIcon);
  const appleIcon=path.join(out,'common/app-store-icon-1024.png');
  await sharp(path.join(root,'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png')).resize(1024,1024).flatten({background:'#000'}).removeAlpha().png().toFile(appleIcon);
  manifest.push({store:'google-play',kind:'icon',path:'common/google-play-icon-512.png',width:512,height:512},{store:'app-store',kind:'icon',path:'common/app-store-icon-1024.png',width:1024,height:1024});
  for(const m of manifest){
    const p=path.join(out,m.path),meta=await sharp(p).metadata();
    if(meta.width!==m.width||meta.height!==m.height)throw Error('Wrong dimensions: '+m.path);
    if(m.kind!=='icon'&&meta.hasAlpha)throw Error('Unexpected alpha: '+m.path);
    if(m.store==='app-store'&&meta.hasAlpha)throw Error('Apple alpha: '+m.path);
    const size=fs.statSync(p).size;m.bytes=size;
    if(m.kind==='icon'&&m.store==='google-play'&&size>1024*1024)throw Error('Play icon file too large');
    if(size>8*1024*1024)throw Error('Oversized image: '+m.path);
    if(m.alt&&Array.from(m.alt).length>140)throw Error('Alt text too long: '+m.path);
  }
  fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify({generated_on:'2026-10-05',total_store_images:manifest.length,assets:manifest},null,2));
  gallery();console.log('Validated '+manifest.length+' final images: dimensions, transparency, size and alt text.');
}
main().catch(e=>{console.error(e);process.exit(1)});
