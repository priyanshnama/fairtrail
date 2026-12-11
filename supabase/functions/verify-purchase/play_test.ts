import { assertEquals } from 'jsr:@std/assert@1';
import { mapSubscription } from './play.ts';

const item = { productId: 'pro_yearly', expiryTime: '2027-12-11T10:00:00Z' };

Deno.test('active and grace period both grant access', () => {
  for (const s of ['SUBSCRIPTION_STATE_ACTIVE', 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD']) {
    assertEquals(mapSubscription({ subscriptionState: s, lineItems: [item] })?.state, 'active');
  }
});

Deno.test('cancelled keeps the expiry so Pro lasts until then', () => {
  assertEquals(mapSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_CANCELED', lineItems: [item] }), {
    productId: 'pro_yearly',
    state: 'canceled',
    expiresAt: '2027-12-11T10:00:00Z',
  });
});

Deno.test('pending, on hold, paused and expired never grant access', () => {
  const expect: Record<string, string> = {
    SUBSCRIPTION_STATE_PENDING: 'pending',
    SUBSCRIPTION_STATE_ON_HOLD: 'on_hold',
    SUBSCRIPTION_STATE_PAUSED: 'on_hold',
    SUBSCRIPTION_STATE_EXPIRED: 'expired',
    SOMETHING_NEW: 'expired',
  };
  for (const [s, state] of Object.entries(expect)) {
    assertEquals(mapSubscription({ subscriptionState: s, lineItems: [item] })?.state, state);
  }
});

Deno.test('another product or a missing expiry is not a Pro subscription', () => {
  assertEquals(mapSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE', lineItems: [{ productId: 'export_single', expiryTime: item.expiryTime }] }), null);
  assertEquals(mapSubscription({ subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE', lineItems: [{ productId: 'pro_monthly' }] }), null);
  assertEquals(mapSubscription({}), null);
});
