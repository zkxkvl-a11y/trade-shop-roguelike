#!/usr/bin/env python3
"""Prepare single-thread Godot Web for Pages; split WASM without changing its bytes."""
import hashlib,json,os,pathlib,re,subprocess,sys
root=pathlib.Path(sys.argv[1]); version=json.loads(pathlib.Path('data/balance.json').read_text())['version']
commit=os.environ.get('CF_PAGES_COMMIT_SHA') or os.environ.get('GITHUB_SHA') or subprocess.check_output(['git','rev-parse','HEAD'],text=True).strip()
prefix='game-'+commit[:12]
html=(root/'index.html').read_text()
for old in list(root.glob('index.*')):
 if old.name=='index.html':continue
 new_name=prefix+old.name[len('index'):]
 old.rename(root/new_name)
 html=html.replace(old.name,new_name)
html=html.replace('"executable":"index"','"executable":"'+prefix+'"').replace('<html lang="en">','<html lang="ko">')
html=html.replace('width=device-width, user-scalable=no, initial-scale=1.0','width=device-width, initial-scale=1.0, viewport-fit=cover')
html=html.replace('"ensureCrossOriginIsolationHeaders":true','"ensureCrossOriginIsolationHeaders":false')
html=re.sub(r'<img id="status-splash"[^>]+>', '<div id="shop-loading"><small>작은 가게, 커다란 한몫</small><h1>한몫상점</h1><p>가게를 준비하고 있어요.</p></div>',html)
html=re.sub(r'<link[^>]+(?:icon|apple-touch-icon)[^>]+>','',html)
html=html.replace('Your browser does not support the canvas tag.','이 브라우저에서 게임 화면을 열 수 없어요.').replace('Your browser does not support JavaScript.','게임을 시작하려면 JavaScript를 켜 주세요.')
css='''<style>
html,body{width:100%;height:100%;background:#14291f;font-family:system-ui,sans-serif}
#canvas{width:calc(100vw - env(safe-area-inset-left) - env(safe-area-inset-right))!important;height:calc(100dvh - env(safe-area-inset-top) - env(safe-area-inset-bottom))!important;margin:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);touch-action:none;overscroll-behavior:none}
#status{background:radial-gradient(ellipse at 50% 40%,#345440,#14291f);color:#f7edcf}
#shop-loading{text-align:center}#shop-loading small{letter-spacing:.15em;color:#edc77b}#shop-loading h1{font-size:clamp(44px,12vw,76px);margin:12px}#shop-loading p{font-size:16px;color:#c6c6a4}
#status-progress{accent-color:#edc77b;border:0;height:8px;border-radius:8px;bottom:20%}
</style>'''
html=html.replace('</head>',css+'</head>')
html=html.replace('Error\\nThe following features required to run Godot projects on the Web are missing:\\n','게임 실행에 필요한 브라우저 기능이 없어요.\\nWebGL2를 지원하고 그래픽 가속을 사용할 수 있는 브라우저에서 열어 주세요.\\n')
html=html.replace('WebGL2 - Check web browser configuration and hardware support','WebGL2 그래픽 기능을 사용할 수 없어요. 브라우저 설정과 지원 여부를 확인해 주세요.')
html=html.replace("missing.join('\\n')", "missing.map(feature=>feature.startsWith('WebGL2')?'WebGL2 그래픽 기능을 사용할 수 없어요.':feature).join('\\n')")
wasm=root/(prefix+'.wasm'); original=wasm.read_bytes(); parts=[]
for i,start in enumerate(range(0,len(original),20*1024*1024)):
 name=prefix+'.wasm.part%03d'%i; (root/name).write_bytes(original[start:start+20*1024*1024]);parts.append(name)
assert b''.join((root/p).read_bytes() for p in parts)==original
wasm.unlink()
loader='''<script>
(()=>{const originalFetch=window.fetch.bind(window);const wasmName=__WASM__;const parts=__PARTS__;
window.fetch=async function(input,init){const url=new URL(typeof input==='string'?input:input instanceof URL?input.href:input.url,location.href);
if(url.pathname.endsWith('/'+wasmName)){
 const buffers=await Promise.all(parts.map(async name=>{const response=await originalFetch(new URL(name,url),init);if(!response.ok)throw Error('게임 파일을 불러오지 못했어요: '+response.status);return response.arrayBuffer()}));
 const data=new Blob(buffers,{type:'application/wasm'});return new Response(data,{status:200,headers:{'Content-Type':'application/wasm','Content-Length':String(data.size)}});
}return originalFetch(input,init)};
document.addEventListener('contextmenu',event=>{if(event.target.id==='canvas')event.preventDefault()});
window.HANMOK_VERSION=__VERSION__;
})();</script>'''.replace('__WASM__',json.dumps(prefix+'.wasm')).replace('__PARTS__',json.dumps(parts)).replace('__VERSION__',json.dumps(version))
html=html.replace('<script src=',loader+'\n<script src=',1)
(root/'index.html').write_text(html)
(root/'_headers').write_text('''/*
  X-Content-Type-Options: nosniff
  Referrer-Policy: strict-origin-when-cross-origin
  Cache-Control: no-cache
/game-*
  Cache-Control: public, max-age=31536000, immutable
''')
info={'version':version,'commit':commit,'engine':'4.7.2','threaded':False,'wasm_bytes':len(original),'wasm_sha256':hashlib.sha256(original).hexdigest(),'wasm_parts':parts}
info['files']={p.name:{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in root.iterdir() if p.is_file() and p.name not in ['version.json','_headers']}
(root/'version.json').write_text(json.dumps(info,indent=2)+'\n')
for path in root.iterdir():
 if path.is_file() and path.stat().st_size>25*1024*1024:raise SystemExit('Pages file exceeds 25 MiB: '+path.name)
assert prefix+'.js' in html and '"executable":"'+prefix+'"' in html
print('WEB_PACKAGE_PASS:',version,commit[:12],len(info['files']),'files; WASM byte reconstruction verified')
