param([string]$Do, [string]$IdList, [string]$Out, [int]$X, [int]$Y, [int]$W, [int]$H)
$Ids = $IdList -split ':' | ForEach-Object { [int]$_ }
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing @"
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Drawing; using System.Drawing.Imaging;
public class N { public struct R{public int L,T,Rt,B;} public delegate bool E(IntPtr h, IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(E e, IntPtr l);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
[DllImport("user32.dll",CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
[DllImport("shcore.dll")] public static extern int SetProcessDpiAwareness(int v);
public static List<string> Wins(uint[] ids){ var o=new List<string>(); EnumWindows((h,l)=>{uint p; GetWindowThreadProcessId(h,out p); if(Array.IndexOf(ids,p)>=0){var s=new StringBuilder(200); GetWindowText(h,s,200); if(s.ToString().StartsWith("DefPresenter")){R r; GetWindowRect(h,out r); int x=GetWindowLong(h,-20);
o.Add("{\"pid\":"+p+",\"title\":\""+s+"\",\"visible\":"+(IsWindowVisible(h)?"true":"false")+",\"rect\":["+r.L+","+r.T+","+(r.Rt-r.L)+","+(r.B-r.T)+"],\"topmost\":"+((x&8)!=0?"true":"false")+",\"noactivate\":"+((x&0x08000000)!=0?"true":"false")+",\"toolwindow\":"+((x&0x80)!=0?"true":"false")+",\"dpi\":"+GetDpiForWindow(h)+"}");}} return true;},IntPtr.Zero); return o; }
public static string Pattern(Bitmap b){ var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb); byte[] a=new byte[d.Stride*b.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); b.UnlockBits(d); long bad=0; for(int y=0;y<b.Height;y++) for(int x=0;x<b.Width;x++){ int v=a[y*d.Stride+x*4+1]; if(v!=((x%2==0)?255:0)) bad++; } return bad+" di "+((long)b.Width*b.Height); } }
"@
[void][N]::SetProcessDpiAwareness(2)
if ($Do -eq 'info') {
  $f = [uint32]0; [void][N]::GetWindowThreadProcessId([N]::GetForegroundWindow(), [ref]$f)
  $mem = $Ids | ForEach-Object { $p = Get-Process -Id $_ -ErrorAction SilentlyContinue; if ($p) { '{"pid":' + $_ + ',"working_mb":' + [math]::Round($p.WorkingSet64/1MB) + ',"private_mb":' + [math]::Round($p.PrivateMemorySize64/1MB) + '}' } }
  '{"foreground":' + $f + ',"windows":[' + ([N]::Wins([uint32[]]$Ids) -join ',') + '],"memory":[' + ($mem -join ',') + ']}'
} else {
  $b = New-Object Drawing.Bitmap $W, $H; $g = [Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($X, $Y, 0, 0, $b.Size); $g.Dispose()
  if ($Do -eq 'pattern') { [N]::Pattern($b) }
  if ($Out) { $b.Save($Out) }; $b.Dispose()
}
