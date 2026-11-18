// Paket gerektirmeyen etkileşim testi: DOM taklidi render doğruluğunu kanıtlamaz.
const fs=require('fs'),vm=require('vm'),assert=require('assert'),path=require('path');
class Element{
 constructor(){this.children=[];this.value='';this.checked=false;this.clientWidth=800;this.clientHeight=600;this.attrs={};this.classList={toggle(){}}}
 setAttribute(k,v){this.attrs[k]=v}getAttribute(k){return this.attrs[k]??null}appendChild(e){this.children.push(e);return e}replaceChildren(){this.children=[]}getBoundingClientRect(){return {left:0,top:0}}setPointerCapture(){}
}
const elements={},get=id=>elements[id]??=new Element();
const context=vm.createContext({console,document:{getElementById:get,createElement:()=>new Element(),createElementNS:()=>new Element(),querySelectorAll:()=>[]},window:{addEventListener(){}},ResizeObserver:class{observe(){}},confirm:()=>true,Image:class{},setTimeout,URL,Blob});
const html=fs.readFileSync(path.join(__dirname,'../sunucu/uygulama/kat_planlari/etiketleme_arayuzu.html'),'utf8');
const script=html.match(/<script>([\s\S]*?)<\/script>/)[1];
vm.runInContext(script,context);
const run=code=>vm.runInContext(code,context);
run(`doc={schema_version:1,building:'B',floor:'Z',image:{data_url:'data:image/png;base64,',width:100,height:100},regions:[],doors:[],corridor_lines:[]};fit();`);
function click(x,y){context.px=x;context.py=y;run(`svg.onpointerdown({clientX:pan.x+px*zoom,clientY:pan.y+py*zoom,button:0,pointerId:1,target:{getAttribute(){return null}}});`)}
run("setMode('room')");click(10,10);click(40,10);click(40,40);run('finish()');
assert.equal(run('doc.regions.length'),1);assert.equal(run('doc.regions[0].polygon[0][0]'),10);
// Aynı çizim aracıyla ikinci şekil, ilk kimliği yanlışlıkla yeniden kullanmamalı.
click(50,50);click(80,50);click(80,80);run('finish()');assert.equal(run('doc.regions.length'),2);assert.notEqual(run('doc.regions[0].id'),run('doc.regions[1].id'));
run("setMode('corridor')");click(60,5);click(90,5);click(90,40);run('finish()');assert.equal(run('doc.regions[2].type'),'corridor_candidate');
run("setMode('door')");click(50,20);assert.equal(run('doc.doors.length'),1);assert.equal(run('doc.doors[0].verification_status'),'pending_review');
run("$('roomLink').value=doc.regions[0].id;$('corridorLink').value=doc.regions[2].id;$('apply').onclick()");assert.equal(run('doc.doors[0].regions.length'),2);
run("$('verified').checked=true;$('apply').onclick()");assert.equal(run('doc.doors[0].verification_status'),'verified');assert.equal(run('doc.doors[0].approach_nodes'),undefined);
// Yakınlaştırma sonrasında da piksel koordinatı aynı olmalı.
run("svg.onwheel({clientX:400,clientY:300,deltaY:-1,preventDefault(){}});setMode('door')");click(25,30);assert.equal(run('doc.doors[1].xy[0]'),25);assert.equal(run('doc.doors[1].xy[1]'),30);
run("select(doc.regions[0].id);$('remove').onclick()");assert.equal(run('doc.doors[0].regions.length'),0);assert.equal(run('doc.doors[0].verification_status'),'pending_review');
run("setMode('line')");click(10,80);click(30,80);run('finish()');assert.equal(run('doc.corridor_lines.length'),1);
console.log('Cizim, ardışık işaret, kapı eşleştirme, onay durumu, zoom koordinatı, silme ve çizgi testleri geçti.');
