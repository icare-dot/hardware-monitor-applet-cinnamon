#!/bin/sh
set -eu
uuid=hardware-monitor@local
dir="$HOME/.local/share/cinnamon/applets/$uuid"
if [ "${1:-}" = --uninstall ]; then
  printf '%s\n' 'Remove Hardware Monitor from your panel using Cinnamon Applets first.'
  rm -rf -- "$dir"
  exit 0
fi
mkdir -p "$dir"
cat > "$dir/metadata.json" <<'JSON'
{"uuid":"hardware-monitor@local","name":"Hardware Monitor","description":"Live CPU, RAM, temperature, network and disk statistics","version":"1.1","max-instances":1}
JSON
cat > "$dir/applet.js" <<'JS'
const Applet = imports.ui.applet;
const GLib = imports.gi.GLib;
const Gio = imports.gi.Gio;
const Mainloop = imports.mainloop;
const ByteArray = imports.byteArray;
function read(p) { try { let [ok,b]=GLib.file_get_contents(p); return ok?ByteArray.toString(b).trim():''; } catch(e){return '';} }
function dirs(p) { let a=[]; try {let e=Gio.File.new_for_path(p).enumerate_children('standard::name',0,null),i; while((i=e.next_file(null))) a.push(i.get_name()); e.close(null);}catch(e){} return a; }
function speed(n){return n>=1048576?(n/1048576).toFixed(1)+' MB/s':(n/1024).toFixed(0)+' KB/s';}
class Monitor extends Applet.TextApplet {
 constructor(o,h,id){super(o,h,id);this.prev=null;this.net=null;this.tick=0;this.disk='—';this.temp='—';this.alive=true;this.set_applet_label('Hardware monitor…');this.update();this.timer=Mainloop.timeout_add_seconds(2,()=>{this.update();return true;});}
 update(){try{
 let c=read('/proc/stat').split('\n')[0].trim().split(/\s+/).slice(1,9).map(Number), total=c.reduce((a,b)=>a+b,0),idle=c[3]+c[4],cpu='—';
 if(this.prev&&total>this.prev[0])cpu=Math.round(100*(1-(idle-this.prev[1])/(total-this.prev[0])))+'%';this.prev=[total,idle];
 let m=read('/proc/meminfo'),t=Number((m.match(/^MemTotal:\s+(\d+)/m)||[])[1]),a=Number((m.match(/^MemAvailable:\s+(\d+)/m)||[])[1]),ram=t?Math.round(100*(1-a/t))+'%':'—';
 let rx=0,tx=0;for(let l of read('/proc/net/dev').split('\n').slice(2)){let p=l.split(':');if(p.length!==2||p[0].trim()==='lo')continue;let v=p[1].trim().split(/\s+/).map(Number);rx+=v[0];tx+=v[8];}let now=GLib.get_monotonic_time()/1e6,net='—';if(this.net&&now>this.net[2]){let dt=now-this.net[2];net='↓ '+speed(Math.max(0,rx-this.net[0])/dt)+' ↑ '+speed(Math.max(0,tx-this.net[1])/dt);}this.net=[rx,tx,now];
 if(this.tick++%3===0){let temps=[];for(let d of dirs('/sys/class/hwmon')){let p='/sys/class/hwmon/'+d+'/',name=read(p+'name');if(!/^(coretemp|k10temp|zenpower|cpu_thermal|soc_thermal)$/.test(name))continue;for(let f of dirs(p)){if(/^temp\d+_input$/.test(f)){let s=read(p+f),v=Number(s);if(s&&v>0&&v<150000)temps.push(v/1000);}}}this.temp=temps.length?Math.round(Math.max(...temps))+'°C':'—';
 try{let info=Gio.File.new_for_path('/').query_filesystem_info('filesystem::size,filesystem::free',null),size=info.get_attribute_uint64('filesystem::size'),free=info.get_attribute_uint64('filesystem::free');this.disk=size?Math.round(100*(1-free/size))+'%':'—';}catch(e){}}
 const markup = '<span foreground="#64B5F6">CPU '+cpu+'</span>  <span foreground="#81C784">RAM '+ram+'</span>  <span foreground="#64B5F6">TEMP '+this.temp+'</span>  <span foreground="#CE93D8">'+net+'</span>  <span foreground="#FFFFFF">DISK '+this.disk+'</span>';
 this._applet_label.clutter_text.set_markup(markup);this.set_applet_tooltip('CPU utilization | RAM used | hottest detected CPU sensor | combined non-loopback network traffic | root filesystem used. — = unavailable or sampling.');
 }catch(e){global.logError(e);}}
 on_applet_removed_from_panel(){this.alive=false;if(this.timer){Mainloop.source_remove(this.timer);this.timer=0;}}
}
function main(metadata,orientation,panel_height,instance_id){return new Monitor(orientation,panel_height,instance_id);}
JS
printf '%s\n' 'Installed Hardware Monitor.' 'Right-click your Cinnamon panel > Applets > Hardware Monitor > + to enable.' 'If not listed, log out and back in.'

