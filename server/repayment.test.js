const test = require('node:test');
const assert = require('node:assert/strict');
const { calculateRepayment } = require('./repayment.js');

test('1,000 birr at 12% for 3 months totals 1,030 birr', () => {
  const result = calculateRepayment({
    principalMinor: 100_000,
    annualRateBps: 1_200,
    months: 3,
  });

  assert.equal(result.totalMinor, 103_000);
  assert.deepEqual(result.installmentsMinor, [34_333, 34_333, 34_334]);
});

test('rejects a loan term of zero months', () => {
  assert.throws(
    () => calculateRepayment({
      principalMinor: 100_000,
      annualRateBps: 1_200,
      months: 0,
    }),
    RangeError,
  );
});