param([int]$ProjPid, [switch]$Dry)
Add-Type @"
using System; using System.Text; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Diagnostics;
public class D { public struct R{public int L,T,Rt,B;} public delegate bool E(IntPtr h, IntPtr l);
[DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint f, out uint p, out uint m);
[DllImport("user32.dll")] static extern int QueryDisplayConfig(uint f, ref uint p, byte[] pa, ref uint m, byte[] ma, IntPtr t);
[DllImport("user32.dll")] static extern int SetDisplayConfig(uint p, byte[] pa, uint m, byte[] ma, uint f);
[DllImport("user32.dll")] static extern bool EnumWindows(E e, IntPtr l);
[DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
[DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
[DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
[DllImport("shcore.dll")] static extern int SetProcessDpiAwareness(int v);
[DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
static uint np,nm; static byte[] P,M;
public static string Prepare(){ SetProcessDpiAwareness(2); int r=GetDisplayConfigBufferSizes(2,out np,out nm); P=new byte[np*72]; M=new byte[nm*64]; r=QueryDisplayConfig(2,ref np,P,ref nm,M,IntPtr.Zero); var s=new StringBuilder("query="+r+" percorsi="+np); for(int i=0;i<np;i++){int k=(int)BitConverter.ToUInt32(P,i*72+12); s.Append(" ["+BitConverter.ToInt32(M,k*64+28)+","+BitConverter.ToInt32(M,k*64+32)+" "+BitConverter.ToUInt32(M,k*64+16)+"x"+BitConverter.ToUInt32(M,k*64+20)+"]");} return s.ToString(); }
static int Off(){ var p=(byte[])P.Clone(); var bad=BitConverter.GetBytes(0xffffffffu); int hit=0; for(int i=0;i<np;i++){int k=(int)BitConverter.ToUInt32(P,i*72+12); if(BitConverter.ToInt32(M,k*64+28)!=0||BitConverter.ToInt32(M,k*64+32)!=0){ hit++; Array.Copy(BitConverter.GetBytes(0u),0,p,i*72+68,4); Array.Copy(bad,0,p,i*72+12,4); Array.Copy(bad,0,p,i*72+32,4);} } if(hit!=1) return -99; return SetDisplayConfig(np,p,nm,M,0x80|0x20|0x400); }
static int On(){ int r=SetDisplayConfig(np,P,nm,M,0x80|0x20|0x400); if(r!=0) r=SetDisplayConfig(0,null,0,null,0x80|0x0F); return r; }
public static List<string> Run(uint pid,int downMs){ var log=new List<string>(); var sw=Stopwatch.StartNew(); IntPtr w=IntPtr.Zero; EnumWindows((h,l)=>{uint q; GetWindowThreadProcessId(h,out q); var s=new StringBuilder(100); GetWindowText(h,s,100); if(q==pid&&s.ToString()=="DefPresenter proiettore") w=h; return true;},IntPtr.Zero);
 bool stop=false; long over=0; var th=new Thread(()=>{ string last=""; long prev=sw.ElapsedMilliseconds; while(!stop){ R r; GetWindowRect(w,out r); bool v=IsWindowVisible(w); long t=sw.ElapsedMilliseconds; if(v&&r.Rt>0) over+=t-prev; prev=t; string n=(v?"visibile":"nascosta")+" "+r.L+","+r.T+" "+(r.Rt-r.L)+"x"+(r.B-r.T); if(n!=last){ lock(log) log.Add(t+" ms: finestra "+n); last=n;} Thread.Sleep(2);} }); th.Start();
 try { Thread.Sleep(500); lock(log) log.Add(sw.ElapsedMilliseconds+" ms: spengo il monitor"); int r=Off(); lock(log) log.Add(sw.ElapsedMilliseconds+" ms: esito "+r+", monitor attivi "+GetSystemMetrics(80)); Thread.Sleep(downMs); }
 finally { lock(log) log.Add(sw.ElapsedMilliseconds+" ms: riaccendo"); int r=On(); lock(log) log.Add(sw.ElapsedMilliseconds+" ms: esito "+r+", monitor attivi "+GetSystemMetrics(80)); }
 Thread.Sleep(4000); stop=true; th.Join(); log.Add("tempo totale sopra il monitor principale: "+over+" ms"); return log; } }
"@
[D]::Prepare(); if (-not $Dry) { [D]::Run([uint32]$ProjPid, 6000); [D]::Prepare() }
