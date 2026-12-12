import json, sys
HEAD = '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Hopper – %(title)s</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@500;600;700&amp;family=Inter:wght@400;500;600;700&amp;family=JetBrains+Mono:wght@400;500;600&amp;display=swap">
<style>
body{margin:0}
button{font-family:inherit;cursor:pointer}
@keyframes mIn{0%%{transform:translateY(14px);opacity:0}100%%{transform:translateY(0);opacity:1}}
@keyframes mBar{0%%{width:%(barfrom)s}100%%{width:%(barto)s}}
@keyframes mPulse{0%%,100%%{opacity:1}50%%{opacity:.45}}
.m-in{animation:mIn .4s cubic-bezier(.2,.8,.2,1) both}
.m-bar{animation:mBar 5s ease-out both}
.m-pulse{animation:mPulse 1.4s ease-in-out infinite}
.mono{font-family:'JetBrains Mono',monospace}
.disp{font-family:'Space Grotesk',sans-serif;font-weight:700}
.lab{font-family:'JetBrains Mono',monospace;font-size:13px;font-weight:600;letter-spacing:1px;color:#6B6358}
.card{background:#FFFFFF;border:2px solid #16130F;border-radius:16px}
.btn{border:3px solid #16130F;border-radius:16px;font-weight:700;display:flex;align-items:center;justify-content:center}
.pri{background:#FF6B2C;box-shadow:4px 4px 0 #16130F}
.sec{background:#FFFFFF}
.note{font-size:13px;color:#6B6358}
.pill{display:inline-block;padding:3px 9px;border-radius:999px;font-family:'JetBrains Mono',monospace;font-size:11px;font-weight:600}
</style>
</helmet>
<div style="width: 1360px; height: 860px; box-sizing: border-box; background: %(bg)s; font-family: Inter, system-ui, sans-serif; color: #16130F; display: flex; flex-direction: column; border-radius: 12px; overflow: hidden; border: 1px solid #DDD5C6; position: relative">
  <div style="height: 64px; flex-shrink: 0; display: flex; align-items: center; gap: 14px; padding: 0 28px; border-bottom: 2px solid #16130F; background: %(barbg)s">
    <span style="width: 30px; height: 30px; background: #FF6B2C; border: 2px solid #16130F; border-radius: 8px 8px 16px 16px"></span>
    <span class="disp" style="font-size: 24px">Hopper</span>
    <span class="mono" style="font-size: 13px; color: #6B6358; margin-left: 8px">%(where)s</span>
    <span style="flex-grow: 1"></span>
    <sc-for list="{{tabs}}" as="t" hint-placeholder-count="%(n)d">
      <button onClick="{{t.go}}" style="{{t.style}}">{{t.label}}</button>
    </sc-for>
  </div>
'''
TAIL = '''</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":1360,"height":860}}'>
class Component extends DCLogic {
  constructor(props) { super(props); this.state = { step: 0 }; }
  renderVals() {
    const st = this.state;
    const labels = %(labels)s;
    const v = {
      tabs: labels.map((label, i) => ({ label, go: () => this.setState({ step: i }),
        style: 'height:36px;padding:0 13px;border-radius:999px;border:2px solid #16130F;font-size:13px;font-weight:600;' + (st.step === i ? 'background:#16130F;color:#F3EFE6;' : 'background:transparent;color:#16130F;') }))
    };
    labels.forEach((_, i) => { v['t' + i] = st.step === i; v['go' + i] = () => this.setState({ step: i }); });
    return v;
  }
}
</script>
</body>
</html>
'''
def build(path, title, where, tabs, bg='#F3EFE6', barbg='transparent', barfrom='10%', barto='60%'):
    out = HEAD % dict(title=title, where=where, n=len(tabs), bg=bg, barbg=barbg, barfrom=barfrom, barto=barto)
    for i, (label, body) in enumerate(tabs):
        out += '  <sc-if value="{{t%d}}" hint-placeholder-val="{{ %s }}">\n    <div class="m-in" style="flex-grow: 1; display: flex; flex-direction: column; min-height: 0">\n%s\n    </div>\n  </sc-if>\n' % (i, 'true' if i == 0 else 'false', body)
    out += TAIL % dict(labels=json.dumps([t[0] for t in tabs]))
    open(path, 'w').write(out)
