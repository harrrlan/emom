const fs = require('fs');
const path = require('path');
const sharp = require('C:/Users/emils/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/sharp');
const generated = path.join(__dirname, 'generated-layout.png');
const capture = 'C:/projekte/emom/branding/store-assets/source/captures/ios-phone/en/01-timer.png';
async function main() {
  // Keep the generated editorial layout and insert the authentic UI unchanged.
  const width = 578, height = 1251;
  const mask = Buffer.from(`<svg width="${width}" height="${height}" xmlns="http://www.w3.org/2000/svg"><rect width="${width}" height="${height}" rx="58" fill="white"/></svg>`);
  const screen = await sharp(capture).resize(width, height, {fit:'fill'}).ensureAlpha().composite([{input:mask,blend:'dest-in'}]).png().toBuffer();
  const composed = await sharp(generated).composite([{input:screen,left:138,top:531}]).png().toBuffer();
  const dest = path.join(__dirname, '01-timer-clean-v2.png');
  await sharp(composed).resize(1242,2688,{fit:'fill'}).removeAlpha().png({compressionLevel:9}).toFile(dest);
  const m = await sharp(dest).metadata();
  if(m.width!==1242 || m.height!==2688 || m.hasAlpha) throw new Error('Invalid store export');
  fs.writeFileSync(path.join(__dirname,'asset-info.json'),JSON.stringify({file:'01-timer-clean-v2.png',locale:'en-US',store:'Apple App Store',device:'iPhone 6.5-inch',width:m.width,height:m.height,alpha:m.hasAlpha,bytes:fs.statSync(dest).size,mode:'built-in image_gen plus exact app screenshot compositing',sourceCapture:capture,prompt:'prompt.txt',note:'Flutter capture with iOS platform settings, generated on Windows with Roboto system-font substitutions; not captured on a physical iPhone.'},null,2));
  console.log(dest);
}
main().catch(e=>{console.error(e);process.exit(1)});
