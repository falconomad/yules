'use strict';
// The characters, how they move and dress, and the phone they live on.
const calm=matchMedia('(prefers-reduced-motion:reduce)').matches, $=(s,r=document)=>r.querySelector(s);
const esc=s=>String(s).replace(/[&<>"']/g,c=>'&#'+c.charCodeAt()+';');
const rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255);

/* ---- The cast ---- */
const word=t=>`<div class="word" role="img" aria-label="${t}">${[...t].map((c,i)=>c===' '?'&nbsp;':`<i style="--i:${i}" aria-hidden="true">${c}</i>`).join('')}</div>`;
// One pink family for her, one pastel family for him. r: how round everything is. fit: outfit. m/hm: her face, his face.
const MOODS={
 happy:{fit:0,name:'Happy',her:['#ffb5cb','#8a0f45','#d81b66'],him:['#bdeed6','#0f4a3c','#0f7d61'],r:27,m:{joy:1},hm:{joy:1},fx:'petal',q:'Main character week.',his:'She’s in a good place today.'},
 energetic:{fit:1,name:'Buzzing',her:['#ff94bd','#7d0a40','#e0115f'],him:['#ffe08f','#57380a','#b36a00'],r:14,m:{},hm:{},fx:'bolt',q:'Too much spark for one body.',his:'She’s got energy for two.'},
 calm:{fit:2,name:'Mellow',her:['#f8cbdc','#743257','#a24a7c'],him:['#cdebbb','#2c4a1c','#4d7f2e'],r:27,m:{},hm:{},fx:'steam',q:'Slow is a speed too.',his:'Slow and settled today.'},
 sensitive:{fit:3,name:'Tender',her:['#eac3f0','#66286b','#94409b'],him:['#bfd9ff','#1c3a6b','#2f63b5'],r:27,m:{sad:1},hm:{sad:.35},fx:'heart',q:'The world has its volume up.',his:'Everything lands a bit harder today.'},
 irritated:{fit:4,name:'Grumpy',her:['#f77f9c','#6d0522','#a8062f'],him:['#ffcb9e','#5c2c08','#b34e09'],r:7,m:{anger:1},hm:{wow:.8},fx:'puff',q:'Hug with caution.',his:'Short fuse. It isn’t about you.'},
 tired:{fit:5,name:'Tired',her:['#d6b2d0','#592450','#87407b'],him:['#cfcdf6','#322e66','#5a53ab'],r:27,m:{sleep:1},hm:{},fx:'z',q:'Blanket on. World off.',his:'Running on low battery.'},
 flirty:{fit:6,name:'Flirty',her:['#ff6d9e','#7d0033','#d1004f'],him:['#ffb5cb','#6d0a35','#c2185b'],r:27,m:{joy:.0},hm:{joy:1},fx:'heart',q:'Somebody warn him.',his:'She said so herself.'}};
const PICK=Object.keys(MOODS).slice(0,6);
// Her own choice of colours. 'mood' follows Pip. [top, ink, accent]
const THEMES={rose:['#ffbccf','#7d0a40','#c2185b'],lilac:['#dccbf7','#432269','#7a45b8'],peach:['#ffcfb8','#6b2a10','#c4501f'],mint:['#bfe9d8','#0f4a3c','#0f7d61'],butter:['#ffe6a3','#5a3d05','#a86a00']};
const HELLO={fit:-1,her:['#ffc4d5','#8a0f45','#b0004a'],him:['#c0efdf','#0f4a3c','#0f7d61'],r:27,m:{},hm:{},fx:'petal'};
/** When nobody knows: a questioning look, a hand at the chin. */
const UNSURE={...HELLO,m:{sad:.18,wow:.22},pose:t=>({a:[.4,.3,2.02+.05*sin(t*1.4),.95],roll:.10+.03*sin(t*.7),look:.06*sin(t*.9)})};
/** The evening version of a colour set [sky, letters, buttons]: a dark sky in the same shade, bright letters and buttons. Last: what is written on a button. */
const DUSK=matchMedia('(prefers-color-scheme: dark)'),EVENING={matches:DUSK.matches},blend=(a,b,k)=>{a=rgb(a);b=rgb(b);return'#'+a.map((v,i)=>Math.round((v+(b[i]-v)*k)*255).toString(16).padStart(2,'0')).join('')};
const shades=([top,ink,acc])=>EVENING.matches?{top:blend(ink,'#170d15',.4),bottom:'#160d14',ink:blend(top,'#ffffff',.5),acc:blend(top,'#ffffff',.12),on:blend(ink,'#000000',.5),card:blend(ink,'#21151e',.78)}:{top,bottom:'#fffafc',ink,acc,on:'#ffffff',card:'#ffffff'};

/* ---- How they move. Angles: 0 hangs down, 3 points up. ---- */
const sin=Math.sin,ab=Math.abs,ease=u=>u*u*(3-2*u);
const POSE=[
 [t=>({a:[.5+.06*sin(t*2),.1,.5+.06*sin(t*2),.1]}),t=>({a:[2.35+.3*sin(t*6),.1,2.35+.3*sin(t*6+1),.1],hop:.12*ab(sin(t*3)),roll:.09*sin(t*3),f:[.04*Math.max(0,sin(t*3)),.04*Math.max(0,-sin(t*3))]}),
  t=>{const j=.5+.5*sin(t*7);return{a:[.6+2*j,.1,.6+2*j,.1],hop:.16*ab(sin(t*3.5)),sq:.05*sin(t*7)}},t=>({a:[.5,.1,.62+.10*sin(t*.8),.75],roll:.05*sin(t*.9)}),
  t=>({a:[.3,.85,.3,.85],roll:.07*sin(t*1.1),sq:.02*sin(t*2.2)}),t=>({a:[1.05+.03*sin(t*31),.35,1.05+.03*sin(t*29),.35],f:[0,.09*Math.max(0,sin(t*9))],roll:.012*sin(t*37)}),
  t=>({a:[.2,.1,.2,.1],roll:.09*sin(t*.8),sq:.045*sin(t*1.5)}),t=>({a:[1.15,.0,2.2+.25*sin(t*5),.2],roll:.12*sin(t*2.2),hop:.03*ab(sin(t*2.2))})],
 [t=>({a:[.5+.06*sin(t*2),.1,.5,.1]}),t=>({a:[.7+.2*sin(t*5),.1,1.25+.12*sin(t*5),.6],hop:.08*ab(sin(t*2.6)),roll:.07*sin(t*2.6)}),
  t=>{const j=.5+.5*sin(t*4);return{a:[.8,.2,.9+1.5*j,.25],sq:-.04*j,hop:.02*j}},t=>({a:[.7,.5,1.35+.25*sin(t*3),.45],roll:.05*sin(t*1.5)}),
  t=>({a:[.22,.85,.22,.85],roll:.09*sin(t*1.2)}),t=>({a:[.75+.04*sin(t*23),.95,.5,.3],sq:.07+.015*sin(t*27),look:.10*sin(t*1.9)}),
  t=>({a:[.35,.2,1.95+.05*sin(t*1.6),.3],roll:.03*sin(t*1.6)}),t=>({a:[.9,.1,1.5+.15*sin(t*3),.5],roll:.10*sin(t*1.8),hop:.03*ab(sin(t*3.6))})]];
// A tap plays the party trick of the outfit. u runs from 0 to 1.
const TRICK=[
 [(u,o)=>{o.spin=ease(u)*6.283;o.hop=.2*sin(u*3.14)},(u,o)=>{o.spin=ease(u)*12.566;o.hop=.24*sin(u*3.14);o.a=[2.9,.1,2.9,.1]},(u,o)=>{o.roll=-ease(u)*6.283;o.hop=.42*sin(u*3.14)},(u,o)=>{o.a=[.5,.1,1.5*sin(u*3.14)+.6,.8+.4*sin(u*3.14)];o.sq=.10*sin(u*3.14);o.pit=.25*sin(u*3.14)},
  (u,o)=>{o.sq=.22*sin(u*9.4)*(1-u);o.a=[.3-.2*sin(u*3.14),1.1,.3-.2*sin(u*3.14),1.1];o.m={joy:sin(u*3.14)}},(u,o)=>{o.hop=u<.5?.38*sin(u*6.283):0;o.sq=u>.5?.28*(1-u)*2:0;o.a=[2.6,.1,2.6,.1];o.m={wow:u<.55?1:0}},
  (u,o)=>{o.m={sleep:-1.2*sin(u*3.14),wow:1.1*sin(u*3.14)};o.hop=u<.25?.16*sin(u*12.566):0;o.a=u<.7?[1.9,.1,1.9,.1]:o.a},(u,o)=>{const k=Math.min(1,sin(u*3.14)*1.7);o.lift=k;o.wink=k;o.a=[1.15,0,.5+.6*k,1.0]}],
 [(u,o)=>{o.spin=ease(u)*6.283},(u,o)=>{o.pit=.5*sin(u*3.14);o.a=[.7,.1,1.2+.5*sin(u*3.14),1.0];o.hop=.1*sin(u*3.14)},(u,o)=>{o.a=[2.9*sin(u*3.14),.1,2.9*sin(u*3.14),.1];o.sq=-.12*sin(u*3.14);o.m={joy:1}},(u,o)=>{o.spin=ease(u)*6.283;o.hop=.16*sin(u*3.14);o.a=[2.6,.1,2.6,.1]},
  (u,o)=>{o.sq=.2*sin(u*9.4)*(1-u);o.a=[1.5,.7,1.5,.7]},(u,o)=>{o.sq=.38*sin(u*3.14);o.m={wow:1};o.a=[1.2,1.2,1.2,1.2]},(u,o)=>{o.pit=.55*sin(u*3.14);o.a=[.3,.9,2.1,.3]},(u,o)=>{o.spin=ease(u)*12.566;o.hop=.2*sin(u*3.14)}]];
// Name, and what he can do about it.
const SYM={cramps:['Cramps','A warm water bottle might be welcome. Ask her.'],bloating:['Bloating','You could offer a peppermint tea, or a light dinner.'],headache:['Headache','Lights low and sound down, if that suits her.'],backache:['Backache','Offer a slow back rub, and carry the heavy bags.'],fatigue:['No energy','Ask what you can take over today.'],breasts:['Sore breasts','Gentle hugs, if she wants any. From the side is a good idea.'],cravings:['Cravings','Ask which snack. Buy two.'],nausea:['Nausea','Go easy on strong smells, and ask what she can eat.'],acne:['Skin','Nothing to do here, and nothing to say about it.'],insomnia:['Bad sleep','If she’d like to sleep in, guard the door.'],dizzy:['Dizzy','Bring her some water, and ask if she’d like you close.'],tummy:['Tummy trouble','Offer plain food and a blanket.'],hot:['Hot flushes','Offer to open a window.'],flirty:['Flirty','She told you herself. Be charming, and let her set the pace.']};

/* ---- Cycle maths ---- */
const DAY=864e5,midnight=d=>{d=new Date(d);d.setHours(12,0,0,0);return d},today=()=>midnight(Date.now()),plus=(d,n)=>{d=new Date(d);d.setDate(d.getDate()+n);return d},
 diff=(a,b)=>Math.round((a-b)/DAY),fmt=d=>d.toLocaleDateString('en-GB',{weekday:'short',day:'numeric',month:'short'});

/* ---- One phone ---- */
const FS=$('#fs').textContent.trim(),VS='#version 300 es\nin vec2 p;void main(){gl_Position=vec4(p,0,1);}';
class Phone{
 constructor(who){this.who=who;this.view='welcome';this.tab='cycle';this.look=HELLO;this.kick=0;this.kv=0;this.yaw=0;this.pit=0;this.yv=0;this.pv=0;this.mm={joy:0,anger:0,sad:0,sleep:0,wow:0};{const c=shades(who?HELLO.him:HELLO.her);this.col={top:rgb(c.top),bot:rgb(c.bottom)}};this.scale=1;this.slow=0;
  const el=this.el=document.createElement('section');el.className='phone';el.setAttribute('aria-label','Yules');el.innerHTML='<div class="sky"></div><canvas class="me" aria-hidden="true"></canvas><div class="ui"></div><canvas class="fx" aria-hidden="true"></canvas><div class="banner" role="status"></div>';
  $('#desk').append(el);this.sky=$('.sky',el);this.cv=$('canvas.me',el);this.fc=$('canvas.fx',el);this.fg=this.fc.getContext('2d');this.bits=[];this.fitN=-1;this.fit=1;this.trick=0;this.ambient=0;this.now={a:[.5,.1,.5,.1],hop:0,roll:0,sq:0,look:0,f:[0,0],lift:0,wink:0};this.ui=$('.ui',el);this.banner=$('.banner',el);this.losses=0;this.crawls=0;this.gaps=0;this.best=1;this.limit=.026;this.pace=.016;this.fast=0;this.gl();this.touch();if(!this.copies)this.cv.addEventListener('webglcontextlost',e=>{e.preventDefault();this.lost=1});if(!this.copies)this.cv.addEventListener('webglcontextrestored',()=>{this.lost=0;if(!this.flat)this.gl()});
  this.ui.addEventListener('click',e=>{const b=e.target.closest('[data-a]');if(b&&!b.disabled)this.act(b.dataset.a,b.dataset.v,b)})}
 /* Two ways to the screen. The iPhone shows the 3D picture itself. On Android it is drawn out of sight and then copied, because some
    phones show a 3D picture as an empty white box. If 3D does not work at all, painted figures take its place: never an empty space. */
 gl(){this.copies=!!window.YulesNative||!!window.testCopies;const c=this.copies?this.off??=document.createElement('canvas'):this.cv;this.programs={};this.shownProgram=null;
  if(this.copies){this.flat2d??=this.cv.getContext('2d');if(!this.probe){this.probe=document.createElement('canvas');this.probe.width=this.probe.height=8;this.probe2d=this.probe.getContext('2d',{willReadFrequently:true})}
   if(!this.off.heard){this.off.heard=1;this.off.addEventListener('webglcontextlost',e=>{e.preventDefault();this.lost=1;if(++this.losses>=2)this.giveUp('lost')});this.off.addEventListener('webglcontextrestored',()=>{this.lost=0;if(!this.flat)this.gl()})}}
  if(location.hash==='#plain')return this.giveUp('it crashed');     // set by the app
  const g=this.g=c.getContext('webgl2',{premultipliedAlpha:true,antialias:false,preserveDrawingBuffer:false});if(!g)return this.giveUp('no 3D');
  this.wait=g.getExtension('KHR_parallel_shader_compile');const info=g.getExtension('WEBGL_debug_renderer_info');this.chip=info?String(g.getParameter(info.UNMASKED_RENDERER_WEBGL)):'';
  g.bindBuffer(g.ARRAY_BUFFER,g.createBuffer());g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0)}
 /** Once, for good. A painted figure costs next to nothing, so it is sharp again even where 3D had become small. */
 giveUp(why){if(this.flat)return;this.flat=why;this.scale=1;console.warn('No 3D: '+why);
  // A canvas that was meant for 3D can't be painted on, so a new one takes its place.
  if(!this.copies){const c=this.cv.cloneNode();this.cv.replaceWith(c);this.cv=c;this.flat2d=c.getContext('2d');if(this.canBeHeld)this.hold()}}
 /** The small program for one outfit. It is made in the background and may not be ready yet. */
 program(who,fit){const g=this.g,key=who+':'+fit,old=this.programs[key];if(!g||this.lost)return null;
  if(!old){const p=g.createProgram(),make=(t,s)=>{const h=g.createShader(t);g.shaderSource(h,s);g.compileShader(h);g.attachShader(p,h);return h};make(g.VERTEX_SHADER,VS);const f=make(g.FRAGMENT_SHADER,FS.replace('#version 300 es',`#version 300 es\n#define WHO ${who}\n#define FIT ${fit}`));g.bindAttribLocation(p,0,'p');g.linkProgram(p);this.programs[key]={p,f,ready:false};return null}
  if(old.ready)return old;if(this.wait&&!g.getProgramParameter(old.p,this.wait.COMPLETION_STATUS_KHR))return null;
  if(!g.getProgramParameter(old.p,g.LINK_STATUS)){if(!g.isContextLost()){console.error(g.getShaderInfoLog(old.f)||g.getProgramInfoLog(old.p));this.giveUp('program')}return null}
  old.u={};for(const n of['res','time','kick','fit','pose','feet','arms','body','mA','wow','wink','lift','top','bottom'])old.u[n]=g.getUniformLocation(old.p,n);old.ready=true;return old}
 /** While nothing else happens, the other outfits are prepared too. */
 prepare(dt){this.idle=(this.idle||0)+dt;if(this.idle<.5||this.flat)return;this.idle=0;for(let f=-1;f<7;f++)if(!this.programs[this.who+':'+f])return void this.program(this.who,f)}
 /** Looks at the finished picture once: clear in the corner, solid in the middle. */
 proves(){const c=this.probe2d;c.clearRect(0,0,8,8);c.drawImage(this.off,0,0,8,8);const d=c.getImageData(0,0,8,8).data,corner=d[3],middle=d[(4*8+4)*4+3];return corner<70&&middle>180}
 /** A painted figure, moved by the same springs as the 3D one. */
 paintFigure(n,o,w){const c=this.flat2d,name=(this.who?'bo-':'pip-')+(['hello',...Object.keys(MOODS)][this.fitN+1]||'hello'),all=Phone.figures??={};if(!c)return;let i=all[name];if(!i){i=all[name]=new Image();i.src=name+'.webp'}
  c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,n,n);if(!i.complete||!i.naturalWidth)return;const one=n/3,q=1+Math.max(-.6,Math.min(1,this.kick*2))*.12+w.sq+.01*Math.sin(performance.now()/530);
  c.fillStyle=`rgba(120,40,75,${.16*(1-w.hop*1.5)})`;c.beginPath();c.ellipse(n/2,n*.823,one*.62*(1-w.hop),one*.075,0,0,7);c.fill();
  c.translate(n/2,n*.78-w.hop*one);c.scale(1/Math.sqrt(q),q);c.translate(0,-n*.24);c.rotate(-w.roll);const turn=Math.cos(this.yaw+o.spin);c.scale(Math.abs(turn)<.12?.12:turn,1);c.translate(0,n*.24);c.drawImage(i,-n*.4,n*(.0667-.78),n*.8,n*.8)}
 touch(){
  // Anywhere else on the screen, a tap throws a little of the mood into the air. Every letter of the big word jumps on its own.
  this.el.addEventListener('pointerdown',e=>{const b=this.el.getBoundingClientRect(),x=e.clientX-b.left,y=e.clientY-b.top,l=e.target.closest('.word i');if(l){l.classList.remove('pop');void l.offsetWidth;l.classList.add('pop');this.burst(x,y,5)}else if(e.target===this.el||e.target===this.sky||e.target===this.ui)this.burst(x,y,8);else if(e.target.closest('.pill.main,.tabs button,.chip'))this.burst(x,y,4)});this.canBeHeld=true;this.hold()}
 hold(){const c=this.cv;let d=null;c.addEventListener('pointerdown',e=>{d={x:e.clientX,y:e.clientY,m:0};c.setPointerCapture(e.pointerId);this.kv-=2.2});
  c.addEventListener('pointermove',e=>{if(!d)return;const dx=e.clientX-d.x,dy=e.clientY-d.y;d.m+=Math.abs(dx)+Math.abs(dy);d.x=e.clientX;d.y=e.clientY;this.yaw=Math.max(-.9,Math.min(.9,this.yaw-dx*.007));this.pit=Math.max(-.5,Math.min(.5,this.pit-dy*.005));this.held=1});
  const up=()=>{if(d&&d.m<8)this.perform();d=null;this.held=0};c.addEventListener('pointerup',up);c.addEventListener('pointercancel',up)}
 wear(look){const f=look.fit;if(look!==this.look){this.next=f!==this.fitN?f:undefined;this.patience=0;if(!this.flat)this.program(this.who,f);this.kv+=3;this.look=look;}
  const{top,bottom,ink,acc,on,card}=this.shades=shades(this.who?look.him:THEMES[S.theme]||look.her),s=this.el.style;this.top=top;this.bottom=bottom;s.setProperty('--card',card);s.setProperty('--ink',ink);s.setProperty('--acc',acc);s.setProperty('--on',on);for(const[k,p]of[['glass',.11],['soft',.18],['mid',.45]])s.setProperty('--'+k,blend(card,acc,p));s.setProperty('--shade',EVENING.matches?'#0000004d':`rgba(${rgb(ink).map(v=>Math.round(v*255))},.1)`);s.setProperty('--r',look.r+'px');
  this.el.classList.remove(...[...this.el.classList].filter(c=>c.startsWith('m-')));this.el.classList.add('m-'+(Object.keys(MOODS).find(k=>MOODS[k]===look)||'hello'))}
 perform(){if(this.trick)return;this.trick=1;buzz(this.look.r<20?'rigid':'soft');const i=this.fitN+1,b=this.cv,x=b.offsetLeft,y=b.offsetTop+b.offsetHeight*.45;
  if(!this.who&&i===5)setTimeout(()=>this.quake(),560);
  setTimeout(()=>this.burst(x,y,i===5?14:18,b.offsetWidth*.25),i===5?540:220)}
 quake(){const c=this.el.classList;c.remove('quake');void this.el.offsetWidth;c.add('quake')}
 bit(o){if(this.bits.length<90)this.bits.push({r:Math.random()*6.28,vr:(Math.random()-.5)*4,age:0,life:1.4,s:9,...o})}
 burst(x,y,n,far=0){if(calm)return;const k=this.look.fx;for(let i=0;i<n;i++){const a=i/n*6.283+Math.random(),v=90+Math.random()*150;this.bit({k,x:x+Math.cos(a)*far,y:y+Math.sin(a)*far*.8,vx:Math.cos(a)*v,vy:Math.sin(a)*v-70,g:k==='heart'||k==='steam'||k==='puff'||k==='z'?-40:240,s:6+Math.random()*8,life:.9+Math.random()*.7})}}
 // Once in a while something of the mood drifts by.
 drift(dt){if(calm||this.view==='lock')return;this.ambient-=dt;if(this.ambient>0)return;const k=this.look.fx,w=this.el.clientWidth,b=this.cv,bx=b.offsetLeft,by=b.offsetTop,bs=b.offsetWidth;this.ambient=k==='bolt'?.45:k==='z'?1.3:k==='steam'?.7:k==='puff'?.9:1;
  if(k==='petal')this.bit({k,x:Math.random()*w,y:-10,vx:14,vy:38,g:0,sway:1,life:9,s:7+Math.random()*5});
  else if(k==='bolt'){const a=Math.random()*6.28;this.bit({k,x:bx+Math.cos(a)*bs*.36,y:by+bs*.5+Math.sin(a)*bs*.36,vx:Math.cos(a)*50,vy:Math.sin(a)*50,g:0,life:.6,s:9})}
  else if(k==='steam')this.bit({k,x:bx+bs*(this.who?.27:.26),y:by+bs*.46,vx:4,vy:-24,g:0,sway:1,life:2,s:7});
  else if(k==='heart')this.bit({k,x:bx+(Math.random()-.5)*bs*.8,y:by+bs*.7,vx:0,vy:-46,g:0,sway:1,life:2.6,s:6+Math.random()*7});
  else if(k==='puff')for(const d of[-1,1])this.bit({k,x:bx+d*bs*.13,y:by+bs*.24,vx:d*46,vy:-34,g:0,life:.8,s:7});
  else this.bit({k,x:bx+bs*.18,y:by+bs*.25,vx:16,vy:-26,g:0,life:2.8,s:15})}
 paint(dt){const c=this.fc,g=this.fg,w=this.el.clientWidth,h=this.el.clientHeight,q=Math.min(2,devicePixelRatio);if(c.width!==Math.round(w*q)||c.height!==Math.round(h*q)){c.width=Math.round(w*q);c.height=Math.round(h*q)}
  if(!this.bits.length&&!this.dirty)return;g.setTransform(q,0,0,q,0,0);g.clearRect(0,0,w,h);this.dirty=this.bits.length;const acc=this.shades.acc;
  this.bits=this.bits.filter(b=>{b.age+=dt;if(b.age>b.life||b.y>h+20)return false;b.vy+=b.g*dt;b.x+=(b.vx+(b.sway?sin(b.age*2+b.r)*18:0))*dt;b.y+=b.vy*dt;b.r+=b.vr*dt*(b.k==='z'||b.k==='heart'||b.k==='bolt'?.12:1);const u=b.age/b.life,z=b.s*(b.k==='steam'||b.k==='puff'?.6+u*1.6:Math.min(1,u*8));
   g.save();g.translate(b.x,b.y);g.rotate(b.k==='heart'||b.k==='z'?sin(b.r)*.35:b.r);g.globalAlpha=(1-u*u)*(b.k==='steam'||b.k==='puff'?.75:.95);g.fillStyle=b.c||(b.k==='petal'?['#ff8fb3','#fff','#ffb38a','#d99bf0'][Math.floor(b.s*7)%4]:b.k==='steam'||b.k==='puff'?'#fff':acc);g.beginPath();
   if(b.k==='petal')g.ellipse(0,0,z,z*.55,0,0,7);else if(b.k==='steam'||b.k==='puff')g.arc(0,0,z,0,7);else if(b.k==='heart'){g.moveTo(0,z*.9);g.bezierCurveTo(-z*1.5,-z*.1,-z*.7,-z*1.1,0,-z*.4);g.bezierCurveTo(z*.7,-z*1.1,z*1.5,-z*.1,0,z*.9)}else if(b.k==='bolt'){for(const[x,y]of[[.2,-1],[-.6,.15],[-.05,.15],[-.2,1],[.6,-.2],[.05,-.2]])g.lineTo(x*z,y*z)}else if(b.k==='bar')g.rect(-z*.6,-z*.3,z*1.2,z*.6);else{g.font=`800 ${z*1.5}px Nunito,sans-serif`;g.fillText('z',0,0)}
   g.fill();g.restore();return true})}
 place(top,size,left='50%'){this.size=size;Object.assign(this.cv.style,{top:top+'px',width:size+'px',height:size+'px',left})}
 frame(t,dt,real){const g=this.g;if(this.el.offsetParent===null&&!this.el.offsetWidth)return;const k=1-Math.exp(-dt*(calm?60:7)),lk=this.look;
  this.kv+=(-160*this.kick-9*this.kv)*dt;this.kick+=this.kv*dt;
  // Changing clothes: the old outfit shrinks away, the new one pops on.
  if(this.next!==undefined){const ready=this.flat||this.copies||this.program(this.who,this.next)||(this.patience+=dt)>1.5;if(ready||this.fit>.06)this.fit=Math.max(.05,this.fit-dt*7);if(ready&&(this.fit<=.05||this.fitN<0||calm)){this.fitN=this.next;this.next=undefined;this.fit=calm?1:.05;this.fv=9;this.trick=0;this.burst(this.cv.offsetLeft,this.cv.offsetTop+this.cv.offsetHeight*.45,10,this.cv.offsetWidth*.2)}}else{this.fv=(this.fv||0)+(-220*(this.fit-1)-15*(this.fv||0))*dt;this.fit=Math.max(.05,this.fit+this.fv*dt)}
  if(!this.held){this.yv+=(-60*this.yaw-7*this.yv)*dt;this.yaw+=this.yv*dt;this.pv+=(-60*this.pit-7*this.pv)*dt;this.pit+=this.pv*dt}
  const o={hop:0,roll:0,sq:0,look:0,lift:0,wink:0,spin:0,pit:0,f:[0,0],...(lk.pose&&this.fitN<0?lk.pose:POSE[this.who][this.fitN+1])(calm?0:t)};
  if(this.trick){this.trick-=dt/(this.fitN===6?1.7:1.05);if(this.trick<=0||calm)this.trick=0;else TRICK[this.who][this.fitN+1](1-this.trick,o)}
  const w=this.now,kk=1-Math.exp(-dt*16);w.a=w.a.map((v,i)=>v+(o.a[i]-v)*kk);for(const n of['hop','sq','look','lift','wink'])w[n]+=(o[n]-w[n])*kk;w.f=w.f.map((v,i)=>v+(o.f[i]-v)*kk);w.roll=this.trick?o.roll:w.roll+(((o.roll-w.roll+9.4248)%6.2832+6.2832)%6.2832-3.1416)*kk;
  const face=this.who?lk.hm:lk.m;for(const m in this.mm){const goal=Math.max(0,Math.min(1.1,(face[m]||0)*(o.m&&m!=='sleep'?Math.max(0,1-(o.m.joy||0)-(o.m.wow||0)):1)+(o.m?.[m]||0)));this.mm[m]+=(goal-this.mm[m])*(o.m?kk:k)}
  const mix=(a,h)=>rgb(h).forEach((v,i)=>a[i]+=(v-a[i])*k);mix(this.col.top,this.top);mix(this.col.bot,this.bottom);this.drift(dt);this.paint(dt);
  const css=a=>`rgb(${a.map(v=>Math.round(v*255))})`,bg=`linear-gradient(${css(this.col.top)},${css(this.col.bot)} 66%)`;if(bg!==this.bg)this.sky.style.background=this.bg=bg;
  if(this.unseen)return;
  // The size it is growing to, not the one it has at this moment: making a new picture sixty times a second stutters.
  const n=Math.round((this.size||this.cv.offsetWidth)*Math.min(2,devicePixelRatio)*this.scale);if(n<2)return;if(this.cv.width!==n)this.cv.width=this.cv.height=n;if(this.off&&this.off.width!==n)this.off.width=this.off.height=n;
  this.keepPace(real);if(this.lost&&(this.away=(this.away||0)+real)>4)this.giveUp('lost');else if(!this.lost)this.away=0;
  const m=this.mm,ready=this.flat||this.lost?null:this.program(this.who,this.fitN);
  if(!ready){if(this.flat2d)this.paintFigure(n,o,w);return}
  const u=ready.u;if(this.shownProgram!==ready){g.useProgram(ready.p);this.shownProgram=ready}
  g.viewport(0,0,n,n);g.uniform2f(u.res,n,n);g.uniform1f(u.time,calm?1:t);g.uniform1f(u.kick,Math.max(-.6,Math.min(1,this.kick*2)));g.uniform1f(u.fit,Math.max(.05,this.fit));g.uniform2f(u.pose,this.yaw+o.spin,this.pit+o.pit);g.uniform2f(u.feet,...w.f);g.uniform4f(u.arms,...w.a);g.uniform4f(u.body,w.hop,w.roll,w.sq,w.look);g.uniform4f(u.mA,m.joy,m.anger,m.sad,m.sleep);g.uniform1f(u.wow,m.wow);g.uniform1f(u.wink,w.wink);g.uniform1f(u.lift,w.lift);g.uniform3f(u.top,...this.col.top);g.uniform3f(u.bottom,...this.col.bot);g.drawArrays(g.TRIANGLES,0,3);
  if(this.copies){if(!ready.proven){if(!this.proves()){this.giveUp('picture');return}ready.proven=true}const c=this.flat2d;c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,n,n);c.drawImage(this.off,0,0)}
  this.prepare(dt)}
 /** Older phones get a slightly softer picture instead of a slow one. `real`: seconds since the last picture. */
 keepPace(real){if(this.flat)return;
  // One long gap is a pause: she was away, or something was loading. Several in a row are a phone that can't keep up at all, and it has to be helped at once.
  const crawl=real>.15;if(!crawl)this.gaps=0;else if(++this.gaps<3)return;
  this.pace+=(real-this.pace)*.1;
  if(real<=this.limit){this.slow=Math.max(0,this.slow-1);
   // It was only busy for a moment, for example while starting: sharp again.
   if(++this.fast>900&&this.scale<this.best){this.scale=Math.min(this.best,this.scale/.85);this.fast=0;this.tries=1}return}
  this.fast=0;if((this.slow+=crawl?9:1)<=25)return;this.slow=0;if(this.scale===1)this.before=this.pace;
  if(this.scale>.45){this.scale*=.85;if(this.tries)this.best=this.scale;return}
  // Smaller, and not a bit faster: the phone itself only allows 30 pictures a second, to save power. Then a soft picture helps nobody.
  if(this.pace<.04&&this.pace>this.before*.85){this.scale=this.best=1;this.limit=.045;this.tries=0;return}
  if(this.copies&&++this.crawls>4)this.giveUp('slow')}
 go(v){this.view=v;this.banner.classList.remove('in');this.draw()}
 // Nothing is really moving fast: then 30 pictures a second are enough and save battery.
 get restful(){return!this.trick&&!this.held&&this.next===undefined&&Math.abs(this.fit-1)<.02&&Math.abs(this.kv)<.05&&this.bits.length<7}
 /** Puts the character into the free space of the page, which is above the text on a phone and beside it on a wide screen. */
 stage(){const g=$('.gap',this.ui);this.unseen=!g||g.offsetHeight<60;if(!g)return void(this.cv.style.visibility='hidden');const w=g.offsetWidth,h=g.offsetHeight,s=Math.max(110,Math.min(w+(this.wide?20:70),h*1.3+20,620));this.cv.style.visibility=h<60?'hidden':'visible';this.place(g.offsetTop+h/2-s/2-s*.02,s,g.offsetLeft+w/2+'px')}
 get wide(){return this.el.clientWidth>this.el.clientHeight||this.el.clientWidth>=700}

 pick(n){if(!S.her)return;const L=S.her.L;n=Math.max(1,Math.min(L,n));if(n===this.day)return;this.day=n;buzz('tick');this.cyc()}
 /** Only a line to slide along. It says nothing about any day. */
 arc(d){return .2+.55*Math.sin(Math.PI*(d-1)/(S.her.L-1))}
 cyc(){const{L,P}=S.her,n=this.day,real=dayNow(),now=Math.min(L,real),is=n===now,u=this.ui,date=plus(today(),n-now),e=S.days[iso(date)],l=e?.mood?e:null,g=l||(is&&real>L)?null:guess(date),md=l?(l.sym.includes('flirty')?'flirty':l.mood):null,m=MOODS[md],{acc}=shades(THEMES[S.theme]||(m||HELLO).her),late=diff(today(),due()),left=-late;
  // Pip only dresses for what she said herself. An estimate is always a question, with its reason.
  this.wear(m||(g?HELLO:UNSURE));
  const b=$('.now',u);b.textContent=is?m||g?`Today  ·  Day ${real}`:'Today':`${fmt(date)}  ·  Day ${n}  ·  Back`;b.setAttribute('aria-label',is?`Today, day ${real}`:'Back to today');b.classList.toggle('off',!is);
  const wd=m?m.name:g?MOODS[g.mood].name+'?':'Day '+(is?real:n);if(this.wd!==wd||!$('.word i',u)){this.wd=wd;$('.word',u).outerHTML=word(wd)}$('.quip',u).textContent=l?(is?'You said so.':'You said so that day.'):g?because(g):is?'How are you today?':'';
  $('.facts',u).textContent=!is?(l?'':g?'An estimate from your own entries':KIND[kindOf(date).kind]):late>leeway()?`${late} days late  ·  Expected ${around()}`:late>=-leeway()?`Period may start any day  ·  ${around()}`:`About ${left} days to go  ·  Period around ${around()}`;
  const usual=common(kindOf(date));$('.common',u).textContent=usual.length?'Common around now: '+usual.map(x=>SYM[x][0].toLowerCase()).join(', '):'';
  const w=$('.wrong',u);w.textContent=!is?'Open this day':l?'Change how I feel':'Say how I feel';
  const c=$('.curve',u),W=c.clientWidth||340,H=c.clientHeight||88,X=d=>8+(d-1)/(L-1)*(W-16),Z={energetic:d=>sin(d*7)*3.5,irritated:d=>((d*2.2)%1-.5)*9,calm:d=>sin(d*1.1)*2,flirty:d=>sin(d*2.4)*3}[md]||(()=>0),Y=d=>H-14-this.arc(d)*(H-30)+Z(d);let p='';for(let d=1;d<=L;d+=.25)p+=(p?'L':'M')+X(d).toFixed(1)+' '+Y(d).toFixed(1);
  c.setAttribute('aria-valuenow',n);c.setAttribute('aria-valuetext',`Day ${n}, ${m?m.name:g?'maybe '+MOODS[g.mood].name:'nothing written down'}`);c.innerHTML=`<path d="${p}" fill="none" stroke="${acc}" stroke-opacity=".28" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><path d="M${X(1)} ${H-3}H${X(P)}" stroke="${acc}" stroke-width="5" stroke-linecap="round"/><circle cx="${X(now)}" cy="${Y(now)}" r="5" fill="${acc}"/><g transform="translate(${X(n)} ${Y(n)})"><circle r="15" fill="var(--card)"/><path d="M0 8.500C-14-1-7-10.500 0-4.500C7-10.500 14-1 0 8.500" fill="${acc}"/></g>`}
}
