from django.urls import path
from . import views

app_name = 'marketplace'
urlpatterns = [
    # --- Shops ---
    path('shops/', views.ShopListView.as_view(), name='shops'),
    path('shops/my/', views.MyShopsView.as_view(), name='my_shops'),
    # --- Shop ↔ Gym links — declared BEFORE `shops/<slug:handle>/` so the
    # 'gym-links' literal is not swallowed by the handle pattern.
    path('shops/gym-links/', views.ShopGymLinkListView.as_view(), name='shop_gym_links'),
    path('shops/gym-links/<int:link_id>/respond/', views.ShopGymLinkRespondView.as_view(), name='shop_gym_link_respond'),
    path('register-creator/', views.RegisterCreatorView.as_view(), name='register_creator'),
    path('shops/<slug:handle>/', views.ShopDetailView.as_view(), name='shop_detail'),
    path('shops/<slug:handle>/inventory/', views.ShopInventoryView.as_view(), name='shop_inventory'),
    # Bulk import: preview first, apply the reviewed batch second.
    path('shops/<slug:handle>/inventory/import/', views.ShopInventoryImportView.as_view(),
         name='shop_inventory_import'),
    path('shops/<slug:handle>/inventory/import/template/', views.ShopInventoryTemplateView.as_view(),
         name='shop_inventory_template'),
    path('shops/<slug:handle>/inventory/import/<uuid:batch_id>/',
         views.ShopInventoryImportDetailView.as_view(), name='shop_inventory_import_detail'),
    path('shops/<slug:handle>/inventory/transfers/', views.ShopStockTransferView.as_view(),
         name='shop_stock_transfers'),
    path('shops/<slug:handle>/inventory/transfers/<uuid:transfer_id>/',
         views.ShopStockTransferDetailView.as_view(), name='shop_stock_transfer_detail'),
    path('shops/<slug:handle>/inventory/<uuid:product_id>/', views.ShopInventoryView.as_view(), name='shop_inventory_item'),
    path('shops/<slug:handle>/public/', views.UserShopView.as_view(), name='shop_public'),
    path('shops/<slug:handle>/members/', views.ShopMembershipView.as_view(), name='shop_members'),
    path('shops/<slug:handle>/gyms/', views.ShopGymLinkView.as_view(), name='shop_gyms'),
    path('shops/<slug:handle>/certification/', views.ShopVerificationApplicationView.as_view(), name='shop_cert'),

    # --- Image Upload ---
    path('upload-cover/', views.CoverImageUploadView.as_view(), name='upload_cover'),

    # --- Push Devices ---
    path('push-devices/', views.PushDeviceView.as_view(), name='push_devices'),

    # --- Meal Plans ---
    path('meal-plans/', views.MealPlanListView.as_view(), name='meal_plans'),
    path('meal-plans/mine/', views.MyMealPlansView.as_view(), name='my_meal_plans'),
    path('meal-plans/<uuid:plan_id>/', views.MealPlanDetailView.as_view(), name='meal_plan_detail'),
    path('meal-plans/<uuid:plan_id>/purchase/', views.PurchaseMealPlanView.as_view(), name='purchase_meal_plan'),
    path('meal-plans/<uuid:plan_id>/personalise/', views.PersonaliseMealPlanView.as_view(), name='personalise'),
    path('meal-plans/<uuid:plan_id>/reviews/', views.MealPlanReviewView.as_view(), name='meal_plan_reviews'),
    path('meal-plans/<uuid:plan_id>/checkins/', views.MealPlanCheckInListView.as_view(), name='meal_plan_checkins'),
    path('meal-plans/<uuid:plan_id>/checkins/<uuid:checkin_id>/', views.MealPlanCheckInDetailView.as_view(), name='meal_plan_checkin_detail'),

    # --- Training Programmes ---
    path('programmes/', views.TrainingProgrammeListView.as_view(), name='programmes'),
    path('programmes/mine/', views.MyProgrammesView.as_view(), name='my_programmes'),
    path('programmes/<uuid:programme_id>/', views.TrainingProgrammeDetailView.as_view(), name='programme_detail'),
    path('programmes/<uuid:programme_id>/purchase/', views.PurchaseTrainingProgrammeView.as_view(), name='purchase_programme'),
    path('programmes/<uuid:programme_id>/reviews/', views.TrainingProgrammeReviewView.as_view(), name='programme_reviews'),
    path('programmes/<uuid:programme_id>/progress/', views.ProgrammeActivityProgressView.as_view(), name='programme_progress'),

    # --- Products ---
    path('barcode-lookup/', views.BarcodeLookupView.as_view(), name='barcode_lookup'),
    path('products/', views.ProductListView.as_view(), name='products'),
    path('products/<uuid:product_id>/', views.ProductDetailView.as_view(), name='product_detail'),
    path('products/<uuid:product_id>/click/', views.ProductClickView.as_view(), name='product_click'),
    path('products/<uuid:product_id>/reviews/', views.ProductReviewView.as_view(), name='product_reviews'),

    # --- Events ---
    path('events/', views.EventListView.as_view(), name='events'),
    path('events/my-tickets/', views.MyEventTicketsView.as_view(), name='my_tickets'),
    # --- Event organiser dashboard ---
    path('events/mine/', views.OrganiserEventListView.as_view(), name='organiser_events'),
    path('events/<uuid:event_id>/attendees/', views.OrganiserEventAttendeesView.as_view(),
         name='event_attendees'),
    path('events/<uuid:event_id>/check-in/', views.OrganiserEventCheckInView.as_view(),
         name='event_check_in'),
    path('events/<uuid:event_id>/check-out/', views.OrganiserEventCheckOutView.as_view(),
         name='event_check_out'),
    path('events/<uuid:event_id>/stats/', views.OrganiserEventStatsView.as_view(),
         name='event_stats'),
    path('events/<uuid:event_id>/', views.EventDetailView.as_view(), name='event_detail'),
    path('events/<uuid:event_id>/remind/', views.EventReminderView.as_view(), name='event_reminder'),
    path('events/<uuid:event_id>/tickets/', views.PurchaseEventTicketView.as_view(), name='purchase_ticket'),
    path('events/tickets/<uuid:ticket_id>/', views.EventTicketDetailView.as_view(), name='ticket_detail'),
    path('events/<uuid:event_id>/media/', views.EventMediaManageView.as_view(), name='event_media'),
    path('events/<uuid:event_id>/feedback/', views.EventFeedbackView.as_view(), name='event_feedback'),
    path('events/<uuid:event_id>/media/<uuid:media_id>/', views.EventMediaManageView.as_view(), name='event_media_delete'),

    # --- Food Recognition ---
    path('food-recognize/', views.FoodRecognizeView.as_view(), name='food_recognize'),

    # --- Creator Studio ---
    path('my-services/', views.MyMarketplaceServicesView.as_view(), name='my_services'),
    path('my-services/analytics/', views.CreatorAnalyticsView.as_view(), name='my_services_analytics'),

    # --- Cart & Checkout ---
    path('cart/', views.CartView.as_view(), name='cart'),
    path('cart/checkout/', views.CheckoutCartView.as_view(), name='cart_checkout'),
    path('cart/discount/', views.DiscountCodeView.as_view(), name='cart_discount'),

    # --- Fulfillment logistics ---
    path('stations/', views.PickupStationListView.as_view(), name='stations'),
    path('stations/<uuid:station_id>/', views.PickupStationDetailView.as_view(), name='station_detail'),
    path('station-applications/', views.StationApplicationView.as_view(), name='station_applications'),
    path('delivery-personnel/', views.DeliveryPersonnelSelfView.as_view(), name='delivery_personnel'),
    path('delivery-personnel-applications/', views.DeliveryPersonnelApplicationView.as_view(),
         name='delivery_personnel_applications'),

    # --- Applications hub & event-organiser application ---
    path('my-applications/', views.MyApplicationsView.as_view(), name='my_applications'),
    path('event-organiser-applications/', views.EventOrganiserApplicationView.as_view(),
         name='event_organiser_applications'),
    path('event-organiser-applications/<uuid:app_id>/review/',
         views.EventOrganiserApplicationReviewView.as_view(),
         name='event_organiser_application_review'),

    # --- Courier dashboard ---
    # Every path here requires the caller to have a DeliveryPersonnel row of
    # their own; without one they get 404 and a link to register.
    path('delivery/summary/', views.CourierSummaryView.as_view(), name='delivery_summary'),
    path('delivery/my-orders/', views.CourierMyOrdersView.as_view(), name='delivery_my_orders'),
    path('delivery/my-orders/<uuid:order_id>/', views.CourierOrderStatusView.as_view(),
         name='delivery_my_order_detail'),
    path('delivery/earnings/', views.CourierEarningsView.as_view(), name='delivery_earnings'),

    # --- Orders & Tracking ---
    path('orders/', views.OrderListView.as_view(), name='orders'),
    path('orders/seller/', views.SellerOrdersView.as_view(), name='seller_orders'),
    path('creator/orders/', views.SellerOrdersView.as_view(), name='creator_orders'),
    path('orders/<uuid:order_id>/', views.OrderDetailView.as_view(), name='order_detail'),
    path('orders/<uuid:order_id>/fulfillment/', views.OrderFulfillmentView.as_view(), name='order_fulfillment'),
    path('orders/<uuid:order_id>/status/', views.OrderFulfillmentView.as_view(), name='order_status'),
    path('orders/<uuid:order_id>/couriers/', views.OrderCourierListView.as_view(), name='order_couriers'),
    # Same view under the seller-namespaced path some clients were built against.
    # Harmless duplicate: the <uuid:...> converter above cannot match 'seller'.
    path('orders/seller/<uuid:order_id>/couriers/', views.OrderCourierListView.as_view(),
         name='seller_order_couriers'),
    path('orders/<uuid:order_id>/cases/', views.OrderCaseView.as_view(), name='order_cases'),
    path('orders/<uuid:order_id>/refund/', views.OrderRefundView.as_view(), name='order_refund'),
    path('orders/payment-intents/', views.OrderPaymentIntentView.as_view(), name='order_payment_intents'),
    path('creator/payout-setup/', views.CreatorPayoutSetupView.as_view(), name='creator_payout_setup'),

    # --- Discount Codes ---
    path('discount-codes/', views.DiscountCodeManageView.as_view(), name='discount_codes'),
    path('discount-codes/<uuid:code_id>/', views.DiscountCodeManageView.as_view(), name='discount_code_detail'),
    path('discount-codes/<uuid:code_id>/analytics/', views.DiscountCodeAnalyticsView.as_view(), name='discount_code_analytics'),
    path('discount-codes/<uuid:code_id>/share/', views.DiscountCodeShareView.as_view(), name='discount_code_share'),
]
