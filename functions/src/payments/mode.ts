/**
 * The switch for real money. While it is false, the live project has no
 * payment functions at all and needs no Razorpay secrets. Set it to true only
 * after docs/GO_LIVE_CHECKLIST.md section 7: two weeks of test payments without
 * an unexplained difference, and an account that Razorpay has verified.
 */
export const PAYMENTS_ARE_LIVE: boolean = false;
