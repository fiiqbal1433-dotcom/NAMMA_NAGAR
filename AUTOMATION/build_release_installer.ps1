param([Parameter(Mandatory=$true)][string]$Zip, [Parameter(Mandatory=$true)][string]$OutputExe)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if (!(Test-Path -LiteralPath $Zip -PathType Leaf)) { throw "Final V2 ZIP not found: $Zip" }
$Zip = (Resolve-Path -LiteralPath $Zip).Path
$out = [IO.Path]::GetFullPath($OutputExe)
$cpu = @(Get-CimInstance Win32_Processor)
if (-not $cpu.Count -or @($cpu | Where-Object Manufacturer -ne "GenuineIntel").Count -gt 0 -or -not [Environment]::Is64BitOperatingSystem) { throw "Build on Intel-powered Windows x64." }
if (-not (Test-Path -LiteralPath (Split-Path -Parent $out) -PathType Container)) { throw "Output directory must exist." }
if (Test-Path -LiteralPath $out) { throw "Setup.exe already exists. Rename it before rebuilding." }
$work = Join-Path $env:TEMP ('NAMMA_Setup_' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($Zip)
    try {
        $names = @($archive.Entries | ForEach-Object { $_.FullName.Replace('\','/') })
        foreach ($required in @('GAME/NAMMA_NAGAR.exe','GAME/NAMMA_NAGAR.pck','GAME/tools/chapter_basin_ai.py','runtime/python.exe','AI/flood_service.py','PLAY-NAMMA-NAGAR.cmd')) {
            if ($names -notcontains "Package/$required") { throw "ZIP missing Package/$required" }
        }
    } finally { $archive.Dispose() }
    Write-Host 'Downloading official Microsoft C++ runtime for clean PCs...'
    $redist = Join-Path $work 'vc_redist.x64.exe'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri 'https://aka.ms/vc14/vc_redist.x64.exe' -OutFile $redist
    $sig = Get-AuthenticodeSignature -FilePath $redist
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Microsoft Corporation') { throw 'Microsoft redistributable signature verification failed.' }
    $source = @'
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Windows.Forms;
using System.ComponentModel;
using System.Diagnostics;
using System.Reflection;
using System.Runtime.InteropServices;
using Microsoft.Win32;
[assembly: AssemblyTitle("NAMMA NAGAR Setup")]
[assembly: AssemblyProduct("NAMMA NAGAR - The City Needs You")]
[assembly: AssemblyCompany("Team BAD COMPANY")]
[assembly: AssemblyVersion("2.0.0.0")]

sealed class PayloadStream : Stream {
    readonly Stream file; readonly long start, length; long pos;
    public PayloadStream(Stream file, long start, long length) { this.file=file; this.start=start; this.length=length; }
    public override bool CanRead { get { return true; } }
    public override bool CanSeek { get { return true; } }
    public override bool CanWrite { get { return false; } }
    public override long Length { get { return length; } }
    public override long Position { get { return pos; } set { Seek(value, SeekOrigin.Begin); } }
    public override int Read(byte[] b, int off, int count) {
        if (pos >= length) return 0;
        file.Position=start+pos;
        int n=file.Read(b, off, (int)Math.Min(count,length-pos)); pos+=n; return n;
    }
    public override long Seek(long offset, SeekOrigin origin) {
        long p=(origin==SeekOrigin.Begin?0:origin==SeekOrigin.Current?pos:length)+offset;
        if(p<0) throw new IOException("Invalid archive offset"); pos=p; return pos;
    }
    public override void Flush() {}
    public override void SetLength(long n) { throw new NotSupportedException(); }
    public override void Write(byte[] b,int o,int n) { throw new NotSupportedException(); }
}
sealed class Setup : Form {
    readonly string target=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Programs","NAMMA NAGAR V2");
    readonly Label heading=new Label(), body=new Label();
    readonly Button next=new Button(), cancel=new Button();
    readonly ProgressBar progress=new ProgressBar();
    readonly CheckBox launch=new CheckBox();
    readonly BackgroundWorker worker=new BackgroundWorker();
    int page=0; bool busy=false, restart=false;
    [STAThread] static void Main() {
        Application.EnableVisualStyles(); Application.SetCompatibleTextRenderingDefault(false);
        if (!Environment.Is64BitOperatingSystem || Environment.OSVersion.Version.Major < 6) { MessageBox.Show("This game requires a compatible Windows 10/11 64-bit PC."); return; }
        Application.Run(new Setup());
    }
    Setup() {
        Text="NAMMA NAGAR Setup"; ClientSize=new Size(620,350); FormBorderStyle=FormBorderStyle.FixedDialog;
        MaximizeBox=false; StartPosition=FormStartPosition.CenterScreen; BackColor=Color.White; Font=new Font("Segoe UI",10);
        var banner=new Panel { BackColor=Color.FromArgb(19,38,51), Bounds=new Rectangle(0,0,620,82) };
        banner.Controls.Add(new Label { Text="NAMMA NAGAR", ForeColor=Color.White, Font=new Font("Segoe UI",22,FontStyle.Bold), Bounds=new Rectangle(22,12,570,40) });
        banner.Controls.Add(new Label { Text="THE CITY NEEDS YOU  |  TEAM BAD COMPANY", ForeColor=Color.FromArgb(159,216,204), Bounds=new Rectangle(25,51,570,25) });
        Controls.Add(banner);
        heading.Font=new Font("Segoe UI",16,FontStyle.Bold); heading.Bounds=new Rectangle(24,100,572,37);
        body.Bounds=new Rectangle(25,145,570,112);
        progress.Bounds=new Rectangle(25,265,570,20); progress.Visible=false;
        launch.Bounds=new Rectangle(25,260,570,28); launch.Text="Launch NAMMA NAGAR"; launch.Checked=true; launch.Visible=false;
        next.Bounds=new Rectangle(390,303,100,32); cancel.Bounds=new Rectangle(500,303,100,32); cancel.Text="Cancel";
        Controls.AddRange(new Control[]{heading,body,progress,launch,next,cancel}); AcceptButton=next; CancelButton=cancel;
        next.Click+=delegate { Advance(); }; cancel.Click+=delegate { if(!busy) Close(); };
        FormClosing+=delegate(object sender, FormClosingEventArgs e) { if(busy) e.Cancel=true; };
        worker.WorkerReportsProgress=true; worker.DoWork+=delegate { Install(); };
        worker.ProgressChanged+=delegate(object sender,ProgressChangedEventArgs e) { progress.Value=e.ProgressPercentage; body.Text=(string)e.UserState; };
        worker.RunWorkerCompleted+=delegate(object sender,RunWorkerCompletedEventArgs e) {
            busy=false; next.Enabled=true; cancel.Enabled=true;
            if(e.Error!=null) { page=1; ShowPage(); MessageBox.Show(this,e.Error.Message,"Installation failed",MessageBoxButtons.OK,MessageBoxIcon.Error); }
            else { page=3; ShowPage(); }
        };
        ShowPage();
    }
    void ShowPage() {
        progress.Visible=page==2; launch.Visible=page==3; cancel.Visible=page!=3;
        if(page==0) { heading.Text="Welcome to NAMMA NAGAR"; body.Text="Chapter 1 - Before the Next Rain\r\n\r\nSetup installs the complete Windows game, AI runtime and a desktop shortcut. Graphics are selected on first launch."; next.Text="Next >"; }
        if(page==1) { heading.Text="Ready to install"; body.Text="Installation location:\r\n"+target+"\r\n\r\nA desktop shortcut will be created. Click Install to continue."; next.Text="Install"; }
        if(page==2) { heading.Text="Installing NAMMA NAGAR"; body.Text="Preparing game files..."; next.Enabled=false; cancel.Enabled=false; progress.Value=0; }
        if(page==3) { heading.Text="Installation complete"; body.Text=restart?"The game is installed. Windows needs a restart to finish the Microsoft runtime installation.":"The game is ready. Start it from your desktop shortcut or select Finish to play now."; launch.Enabled=!restart; launch.Checked=!restart; next.Text="Finish"; }
    }
    void Advance() {
        if(page==0) { page=1; ShowPage(); }
        else if(page==1) { if(Directory.Exists(target)) { MessageBox.Show(this,"The installation folder already exists. Rename or remove that folder before reinstalling. Your original files will not be overwritten."); return; } page=2; busy=true; ShowPage(); worker.RunWorkerAsync(); }
        else if(page==3) { if(launch.Checked) try { Process.Start(new ProcessStartInfo(Path.Combine(target,"GAME","NAMMA_NAGAR.exe")) { WorkingDirectory=Path.Combine(target,"GAME"), UseShellExecute=true }); } catch(Exception ex) { MessageBox.Show(ex.Message); return; } Close(); }
    }
    void Report(int percent,string message) { worker.ReportProgress(Math.Max(0,Math.Min(100,percent)),message); }
    void Install() {
        string stage=target+".installing-"+Guid.NewGuid().ToString("N"); string vc=null;
        try {
            using(var file=File.OpenRead(Application.ExecutablePath)) {
                if(file.Length<24) throw new IOException("Invalid setup file.");
                file.Position=file.Length-24;
                var reader=new BinaryReader(file); long zipLength=reader.ReadInt64(); long vcLength=reader.ReadInt64();
                if(System.Text.Encoding.ASCII.GetString(reader.ReadBytes(8))!="NNSETUP2" || zipLength<=0 || vcLength<=0 || vcLength>file.Length-24 || zipLength>file.Length-24-vcLength) throw new IOException("Setup download is incomplete or corrupt.");
                long zipStart=file.Length-24-vcLength-zipLength;
                Directory.CreateDirectory(stage);
                using(var zip=new ZipArchive(new PayloadStream(file,zipStart,zipLength),ZipArchiveMode.Read,false)) {
                    long total=0, done=0; foreach(var entry in zip.Entries) total=checked(total+entry.Length);
                    var drive=new DriveInfo(Path.GetPathRoot(stage)); if(drive.AvailableFreeSpace<total+128L*1024*1024) throw new IOException("Not enough free disk space to install the game.");
                    string root=Path.GetFullPath(stage)+Path.DirectorySeparatorChar;
                    byte[] buffer=new byte[1024*1024]; int last=-1;
                    foreach(var entry in zip.Entries) {
                        string name=entry.FullName.Replace('\\','/');
                        if(name=="Package" || name=="Package/") continue;
                        if(!name.StartsWith("Package/",StringComparison.OrdinalIgnoreCase)) throw new IOException("Unexpected archive layout.");
                        string relative=name.Substring(8);
                        if(relative.Contains(":") || relative.StartsWith("/")) throw new IOException("Unsafe archive path.");
                        string dest=Path.GetFullPath(Path.Combine(stage,relative.Replace('/',Path.DirectorySeparatorChar)));
                        if(!dest.StartsWith(root,StringComparison.OrdinalIgnoreCase)) throw new IOException("Unsafe archive path.");
                        if(name.EndsWith("/")) { Directory.CreateDirectory(dest); continue; }
                        Directory.CreateDirectory(Path.GetDirectoryName(dest));
                        using(var input=entry.Open()) using(var output=new FileStream(dest,FileMode.CreateNew,FileAccess.Write)) {
                            int n; while((n=input.Read(buffer,0,buffer.Length))>0) { output.Write(buffer,0,n); done+=n; int p=(int)(90.0*done/Math.Max(1,total)); if(p!=last) { last=p; Report(p,"Extracting game files... "+p+"%"); } }
                        }
                    }
                }
                foreach(string needed in new[]{@"GAME\NAMMA_NAGAR.exe",@"GAME\NAMMA_NAGAR.pck",@"runtime\python.exe",@"AI\flood_service.py",@"GAME\tools\chapter_basin_ai.py"}) if(!File.Exists(Path.Combine(stage,needed))) throw new IOException("Missing game file: "+needed);
                Report(92,"Checking Microsoft Visual C++ runtime...");
                vc=Path.Combine(Path.GetTempPath(),"NAMMA_VC_"+Guid.NewGuid().ToString("N")+".exe");
                using(var input=new PayloadStream(file,zipStart+zipLength,vcLength)) using(var output=File.Create(vc)) input.CopyTo(output);
            }
            var v=FileVersionInfo.GetVersionInfo(vc); Version required=new Version(v.FileMajorPart,v.FileMinorPart,v.FileBuildPart,v.FilePrivatePart);
            bool ready=false;
            using(var lm=RegistryKey.OpenBaseKey(RegistryHive.LocalMachine,RegistryView.Registry64)) using(var k=lm.OpenSubKey(@"SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64")) {
                Version installed; if(k!=null && Convert.ToInt32(k.GetValue("Installed",0))==1 && Version.TryParse(Convert.ToString(k.GetValue("Version","")).TrimStart('v','V'),out installed)) ready=installed>=required;
            }
            if(!ready) {
                Report(95,"Installing Microsoft runtime. Approve Windows permission if requested.");
                using(var p=Process.Start(new ProcessStartInfo(vc,"/install /passive /norestart") { UseShellExecute=true,Verb="runas" })) {
                    p.WaitForExit(); int code=p.ExitCode; if(code!=0 && code!=1638 && code!=3010 && code!=1641) throw new IOException("Microsoft runtime setup failed ("+code+")."); restart=code==3010 || code==1641;
                }
            }
            Directory.Move(stage,target);
            Report(98,"Creating desktop shortcut...");
            MakeShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),"NAMMA NAGAR.lnk"));
            Report(100,"Installation complete.");
        } finally { if(Directory.Exists(stage)) Directory.Delete(stage,true); if(vc!=null && File.Exists(vc)) try { File.Delete(vc); } catch {} }
    }
    void MakeShortcut(string path) {
        object shell=null, link=null;
        try {
            shell=Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
            link=shell.GetType().InvokeMember("CreateShortcut",BindingFlags.InvokeMethod,null,shell,new object[]{path});
            Type t=link.GetType(); string exe=Path.Combine(target,"GAME","NAMMA_NAGAR.exe");
            t.InvokeMember("TargetPath",BindingFlags.SetProperty,null,link,new object[]{exe});
            t.InvokeMember("WorkingDirectory",BindingFlags.SetProperty,null,link,new object[]{Path.Combine(target,"GAME")});
            t.InvokeMember("Description",BindingFlags.SetProperty,null,link,new object[]{"NAMMA NAGAR - The City Needs You"});
            t.InvokeMember("Save",BindingFlags.InvokeMethod,null,link,null);
        } catch { Report(99,"Game installed. If the desktop shortcut is unavailable, open the game in its installation folder."); }
        finally { if(link!=null && Marshal.IsComObject(link)) Marshal.ReleaseComObject(link); if(shell!=null && Marshal.IsComObject(shell)) Marshal.ReleaseComObject(shell); }
    }
}
'@
    $cs = Join-Path $work 'Setup.cs'
    [IO.File]::WriteAllText($cs,$source,(New-Object System.Text.UTF8Encoding($false)))
    $framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
    $csc = Join-Path $framework 'csc.exe'
    if (!(Test-Path $csc)) { throw 'Built-in Windows .NET Framework C# compiler not found.' }
    $stub = Join-Path $work 'Setup.exe'
    Write-Host 'Building setup wizard with Windows built-in compiler...'
    & $csc /nologo /target:winexe /platform:x64 /optimize+ "/out:$stub" /reference:System.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll /reference:System.IO.Compression.dll $cs
    if ($LASTEXITCODE -ne 0 -or !(Test-Path $stub)) { throw 'Setup wizard compilation failed.' }
    Write-Host 'Embedding the complete game and Microsoft runtime...'
    $tempOut = "$out.partial"
    $output = [IO.File]::Open($tempOut,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write)
    try {
        foreach ($file in @($stub,$Zip,$redist)) {
            $inputFile = [IO.File]::OpenRead($file)
            try { $inputFile.CopyTo($output) } finally { $inputFile.Dispose() }
        }
        $writer = New-Object IO.BinaryWriter($output)
        $writer.Write([long](Get-Item -LiteralPath $Zip).Length)
        $writer.Write([long](Get-Item -LiteralPath $redist).Length)
        $writer.Write([Text.Encoding]::ASCII.GetBytes('NNSETUP2'))
        $writer.Flush()
    } finally { $output.Dispose() }
    Move-Item -LiteralPath $tempOut -Destination $out
    Get-Item -LiteralPath $out | Select-Object FullName,Length
    Get-FileHash -LiteralPath $out -Algorithm SHA256
    Write-Host 'SETUP EXE CREATED - test it on Intel before publishing.' -ForegroundColor Green
} finally {
    if (Test-Path $work) { Remove-Item -LiteralPath $work -Recurse -Force }
}