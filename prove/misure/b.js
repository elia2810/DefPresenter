const {ps,wait,start,alive,D}=require('./a.js');const {execFile,execFileSync,spawn}=require('child_process'),fs=require('fs');
(async()=>{const {p,c,proj}=await start();const send=(a)=>c.ws.send(JSON.stringify({type:'command',id:1,action:a,rev:c.state.rev}));
 send('next');await wait(400);console.log('scala dichiarata dopo il primo disegno:',c.acks.at(-1).dpr);
 const mem=()=>JSON.parse(ps('-Do','info','-IdList',`${p.pid}:${proj}`));
 const run=new Promise(r=>execFile('powershell.exe',['-NoProfile','-ExecutionPolicy','Bypass','-File',D+'/stacca.ps1','-ProjPid',''+proj],{encoding:'utf8'},(e,o,er)=>r(o+(er||''))));
 // mentre il monitor è spento la regia continua a comandare
 let off=false;for(let i=0;i<60&&!off;i++){await wait(200);off=!mem().windows.find(w=>w.pid===proj)?.visible}
 const n=c.acks.length;send('next');await wait(500);console.log('durante lo scollegamento: finestra nascosta',off,'| indice',c.state.index,'| il proiettore ha risposto',c.acks.length>n,'| processi vivi',alive(p.pid),alive(proj));
 console.log(await run);
 const after=mem();const w=after.windows.find(w=>w.pid===proj);console.log('dopo:',JSON.stringify(w),'focus al proiettore',after.foreground===proj,'scala',c.acks.at(-1).dpr);
 ps('-Do','shot','-X','-1920','-Y','584','-W','1920','-H','1080','-Out',D+'/dopo.png');send('next');await wait(500);console.log('nitidezza dopo il ricollegamento, pixel sbagliati:',ps('-Do','pattern','-X','-1920','-Y','584','-W','1920','-H','1080'));
 // proiettore sul monitor al 150%
 const b=JSON.parse(fs.readFileSync(D+'/b.json')).monitors.find(m=>m.primary);const exe=execFileSync('powershell.exe',['-NoProfile','-Command',`(Get-Process -Id ${p.pid}).Path`],{encoding:'utf8'}).trim();
 const q=spawn(exe,['--projector','--monitor='+b.id,'--port=47470'],{stdio:'ignore'});await wait(2200);const r=ps('-Do','pattern','-X','0','-Y','0','-W','3840','-H','2160');const i2=JSON.parse(ps('-Do','info','-IdList',''+q.pid));q.kill();
 console.log('proiettore sul 150%:',JSON.stringify(i2.windows[0]),'pixel sbagliati',r,'scala',c.acks.at(-1).dpr);
 execFileSync('powershell.exe',['-NoProfile','-Command',`[void](Get-Process -Id ${p.pid}).CloseMainWindow()`]);await wait(800);console.log('chiusi tutti:',!alive(p.pid)&&!alive(proj));process.exit(0)})().catch(e=>{console.error(e);try{execFileSync('taskkill',['/F','/IM','prova_pc.exe'])}catch{};process.exit(1)});
