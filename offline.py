"""Local structural checks. Run from repository root, without printing credentials."""
from pathlib import Path
from subprocess import check_output
from tempfile import TemporaryDirectory
import json, re

def run(*args):
    return check_output(args).decode().replace('\r\n','\n')

assert Path('verify.sh').read_bytes().replace(b'\r\n',b'\n') == check_output(['git','show','HEAD:verify.sh'])
print('PASS grader content matches HEAD after newline normalization')
for files in [['docker-compose.yml'],['docker-compose.yml','compose.registry.yml','compose.monitoring.yml']]:
    args = [x for f in files for x in ('-f',f)]
    cfg=json.loads(run('docker','compose',*args,'config','--format','json'))
    s=cfg['services']
    assert cfg['networks']['default']['driver']=='bridge'
    assert all('default' in a['networks'] for a in s.values())
    assert 'backend' in s['frontend']['depends_on']
    assert all(not s[k].get('ports') for k in ['postgres','redis','backend'])
    ports={k:int(p['published']) for k,v in s.items() for p in v.get('ports',[])}
    assert 3000 not in ports.values() and ports['frontend']==80
    print('PASS Compose published ports',ports)
assert ports['grafana']==3002 and 'GRAFANA_URL="http://127.0.0.1:3002"' in Path('verify.env').read_text()
for file in Path('backend/src').glob('*.js'):
    run('node','--check',str(file))
print('PASS Node syntax for backend')
def build(y):
    with TemporaryDirectory() as d:
        root=Path(d)
        (root/'resources.yaml').write_text(y)
        (root/'kustomization.yaml').write_text('resources: [resources.yaml]')
        result=run('kubectl','kustomize',d)
        assert result.count('kind: Deployment')==4 and result.count('kind: Service')==5
        assert 'kind: PersistentVolumeClaim' in result and 'kind: ConfigMap' in result
        return result
static=Path('k8s/taskflow.yaml').read_text()
assert 'replicas: 3' in build(static)
print('PASS kubectl kustomize build of static resources (no API server)')
chart=Path('helm/ssed-makeup/templates/taskflow.yaml').read_text()
for key,val in [('replicaCount','7'),('image.repository','localhost:5000/ssed-frontend'),('image.tag','verify-tag-999'),('service.port','18443'),('storage','1Gi'),('backendImage | quote','"localhost:5000/ssed-backend:1.0.0"')]:
    chart=chart.replace('{{ .Values.'+key+' }}',val)
out=build(chart)
assert all(x in out for x in ['replicas: 7','port: 18443',':verify-tag-999'])
print('PASS sample substitutions plus Kustomize (excludes Secret and Helm execution)')
tf=Path('terraform/main.tf').read_text()
assert all(x in tf for x in ['provider "docker"','resource "docker_container"','resource "docker_network"','labels {','output "app_url"'])
assert tf.count('{')==tf.count('}')
print('PASS Terraform required text and paired brace counts only')
dash=json.loads(Path('monitoring/dashboard.json').read_text())
assert len(dash['panels'])==5 and all(p['targets'][0]['expr'] and p['datasource']['uid']=='taskflow-prom' for p in dash['panels'])
print('PASS dashboard JSON, panel queries and datasource references')
print('Offline only. No verify.sh test counts.')


grader=Path('verify.sh').read_text(encoding='utf8')
entries=re.findall(r'run_tc "(TC\d+\.\d+)" "lab(\d)" (\d+) "([^"]+)"',grader)
assert [sum(lab==str(i) for _,lab,_,_ in entries) for i in range(1,7)]==[9,5,6,7,6,5]
assert sum(int(x[2]) for x in entries)==100
workflow=Path('setup-and-deploy.sh').read_text()
assert re.findall(r'^run_stage (lab\d)$',workflow,re.M)==['lab'+str(i) for i in range(1,7)]
print('PASS 38 case definitions, 100 points and six ordered deployment stages')
for f in ['lab.sh','prerequisites.sh','vm.sh','setup-and-deploy.sh','run-verification.sh']:
    assert Path(f).read_bytes().startswith(b'#!/usr/bin/env bash\n') and b'\r' not in Path(f).read_bytes()
nginx=Path('frontend/nginx.conf').read_text()
for header,value in [('Host','host'),('X-Real-IP','remote_addr'),('X-Forwarded-For','proxy_add_x_forwarded_for'),('X-Forwarded-Proto','scheme')]:
    assert 'proxy_set_header '+header+' $'+value+';' in nginx
assert 'proxy_pass http://backend:3000;' in nginx
for tier in ('frontend','backend'):
    image=s[tier]['image']
    assert image=='localhost:5000/ssed-'+tier+':1.0.0' and image in static
    assert image in Path('verify.env').read_text()
    assert s[tier]['restart']=='unless-stopped'
    assert all(':' in line.split()[1] and ':latest' not in line for line in Path(tier+'/Dockerfile').read_text().splitlines() if line.startswith('FROM '))
assert all('healthcheck' in s[k] for k in ('postgres','redis','frontend','backend'))
assert 'ssed-backend-svc' in static and 'ssed-frontend-svc' in static and 'nodePort: 30080' in static
assert Path('monitoring/alerts.yml').read_text().count('- alert:')==3
print('PASS LF workflow files, proxy headers, image tags, health checks, service names and alert count')
Path('reports').mkdir(exist_ok=True)
with Path('reports/requirements.md').open('w',encoding='utf8') as out:
    print('# Original acceptance tests\n\nInventory only. Live results are pending.\n\n| ID | Points | Grader requirement | Configuration or workflow |\n|---|---|---|---|',file=out)
    for case,lab,pts,name in entries:
        files=['Dockerfiles, docker-compose.yml, frontend/nginx.conf','compose.registry.yml, vm.sh','terraform/main.tf','k8s/taskflow.yaml','helm/ssed-makeup','compose.monitoring.yml, monitoring/'][int(lab)-1]
        print(f'| {case} | {pts} | {name} | {files} |',file=out)
