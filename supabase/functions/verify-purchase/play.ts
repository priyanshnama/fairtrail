// Maps a Google Play `subscriptionsv2` response to the state we store.
// Pure: no network, so it is tested with recorded-shape fixtures.

export type EntitlementState = 'active' | 'canceled' | 'pending' | 'on_hold' | 'expired';

export interface PlaySubscription {
  subscriptionState?: string;
  lineItems?: { productId?: string; expiryTime?: string }[];
}

export interface Mapped {
  productId: string;
  state: EntitlementState;
  expiresAt: string;
}

const PRODUCTS = new Set(['pro_monthly', 'pro_yearly']);

/** Returns null when the response is not a Fairtrail Pro subscription. */
export function mapSubscription(sub: PlaySubscription): Mapped | null {
  const item = sub.lineItems?.find((l) => l.productId && PRODUCTS.has(l.productId));
  if (!item?.productId || !item.expiryTime) return null;

  let state: EntitlementState;
  switch (sub.subscriptionState) {
    case 'SUBSCRIPTION_STATE_ACTIVE':
    // Grace period: payment failed but Play still grants access.
    case 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD':
      state = 'active';
      break;
    case 'SUBSCRIPTION_STATE_CANCELED':
      state = 'canceled'; // auto-renew off, access until expiry
      break;
    case 'SUBSCRIPTION_STATE_PENDING':
      state = 'pending';
      break;
    case 'SUBSCRIPTION_STATE_ON_HOLD':
    case 'SUBSCRIPTION_STATE_PAUSED':
      state = 'on_hold';
      break;
    default:
      state = 'expired';
  }
  return { productId: item.productId, state, expiresAt: item.expiryTime };
}
