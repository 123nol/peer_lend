const assert = require('node:assert/strict');
const {spawnSync} = require('node:child_process');
const {test} = require('node:test');

function startCloudApi(overrides) {
  return spawnSync(process.execPath, [require.resolve('./cloud')], {
    encoding: 'utf8',
    env: {...process.env, ...overrides},
  });
}

test('cloud API rejects either emulator host before loading credentials', () => {
  for (const variable of ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST']) {
    const result = startCloudApi({[variable]: '127.0.0.1:9999'});
    assert.equal(result.status, 1);
    assert.match(result.stderr, /Unset both Firebase emulator host variables/);
  }
});

test('cloud API rejects a project other than peerlend-project', () => {
  for (const variable of ['GCLOUD_PROJECT', 'GOOGLE_CLOUD_PROJECT']) {
    const result = startCloudApi({
      FIRESTORE_EMULATOR_HOST: '',
      FIREBASE_AUTH_EMULATOR_HOST: '',
      [variable]: 'demo-peer-lend',
    });
    assert.equal(result.status, 1);
    assert.match(result.stderr, /cloud demo uses peerlend-project/);
  }
});
