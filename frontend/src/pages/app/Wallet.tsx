import { useState, useEffect, useCallback, useRef } from 'react';
import { ShoppingBag, Send, Clock, ArrowDownLeft, ArrowUpRight, DollarSign, CreditCard, Smartphone, Search, X, Plus, Minus, Building2, Edit2, ArrowRightLeft, Wallet as WalletIcon, ShieldCheck } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Card } from '@/components/ui/Card';
import { ArtifactIcon } from '@/components/ui/ArtifactIcon';
import { Badge } from '@/components/ui/Badge';
import { Avatar } from '@/components/ui/Avatar';
import { walletApi } from '@/api/wallet';
import { profilesApi } from '@/api/profiles';
import { WalletTopUpPanel, CashSendPanel, PayoutMethodsManager } from './wallet/WalletMoneyPanels';
import type { BalanceResponse, BundleInfo, SavedPaymentMethod } from '@/api/wallet';
import type { ArtifactTransaction } from '@/types';
import type { Profile } from '@/types';

type WalletTab = 'overview' | 'buy' | 'send' | 'history' | 'withdraw';
const ALL_ARTIFACTS = ['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'];

export default function Wallet() {
  const [activeTab, setActiveTab] = useState<WalletTab>('overview');
  const [balance, setBalance] = useState<BalanceResponse | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  const fetchBalance = useCallback(async () => {
    try {
      const res = await walletApi.getBalance();
      setBalance(res.data);
    } catch {} finally {
      setIsLoading(false);
    }
  }, []);

  useEffect(() => { fetchBalance(); }, [fetchBalance]);

  const tabs: { key: WalletTab; label: string; icon: typeof ShoppingBag }[] = [
    { key: 'overview', label: 'Overview', icon: ShoppingBag },
    { key: 'buy', label: 'Deposit', icon: CreditCard },
    { key: 'send', label: 'Send', icon: Send },
    { key: 'history', label: 'History', icon: Clock },
    { key: 'withdraw', label: 'Withdraw', icon: DollarSign },
  ];

  return (
    <div className="max-w-lg lg:max-w-2xl xl:max-w-3xl mx-auto p-4">
      <h1 className="font-display text-2xl font-extrabold mb-4">Wallet</h1>

      <div className="flex overflow-x-auto gap-2 mb-4 scrollbar-hide">
        {tabs.map(({ key, label, icon: Icon }) => (
          <button key={key} onClick={() => setActiveTab(key)}
            className={`flex items-center gap-1.5 px-4 py-2 rounded-full text-xs font-medium whitespace-nowrap transition-colors ${
              activeTab === key ? 'bg-buddy-green text-[#04241A]' : 'text-buddy-text-secondary border border-buddy-surface hover:text-buddy-text-primary'
            }`}
          ><Icon size={14} /> {label}</button>
        ))}
      </div>

      {isLoading ? (
        <div className="space-y-3">
          <div className="bg-buddy-surface rounded-2xl h-40 animate-pulse" />
          <div className="bg-buddy-surface rounded-2xl h-64 animate-pulse" />
        </div>
      ) : (
        <>
          {activeTab === 'overview' && <OverviewTab balance={balance} onBuyClick={() => setActiveTab('buy')} onSendClick={() => setActiveTab('send')} refetchBalance={fetchBalance} />}
          {activeTab === 'buy' && <BuyTab refetch={fetchBalance} />}
          {activeTab === 'send' && <SendTab refetch={fetchBalance} />}
          {activeTab === 'history' && <HistoryTab />}
          {activeTab === 'withdraw' && <WithdrawTab balance={balance} refetch={fetchBalance} />}
        </>
      )}
    </div>
  );
}

function OverviewTab({ balance, onBuyClick, onSendClick, refetchBalance }: { balance: BalanceResponse | null; onBuyClick?: () => void; onSendClick?: () => void; refetchBalance: () => void; }) {
  const [rates, setRates] = useState<{ conversion_rate: number; base_currency: string; local_currency: string } | null>(null);
  const [showTransfer, setShowTransfer] = useState(false);
  const [transferTarget, setTransferTarget] = useState<{ artifact: string; available: number } | null>(null);
  const [showCreatorNameEdit, setShowCreatorNameEdit] = useState(false);
  const hasCreatorBalance = (balance?.creator_balance || []).some((i) => i.quantity > 0);

  const openTransfer = (artifact: string, available: number) => {
    setTransferTarget({ artifact, available });
    setShowTransfer(true);
  };

  useEffect(() => {
    walletApi.getExchangeRates().then((res) => {
      setRates(res.data);
    }).catch(() => {});
  }, []);

  return (
    <div className="space-y-4">
      <Card className="p-6 border-l-2 border-buddy-green">
        <p className="text-sm text-buddy-text-secondary">Spendable balance</p>
        <p className="font-display text-3xl font-extrabold mt-1">{balance?.regular_total_label || '$0.00'}</p>
        <p className="text-xs text-buddy-text-secondary mt-1">
          What you can spend at checkout. Earnings stay separate until you transfer them.
        </p>
      </Card>

      <Card className="p-5 border-l-2 border-buddy-electric">
        <div className="flex items-center justify-between gap-3">
          <div className="min-w-0">
            <p className="text-sm text-buddy-text-secondary flex items-center gap-1.5">
              <WalletIcon size={14} className="text-buddy-electric" /> Cash wallet
            </p>
            <p className="font-display text-2xl font-extrabold mt-0.5">
              ${(balance?.cash_balance ?? 0).toFixed(2)}
              <span className="text-xs font-medium text-buddy-text-secondary ml-1">USD</span>
            </p>
            <p className="text-[11px] text-buddy-text-secondary mt-0.5">
              Top up and send cash without converting to artifacts.
            </p>
          </div>
          <div className="flex flex-col gap-2 flex-shrink-0">
            <Button size="sm" onClick={onBuyClick}><Plus size={14} /> Add</Button>
            <Button size="sm" variant="outline" onClick={onSendClick}><Send size={14} /> Send</Button>
          </div>
        </div>
      </Card>

      <div>
        <p className="text-[11px] text-buddy-text-secondary mb-1.5">All tokens · spendable + earnings</p>
        <div className="flex flex-wrap gap-2">
          {(balance?.balance || []).map((item) => (
            <Card key={item.artifact_type}
              className={`p-3 text-center flex-1 min-w-[80px] ${item.quantity > 0 ? 'bg-buddy-surface-raised' : 'opacity-50'}`}>
              <ArtifactIcon artifact={item.artifact_type} size={24} quantity={item.quantity} />
              <p className="font-mono text-xs mt-1 font-bold">{item.quantity}</p>
              <p className="text-[10px] text-buddy-text-secondary">${item.usd_value.toFixed(2)}</p>
            </Card>
          ))}
        </div>
      </div>

      {/* Regular Wallet Section */}
      <Card className="p-4">
        <p className="text-xs font-bold text-buddy-text-secondary uppercase mb-2">Wallet Balance</p>
        <div className="flex flex-wrap gap-2">
          {(balance?.regular_balance || []).filter((i) => i.quantity > 0).map((item) => (
            <Card key={item.artifact_type} className="p-2.5 text-center flex-1 min-w-[70px] bg-buddy-surface-raised">
              <ArtifactIcon artifact={item.artifact_type} size={20} quantity={item.quantity} />
              <p className="font-mono text-[11px] mt-1 font-bold">{item.quantity}</p>
            </Card>
          ))}
          {(balance?.regular_balance || []).filter((i) => i.quantity > 0).length === 0 && (
            <p className="text-xs text-buddy-text-secondary">No tokens in regular wallet.</p>
          )}
        </div>
        <p className="text-right text-xs text-buddy-text-secondary mt-2">Spendable · {balance?.regular_total_label || 'USD $0.00'}</p>
      </Card>

      {(hasCreatorBalance || (balance?.creator_display_name)) && (
        <Card className="p-4 border-l-2 border-buddy-gold/60">
          <div className="flex items-center justify-between mb-1">
            <p className="text-xs font-bold text-buddy-gold uppercase">
              {balance?.creator_display_name ? `${balance.creator_display_name}'s Creator Wallet` : 'Creator Wallet'}
            </p>
            <button
              onClick={() => setShowCreatorNameEdit(true)}
              className="text-buddy-text-secondary hover:text-buddy-gold transition-colors"
              title="Edit creator display name"
            >
              <Edit2 size={12} />
            </button>
          </div>
          <div className="flex flex-wrap gap-2">
            {(balance?.creator_balance || []).filter((i) => i.quantity > 0).map((item) => (
              <button
                key={item.artifact_type}
                onClick={() => openTransfer(item.artifact_type, item.quantity)}
                className="p-2.5 text-center flex-1 min-w-[70px] bg-buddy-gold/5 hover:bg-buddy-gold/15 rounded-xl transition-colors"
                title="Transfer to wallet"
              >
                <ArtifactIcon artifact={item.artifact_type} size={20} quantity={item.quantity} />
                <p className="font-mono text-[11px] mt-1 font-bold">{item.quantity}</p>
              </button>
            ))}
            {(balance?.creator_balance || []).filter((i) => i.quantity > 0).length === 0 && (
              <p className="text-xs text-buddy-text-secondary">No marketplace earnings yet.</p>
            )}
          </div>
          <p className="text-right text-xs text-buddy-text-secondary mt-2">Earnings · {balance?.creator_total_label || 'USD $0.00'}</p>
        </Card>
      )}

      {showTransfer && transferTarget && (
        <TransferModal
          artifact={transferTarget.artifact}
          available={transferTarget.available}
          onClose={() => setShowTransfer(false)}
          onTransferred={() => { setShowTransfer(false); refetchBalance(); }}
        />
      )}

      {showCreatorNameEdit && (
        <CreatorNameEditModal
          current={balance?.creator_display_name || ''}
          onClose={() => setShowCreatorNameEdit(false)}
          onSaved={() => { setShowCreatorNameEdit(false); refetchBalance(); }}
        />
      )}

      {rates && (
        <Card className="p-3 flex items-center justify-between text-xs text-buddy-text-secondary">
          <span>Exchange Rate</span>
          <span className="font-medium">1 {rates.base_currency} = {rates.conversion_rate} {rates.local_currency}</span>
        </Card>
      )}

      <div className="grid grid-cols-2 gap-3">
        <Card className="p-4 text-center hover:bg-buddy-surface-raised cursor-pointer transition-colors" onClick={onBuyClick}>
          <CreditCard size={24} className="mx-auto text-buddy-green mb-2" />
          <p className="font-medium text-sm">Deposit / Buy</p>
        </Card>
        <Card className="p-4 text-center hover:bg-buddy-surface-raised cursor-pointer transition-colors" onClick={onSendClick}>
          <Send size={24} className="mx-auto text-buddy-electric mb-2" />
          <p className="font-medium text-sm">Send / Tip</p>
        </Card>
      </div>
    </div>
  );
}

const ARTIFACT_UNIT_PRICES: Record<string, number> = {
  dumbbell: 0.10, barbell: 0.50, burpee: 1.00,
  squat: 2.50, sprint: 5.00, pr: 10.00, champion: 25.00,
};

function BuyModeSwitch({ mode, onChange }: { mode: 'wallet' | 'artifact'; onChange: (m: 'wallet' | 'artifact') => void }) {
  const options = [
    { value: 'wallet' as const, label: 'Wallet', icon: WalletIcon },
    { value: 'artifact' as const, label: 'Buy artifacts', icon: ShoppingBag },
  ];
  return (
    <div className="grid grid-cols-2 gap-1 rounded-2xl bg-buddy-surface p-1">
      {options.map(({ value, label, icon: Icon }) => (
        <button key={value} onClick={() => onChange(value)}
          className={`flex items-center justify-center gap-1.5 py-2.5 rounded-xl text-sm font-medium transition-all ${
            mode === value ? 'bg-buddy-green text-[#04241A] shadow-sm' : 'text-buddy-text-secondary hover:text-buddy-text-primary'
          }`}>
          <Icon size={15} /> {label}
        </button>
      ))}
    </div>
  );
}

function BuyTab({ refetch }: { refetch: () => void }) {
  const [bundles, setBundles] = useState<BundleInfo[]>([]);
  const [selected, setSelected] = useState<string | null>(null);
  const [mode, setMode] = useState<'wallet' | 'artifact'>('wallet');
  const [method, setMethod] = useState<'card' | 'mpesa' | 'paypal'>('card');
  const [isPurchasing, setIsPurchasing] = useState(false);
  const [isConfirming, setIsConfirming] = useState(false);
  const [success, setSuccess] = useState('');
  const [error, setError] = useState('');
  const [pendingTxRef, setPendingTxRef] = useState<string | null>(null);
  const [pendingProvider, setPendingProvider] = useState<string>('flutterwave');
  const [review, setReview] = useState<{ type: string; qty: number; bundleId?: string; amount: number; label: string } | null>(null);

  const [customType, setCustomType] = useState('dumbbell');
  const [customQty, setCustomQty] = useState(10);
  const [showCustom, setShowCustom] = useState(false);
  const [customUsd, setCustomUsd] = useState<number | null>(null);

  const [mpesaPhone, setMpesaPhone] = useState('');

  useEffect(() => {
    walletApi.getBundles().then((res) => setBundles(res.data || [])).catch(() => {});
  }, []);

  useEffect(() => {
    if (!showCustom) return;
    const bundle = bundles.find((b) => b.artifact_type === customType);
    if (bundle) {
      const unitPrice = bundle.price_usd / bundle.quantity;
      setCustomUsd(unitPrice * customQty);
    } else {
      const unitPrice = ARTIFACT_UNIT_PRICES[customType] || 0;
      setCustomUsd(unitPrice * customQty);
    }
  }, [customType, customQty, bundles, showCustom]);

  const openReview = (type: string, qty: number, bundleId?: string) => {
    const bundle = bundleId ? bundles.find((b) => b.id === bundleId) : null;
    const amount = bundle ? bundle.price_usd : (ARTIFACT_UNIT_PRICES[type] || 0) * qty;
    const label = bundle ? `${bundle.quantity} ${bundle.artifact_label}s` : `${qty} ${type}(s)`;
    setReview({ type, qty, bundleId, amount, label });
    setError('');
  };

  const confirmAndPay = async () => {
    if (!review) return;
    const { type, qty, bundleId } = review;
    setIsPurchasing(true);
    setError('');
    try {
      const opts = { ...(bundleId ? { bundle: bundleId } : {}), provider: 'auto' as const, ...(method === 'mpesa' ? { mpesa_phone: mpesaPhone } : {}) };
      const res = await walletApi.initializePurchase(type, qty, method, opts);
      const data = res.data;
      setPendingProvider(String(data.provider || 'auto'));
      setReview(null);

      if (method === 'mpesa') {
        setPendingTxRef(data.tx_ref);
        setIsPurchasing(false);
        return;
      }

      // IntaSend hosts the checkout page: open it, then let Confirm verify.
      if (data.provider === 'intasend' && data.checkout_url) {
        window.open(String(data.checkout_url), '_blank', 'noopener,noreferrer');
        setPendingTxRef(data.tx_ref);
        setIsPurchasing(false);
        setError('IntaSend checkout opened in a new tab. Complete the payment, then press Confirm payment.');
        return;
      }

      // Paystack hosted checkout
      if (data.provider === 'paystack' && data.authorization_url) {
        window.open(data.authorization_url, '_blank', 'noopener,noreferrer');
        setPendingTxRef(data.tx_ref);
        setIsPurchasing(false);
        return;
      }

      // Stripe: show client secret reference for now (test mode) and allow confirm check.
      if (data.provider === 'stripe') {
        setPendingTxRef(data.tx_ref);
        setIsPurchasing(false);
        setError(`Stripe initialized (test). PaymentIntent: ${data.payment_intent_id || 'created'}. Complete payment then press confirm.`);
        return;
      }

      // Flutterwave inline checkout (card or PayPal)
      const pubKey = data.public_key || (window as any).__FLW_PUBLIC_KEY || '';
      if (!pubKey || typeof window.FlutterwaveCheckout !== 'function') {
        setError('Payment provider checkout is unavailable. Please try another provider.');
        setIsPurchasing(false);
        return;
      }
      window.FlutterwaveCheckout({
        public_key: pubKey,
        tx_ref: data.tx_ref,
        amount: data.amount || review.amount,
        currency: data.currency || 'USD',
        payment_options: method === 'paypal' ? 'paypal,card' : 'card',
        customer: { email: data.customer_email || '', name: data.customer_name || '' },
        callback: async (response: any) => {
          if (response.status === 'successful' || response.status === 'completed') {
            try {
              const confirmRes = await walletApi.confirmPurchase(data.tx_ref, String(response.transaction_id || ''), { provider: String(data.provider || 'flutterwave'), provider_ref: String(response.transaction_id || '') });
              const tx = (confirmRes.data as any).transaction || (confirmRes.data as any);
              setSuccess(`Deposited ${tx?.quantity ?? qty} ${tx?.artifact_type ?? type}(s) successfully.`);
              refetch();
            } catch {
              setError('Payment completed but confirmation failed. Use "Confirm payment" or contact support.');
              setPendingTxRef(data.tx_ref);
            }
          }
        },
        onclose: () => setIsPurchasing(false),
        customizations: { title: 'BuddyUp Fit', description: 'Wallet deposit', logo: 'https://buddyup.app/logo.png' },
      });
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Payment initialization failed.');
      setIsPurchasing(false);
    }
  };

  const confirmPendingPayment = async () => {
    if (!pendingTxRef) return;
    setIsConfirming(true);
    setError('');
    try {
      const res = await walletApi.confirmPurchase(pendingTxRef, '', { provider: pendingProvider, provider_ref: pendingTxRef });
      const tx = (res.data as any).transaction || (res.data as any);
      if ((res.data as any)?.payment_state === 'pending') {
        setError(res.message || 'Payment is still pending. If you completed it, wait a moment and confirm again.');
        return;
      }
      setSuccess(`Deposited ${tx?.quantity ?? ''} ${tx?.artifact_type ?? 'tokens'} successfully.`);
      setPendingTxRef(null);
      refetch();
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Payment confirmation failed. If you paid, try again shortly.');
    } finally {
      setIsConfirming(false);
    }
  };

  if (mode === 'wallet') {
    return (
      <div className="space-y-4">
        <BuyModeSwitch mode={mode} onChange={setMode} />
        <WalletTopUpPanel onCredited={refetch} />
      </div>
    );
  }

  if (success) {
    return (
      <Card className="p-8 text-center">
        <span className="text-5xl">🎉</span>
        <h3 className="font-heading text-lg font-semibold mt-4">Deposit confirmed</h3>
        <p className="text-buddy-text-secondary text-sm mt-1">{success}</p>
        <Button variant="outline" className="mt-4" onClick={() => setSuccess('')}>Make another deposit</Button>
      </Card>
    );
  }

  if (pendingTxRef) {
    return (
      <Card className="p-8 text-center space-y-4">
        <Smartphone size={48} className="mx-auto text-buddy-green" />
        <h3 className="font-heading text-lg font-semibold">Complete your payment</h3>
        <p className="text-buddy-text-secondary text-sm">
          {method === 'mpesa' ? `An M-Pesa prompt was sent to ${mpesaPhone}. Enter your PIN on your phone, then confirm.` : 'Complete the payment in the provider window, then confirm here. Your wallet is credited only after confirmation.'}
        </p>
        <p className="text-[11px] text-buddy-text-secondary">Reference: {pendingTxRef}</p>
        <Button className="w-full" size="lg" onClick={confirmPendingPayment} isLoading={isConfirming}>I've paid — confirm deposit</Button>
        <Button variant="ghost" size="sm" onClick={() => { setPendingTxRef(null); setIsPurchasing(false); }}>Cancel</Button>
        {error && <p className="text-xs text-buddy-red">{error}</p>}
      </Card>
    );
  }

  const handlePurchase = (type: string, qty: number, bundleId?: string) => {
    if (method === 'mpesa' && !mpesaPhone.trim()) { setError('Please enter your M-Pesa phone number.'); return; }
    openReview(type, qty, bundleId);
  };

  return (
    <div className="space-y-4">
      <BuyModeSwitch mode={mode} onChange={setMode} />

      <Card className="p-4 border-l-2 border-buddy-green">
        <h3 className="font-heading font-semibold">Buy artifacts</h3>
        <p className="text-xs text-buddy-text-secondary mt-1">Buy token bundles with Card or M-Pesa. The fastest available provider is selected automatically at checkout.</p>
      </Card>

      <h3 className="font-heading font-semibold">Choose amount / bundle</h3>
      <div className="space-y-2">
        {bundles.map((b) => (
          <button key={b.id} onClick={() => { setSelected(b.id); setShowCustom(false); }}
            className={`w-full p-4 rounded-xl border-2 text-left transition-colors flex items-center gap-3 ${selected === b.id ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'}`}>
            <ArtifactIcon artifact={b.artifact_type} size={28} />
            <div className="flex-1">
              <p className="font-medium text-sm">{b.quantity} {b.artifact_label}s</p>
              <p className="text-xs text-buddy-text-secondary">${b.price_usd.toFixed(2)} USD</p>
            </div>
            {b.savings > 0 && <Badge variant="green" label={`Save $${b.savings.toFixed(2)}`} size="sm" />}
          </button>
        ))}
      </div>

      <button onClick={() => setShowCustom(!showCustom)}
        className="w-full p-3 rounded-xl border-2 border-dashed border-buddy-surface hover:border-buddy-green/50 text-sm text-buddy-text-secondary hover:text-buddy-green transition-colors flex items-center justify-center gap-2">
        {showCustom ? <Minus size={16} /> : <Plus size={16} />}
        {showCustom ? 'Hide Custom Purchase' : 'Custom Quantity'}
      </button>

      {showCustom && (
        <Card className="p-4 space-y-3">
          <div>
            <label className="text-xs font-medium text-buddy-text-secondary mb-1 block">Artifact Type</label>
            <div className="flex gap-1.5 flex-wrap">
              {ALL_ARTIFACTS.map((a) => (
                <button key={a} onClick={() => setCustomType(a)} className={`p-2 rounded-lg border text-xs transition-colors ${customType === a ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface'}`}>
                  <ArtifactIcon artifact={a} size={20} />
                </button>
              ))}
            </div>
          </div>
          <div className="flex items-center gap-3">
            <Input label="Quantity" type="number" min={1} max={100000} value={customQty} onChange={(e) => setCustomQty(parseInt(e.target.value) || 1)} />
            <div className="text-right flex-shrink-0">
              {customUsd !== null ? (<><p className="font-display font-bold text-buddy-green">${customUsd.toFixed(2)}</p><p className="text-[10px] text-buddy-text-secondary">${(customUsd / customQty).toFixed(2)} each</p></>) : <p className="text-xs text-buddy-text-secondary">--</p>}
            </div>
          </div>
          <Button size="sm" onClick={() => handlePurchase(customType, customQty)} isLoading={isPurchasing}>Review deposit</Button>
        </Card>
      )}

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Payment method</label>
        <div className="grid grid-cols-3 gap-2">
          {[
            { value: 'mpesa', label: 'M-Pesa', icon: Smartphone },
            { value: 'card', label: 'Card', icon: CreditCard },
            { value: 'paypal', label: 'PayPal', icon: DollarSign },
          ].map(({ value, label, icon: Icon }) => (
            <button key={value} onClick={() => setMethod(value as any)} className={`flex items-center gap-2 p-3 rounded-xl border transition-colors ${method === value ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'}`}>
              <Icon size={16} /> <span className="text-sm">{label}</span>
            </button>
          ))}
        </div>
      </div>

      {method === 'mpesa' && <Input label="M-Pesa Phone Number" value={mpesaPhone} onChange={(e) => setMpesaPhone(e.target.value)} placeholder="+254 712 345 678" />}

      {selected && !showCustom && (
        <Button className="w-full" size="lg" onClick={() => { const bundle = bundles.find((b) => b.id === selected); if (bundle) handlePurchase(bundle.artifact_type, bundle.quantity, selected); }} isLoading={isPurchasing}>
          Review deposit
        </Button>
      )}

      {error && <p className="text-xs text-buddy-red text-center">{error}</p>}

      {review && (
        <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4" onClick={() => !isPurchasing && setReview(null)}>
          <Card className="p-6 max-w-md w-full space-y-4" onClick={(e) => e.stopPropagation()}>
            <h3 className="font-heading text-lg font-semibold">Review deposit</h3>
            <div className="space-y-2 text-sm">
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Item</span><span className="font-medium">{review.label}</span></div>
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Amount</span><span className="font-medium">${review.amount.toFixed(2)} USD</span></div>
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Method</span><span className="font-medium">{method.toUpperCase()}</span></div>
              {method === 'mpesa' && <div className="flex justify-between"><span className="text-buddy-text-secondary">M-Pesa number</span><span className="font-medium">{mpesaPhone}</span></div>}
            </div>
            <div className="text-xs text-buddy-text-secondary bg-buddy-surface p-3 rounded-xl">Confirm only if these details are correct. Your wallet is credited after successful payment confirmation.</div>
            <div className="flex gap-2">
              <Button variant="ghost" className="flex-1" onClick={() => setReview(null)} disabled={isPurchasing}>Cancel</Button>
              <Button className="flex-1" onClick={confirmAndPay} isLoading={isPurchasing}>Confirm & pay</Button>
            </div>
          </Card>
        </div>
      )}
    </div>
  );
}

function SendSourceSwitch({ source, onChange }: { source: 'wallet' | 'artifact'; onChange: (s: 'wallet' | 'artifact') => void }) {
  const options = [
    { value: 'wallet' as const, label: 'From wallet', icon: WalletIcon },
    { value: 'artifact' as const, label: 'From artifacts', icon: ShoppingBag },
  ];
  return (
    <div className="grid grid-cols-2 gap-1 rounded-2xl bg-buddy-surface p-1">
      {options.map(({ value, label, icon: Icon }) => (
        <button key={value} onClick={() => onChange(value)}
          className={`flex items-center justify-center gap-1.5 py-2.5 rounded-xl text-sm font-medium transition-all ${
            source === value ? 'bg-buddy-green text-[#04241A] shadow-sm' : 'text-buddy-text-secondary hover:text-buddy-text-primary'
          }`}>
          <Icon size={15} /> {label}
        </button>
      ))}
    </div>
  );
}

function SendTab({ refetch }: { refetch: () => void }) {
  const [source, setSource] = useState<'wallet' | 'artifact'>('wallet');
  const [mode, setMode] = useState<'tip' | 'gift'>('tip');
  const [username, setUsername] = useState('');
  const [searchResults, setSearchResults] = useState<Profile[]>([]);
  const [showSearch, setShowSearch] = useState(false);
  const [selectedUser, setSelectedUser] = useState<Profile | null>(null);
  const [searching, setSearching] = useState(false);
  const [searchedTerm, setSearchedTerm] = useState('');
  const searchTimer = useRef<ReturnType<typeof setTimeout>>();
  const searchRef = useRef<HTMLDivElement>(null);
  const searchInputRef = useRef<HTMLInputElement>(null);
  const [highlightIdx, setHighlightIdx] = useState(-1);
  const [artifactType, setArtifactType] = useState('dumbbell');
  const [quantity, setQuantity] = useState(1);
  const [message, setMessage] = useState('');
  const [isSending, setIsSending] = useState(false);
  const [success, setSuccess] = useState('');
  const [error, setError] = useState('');

  const handleSearch = useCallback((q: string) => {
    setUsername(q);
    setSelectedUser(null);
    setHighlightIdx(-1);
    if (searchTimer.current) clearTimeout(searchTimer.current);
    if (!q.trim()) { setSearchResults([]); setShowSearch(false); setSearchedTerm(''); return; }
    setSearching(true);
    setSearchedTerm(q.trim());
    searchTimer.current = setTimeout(async () => {
      try {
        const res = await profilesApi.searchProfiles({ q: q.trim(), limit: 10 });
        setSearchResults(res.data || []);
        setShowSearch(true);
      } catch { setSearchResults([]); }
      setSearching(false);
    }, 300);
  }, []);

  useEffect(() => {
    const h = (e: MouseEvent) => {
      if (searchRef.current && !searchRef.current.contains(e.target as Node)) setShowSearch(false);
    };
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, []);

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (!showSearch || searchResults.length === 0) return;
    if (e.key === 'ArrowDown') {
      e.preventDefault();
      setHighlightIdx((prev) => Math.min(prev + 1, searchResults.length - 1));
    } else if (e.key === 'ArrowUp') {
      e.preventDefault();
      setHighlightIdx((prev) => Math.max(prev - 1, 0));
    } else if (e.key === 'Enter' && highlightIdx >= 0) {
      e.preventDefault();
      const p = searchResults[highlightIdx];
      setSelectedUser(p);
      setUsername(p.username);
      setShowSearch(false);
      setHighlightIdx(-1);
    } else if (e.key === 'Escape') {
      setShowSearch(false);
      setHighlightIdx(-1);
    }
  };

  const handleSend = async () => {
    const target = selectedUser?.username || username.trim();
    if (!target) return;
    setIsSending(true);
    setError('');
    try {
      if (mode === 'tip') {
        await walletApi.tip(target, artifactType, quantity, message);
        setSuccess(`Tipped @${target} ${quantity} ${artifactType}!`);
      } else {
        await walletApi.gift(target, artifactType, quantity, message);
        setSuccess(`Gifted @${target} ${quantity} ${artifactType}!`);
      }
      refetch();
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Transaction failed.');
    } finally {
      setIsSending(false);
    }
  };

  if (source === 'wallet') {
    return (
      <div className="space-y-4">
        <SendSourceSwitch source={source} onChange={setSource} />
        <CashSendPanel onSent={refetch} />
      </div>
    );
  }

  if (success) {
    return (
      <Card className="p-8 text-center">
        <span className="text-5xl">{mode === 'tip' ? '💝' : '🎁'}</span>
        <h3 className="font-heading text-lg font-semibold mt-4">{mode === 'tip' ? 'Tip Sent!' : 'Gift Sent!'}</h3>
        <p className="text-buddy-text-secondary text-sm mt-1">{success}</p>
        <Button variant="outline" className="mt-4" onClick={() => { setSuccess(''); setSelectedUser(null); setUsername(''); }}>Send Another</Button>
      </Card>
    );
  }

  return (
    <div className="space-y-4">
      <SendSourceSwitch source={source} onChange={setSource} />

      <div className="flex rounded-xl bg-buddy-surface p-1">
        {[
          { value: 'tip' as const, label: 'Tip Creator' },
          { value: 'gift' as const, label: 'Gift to Friend' },
        ].map(({ value, label }) => (
          <button key={value} onClick={() => setMode(value)}
            className={`flex-1 py-2 text-sm font-medium rounded-lg transition-colors ${
              mode === value ? 'bg-buddy-green text-[#04241A]' : 'text-buddy-text-secondary hover:text-buddy-text-primary'
            }`}>{label}</button>
        ))}
      </div>

      <div ref={searchRef} className="relative">
        <div className="relative">
          <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-buddy-text-secondary" />
          <input ref={searchInputRef} value={selectedUser ? `@${selectedUser.username}` : username}
            onChange={(e) => handleSearch(e.target.value.replace('@', ''))}
            onKeyDown={handleKeyDown}
            placeholder="@username"
            className="w-full bg-buddy-surface rounded-xl pl-9 pr-10 py-2.5 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
          {selectedUser && (
            <button onClick={() => { setSelectedUser(null); setUsername(''); }} className="absolute right-3 top-1/2 -translate-y-1/2">
              <X size={14} className="text-buddy-text-secondary" />
            </button>
          )}
          {searching && (
            <div className="absolute right-3 top-1/2 -translate-y-1/2">
              <div className="w-3.5 h-3.5 border-2 border-buddy-green border-t-transparent rounded-full animate-spin" />
            </div>
          )}
        </div>
        {showSearch && searchResults.length > 0 && (
          <Card className="absolute top-full left-0 right-0 mt-1 z-20 p-1 shadow-xl">
            {searchResults.map((p, i) => (
              <button key={p.user_id} onClick={() => { setSelectedUser(p); setUsername(p.username); setShowSearch(false); setHighlightIdx(-1); }}
                className={`w-full flex items-center gap-2 p-2 rounded-lg text-left transition-colors ${i === highlightIdx ? 'bg-buddy-surface' : 'hover:bg-buddy-surface'}`}>
                <Avatar src={p.avatar_url} alt={p.display_name} size="sm" />
                <div>
                  <p className="text-sm font-medium">{p.display_name}</p>
                  <p className="text-xs text-buddy-text-secondary">@{p.username}</p>
                </div>
              </button>
            ))}
          </Card>
        )}
        {showSearch && searchResults.length === 0 && !searching && searchedTerm && (
          <Card className="absolute top-full left-0 right-0 mt-1 z-20 p-3 shadow-xl text-center text-sm text-buddy-text-secondary">
            No users found matching "{searchedTerm}"
          </Card>
        )}
      </div>

      {selectedUser && (
        <div className="flex items-center gap-2 bg-buddy-surface rounded-xl px-3 py-2">
          <Avatar src={selectedUser.avatar_url} alt={selectedUser.display_name} size="sm" />
          <span className="text-sm font-medium flex-1">{selectedUser.display_name}</span>
          <span className="text-xs text-buddy-text-secondary">@{selectedUser.username}</span>
          <button onClick={() => { setSelectedUser(null); setUsername(''); }} className="p-1"><X size={14} className="text-buddy-text-secondary" /></button>
        </div>
      )}

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Artifact</label>
        <div className="flex gap-1.5 flex-wrap">
          {ALL_ARTIFACTS.map((a) => (
            <button key={a} onClick={() => setArtifactType(a)}
              className={`flex-1 min-w-[40px] p-2.5 rounded-xl border text-center transition-colors ${
                artifactType === a ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'
              }`}>
              <ArtifactIcon artifact={a} size={20} />
            </button>
          ))}
        </div>
      </div>

      <Input label="Quantity" type="number" min={1} max={100} value={quantity}
        onChange={(e) => setQuantity(parseInt(e.target.value) || 1)} />

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Message (optional)</label>
        <textarea value={message} onChange={(e) => setMessage(e.target.value)}
          placeholder="You crushed it! 💪"
          className="w-full bg-buddy-surface rounded-xl px-4 py-3 text-sm text-buddy-text-primary placeholder:text-buddy-text-secondary/50 focus:outline-none focus:ring-2 focus:ring-buddy-green/30 resize-none h-20" />
      </div>

      {error && <p className="text-xs text-buddy-red">{error}</p>}

      <Button className="w-full" size="lg" onClick={handleSend} isLoading={isSending}
        disabled={!(selectedUser || username.trim())}>
        {mode === 'tip' ? 'Send Tip' : 'Send Gift'}
      </Button>
    </div>
  );
}

function HistoryTab() {
  const [transactions, setTransactions] = useState<ArtifactTransaction[]>([]);
  const [filter, setFilter] = useState('');
  const [isLoading, setIsLoading] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [nextCursor, setNextCursor] = useState<string | null>(null);

  const fetchTx = useCallback(async (cursor?: string) => {
    try {
      const res = await walletApi.getTransactions({ type: filter || undefined, cursor });
      return res;
    } catch { return null; }
  }, [filter]);

  useEffect(() => {
    setIsLoading(true);
    setNextCursor(null);
    fetchTx().then((res) => {
      if (res) {
        setTransactions(res.data || []);
        const url = res.pagination?.next;
        setNextCursor(url ? extractCursor(url) : null);
      }
    }).catch(() => {}).finally(() => setIsLoading(false));
  }, [fetchTx]);

  const loadMore = async () => {
    if (!nextCursor || loadingMore) return;
    setLoadingMore(true);
    const res = await fetchTx(nextCursor);
    if (res) {
      setTransactions((prev) => [...prev, ...(res.data || [])]);
      const url = res.pagination?.next;
      setNextCursor(url ? extractCursor(url) : null);
    }
    setLoadingMore(false);
  };

  const types = ['', 'purchase', 'tip_sent', 'tip_received', 'live_fee', 'gym_subscription', 'session_fee', 'marketplace', 'creator_transfer', 'withdrawal', 'gift_sent', 'gift_received', 'platform_cut'];

  return (
    <div className="space-y-4">
      <div className="sticky top-12 lg:top-0 z-10 bg-buddy-black pb-2 -mx-4 px-4 border-b border-buddy-surface mb-2">
        <div className="flex gap-2 overflow-x-auto scrollbar-hide">
          {types.map((t) => (
            <button key={t} onClick={() => setFilter(t)}
              className={`px-3 py-1.5 rounded-full text-xs whitespace-nowrap capitalize transition-colors flex-shrink-0 ${
                filter === t ? 'bg-buddy-green text-[#04241A] font-medium' : 'border border-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary'
              }`}>{t.replace(/_/g, ' ') || 'All'}</button>
          ))}
        </div>
      </div>

      {isLoading ? (
        <div className="space-y-2">
          {Array.from({ length: 5 }).map((_, i) => (
            <Card key={i} className="p-3 animate-pulse"><div className="h-10 bg-buddy-surface-raised rounded-xl" /></Card>
          ))}
        </div>
      ) : transactions.length === 0 ? (
        <div className="text-center py-12">
          <Clock size={48} className="mx-auto text-buddy-text-secondary/30 mb-4" />
          <p className="text-buddy-text-secondary">No transactions yet</p>
        </div>
      ) : (
        <div className="space-y-1">
          {transactions.map((tx) => (
            <Card key={tx.id} className="p-3 flex items-center gap-3 w-full">
              <div className={`w-9 h-9 rounded-xl flex items-center justify-center flex-shrink-0 ${
                tx.direction === 'credit' ? 'bg-buddy-green/10' : 'bg-buddy-red/10'
              }`}>
                {tx.direction === 'credit' ? <ArrowDownLeft size={16} className="text-buddy-green" /> : <ArrowUpRight size={16} className="text-buddy-red" />}
              </div>
              <div className="flex-1 min-w-0">
                <p className="text-sm font-medium truncate">{tx.description || `${tx.direction === 'credit' ? 'Received' : 'Sent'} ${tx.artifact_type}`}</p>
                <p className="text-xs text-buddy-text-secondary">
                  {tx.transaction_type.replace(/_/g, ' ')} · {new Date(tx.created_at).toLocaleDateString()}
                  {tx.status === 'pending' && <Badge variant="orange" label="Pending" size="sm" className="ml-1" />}
                </p>
              </div>
              <div className="text-right flex-shrink-0">
                <p className={`font-mono text-sm font-bold ${tx.direction === 'credit' ? 'text-buddy-green' : 'text-buddy-red'}`}>
                  {tx.direction === 'credit' ? '+' : '-'}{tx.quantity}
                </p>
                {tx.fiat_amount && (
                  <p className="text-xs text-buddy-text-secondary">{tx.fiat_currency} {tx.fiat_amount}</p>
                )}
              </div>
            </Card>
          ))}
          {nextCursor && (
            <div className="flex justify-center mt-3">
              <Button variant="outline" className="w-fit" onClick={loadMore} isLoading={loadingMore}>
                Load More
              </Button>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

function WithdrawTab({ balance, refetch }: { balance: BalanceResponse | null; refetch: () => void }) {
  const [artifactType, setArtifactType] = useState('dumbbell');
  const [quantity, setQuantity] = useState(10);
  const [method, setMethod] = useState<'mpesa' | 'bank_transfer' | 'paypal'>('mpesa');
  const [savedMethods, setSavedMethods] = useState<SavedPaymentMethod[]>([]);
  const [savedMethodId, setSavedMethodId] = useState('');
  const [saveDetails, setSaveDetails] = useState(false);
  const [phone, setPhone] = useState('');
  const [paypalEmail, setPaypalEmail] = useState('');
  const [source, setSource] = useState<'regular' | 'creator'>('regular');

  const [banks, setBanks] = useState<{ code: string; name: string }[]>([]);
  const [loadingBanks, setLoadingBanks] = useState(false);
  const [bankCode, setBankCode] = useState('');
  const [bankAccount, setBankAccount] = useState('');
  const [accountName, setAccountName] = useState('');
  const [resolving, setResolving] = useState(false);
  const [resolved, setResolved] = useState(false);

  const [isSubmitting, setIsSubmitting] = useState(false);
  const [success, setSuccess] = useState('');
  const [error, setError] = useState('');
  const [review, setReview] = useState<any>(null);

  const sourceList = source === 'creator' ? (balance?.creator_balance || []) : (balance?.regular_balance || []);
  const balanceItem = sourceList.find((b) => b.artifact_type === artifactType);
  const available = balanceItem?.quantity || 0;
  const fiatPerUnit = balanceItem ? balanceItem.usd_value / (balanceItem.quantity || 1) : 0;
  const fiatEquivalent = quantity * fiatPerUnit;

  useEffect(() => {
    if (method === 'bank_transfer' && banks.length === 0) {
      setLoadingBanks(true);
      walletApi.getBanks().then((res) => setBanks(res.data || [])).catch(() => {}).finally(() => setLoadingBanks(false));
    }
  }, [method, banks.length]);

  useEffect(() => {
    walletApi.getSavedPaymentMethods()
      .then((res) => setSavedMethods(res.data || []))
      .catch(() => {});
  }, []);

  const selectSavedMethod = (id: string) => {
    setSavedMethodId(id);
    setError('');
    if (!id) return;
    const m = savedMethods.find((x) => x.id === id);
    if (!m) return;
    if (m.provider === 'mpesa') setMethod('mpesa');
    else if (m.provider === 'paypal') setMethod('paypal');
    else if (m.provider === 'bank') setMethod('bank_transfer');
  };

  const handleResolveAccount = async () => {
    if (!bankCode || !bankAccount.trim()) { setError('Select a bank and enter account number.'); return; }
    setResolving(true);
    setError('');
    try {
      const res = await walletApi.resolveBank(bankAccount.trim(), bankCode);
      setAccountName(res.data.account_name);
      setResolved(true);
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Could not resolve account name.');
    } finally {
      setResolving(false);
    }
  };

  const handleWithdraw = async () => {
    if (quantity > available) { setError(`Insufficient ${artifactType} balance. You have ${available}.`); return; }
    if (!savedMethodId) {
      if (method === 'mpesa' && !phone.trim()) { setError('Phone number required for M-Pesa.'); return; }
      if (method === 'paypal' && !paypalEmail.trim()) { setError('PayPal email is required.'); return; }
      if (method === 'bank_transfer' && (!bankAccount.trim() || !bankCode || !accountName)) { setError('Complete bank account details first.'); return; }
    }
    setError('');
    try {
      const previewRes = await walletApi.previewWithdraw({
        artifact_type: artifactType, quantity, method, provider: 'auto', source,
        saved_payment_method_id: savedMethodId || undefined,
        phone_number: phone, bank_account: bankAccount, bank_code: bankCode, account_name: accountName, paypal_email: paypalEmail,
      } as any);
      setReview(previewRes.data);
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Could not prepare withdrawal review.');
    }
  };

  const confirmWithdraw = async () => {
    if (!review) return;
    setIsSubmitting(true);
    setError('');
    try {
      const opts = method === 'mpesa'
        ? { phone_number: phone }
        : method === 'paypal'
          ? { paypal_email: paypalEmail }
          : { bank_account: bankAccount, bank_code: bankCode, account_name: accountName };
      const res = await walletApi.withdraw(artifactType, quantity, method, {
        ...opts, source, provider: 'auto', confirmed: true,
        saved_payment_method_id: savedMethodId || undefined,
        save_method: !savedMethodId && saveDetails,
        idempotency_key: `wd-${Date.now()}-${Math.random().toString(36).slice(2,8)}`,
      } as any);
      const data = (res as any).data || res;
      setReview(null);
      setSuccess(data?.status === 'pending'
        ? (res.message || `Withdrawal submitted (${quantity} ${artifactType}). Funds reserved — settlement is pending confirmation.`)
        : `Withdrawal of ${quantity} ${artifactType}(s) processed!`);
      refetch();
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Withdrawal failed.');
    } finally {
      setIsSubmitting(false);
    }
  };

  if (success) {
    return (
      <Card className="p-8 text-center">
        <DollarSign size={48} className="mx-auto text-buddy-green mb-4" />
        <h3 className="font-heading text-lg font-semibold mt-4">Withdrawal submitted</h3>
        <p className="text-buddy-text-secondary text-sm mt-1">{success}</p>
        <Button variant="outline" className="mt-4" onClick={() => { setSuccess(''); setResolved(false); setAccountName(''); }}>New Withdrawal</Button>
      </Card>
    );
  }

  return (
    <div className="space-y-4">
      <div className="bg-buddy-orange/10 border border-buddy-orange/20 rounded-xl p-4 text-sm text-buddy-text-secondary">
        <p>Minimum withdrawal: $10.00 equivalent. ID verification required.</p>
        <p className="text-xs mt-1">Platform fee: 2.5% + processor fee.</p>
      </div>

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Withdraw From</label>
        <div className="grid grid-cols-2 gap-2">
          <button onClick={() => { setSource('regular'); setArtifactType('dumbbell'); }}
            className={`p-3 rounded-xl border text-sm transition-colors text-left ${
              source === 'regular' ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'
            }`}>
            <p className="font-semibold">Regular Wallet</p>
            <p className="text-[10px] text-buddy-text-secondary mt-0.5">${balance?.regular_total_fiat.toFixed(2) || '0.00'}</p>
          </button>
          <button onClick={() => { setSource('creator'); setArtifactType('dumbbell'); }}
            disabled={(balance?.creator_balance || []).every((i) => i.quantity === 0)}
            className={`p-3 rounded-xl border text-sm transition-colors text-left ${
              source === 'creator' ? 'border-buddy-gold bg-buddy-gold/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'
            } disabled:opacity-50 disabled:cursor-not-allowed`}>
            <p className="font-semibold">Creator Wallet</p>
            <p className="text-[10px] text-buddy-text-secondary mt-0.5">${balance?.creator_total_fiat.toFixed(2) || '0.00'}</p>
          </button>
        </div>
      </div>

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Select Artifact</label>
        <div className="flex gap-1.5 flex-wrap">
          {ALL_ARTIFACTS.map((a) => {
            const bal = sourceList.find((b) => b.artifact_type === a);
            return (
              <button key={a} onClick={() => setArtifactType(a)} disabled={!bal || bal.quantity === 0}
                className={`flex items-center gap-1 px-3 py-2 rounded-xl border text-sm transition-colors disabled:opacity-40 disabled:cursor-not-allowed ${
                  artifactType === a ? (source === 'creator' ? 'border-buddy-gold bg-buddy-gold/5' : 'border-buddy-green bg-buddy-green/5') : 'border-buddy-surface hover:border-buddy-text-secondary/30'
                }`}>
                <ArtifactIcon artifact={a} size={18} /> {a}
                {bal && <span className="text-[10px] text-buddy-text-secondary ml-0.5">({bal.quantity})</span>}
              </button>
            );
          })}
        </div>
      </div>

      <div className="flex items-center justify-between text-sm">
        <span className="text-buddy-text-secondary">Available Balance:</span>
        <span className="font-bold">{available} {artifactType}</span>
      </div>

      <Input label="Quantity" type="number" min={1} max={available} value={quantity}
        onChange={(e) => setQuantity(Math.min(parseInt(e.target.value) || 1, available))} />

      {fiatEquivalent > 0 && (
        <div className="text-right">
          <p className="text-xs text-buddy-text-secondary">Equivalent Value</p>
          <p className="font-display font-bold text-buddy-green">${fiatEquivalent.toFixed(2)} USD</p>
        </div>
      )}

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Method</label>
        <div className="space-y-2">
          {[
            { value: 'mpesa', label: 'M-Pesa', icon: Smartphone },
            { value: 'bank_transfer', label: 'Bank Transfer', icon: Building2 },
            { value: 'paypal', label: 'PayPal', icon: DollarSign },
          ].map(({ value, label, icon: Icon }) => (
            <button key={value} onClick={() => { setMethod(value as any); setResolved(false); setAccountName(''); }}
              className={`w-full p-3 rounded-xl border text-left text-sm flex items-center gap-3 transition-colors ${
                method === value ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'
              }`}>
              <Icon size={18} /> {label}
            </button>
          ))}
        </div>
      </div>

      {savedMethods.length > 0 && (
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Use saved account</label>
          <select
            value={savedMethodId}
            onChange={(e) => selectSavedMethod(e.target.value)}
            className="w-full bg-buddy-surface border border-transparent rounded-xl px-4 py-3 text-sm text-buddy-text-primary focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
          >
            <option value="">Enter new payout details</option>
            {savedMethods.map((m) => (
              <option key={m.id} value={m.id}>
                {m.provider === 'mpesa' ? 'M-Pesa' : m.provider === 'paypal' ? 'PayPal' : 'Bank'}
                {(m as SavedPaymentMethod & { display_hint?: string }).display_hint ? ` · ${(m as SavedPaymentMethod & { display_hint?: string }).display_hint}` : ''}
              </option>
            ))}
          </select>
        </div>
      )}

      {savedMethodId ? (
        <Card className="p-3 bg-buddy-green/5 border border-buddy-green/20 flex items-center gap-2">
          <ShieldCheck size={16} className="text-buddy-green flex-shrink-0" />
          <p className="text-xs text-buddy-text-secondary">
            Destination loaded from your securely saved account. You can review it in the confirmation step.
          </p>
        </Card>
      ) : (
        <>
          {method === 'mpesa' && (
            <Input label="M-Pesa Phone Number" value={phone} onChange={(e) => setPhone(e.target.value)}
              placeholder="+254 712 345 678" />
          )}

          {method === 'paypal' && (
            <Input label="PayPal email" value={paypalEmail} onChange={(e) => setPaypalEmail(e.target.value)} placeholder="you@example.com" />
          )}

          {method === 'bank_transfer' && (
            <div className="space-y-3">
              <div>
                <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Select Bank</label>
                <select value={bankCode} onChange={(e) => { setBankCode(e.target.value); setResolved(false); setAccountName(''); }}
                  className="w-full bg-buddy-surface border border-transparent rounded-xl px-4 py-3 text-sm text-buddy-text-primary focus:outline-none focus:ring-2 focus:ring-buddy-green/30">
                  <option value="">{loadingBanks ? 'Loading banks...' : 'Choose a bank'}</option>
                  {banks.map((b) => (
                    <option key={b.code} value={b.code}>{b.name}</option>
                  ))}
                </select>
              </div>

              <Input label="Account Number" value={bankAccount} onChange={(e) => { setBankAccount(e.target.value); setResolved(false); setAccountName(''); }}
                placeholder="e.g. 1234567890" maxLength={10} />

              {!resolved ? (
                <Button variant="outline" className="w-full" onClick={handleResolveAccount} isLoading={resolving}
                  disabled={!bankCode || !bankAccount.trim()}>
                  Verify Account Name
                </Button>
              ) : (
                <Card className="p-3 bg-buddy-green/5 border border-buddy-green/20">
                  <p className="text-xs text-buddy-text-secondary">Account Name</p>
                  <p className="font-medium">{accountName}</p>
                </Card>
              )}
            </div>
          )}

          <label className="flex items-center gap-2 text-xs text-buddy-text-secondary cursor-pointer select-none">
            <input type="checkbox" checked={saveDetails} onChange={(e) => setSaveDetails(e.target.checked)}
              className="w-4 h-4 accent-buddy-green" />
            Save these payout details securely for next time
          </label>
        </>
      )}

      {error && <p className="text-xs text-buddy-red">{error}</p>}

      <Button className="w-full" size="lg" onClick={handleWithdraw} isLoading={isSubmitting}
        disabled={quantity > available || quantity < 1 || (method === 'bank_transfer' && !resolved && !savedMethodId)}>
        Review withdrawal
      </Button>

      <PayoutMethodsManager />

      {review && (
        <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4" onClick={() => !isSubmitting && setReview(null)}>
          <Card className="p-6 max-w-md w-full space-y-4" onClick={(e) => e.stopPropagation()}>
            <h3 className="font-heading text-lg font-semibold">Review withdrawal</h3>
            <div className="space-y-2 text-sm">
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Amount</span><span className="font-medium">{review.quantity} {review.artifact_label}</span></div>
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Value</span><span className="font-medium">USD {Number(review.fiat_amount_usd).toFixed(2)}</span></div>
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Source</span><span className="font-medium">{review.source}</span></div>
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Method</span><span className="font-medium">{String(review.method).toUpperCase()}</span></div>
              <div className="flex justify-between"><span className="text-buddy-text-secondary">Destination</span><span className="font-medium text-right break-all">{Object.values(review.destination || {}).filter(Boolean).join(' · ') || '—'}</span></div>
            </div>
            <div className="text-xs text-buddy-text-secondary bg-buddy-surface p-3 rounded-xl">Confirm only if the destination is correct. Funds are reserved after confirmation and released only after settlement/failure handling.</div>
            <div className="flex gap-2">
              <Button variant="ghost" className="flex-1" onClick={() => setReview(null)} disabled={isSubmitting}>Cancel</Button>
              <Button className="flex-1" onClick={confirmWithdraw} isLoading={isSubmitting}>Confirm withdrawal</Button>
            </div>
          </Card>
        </div>
      )}
    </div>
  );
}

function extractCursor(url: string): string | null {
  try {
    const u = new URL(url);
    return u.searchParams.get('cursor');
  } catch {
    return null;
  }
}

function TransferModal({ artifact, available, onClose, onTransferred }: { artifact: string; available: number; onClose: () => void; onTransferred: () => void; }) {
  const [quantity, setQuantity] = useState(1);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [error, setError] = useState('');

  const handleTransfer = async () => {
    if (quantity <= 0 || quantity > available) { setError(`Enter 1-${available}.`); return; }
    setIsSubmitting(true);
    setError('');
    try {
      await walletApi.transferFromCreator(artifact, quantity);
      onTransferred();
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Transfer failed.');
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 bg-black/70 flex items-center justify-center p-4">
      <Card className="p-6 max-w-sm w-full space-y-3">
        <div className="flex items-center justify-between">
          <h3 className="font-heading text-lg font-semibold flex items-center gap-2"><ArrowRightLeft size={18} className="text-buddy-gold" /> Transfer to Wallet</h3>
          <button onClick={onClose} className="p-1 hover:bg-buddy-surface-raised rounded-lg"><X size={18} /></button>
        </div>
        <p className="text-xs text-buddy-text-secondary">Move {artifact} tokens from your creator wallet to your regular wallet so you can withdraw them.</p>
        <div>
          <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Quantity (available: {available})</label>
          <Input type="number" min={1} max={available} value={quantity} onChange={(e) => setQuantity(Math.max(1, Math.min(available, Number(e.target.value) || 1)))} />
        </div>
        {error && <p className="text-xs text-buddy-red">{error}</p>}
        <div className="flex gap-2">
          <Button variant="ghost" className="flex-1" onClick={onClose}>Cancel</Button>
          <Button className="flex-1" isLoading={isSubmitting} onClick={handleTransfer}>Transfer</Button>
        </div>
      </Card>
    </div>
  );
}

function CreatorNameEditModal({ current, onClose, onSaved }: { current: string; onClose: () => void; onSaved: () => void; }) {
  const [name, setName] = useState(current);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [error, setError] = useState('');

  const handleSave = async () => {
    const trimmed = name.trim();
    if (trimmed && (trimmed.length < 3 || trimmed.length > 50)) {
      setError('Display name must be 3-50 characters.');
      return;
    }
    setIsSubmitting(true);
    setError('');
    try {
      await walletApi.updateCreatorProfile({ creator_display_name: trimmed });
      onSaved();
    } catch (err: unknown) {
      const data = (err as { response?: { data?: { message?: string } } })?.response?.data;
      setError(data?.message || 'Save failed.');
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 bg-black/70 flex items-center justify-center p-4">
      <Card className="p-6 max-w-sm w-full space-y-3">
        <div className="flex items-center justify-between">
          <h3 className="font-heading text-lg font-semibold">Creator Display Name</h3>
          <button onClick={onClose} className="p-1 hover:bg-buddy-surface-raised rounded-lg"><X size={18} /></button>
        </div>
        <p className="text-xs text-buddy-text-secondary">Shown to buyers alongside your marketplace services. Leave empty to clear.</p>
        <div>
          <Input placeholder="e.g. Coach Imani" value={name} onChange={(e) => setName(e.target.value)} maxLength={50} />
        </div>
        {error && <p className="text-xs text-buddy-red">{error}</p>}
        <div className="flex gap-2">
          <Button variant="ghost" className="flex-1" onClick={onClose}>Cancel</Button>
          <Button className="flex-1" isLoading={isSubmitting} onClick={handleSave}>Save</Button>
        </div>
      </Card>
    </div>
  );
}
