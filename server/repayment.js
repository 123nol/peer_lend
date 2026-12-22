function calculateRepayment({ principalMinor, annualRateBps, months }) {
    if (!Number.isInteger(months) || months < 1 || months > 60) {
        throw new RangeError('Loan term must be a whole number from 1 to 60 months.');
    }
    if (!Number.isInteger(principalMinor) || principalMinor < 100 || principalMinor > 100_000_000) {
        throw new RangeError('Loan amount must be between 1 and 1,000,000 birr.');
    }
    if (!Number.isInteger(annualRateBps) || annualRateBps < 0 || annualRateBps > 10_000) {
        throw new RangeError('Annual rate must be between 0% and 100%.');
    }
    const interestMinor = Math.round(
        (principalMinor * annualRateBps * months) / 120_000,
    );

    const totalMinor = principalMinor + interestMinor;
    const baseMinor = Math.floor(totalMinor / months);
    const installmentsMinor = Array(months).fill(baseMinor);
    installmentsMinor[months - 1] += totalMinor % months;

    return { totalMinor, installmentsMinor };
}

module.exports = { calculateRepayment };