from django.urls import path
from . import views

app_name = 'wallet'
urlpatterns = [
    path('balance/', views.WalletBalanceView.as_view(), name='balance'),
    path('creator/transfer/', views.CreatorWalletTransferView.as_view(), name='creator_transfer'),
    path('creator/profile/', views.CreatorProfileView.as_view(), name='creator_profile'),
    path('transactions/', views.TransactionHistoryView.as_view(), name='transactions'),
    path('payment-config/', views.PaymentConfigView.as_view(), name='payment_config'),
    path('subscription-plans/', views.SubscriptionPlansView.as_view(), name='subscription_plans'),
    path('purchase/preview/', views.PurchasePreviewView.as_view(), name='purchase_preview'),
    path('purchase/initialize/', views.InitializePurchaseView.as_view(), name='purchase_initialize'),
    path('purchase/confirm/', views.ConfirmPurchaseView.as_view(), name='purchase_confirm'),
    path('tip/', views.TipUserView.as_view(), name='tip'),
    path('gift/', views.GiftArtifactsView.as_view(), name='gift'),
    path('withdraw/preview/', views.WithdrawPreviewView.as_view(), name='withdraw_preview'),
    path('withdraw/', views.WithdrawView.as_view(), name='withdraw'),
    path('withdraw/banks/', views.BankListView.as_view(), name='bank_list'),
    path('withdraw/bank-resolve/', views.BankResolveView.as_view(), name='bank_resolve'),
    path('bundles/', views.BundleListView.as_view(), name='bundles'),
    path('exchange-rates/', views.ExchangeRateView.as_view(), name='exchange_rates'),
    path('payout-request/', views.PayoutRequestView.as_view(), name='payout_request'),
    path('payout-history/', views.PayoutHistoryView.as_view(), name='payout_history'),
    # Fiat cash wallet (deposit to wallet without artifact conversion).
    path('topups/', views.WalletTopUpListCreateView.as_view(), name='topup_list_create'),
    path('topups/confirm/', views.WalletTopUpConfirmView.as_view(), name='topup_confirm'),
    path('send-cash/', views.CashSendView.as_view(), name='send_cash'),
    # Encrypted saved external payout methods + withdrawal automations.
    path('saved-payment-methods/', views.SavedPaymentMethodListCreateView.as_view(), name='saved_method_list_create'),
    path('saved-payment-methods/<uuid:pk>/', views.SavedPaymentMethodDetailView.as_view(), name='saved_method_detail'),
    path('withdrawal-automations/', views.WithdrawalAutomationListCreateView.as_view(), name='automation_list_create'),
    path('withdrawal-automations/<uuid:pk>/', views.WithdrawalAutomationDetailView.as_view(), name='automation_detail'),
    path('withdrawal-automations/<uuid:pk>/run/', views.WithdrawalAutomationRunView.as_view(), name='automation_run'),
    path('flutterwave-webhook/', views.FlutterwaveWebhookView.as_view(), name='flutterwave_webhook'),
    path('paystack-webhook/', views.PaystackWebhookView.as_view(), name='paystack_webhook'),
    path('stripe-webhook/', views.StripeWebhookView.as_view(), name='stripe_webhook'),
    path('intasend-webhook/', views.IntaSendWebhookView.as_view(), name='intasend_webhook'),
    path('mpesa/callback/', views.MpesaCallbackView.as_view(), name='mpesa_callback'),
]
