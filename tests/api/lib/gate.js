'use strict';
// D30 approval gate switch for API tests (LOCAL stack only). The slice 2 to 5a contract tests describe the rules WITHOUT the gate (the supported rollback
// position); tests/api/employer_approval.test.js runs WITH it. The previous values are put back when the process exits, also after a failure.
function setGate(psql, on) {
  const read = (k, f) => psql(`select coalesce(value ->> '${f}', '') from app_private.app_config where key = '${k}'`).trim();
  const was = { required: read('approval', 'required') === 'true', review: read('jobs', 'first_job_review') !== 'false' };
  const write = (required, review) => psql(`update app_private.app_config set value = value || '{"required": ${required}}' where key = 'approval';
    update app_private.app_config set value = value || '{"first_job_review": ${review}}' where key = 'jobs';`);
  write(on, !on);
  process.on('exit', () => write(was.required, was.review));
}
module.exports = { setGate };
