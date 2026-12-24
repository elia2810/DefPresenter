const {spawn,execFileSync}=require('child_process'),fs=require('fs');const D=__dirname,EXE='C:/Users/User/Desktop/Repos/DefPresenter/prove/prova_pc/build/windows/x64/runner/Release/prova_pc.exe';
const wait=ms=>new Promise(r=>setTimeout(r,ms)),now=()=>(performance.timeOrigin+performance.now())*1000;
const ps=(...a)=>execFileSync('powershell.exe',['-NoProfile','-ExecutionPolicy','Bypass','-File',D+'/win.ps1',...a],{encoding:'utf8'}).trim();
const alive=pid=>{try{process.kill(pid,0);return true}catch{return false}};
const connect=async()=>{for(let i=0;i<60;i++){try{const ws=new WebSocket('ws://127.0.0.1:47470/ws');await new Promise((ok,no)=>{ws.onopen=ok;ws.onerror=no});const c={ws,state:null,acks:[],results:[]};ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.type==='welcome')c.state=m.state;if(m.type==='state')c.state=m;if(m.type==='ack')c.acks.push(m);if(m.type==='result')c.results.push(m)};ws.send(JSON.stringify({type:'hello',v:1,device_id:'tester',form:'test'}));return c}catch{await wait(200)}}throw new Error('server non raggiungibile')};
const start=async(extra=[])=>{const p=spawn(EXE,['--auto',...extra],{stdio:'ignore'});const c=await connect();for(let i=0;i<60&&!(c.state&&c.state.clients.some(x=>x.form==='projector'));i++)await wait(100);await wait(1500);const kids=execFileSync('powershell.exe',['-NoProfile','-Command',`(Get-CimInstance Win32_Process -Filter "ParentProcessId=${p.pid} and Name='prova_pc.exe'").ProcessId`],{encoding:'utf8'}).trim().split(/\s+/).map(Number);return{p,c,proj:kids[0]}};
module.exports={ps,wait,now,start,connect,alive,D};
if(require.main===module)(async()=>{const R={};
 const before=JSON.parse(ps('-Do','info','-IdList','0')).foreground;
 let {p,c,proj}=await start(['--report='+D+'/b.json']);R.projector_hello=c.state.clients.find(x=>x.form==='projector');
 const info=JSON.parse(ps('-Do','info','-IdList',`${p.pid}:${proj}`));R.windows=info.windows;R.memory=info.memory.map(m=>({...m,who:m.pid===proj?'proiettore':'regia'}));R.projector_took_focus=info.foreground===proj;
 const send=(action,rev)=>c.ws.send(JSON.stringify({type:'command',id:1,action,rev}));
 const lat=[],recv=[];for(let i=0;i<80;i++){const want=c.state.rev+1,t=now();send(i%2?'prev':'next',c.state.rev);for(let k=0;k<200&&!c.acks.some(a=>a.rev===want);k++)await wait(2);const a=c.acks.find(a=>a.rev===want);if(a){lat.push((a.drawn-t)/1000);recv.push((a.received-t)/1000)}await wait(60)}
 const st=x=>{x.sort((a,b)=>a-b);return{n:x.length,mediana:+x[x.length>>1].toFixed(1),p95:+x[Math.floor(x.length*.95)].toFixed(1),max:+x.at(-1).toFixed(1)}};R.latency_to_projector_ms={ricevuto:st(recv),disegnato:st(lat)};
 c.results.length=0;const old=c.state.rev;send('next',old);send('next',old);await wait(300);R.double_next=c.results.map(r=>r.ok?'ok':r.error);
 while(c.state.index<3){send('next',c.state.rev);await wait(150)}await wait(400);
 const m=R.windows.find(w=>w.pid===proj).rect;R.pattern_wrong_pixels=ps('-Do','pattern','-X',''+m[0],'-Y',''+m[1],'-W',''+m[2],'-H',''+m[3]);
 send('first');await wait(500);ps('-Do','shot','-X',''+m[0],'-Y',''+m[1],'-W',''+m[2],'-H',''+m[3],'-Out',D+'/slide.png');
 await wait(2000);
 // crash simulato della regia
 let t=Date.now();process.kill(p.pid,'SIGKILL');while(alive(proj)&&Date.now()-t<5000)await wait(5);R.regia_uccisa={proiettore_chiuso:!alive(proj),ms:Date.now()-t};
 // chiusura normale, e proiettore che muore da solo
 ({p,c,proj}=await start());process.kill(proj,'SIGKILL');await wait(700);R.proiettore_ucciso={regia_viva:alive(p.pid),client_rimasti:c.state.clients.map(x=>x.form)};
 try{c.ws.close()}catch{};execFileSync('powershell.exe',['-NoProfile','-Command',`[void](Get-Process -Id ${p.pid}).CloseMainWindow()`]);await wait(1500);R.regia_chiusa_dopo=!alive(p.pid);
 ({p,c,proj}=await start());t=Date.now();execFileSync('powershell.exe',['-NoProfile','-Command',`[void](Get-Process -Id ${p.pid}).CloseMainWindow()`]);const t1=Date.now();while(alive(proj)&&Date.now()-t1<5000)await wait(5);R.chiusura_normale={proiettore_chiuso:!alive(proj),regia_chiusa:!alive(p.pid),ms_dopo_il_comando:Date.now()-t1};
 console.log(JSON.stringify(R,null,1));console.log('--- B');console.log(fs.readFileSync(D+'/b.json','utf8'));process.exit(0)})().catch(e=>{console.error(e);try{execFileSync('taskkill',['/F','/IM','prova_pc.exe'])}catch{};process.exit(1)});
