import { useCallback, useEffect, useRef, useState } from 'react';
import {
  Smartphone, CreditCard, Building2, DollarSign, ShieldCheck, Plus, Trash2,
  Zap, Repeat, Gauge, Play, Pause, Send, Search, X, Check, Wallet as WalletIcon,
  Landmark,
} from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { Card } from '@/components/ui/Card';
import { ArtifactIcon } from '@/components/ui/ArtifactIcon';
import { Avatar } from '@/components/ui/Avatar';
import { walletApi } from '@/api/wallet';
import type {
  SavedPaymentMethod, WithdrawalAutomation, TopUpConfirmResult,
} from '@/api/wallet';
import { profilesApi } from '@/api/profiles';
import type { Profile } from '@/types';

const ARTIFACTS = ['dumbbell', 'barbell', 'burpee', 'squat', 'sprint', 'pr', 'champion'];

function errMsg(e: unknown, fallback: string): string {
  const data = (e as { response?: { data?: { message?: string } } })?.response?.data;
  return data?.message || fallback;
}

function ProviderGlyph({ provider, size = 18 }: { provider: string; size?: number }) {
  if (provider === 'mpesa') return <Smartphone size={size} className="text-buddy-green" />;
  if (provider === 'paypal') return <DollarSign size={size} className="text-buddy-electric" />;
  if (provider === 'bank') return <Landmark size={size} className="text-buddy-gold" />;
  return <CreditCard size={size} />;
}

function providerLabel(p: string): string {
  if (p === 'mpesa') return 'M-Pesa';
  if (p === 'paypal') return 'PayPal';
  if (p === 'bank') return 'Bank account';
  return p;
}

/* ─────────────────────────── Wallet top-up ─────────────────────────── */

const TOPUP_PRESETS = [10, 20, 50, 100];

export function WalletTopUpPanel({ onCredited }: { onCredited?: () => void }) {
  const [preset, setPreset] = useState(20);
  const [custom, setCustom] = useState('');
  const [method, setMethod] = useState<'card' | 'mpesa'>('card');
  const [phone, setPhone] = useState('');
  const [busy, setBusy] = useState(false);
  const [confirming, setConfirming] = useState(false);
  const [error, setError] = useState('');
  const [pendingRef, setPendingRef] = useState<string | null>(null);
  const [done, setDone] = useState<TopUpConfirmResult | null>(null);

  const amount = custom ? Math.max(0, parseFloat(custom) || 0) : preset;

  const start = async () => {
    if (!amount || amount < 1) { setError('Enter an amount of at least $1.'); return; }
    if (method === 'mpesa' && phone.replace(/\D/g, '').length < 9) {
      setError('Enter a valid M-Pesa phone number.');
      return;
    }
    setBusy(true);
    setError('');
    try {
      const res = await walletApi.createTopUp(
        Number(amount.toFixed(2)), method, method === 'mpesa' ? phone : undefined,
      );
      const data = res.data;
      if (data?.checkout_url) {
        window.open(String(data.checkout_url), '_blank', 'noopener,noreferrer');
      }
      setPendingRef(data.tx_ref);
    } catch (e) {
      setError(errMsg(e, 'Could not start the top-up. Please try again.'));
    } finally {
      setBusy(false);
    }
  };

  const confirm = async () => {
    if (!pendingRef) return;
    setConfirming(true);
    setError('');
    try {
      const res = await walletApi.confirmTopUp(pendingRef);
      const data = res.data;
      if (data?.payment_state === 'completed') {
        setDone(data);
        setPendingRef(null);
        onCredited?.();
      } else {
        setError(res.message || 'Payment is still pending. Complete the checkout, then try again.');
      }
    } catch (e) {
      setError(errMsg(e, 'Confirmation failed. If you paid, try again shortly.'));
    } finally {
      setConfirming(false);
    }
  };

  if (done) {
    return (
      <Card className="p-8 text-center">
        <span className="text-5xl">✅</span>
        <h3 className="font-heading text-lg font-semibold mt-4">Wallet topped up</h3>
        <p className="text-buddy-text-secondary text-sm mt-1">
          ${Number(done.cash_balance).toFixed(2)} is now available in your wallet balance.
        </p>
        <Button variant="outline" className="mt-4" onClick={() => { setDone(null); setCustom(''); }}>
          Add more money
        </Button>
      </Card>
    );
  }

  if (pendingRef) {
    return (
      <Card className="p-8 text-center space-y-4">
        <WalletIcon size={44} className="mx-auto text-buddy-green" />
        <h3 className="font-heading text-lg font-semibold">Complete your top-up</h3>
        <p className="text-buddy-text-secondary text-sm">
          {method === 'mpesa'
            ? `Approve the M-Pesa prompt sent to ${phone || 'your phone'}, then confirm below.`
            : 'Complete the secure checkout in the opened tab, then confirm below.'}
        </p>
        <p className="text-[11px] text-buddy-text-secondary break-all">Reference: {pendingRef}</p>
        <Button className="w-full" size="lg" onClick={confirm} isLoading={confirming}>
          I&apos;ve paid — update wallet
        </Button>
        <Button variant="ghost" size="sm" onClick={() => setPendingRef(null)}>Cancel</Button>
        {error && <p className="text-xs text-buddy-red">{error}</p>}
      </Card>
    );
  }

  return (
    <div className="space-y-4">
      <Card className="p-4 border-l-2 border-buddy-green">
        <div className="flex items-center gap-2">
          <WalletIcon size={18} className="text-buddy-green" />
          <h3 className="font-heading font-semibold">Deposit to wallet</h3>
        </div>
        <p className="text-xs text-buddy-text-secondary mt-1">
          Add money to your cash balance. It stays as wallet credit — no artifacts are bought.
          Secure checkout, provider selected automatically.
        </p>
      </Card>

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Amount (USD)</label>
        <div className="grid grid-cols-4 gap-2 mb-2">
          {TOPUP_PRESETS.map((v) => (
            <button key={v} onClick={() => { setPreset(v); setCustom(''); }}
              className={`py-2.5 rounded-xl border text-sm font-semibold transition-colors ${
                !custom && preset === v
                  ? 'border-buddy-green bg-buddy-green/10 text-buddy-green'
                  : 'border-buddy-surface hover:border-buddy-text-secondary/30'
              }`}>
              ${v}
            </button>
          ))}
        </div>
        <Input
          type="number" min={1} step="0.01" inputMode="decimal"
          placeholder="Or enter a custom amount"
          value={custom}
          onChange={(e) => setCustom(e.target.value)}
        />
      </div>

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-2">Payment method</label>
        <div className="grid grid-cols-2 gap-2">
          {([
            { value: 'card', label: 'Card', icon: CreditCard },
            { value: 'mpesa', label: 'M-Pesa', icon: Smartphone },
          ] as const).map(({ value, label, icon: Icon }) => (
            <button key={value} onClick={() => setMethod(value)}
              className={`flex items-center justify-center gap-2 p-3 rounded-xl border text-sm transition-colors ${
                method === value ? 'border-buddy-green bg-buddy-green/5' : 'border-buddy-surface hover:border-buddy-text-secondary/30'
              }`}>
              <Icon size={16} /> {label}
            </button>
          ))}
        </div>
      </div>

      {method === 'mpesa' && (
        <Input label="M-Pesa phone number" value={phone} onChange={(e) => setPhone(e.target.value)}
          placeholder="+254 712 345 678" />
      )}

      <div className="flex items-start gap-2 text-[11px] text-buddy-text-secondary">
        <ShieldCheck size={14} className="text-buddy-green flex-shrink-0 mt-0.5" />
        <span>Payments are processed by our certified partners. Your card or M-Pesa details are never stored by BuddyUp Fit.</span>
      </div>

      {error && <p className="text-xs text-buddy-red text-center">{error}</p>}
      <Button className="w-full" size="lg" onClick={start} isLoading={busy}>
        Add ${amount ? amount.toFixed(2) : '0.00'} to wallet
      </Button>
    </div>
  );
}

/* ───────────────────────────── Cash send ───────────────────────────── */

export function CashSendPanel({ onSent }: { onSent?: () => void }) {
  const [query, setQuery] = useState('');
  const [results, setResults] = useState<Profile[]>([]);
  const [showResults, setShowResults] = useState(false);
  const [selected, setSelected] = useState<Profile | null>(null);
  const [searching, setSearching] = useState(false);
  const [amount, setAmount] = useState('');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const timer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const boxRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const q = query.trim().replace(/^@/, '');
    if (selected) return;
    if (timer.current) clearTimeout(timer.current);
    if (q.length < 2) { setResults([]); setShowResults(false); return; }
    setSearching(true);
    timer.current = setTimeout(() => {
      profilesApi.searchProfiles({ q, limit: 5 })
        .then((res) => { setResults(res.data || []); setShowResults(true); })
        .catch(() => setResults([]))
        .finally(() => setSearching(false));
    }, 250);
    return () => { if (timer.current) clearTimeout(timer.current); };
  }, [query, selected]);

  useEffect(() => {
    const onClick = (e: MouseEvent) => {
      if (boxRef.current && !boxRef.current.contains(e.target as Node)) setShowResults(false);
    };
    document.addEventListener('mousedown', onClick);
    return () => document.removeEventListener('mousedown', onClick);
  }, []);

  const pick = (p: Profile) => {
    setSelected(p);
    setQuery(p.username);
    setShowResults(false);
  };

  const send = async () => {
    const target = selected?.username || query.trim().replace(/^@/, '');
    const value = parseFloat(amount);
    if (!target) { setError('Choose a recipient.'); return; }
    if (!value || value <= 0) { setError('Enter an amount greater than zero.'); return; }
    setBusy(true);
    setError('');
    try {
      const idem = `cash-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
      const res = await walletApi.sendCash(target, Number(value.toFixed(2)), note || undefined, idem);
      setSuccess(`Sent $${Number(res.data.amount).toFixed(2)} to @${res.data.recipient}.`);
      setAmount('');
      setNote('');
      setSelected(null);
      setQuery('');
      onSent?.();
    } catch (e) {
      setError(errMsg(e, 'Could not send cash.'));
    } finally {
      setBusy(false);
    }
  };

  if (success) {
    return (
      <Card className="p-8 text-center">
        <span className="text-5xl">💸</span>
        <h3 className="font-heading text-lg font-semibold mt-4">Cash sent</h3>
        <p className="text-buddy-text-secondary text-sm mt-1">{success}</p>
        <Button variant="outline" className="mt-4" onClick={() => setSuccess('')}>Send more</Button>
      </Card>
    );
  }

  return (
    <div className="space-y-4">
      <Card className="p-4 border-l-2 border-buddy-electric">
        <div className="flex items-center gap-2">
          <Send size={18} className="text-buddy-electric" />
          <h3 className="font-heading font-semibold">Send from wallet</h3>
        </div>
        <p className="text-xs text-buddy-text-secondary mt-1">
          Send cash from your wallet balance to any BuddyUp Fit user.
        </p>
      </Card>

      <div ref={boxRef} className="relative">
        <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">To</label>
        <div className="relative">
          <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-buddy-text-secondary" />
          <input
            value={selected ? `@${selected.username}` : query}
            onChange={(e) => { setQuery(e.target.value); setSelected(null); }}
            placeholder="@username"
            className="w-full bg-buddy-surface rounded-xl pl-9 pr-9 py-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30"
          />
          {selected && (
            <button onClick={() => { setSelected(null); setQuery(''); }} className="absolute right-3 top-1/2 -translate-y-1/2">
              <X size={14} className="text-buddy-text-secondary" />
            </button>
          )}
          {searching && <div className="absolute right-3 top-1/2 -translate-y-1/2 w-3.5 h-3.5 border-2 border-buddy-green border-t-transparent rounded-full animate-spin" />}
        </div>
        {showResults && results.length > 0 && (
          <Card className="absolute top-full left-0 right-0 mt-1 z-20 p-1 shadow-xl">
            {results.map((p) => (
              <button key={p.user_id} onClick={() => pick(p)}
                className="w-full flex items-center gap-2 p-2 rounded-lg text-left hover:bg-buddy-surface">
                <Avatar src={p.avatar_url} alt={p.display_name} size="sm" />
                <div className="min-w-0">
                  <p className="text-sm font-medium truncate">{p.display_name}</p>
                  <p className="text-xs text-buddy-text-secondary truncate">@{p.username}</p>
                </div>
              </button>
            ))}
          </Card>
        )}
      </div>

      <Input label="Amount (USD)" type="number" min="0.01" step="0.01" inputMode="decimal"
        value={amount} onChange={(e) => setAmount(e.target.value)} placeholder="0.00" />

      <div>
        <label className="block text-sm font-medium text-buddy-text-secondary mb-1.5">Note (optional)</label>
        <textarea value={note} onChange={(e) => setNote(e.target.value)} maxLength={200}
          placeholder="Say something…"
          className="w-full bg-buddy-surface rounded-xl px-4 py-3 text-sm resize-none h-20 focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
      </div>

      {error && <p className="text-xs text-buddy-red">{error}</p>}
      <Button className="w-full" size="lg" onClick={send} isLoading={busy}>
        <Send size={16} /> Send cash
      </Button>
    </div>
  );
}

/* ───────────── Saved payout methods + automations ───────────── */

interface Bank { code: string; name: string }

export function PayoutMethodsManager() {
  const [methods, setMethods] = useState<SavedPaymentMethod[]>([]);
  const [autos, setAutos] = useState<WithdrawalAutomation[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const load = useCallback(async () => {
    try {
      const [m, a] = await Promise.all([
        walletApi.getSavedPaymentMethods(),
        walletApi.getAutomations(),
      ]);
      setMethods(m.data || []);
      setAutos(a.data || []);
    } catch (e) {
      setError(errMsg(e, 'Could not load payout methods.'));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => { load(); }, [load]);

  const removeMethod = async (id: string) => {
    setError('');
    try {
      await walletApi.deletePaymentMethod(id);
      setMethods((prev) => prev.filter((m) => m.id !== id));
      setAutos((prev) => prev.filter((a) => a.saved_payment_method_id !== id));
    } catch (e) {
      setError(errMsg(e, 'Could not remove method.'));
    }
  };

  const toggleAuto = async (a: WithdrawalAutomation) => {
    try {
      const res = await walletApi.updateAutomation(a.id, { is_active: !a.is_active });
      setAutos((prev) => prev.map((x) => (x.id === a.id ? res.data : x)));
    } catch (e) {
      setError(errMsg(e, 'Could not update automation.'));
    }
  };

  const runAuto = async (id: string) => {
    setError('');
    try {
      const res = await walletApi.runAutomation(id);
      setAutos((prev) => prev.map((x) => (x.id === id ? res.data : x)));
    } catch (e) {
      setError(errMsg(e, 'Run failed. Check the method and balance, then retry.'));
      await load();
    }
  };

  const removeAuto = async (id: string) => {
    try {
      await walletApi.deleteAutomation(id);
      setAutos((prev) => prev.filter((a) => a.id !== id));
    } catch (e) {
      setError(errMsg(e, 'Could not remove automation.'));
    }
  };

  return (
    <Card className="p-4 space-y-4">
      <div className="flex items-center gap-2">
        <Repeat size={18} className="text-buddy-green" />
        <div>
          <h3 className="font-heading font-semibold text-sm">Payout methods &amp; automatic withdrawals</h3>
          <p className="text-[11px] text-buddy-text-secondary">
            For creators, shops, businesses and gyms. Connect M-Pesa, PayPal or a Kenyan bank,
            then withdraw manually or automate on a schedule / balance.
          </p>
        </div>
      </div>

      {error && <p className="text-xs text-buddy-red">{error}</p>}

      <SavedMethodForm onSaved={load} />

      <div className="space-y-2">
        <p className="text-xs font-bold text-buddy-text-secondary uppercase">Saved methods</p>
        {loading ? (
          <p className="text-xs text-buddy-text-secondary">Loading…</p>
        ) : methods.length === 0 ? (
          <p className="text-xs text-buddy-text-secondary">No saved payout methods yet.</p>
        ) : methods.map((m) => (
          <div key={m.id} className="flex items-center gap-3 bg-buddy-surface rounded-xl px-3 py-2.5">
            <ProviderGlyph provider={m.provider} />
            <div className="flex-1 min-w-0">
              <p className="text-sm font-medium">{providerLabel(m.provider)}</p>
              <p className="text-[11px] text-buddy-text-secondary truncate">
                {(m as SavedPaymentMethod & { display_hint?: string }).display_hint || 'Saved securely'}
                {m.subscription_plan ? ` · ${m.subscription_plan}` : ''}
              </p>
            </div>
            <button onClick={() => removeMethod(m.id)}
              className="p-2 text-buddy-text-secondary hover:text-buddy-red transition-colors"
              title="Remove method">
              <Trash2 size={15} />
            </button>
          </div>
        ))}
      </div>

      <AutomationForm methods={methods} onCreated={load} />

      <div className="space-y-2">
        <p className="text-xs font-bold text-buddy-text-secondary uppercase">Automations</p>
        {autos.length === 0 ? (
          <p className="text-xs text-buddy-text-secondary">No automatic withdrawal rules.</p>
        ) : autos.map((a) => (
          <div key={a.id} className="bg-buddy-surface rounded-xl p-3 space-y-2">
            <div className="flex items-center gap-2">
              {a.trigger === 'interval'
                ? <Repeat size={15} className="text-buddy-electric" />
                : <Gauge size={15} className="text-buddy-gold" />}
              <p className="text-sm font-medium flex-1">
                {a.trigger === 'interval'
                  ? `Every ${a.interval_days} day${a.interval_days === 1 ? '' : 's'}`
                  : `When wallet reaches $${Number(a.minimum_allowed).toFixed(2)}`}
              </p>
              <span className={`text-[10px] px-2 py-0.5 rounded-full ${a.is_active ? 'bg-buddy-green/15 text-buddy-green' : 'bg-buddy-surface-raised text-buddy-text-secondary'}`}>
                {a.is_active ? 'Active' : 'Paused'}
              </span>
            </div>
            <p className="text-[11px] text-buddy-text-secondary">
              {a.quantity} {a.artifact_type} from {a.source} wallet → {providerLabel(a.provider)}
              {a.last_run_status ? ` · last: ${a.last_run_status}` : ''}
            </p>
            {a.last_run_message && (
              <p className="text-[11px] text-buddy-text-secondary/80 line-clamp-2">{a.last_run_message}</p>
            )}
            <div className="flex items-center gap-2 pt-1">
              <button onClick={() => runAuto(a.id)}
                className="flex items-center gap-1 text-[11px] px-2.5 py-1.5 rounded-lg bg-buddy-green/10 text-buddy-green hover:bg-buddy-green/20 transition-colors">
                <Play size={12} /> Run now
              </button>
              <button onClick={() => toggleAuto(a)}
                className="flex items-center gap-1 text-[11px] px-2.5 py-1.5 rounded-lg bg-buddy-surface-raised hover:opacity-80 transition-opacity">
                {a.is_active ? <Pause size={12} /> : <Play size={12} />}
                {a.is_active ? 'Pause' : 'Resume'}
              </button>
              <button onClick={() => removeAuto(a.id)}
                className="flex items-center gap-1 text-[11px] px-2.5 py-1.5 rounded-lg text-buddy-red/80 hover:text-buddy-red transition-colors ml-auto">
                <Trash2 size={12} /> Delete
              </button>
            </div>
          </div>
        ))}
      </div>
    </Card>
  );
}

function SavedMethodForm({ onSaved }: { onSaved: () => void }) {
  const [open, setOpen] = useState(false);
  const [provider, setProvider] = useState<'mpesa' | 'paypal' | 'bank'>('mpesa');
  const [phone, setPhone] = useState('');
  const [email, setEmail] = useState('');
  const [banks, setBanks] = useState<Bank[]>([]);
  const [bankCode, setBankCode] = useState('');
  const [account, setAccount] = useState('');
  const [accountName, setAccountName] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    if (provider === 'bank' && banks.length === 0) {
      walletApi.getBanks().then((r) => setBanks(r.data || [])).catch(() => {});
    }
  }, [provider, banks.length]);

  const save = async () => {
    let payload: Record<string, string>;
    if (provider === 'mpesa') {
      if (phone.replace(/\D/g, '').length < 9) { setError('Enter a valid M-Pesa number.'); return; }
      payload = { phone };
    } else if (provider === 'paypal') {
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) { setError('Enter a valid PayPal email.'); return; }
      payload = { email };
    } else {
      if (!bankCode || account.replace(/\D/g, '').length < 6 || !accountName.trim()) {
        setError('Select a bank and enter the account number and name.');
        return;
      }
      payload = { bank_code: bankCode, account_number: account, account_name: accountName.trim() };
    }
    setBusy(true);
    setError('');
    try {
      await walletApi.savePaymentMethod(provider, payload);
      setOpen(false);
      setPhone(''); setEmail(''); setAccount(''); setAccountName(''); setBankCode('');
      onSaved();
    } catch (e) {
      setError(errMsg(e, 'Could not save method.'));
    } finally {
      setBusy(false);
    }
  };

  if (!open) {
    return (
      <button onClick={() => setOpen(true)}
        className="w-full flex items-center justify-center gap-2 p-3 rounded-xl border-2 border-dashed border-buddy-surface text-sm text-buddy-text-secondary hover:border-buddy-green/50 hover:text-buddy-green transition-colors">
        <Plus size={16} /> Connect a payout account
      </button>
    );
  }

  return (
    <div className="space-y-3 bg-buddy-surface/60 rounded-xl p-3">
      <div className="grid grid-cols-3 gap-2">
        {([
          { v: 'mpesa', label: 'M-Pesa', icon: Smartphone },
          { v: 'bank', label: 'Bank', icon: Building2 },
          { v: 'paypal', label: 'PayPal', icon: DollarSign },
        ] as const).map(({ v, label, icon: Icon }) => (
          <button key={v} onClick={() => { setProvider(v); setError(''); }}
            className={`flex items-center justify-center gap-1.5 py-2 rounded-lg border text-xs transition-colors ${
              provider === v ? 'border-buddy-green bg-buddy-green/10 text-buddy-green' : 'border-buddy-surface'
            }`}>
            <Icon size={14} /> {label}
          </button>
        ))}
      </div>

      {provider === 'mpesa' && (
        <Input label="M-Pesa phone" value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="+254 712 345 678" />
      )}
      {provider === 'paypal' && (
        <Input label="PayPal email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="you@example.com" />
      )}
      {provider === 'bank' && (
        <div className="space-y-2">
          <select value={bankCode} onChange={(e) => setBankCode(e.target.value)}
            className="w-full bg-buddy-surface border border-transparent rounded-xl px-4 py-3 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30">
            <option value="">Choose a bank</option>
            {banks.map((b) => <option key={b.code} value={b.code}>{b.name}</option>)}
          </select>
          <Input label="Account number" value={account} onChange={(e) => setAccount(e.target.value)} placeholder="1234567890" />
          <Input label="Account name" value={accountName} onChange={(e) => setAccountName(e.target.value)} placeholder="Name on account" />
        </div>
      )}

      {error && <p className="text-xs text-buddy-red">{error}</p>}
      <div className="flex gap-2">
        <Button variant="ghost" className="flex-1" onClick={() => setOpen(false)}>Cancel</Button>
        <Button className="flex-1" onClick={save} isLoading={busy}><Check size={15} /> Save securely</Button>
      </div>
    </div>
  );
}

function AutomationForm({ methods, onCreated }: { methods: SavedPaymentMethod[]; onCreated: () => void }) {
  const [open, setOpen] = useState(false);
  const [methodId, setMethodId] = useState('');
  const [trigger, setTrigger] = useState<'interval' | 'minimum'>('interval');
  const [days, setDays] = useState(7);
  const [minimum, setMinimum] = useState('50');
  const [source, setSource] = useState<'regular' | 'creator'>('creator');
  const [artifact, setArtifact] = useState('burpee');
  const [qty, setQty] = useState(5);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    if (!methodId && methods[0]) setMethodId(methods[0].id);
  }, [methods, methodId]);

  const create = async () => {
    if (!methodId) { setError('Connect a payout method first.'); return; }
    setBusy(true);
    setError('');
    try {
      await walletApi.createAutomation({
        saved_payment_method_id: methodId,
        trigger,
        interval_days: days,
        minimum_allowed: trigger === 'minimum' ? minimum : undefined,
        source,
        artifact_type: artifact,
        quantity: qty,
      });
      setOpen(false);
      onCreated();
    } catch (e) {
      setError(errMsg(e, 'Could not create automation.'));
    } finally {
      setBusy(false);
    }
  };

  if (methods.length === 0) return null;

  if (!open) {
    return (
      <button onClick={() => setOpen(true)}
        className="w-full flex items-center justify-center gap-2 p-3 rounded-xl bg-buddy-green/10 text-buddy-green text-sm font-medium hover:bg-buddy-green/20 transition-colors">
        <Zap size={16} /> Create automatic withdrawal
      </button>
    );
  }

  return (
    <div className="space-y-3 bg-buddy-surface/60 rounded-xl p-3">
      <p className="text-xs font-bold text-buddy-text-secondary uppercase">New automation</p>

      <div>
        <label className="text-[11px] text-buddy-text-secondary block mb-1">Pay out to</label>
        <select value={methodId} onChange={(e) => setMethodId(e.target.value)}
          className="w-full bg-buddy-surface rounded-xl px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30">
          {methods.map((m) => <option key={m.id} value={m.id}>{providerLabel(m.provider)}</option>)}
        </select>
      </div>

      <div className="grid grid-cols-2 gap-2">
        <button onClick={() => setTrigger('interval')}
          className={`flex items-center justify-center gap-1.5 py-2 rounded-lg border text-xs ${trigger === 'interval' ? 'border-buddy-green bg-buddy-green/10 text-buddy-green' : 'border-buddy-surface'}`}>
          <Repeat size={13} /> Every N days
        </button>
        <button onClick={() => setTrigger('minimum')}
          className={`flex items-center justify-center gap-1.5 py-2 rounded-lg border text-xs ${trigger === 'minimum' ? 'border-buddy-green bg-buddy-green/10 text-buddy-green' : 'border-buddy-surface'}`}>
          <Gauge size={13} /> Balance threshold
        </button>
      </div>

      {trigger === 'interval' ? (
        <Input label="Every how many days?" type="number" min={1} max={365}
          value={days} onChange={(e) => setDays(parseInt(e.target.value) || 7)} />
      ) : (
        <Input label="Fire when wallet value reaches (USD)" type="number" min="1" step="0.01"
          value={minimum} onChange={(e) => setMinimum(e.target.value)} />
      )}

      <div className="grid grid-cols-2 gap-2">
        <div>
          <label className="text-[11px] text-buddy-text-secondary block mb-1">Wallet</label>
          <select value={source} onChange={(e) => setSource(e.target.value as 'regular' | 'creator')}
            className="w-full bg-buddy-surface rounded-xl px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30">
            <option value="creator">Creator / earnings</option>
            <option value="regular">Regular</option>
          </select>
        </div>
        <div>
          <label className="text-[11px] text-buddy-text-secondary block mb-1">Quantity</label>
          <input type="number" min={1} value={qty}
            onChange={(e) => setQty(parseInt(e.target.value) || 1)}
            className="w-full bg-buddy-surface rounded-xl px-3 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-buddy-green/30" />
        </div>
      </div>

      <div>
        <label className="text-[11px] text-buddy-text-secondary block mb-1">Artifact to withdraw</label>
        <div className="flex gap-1.5 flex-wrap">
          {ARTIFACTS.map((a) => (
            <button key={a} onClick={() => setArtifact(a)}
              className={`p-2 rounded-lg border transition-colors ${artifact === a ? 'border-buddy-green bg-buddy-green/10' : 'border-buddy-surface'}`}>
              <ArtifactIcon artifact={a} size={18} />
            </button>
          ))}
        </div>
      </div>

      {error && <p className="text-xs text-buddy-red">{error}</p>}
      <div className="flex gap-2">
        <Button variant="ghost" className="flex-1" onClick={() => setOpen(false)}>Cancel</Button>
        <Button className="flex-1" onClick={create} isLoading={busy}>Create rule</Button>
      </div>
    </div>
  );
}
