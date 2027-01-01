import { apiClient } from './client';
import type { ApiResponse, ArtifactTransaction } from '@/types';

export interface BalanceItem {
  artifact_type: string;
  label: string;
  quantity: number;
  usd_value: number;
}

export interface BalanceResponse {
  /** Legacy combined view (regular + creator). */
  balance: BalanceItem[];
  total_label: string;
  total_fiat: number;
  fiat_currency: string;
  /** Spendable at checkout. */
  regular_balance: BalanceItem[];
  regular_total_fiat: number;
  regular_total_label: string;
  /** Earnings — not spendable until transferred. */
  creator_balance: BalanceItem[];
  creator_total_fiat: number;
  creator_total_label: string;
  creator_display_name: string;
}

export interface BundleInfo {
  id: string;
  artifact_type: string;
  artifact_label: string;
  quantity: number;
  price_usd: number;
  savings: number;
}

export interface InitializeResponse {
  tx_ref: string;
  flutterwave_ref?: string;
  status?: string;
  requires_otp?: boolean;
  public_key?: string;
  amount?: number;
  currency?: string;
  customer_email?: string;
  customer_name?: string;
  provider?: 'flutterwave' | 'paystack' | 'stripe' | 'daraja' | 'intasend' | string;
  payment_method?: 'card' | 'mpesa' | 'paypal' | 'bank_transfer' | string;
  authorization_url?: string;
  checkout_url?: string;
  checkout_id?: string;
  access_code?: string;
  reference?: string;
  client_secret?: string;
  payment_intent_id?: string;
  checkout_request_id?: string;
  payment_options?: string;
  preview?: boolean;
  confirm_required?: boolean;
  steps?: string[];
  warnings?: string[];
}

export interface BankInfo {
  code: string;
  name: string;
}

export interface PaymentConfig {
  test_mode: boolean;
  default_provider: string;
  enabled_providers: string[];
  methods: Record<string, { providers: string[]; label: string }>;
  keys: {
    flutterwave_public_key: string;
    paystack_public_key: string;
    stripe_public_key: string;
    intasend_publishable_key: string;
  };
}

export interface PurchasePreview {
  preview: true;
  tx_ref: string;
  purpose: 'deposit' | 'purchase' | 'subscription';
  subscription_plan?: string;
  subscription_label?: string;
  artifact_type: string;
  artifact_label: string;
  quantity: number;
  bundle?: string;
  payment_method: string;
  provider: string;
  amount: number;
  currency: string;
  fiat_amount_usd: number;
  display_amount: string;
  confirm_required: boolean;
  steps: string[];
  warnings: string[];
  customer_email?: string;
  customer_name?: string;
}

export interface WithdrawPreview {
  preview: true;
  artifact_type: string;
  artifact_label: string;
  quantity: number;
  source: 'regular' | 'creator';
  method: string;
  provider: string;
  fiat_amount_usd: number;
  local_amount: number;
  local_currency: string;
  destination: Record<string, string>;
  confirm_required: boolean;
  steps: string[];
  warnings: string[];
}

export interface SubscriptionPlan {
  id: string;
  label: string;
  role: string;
  interval: 'month' | 'year';
  price_usd: number;
  artifacts: Record<string, number>;
  currency: string;
}

export const walletApi = {
  getBalance: () =>
    apiClient.get<ApiResponse<BalanceResponse>>('/wallet/balance/').then((r) => r.data),

  getTransactions: (params?: { type?: string; direction?: string; cursor?: string }) =>
    apiClient.get<ApiResponse<ArtifactTransaction[]>>('/wallet/transactions/', { params }).then((r) => r.data),

  getPaymentConfig: () =>
    apiClient.get<ApiResponse<PaymentConfig>>('/wallet/payment-config/').then((r) => r.data),

  getSubscriptionPlans: () =>
    apiClient.get<ApiResponse<SubscriptionPlan[]>>('/wallet/subscription-plans/').then((r) => r.data),

  previewPurchase: (data: {
    artifact_type?: string;
    quantity?: number;
    bundle?: string;
    payment_method: 'card' | 'mpesa' | 'bank_transfer' | 'paypal';
    provider?: 'auto' | 'flutterwave' | 'paystack' | 'stripe' | 'daraja';
    mpesa_phone?: string;
    purpose?: 'deposit' | 'purchase' | 'subscription';
    subscription_plan?: string;
  }) =>
    apiClient.post<ApiResponse<PurchasePreview>>('/wallet/purchase/preview/', data).then((r) => r.data),

  initializePurchase: (artifact_type: string, quantity: number, payment_method: string, options?: { bundle?: string; mpesa_phone?: string; card_details?: Record<string, string>; provider?: string; idempotency_key?: string; confirmed?: boolean; purpose?: 'deposit' | 'purchase' | 'subscription'; subscription_plan?: string }) =>
    apiClient.post<ApiResponse<InitializeResponse>>('/wallet/purchase/initialize/', {
      artifact_type, quantity, payment_method, ...options,
    }).then((r) => r.data),

  confirmPurchase: (tx_ref: string, flutterwave_id: string, options?: { provider?: string; provider_ref?: string; otp?: string }) =>
    apiClient.post<ApiResponse<{ transaction: ArtifactTransaction; new_balance: Record<string, number> }>>('/wallet/purchase/confirm/', {
      tx_ref, flutterwave_id, ...(options || {}),
    }).then((r) => r.data),

  tip: (username: string, artifact_type: string, quantity: number, message?: string) =>
    apiClient.post<ApiResponse<null>>('/wallet/tip/', { username, artifact_type, quantity, message }).then((r) => r.data),

  gift: (username: string, artifact_type: string, quantity: number, message?: string) =>
    apiClient.post<ApiResponse<null>>('/wallet/gift/', { username, artifact_type, quantity, message }).then((r) => r.data),

  previewWithdraw: (data: {
    artifact_type: string;
    quantity: number;
    method: 'bank_transfer' | 'mpesa' | 'paypal';
    provider?: 'auto' | 'flutterwave' | 'paystack' | 'stripe' | 'daraja';
    phone_number?: string;
    bank_account?: string;
    bank_code?: string;
    account_name?: string;
    paypal_email?: string;
    source?: 'regular' | 'creator';
  }) =>
    apiClient.post<ApiResponse<WithdrawPreview>>('/wallet/withdraw/preview/', data).then((r) => r.data),

  withdraw: (artifact_type: string, quantity: number, method: string, options?: { phone_number?: string; bank_account?: string; bank_code?: string; account_name?: string; paypal_email?: string; provider?: string; idempotency_key?: string; confirmed?: boolean; source?: 'regular' | 'creator' }) =>
    apiClient.post<ApiResponse<ArtifactTransaction | WithdrawPreview>>('/wallet/withdraw/', {
      artifact_type, quantity, method, ...options,
    }).then((r) => r.data),

  getBanks: (country?: string) =>
    apiClient.get<ApiResponse<BankInfo[]>>('/wallet/withdraw/banks/', { params: country ? { country } : {} }).then((r) => r.data),

  resolveBank: (account_number: string, bank_code: string) =>
    apiClient.post<ApiResponse<{ account_number: string; bank_code: string; account_name: string }>>('/wallet/withdraw/bank-resolve/', {
      account_number, bank_code,
    }).then((r) => r.data),

  getBundles: () =>
    apiClient.get<ApiResponse<BundleInfo[]>>('/wallet/bundles/').then((r) => r.data),

  getExchangeRates: () =>
    apiClient.get<ApiResponse<{ rates: Record<string, number>; base_currency: string; local_currency: string; conversion_rate: number; labels: Record<string, string> }>>('/wallet/exchange-rates/').then((r) => r.data),

  transferFromCreator: (artifact_type: string, quantity: number) =>
    apiClient.post<ApiResponse<BalanceResponse>>('/wallet/creator/transfer/', {
      artifact_type, quantity,
    }).then((r) => r.data),

  updateCreatorProfile: (data: string | { creator_display_name: string }) =>
    apiClient.patch<ApiResponse<{ creator_display_name: string }>>('/wallet/creator/profile/', typeof data === 'string' ? {
      creator_display_name: data,
    } : data).then((r) => r.data),

  requestPayout: (data?: Record<string, unknown>) =>
    apiClient.post<ApiResponse<any>>('/wallet/payout-request/', data || {}).then((r) => r.data),

  getPayoutHistory: () =>
    apiClient.get<ApiResponse<ArtifactTransaction[]>>('/wallet/payout-history/').then((r) => r.data),
};
