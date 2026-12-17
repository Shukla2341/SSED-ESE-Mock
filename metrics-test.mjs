import {EventEmitter} from 'node:events';
import assert from 'node:assert/strict';
import {metricsMiddleware,renderMetrics} from './backend/src/metrics.js';
for (const path of ['/api/tasks','/metrics']) {
  const res = Object.assign(new EventEmitter(),{statusCode:401});
  metricsMiddleware({method:'GET',path,route:{path}},res,()=>res.emit('finish'));
}
const data=renderMetrics();
assert.match(data,/http_requests_total\{.*status="401".*\} 1/);
assert.match(data,/http_request_duration_seconds_bucket\{.*le="\+Inf".*\} 1/);
assert(!data.includes('/metrics'));
console.log('PASS in-process error counter, histogram and exclusion of scrapes');
