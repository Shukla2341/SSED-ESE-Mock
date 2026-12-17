import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
const root=process.argv[2] || 'http://127.0.0.1';
let token;
async function call(path,body) {
  const response=await fetch(root+path,{method:body?'POST':'GET',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},body:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
  assert(response.ok,path+' returned '+response.status);
  return response.json();
}
const health=await call('/health');
assert.equal(health.postgres,'ok');
assert.equal(health.redis,'ok');
const user={name:'Lab test',email:randomUUID()+'@example.invalid',password:randomUUID()};
await call('/api/auth/register',user);
token=(await call('/api/auth/login',user)).token;
assert(token);
await call('/api/tasks',{title:'Verify persistence'});
const first=await call('/api/tasks');
assert.equal(first.source,'postgres');
assert.equal(first.tasks[0].title,'Verify persistence');
assert.equal((await call('/api/tasks')).source,'redis-cache');
console.log('PASS health, registration, login, task write, database and cache reads');
