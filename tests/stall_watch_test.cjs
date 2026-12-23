// node tests/stall_watch_test.cjs
const assert = require('node:assert/strict');
const vm = require('node:vm');
const code = require('node:fs').readFileSync(__dirname+'/../docs/stall-watch.js','utf8');
let now = 1700000000000, stored, kept, dead = 0;
function load(type = 'navigate') {
    const events = {};
    const window = {addEventListener: (key,fn) => events[key]=fn};
    const document = {...window,hidden:false,getElementById:id=>id==='dead'?null:window,
        createElement:()=>({style:{},setAttribute(){},append(){}}),body:{append:()=>dead++}};
    const context = {window,document,navigator:{userAgent:'Chrome'},Date:{now:()=>now},
        performance:{now:()=>now,timeOrigin:now,getEntriesByType:()=>[{type}]},
        sessionStorage:{getItem:()=>stored,setItem:(_,s)=>stored=s,removeItem:()=>stored=null},
        localStorage:{getItem:()=>kept,setItem:(_,s)=>kept=s,removeItem:()=>kept=null},
        setInterval:fn=>events.poll=fn};
    vm.runInNewContext(code,context);
    const api=window.dominoWatch;
    api.start();
    return {api,events,document,beat:()=>api.tick('0.1.test','stage','tutorial_1','result','abc','next_level','tutorial_2')};
}
let t=load();
t.beat();
now+=1000;
t.document.hidden=true;
t.events.visibilitychange();
now+=60000;
t.events.poll();
t.document.hidden=false;
t.beat();
assert.equal(t.api.take(),'');
now+=7000;
t.events.poll();
const gap=JSON.parse(t.api.take());
assert.equal(gap.reason,'frame_gap');
assert.equal(gap.gap_ms,7000);
assert.equal(gap.destination,'tutorial_2');
assert.equal(t.api.take(),'');
t=load('reload');
assert.deepEqual(JSON.parse(t.api.take()),gap);
t.api.ack(gap.at);
t=load('reload');
assert.equal(t.api.take(),'');
t.beat();
t.events.webglcontextlost();
t.events.pagehide();
t=load('reload');
assert.equal(JSON.parse(t.api.take()).reason,'webgl_lost');
t.api.ack(now);
t.beat();
now+=9000;
t=load('reload');
assert.equal(JSON.parse(t.api.take()).reason,'reload_gap');
t.api.ack(now-9000);
t.beat();
t.events.pagehide();
now+=20000;
assert.equal(load('reload').api.take(),'');
for (const [message,reason] of [['RuntimeError: unreachable','runtime_error'],['out of memory','memory_error']]) {
    t=load();
    t.beat();
    t.api.error(message);
    const payload=t.api.take();
    assert.equal(JSON.parse(payload).reason,reason);
    assert(!payload.includes(message));
    t.api.ack(now);
}
t=load();
t.beat();
now+=350;
t.events.error({message:'Uncaught RuntimeError: null function',error:{stack:'at https://x.example/index.wasm:wasm-function[2736]:0x1\nat foo (https://x.example/index.js:1:2)\nat wasm-function[58612]:0x2'}});
const crash=t.api.take();
assert.equal(JSON.parse(crash).trace,'null_function.350ms.2736.58612');
assert(!crash.includes('example'));
t.api.ack(now-350);
// A crash report must survive closing the tab, and the player must get a restart button.
dead=0;
t=load();
t.beat();
t.events.error({message:'Uncaught RuntimeError: unreachable'});
assert.equal(dead,1);
t.events.error({message:'Uncaught TypeError: harmless'});
assert.equal(dead,1);
stored=null;   // new tab
t=load();
assert.equal(JSON.parse(t.api.take()).reason,'runtime_error');
t.api.ack(now);
stored=null;
assert.equal(load().api.take(),'');
console.log('PASS visible gaps, background, reload recovery, context loss, errors and acknowledgement');
t=load();
t.beat();
t.api.stop();
now+=8000;
t.beat();
t.events.poll();
t.api.error('RuntimeError');
assert.equal(t.api.take(),'');
assert.equal(load('reload').api.take(),'');
console.log('PASS no stall report after developer mode');
