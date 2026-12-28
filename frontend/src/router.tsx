import { createBrowserRouter, Navigate, Outlet, useLocation } from 'react-router-dom';
import { lazy, Suspense } from 'react';
import { AppShell } from '@/components/layout/AppShell';
import { AdminLayout } from '@/components/layout/AdminLayout';
import { Skeleton } from '@/components/ui/Skeleton';
import { ScrollToHash } from '@/components/ScrollToHash';
import { useAuthStore } from '@/store/authStore';
import { useAdminDeviceAllowed } from '@/hooks/useAdminDeviceAllowed';
import AdminDesktopOnly from '@/pages/admin/AdminDesktopOnly';

const PUBLIC_ROUTES = [
  '/', '/login', '/signup', '/verify-registration-otp', '/activate', '/verify-age',
  '/forgot-password', '/reset-password',
  '/terms', '/privacy', '/community-guidelines', '/cookie-policy',
  '/medical-disclaimer', '/sponsorship-policy', '/adult-content-policy', '/teen-safety', '/help',
  '/about', '/careers', '/contact', '/services',
  '/totp-setup', '/totp-challenge',
  // Guardian invite landing: unauthenticated visitors are redirected by the
  // page itself so the invite token survives via ?next=.
  '/settings/family/accept',
];

function AuthGuard() {
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated);
  const isLoading = useAuthStore((s) => s.isLoading);
  const profile = useAuthStore((s) => s.profile);
  const user = useAuthStore((s) => s.user);
  const location = useLocation();

  if (isLoading) return <PageLoader />;
  if (!isAuthenticated && !PUBLIC_ROUTES.includes(location.pathname)) return <Navigate to="/login" replace />;
  // Required-once onboarding: incomplete accounts are routed through the
  // pipeline (DOB → terms → profile → interests) before anything else.
  if (
    isAuthenticated &&
    profile &&
    profile.onboarding_completed === false &&
    location.pathname !== '/onboarding' &&
    !location.pathname.startsWith('/settings')
  ) {
    return <Navigate to={user && user.is_adult === false ? '/onboarding?step=age' : '/onboarding'} replace />;
  }
  return <Outlet />;
}

function AdminGuard() {
  const isStaff = useAuthStore((s) => s.user?.is_staff);
  // Staff-only is the permission gate; desktop-only is the device policy.
  // Tablets and phones get the notice instead of the console.
  const deviceAllowed = useAdminDeviceAllowed();
  if (!isStaff) return <Navigate to="/feed" replace />;
  if (!deviceAllowed) return <AdminDesktopOnly />;
  return <Outlet />;
}

const Login = lazy(() => import('@/pages/auth/Login'));
const Register = lazy(() => import('@/pages/auth/Register'));
const VerifyRegistrationOtp = lazy(() => import('@/pages/auth/VerifyRegistrationOtp'));
const Activate = lazy(() => import('@/pages/auth/Activate'));
const VerifyAge = lazy(() => import('@/pages/auth/VerifyAge'));
const Onboarding = lazy(() => import('@/pages/auth/Onboarding'));
const ForgotPassword = lazy(() => import('@/pages/auth/ForgotPassword'));
const ResetPasswordConfirm = lazy(() => import('@/pages/auth/ResetPasswordConfirm'));
const TotpSetup = lazy(() => import('@/pages/auth/TotpSetup'));
const TotpChallenge = lazy(() => import('@/pages/auth/TotpChallenge'));

const Feed = lazy(() => import('@/pages/app/Feed'));
const FullScreenVideoFeed = lazy(() => import('@/pages/app/FullScreenVideoFeed'));
const CreateStudio = lazy(() => import('@/pages/app/CreateStudio'));
const Discover = lazy(() => import('@/pages/app/Discover'));
const Lives = lazy(() => import('@/pages/app/Lives'));
const Gyms = lazy(() => import('@/pages/app/Gyms'));
const GymDetail = lazy(() => import('@/pages/app/GymDetail'));
const Trainers = lazy(() => import('@/pages/app/Trainers'));
const TrainerProfile = lazy(() => import('@/pages/app/TrainerProfile'));
const Marketplace = lazy(() => import('@/pages/app/Marketplace'));
const EventDetail = lazy(() => import('@/pages/app/EventDetail'));
const CreateEvent = lazy(() => import('@/pages/app/CreateEvent'));
const MyEventTickets = lazy(() => import('@/pages/app/MyEventTickets'));
const CartPage = lazy(() => import('@/pages/app/CartPage'));
const CheckoutPage = lazy(() => import('@/pages/app/CheckoutPage'));
const OrderHistory = lazy(() => import('@/pages/app/OrderHistory'));
const OrderDetail = lazy(() => import('@/pages/app/OrderDetail'));
const CreatorStudio = lazy(() => import('@/pages/app/CreatorStudio'));
const DiscountCodes = lazy(() => import('@/pages/app/DiscountCodes'));
const MyShops = lazy(() => import('@/pages/app/MyShops'));
const ShopManage = lazy(() => import('@/pages/app/ShopManage'));
const CreateShop = lazy(() => import('@/pages/app/CreateShop'));
const EventOrganiser = lazy(() => import('@/pages/app/EventOrganiser'));
const StationManage = lazy(() => import('@/pages/app/StationManage'));
const CourierDashboard = lazy(() => import('@/pages/app/CourierDashboard'));
const CourierRegister = lazy(() => import('@/pages/app/CourierRegister'));
const GymManage = lazy(() => import('@/pages/app/GymManage'));
const CoachInviteRespond = lazy(() => import('@/pages/app/CoachInviteRespond'));
const ManagedGymsPage = lazy(() => import('@/pages/app/ManagedGymsPage'));
const CreatorInsightsPage = lazy(() => import('@/pages/app/CreatorInsightsPage'));

const DiscountCodeAnalyticsPage = lazy(() => import('@/pages/app/DiscountCodeAnalytics'));
const ShopDetail = lazy(() => import('@/pages/app/ShopDetail'));
const MealPlanDetail = lazy(() => import('@/pages/app/MealPlanDetail'));
const CreateMealPlan = lazy(() => import('@/pages/app/CreateMealPlan'));
const ProgrammeDetail = lazy(() => import('@/pages/app/ProgrammeDetail'));
const CreateProgramme = lazy(() => import('@/pages/app/CreateProgramme'));
const ProgrammeActivityFocus = lazy(() => import('@/pages/app/ProgrammeActivityFocus'));
const ProductDetail = lazy(() => import('@/pages/app/ProductDetail'));
const CreateProduct = lazy(() => import('@/pages/app/CreateProduct'));
const Sessions = lazy(() => import('@/pages/app/Sessions'));
const Schedule = lazy(() => import('@/pages/app/Schedule'));
const Routines = lazy(() => import('@/pages/app/Routines'));
const CreateSessionOffering = lazy(() => import('@/pages/app/CreateSessionOffering'));
const SessionDetail = lazy(() => import('@/pages/app/SessionDetail'));
const Messages = lazy(() => import('@/pages/app/Messages'));
const BuddyMessages = lazy(() => import('@/pages/app/BuddyMessages'));
const Communities = lazy(() => import('@/pages/app/Communities'));
const CommunityDetail = lazy(() => import('@/pages/app/CommunityDetail'));
const Wallet = lazy(() => import('@/pages/app/Wallet'));
const Notifications = lazy(() => import('@/pages/app/Notifications'));
const Profile = lazy(() => import('@/pages/app/Profile'));
const EditProfile = lazy(() => import('@/pages/app/EditProfile'));
const UserProfile = lazy(() => import('@/pages/app/UserProfile'));
const FollowListScreen = lazy(() => import('@/pages/app/FollowListScreen'));
const Settings = lazy(() => import('@/pages/settings/Settings'));
const SettingsSection = lazy(() => import('@/pages/settings/SettingsSection'));
const FamilyAccept = lazy(() => import('@/pages/settings/FamilyAccept'));
const BuddiesPage = lazy(() => import('@/pages/app/BuddiesPage'));
const FindBuddy = lazy(() => import('@/pages/app/FindBuddy'));
const FindBuddyProfile = lazy(() => import('@/pages/app/FindBuddyProfile'));
const CreateGymPage = lazy(() => import('@/pages/app/CreateGymPage'));
const LiveRoom = lazy(() => import('@/pages/app/LiveRoom'));
const HealthInsights = lazy(() => import('@/pages/app/HealthInsights'));
const WorkoutForm = lazy(() => import('@/pages/app/WorkoutForm'));
const Verification = lazy(() => import('@/pages/app/Verification'));
const CategoryApplication = lazy(() => import('@/pages/app/CategoryApplication'));
const ApplicationsPage = lazy(() => import('@/pages/app/ApplicationsPage'));
const AnalyticsPage = lazy(() => import('@/pages/app/AnalyticsPage'));
const CountdownsPage = lazy(() => import('@/pages/app/CountdownsPage'));
const ActivitiesPage = lazy(() => import('@/pages/app/ActivitiesPage'));
const NewActivity = lazy(() => import('@/pages/app/NewActivity'));
const AdminDashboard = lazy(() => import('@/pages/app/AdminDashboard'));
const ModerationQueue = lazy(() => import('@/pages/app/ModerationQueue'));
const AdminVerification = lazy(() => import('@/pages/app/AdminVerification'));
const AdminEventOrganisers = lazy(() => import('@/pages/admin/AdminEventOrganisers'));
const AdminGuardians = lazy(() => import('@/pages/admin/AdminGuardians'));
const AdminHome = lazy(() => import('@/pages/admin/AdminHome'));
const AdminAnalytics = lazy(() => import('@/pages/admin/AdminAnalytics'));
const AdminUsers = lazy(() => import('@/pages/admin/AdminUsers'));
const AdminShops = lazy(() => import('@/pages/admin/AdminShops'));
const AdminOrders = lazy(() => import('@/pages/admin/AdminOrders'));
const AdminOrderCases = lazy(() => import('@/pages/admin/AdminOrderCases'));
const AdminGyms = lazy(() => import('@/pages/admin/AdminGyms'));
const AdminCommunities = lazy(() => import('@/pages/admin/AdminCommunities'));
const AdminStations = lazy(() => import('@/pages/admin/AdminStations'));
const AdminDelivery = lazy(() => import('@/pages/admin/AdminDelivery'));
const AdminWallet = lazy(() => import('@/pages/admin/AdminWallet'));
// Governance surfaces. These decide who may use the console above and record
// the actions too dangerous to apply in one step, so they live beside — and
// visibly apart from — the day-to-day domain pages.
const AdminModeration = lazy(() => import('@/pages/admin/AdminModeration'));
const AdminApprovals = lazy(() => import('@/pages/admin/AdminApprovals'));
const AdminAudit = lazy(() => import('@/pages/admin/AdminAudit'));
const AdminEmail = lazy(() => import('@/pages/admin/AdminEmail'));
const AdminStaff = lazy(() => import('@/pages/admin/AdminStaff'));
const AcceptStaffInvite = lazy(() => import('@/pages/app/AcceptStaffInvite'));

const Terms = lazy(() => import('@/pages/legal/Terms'));
const Privacy = lazy(() => import('@/pages/legal/Privacy'));
const CommunityGuidelines = lazy(() => import('@/pages/legal/CommunityGuidelines'));
const TeenSafety = lazy(() => import('@/pages/legal/TeenSafety'));
const CookiePolicy = lazy(() => import('@/pages/legal/CookiePolicy'));
const MedicalDisclaimer = lazy(() => import('@/pages/legal/MedicalDisclaimer'));
const SponsorshipPolicy = lazy(() => import('@/pages/legal/SponsorshipPolicy'));
const AdultContentPolicy = lazy(() => import('@/pages/legal/AdultContentPolicy'));
const Help = lazy(() => import('@/pages/legal/Help'));
const About = lazy(() => import('@/pages/about/About'));
const Careers = lazy(() => import('@/pages/Careers'));
const Contact = lazy(() => import('@/pages/Contact'));
const Services = lazy(() => import('@/pages/Services'));

const Landing = lazy(() => import('@/pages/Landing'));

function PageLoader() {
  return (
    <div className="p-4 space-y-4">
      <Skeleton className="h-8 w-1/3" />
      <Skeleton className="h-64 w-full" />
      <Skeleton className="h-4 w-full" />
      <Skeleton className="h-4 w-3/4" />
    </div>
  );
}

function SWrapper({ children }: { children: React.ReactNode }) {
  return (
    <Suspense fallback={<PageLoader />}>
      <ScrollToHash />
      {children}
    </Suspense>
  );
}

export const router = createBrowserRouter([
  {
    path: '/',
    element: <SWrapper><Landing /></SWrapper>,
  },
  { path: '/login', element: <SWrapper><Login /></SWrapper> },
  { path: '/signup', element: <SWrapper><Register /></SWrapper> },
  { path: '/verify-registration-otp', element: <SWrapper><VerifyRegistrationOtp /></SWrapper> },
  { path: '/activate', element: <SWrapper><Activate /></SWrapper> },
  { path: '/verify-age', element: <SWrapper><VerifyAge /></SWrapper> },
  { path: '/onboarding', element: <SWrapper><Onboarding /></SWrapper> },
  { path: '/forgot-password', element: <SWrapper><ForgotPassword /></SWrapper> },
  { path: '/reset-password', element: <SWrapper><ResetPasswordConfirm /></SWrapper> },
  { path: '/totp-setup', element: <SWrapper><TotpSetup /></SWrapper> },
  { path: '/totp-challenge', element: <SWrapper><TotpChallenge /></SWrapper> },
  // Public and outside the authenticated shell on purpose: the person
  // following an emailed invitation link may have no account yet, and sending
  // them to a login wall before they can even read what they were offered is
  // the wrong first impression of a platform asking them to run it.
  { path: '/staff-invite/:token', element: <AcceptStaffInvite /> },

  { path: '/terms', element: <SWrapper><Terms /></SWrapper> },
  { path: '/privacy', element: <SWrapper><Privacy /></SWrapper> },
  { path: '/community-guidelines', element: <SWrapper><CommunityGuidelines /></SWrapper> },
  { path: '/teen-safety', element: <SWrapper><TeenSafety /></SWrapper> },
  { path: '/cookie-policy', element: <SWrapper><CookiePolicy /></SWrapper> },
  { path: '/medical-disclaimer', element: <SWrapper><MedicalDisclaimer /></SWrapper> },
  { path: '/sponsorship-policy', element: <SWrapper><SponsorshipPolicy /></SWrapper> },
  { path: '/adult-content-policy', element: <SWrapper><AdultContentPolicy /></SWrapper> },
  { path: '/help', element: <SWrapper><Help /></SWrapper> },
  { path: '/about', element: <SWrapper><About /></SWrapper> },
  { path: '/careers', element: <SWrapper><Careers /></SWrapper> },
  { path: '/contact', element: <SWrapper><Contact /></SWrapper> },
  { path: '/services', element: <SWrapper><Services /></SWrapper> },
  {
    element: <AuthGuard />,
    children: [
      {
        element: <AppShell />,
        children: [
          { path: '/feed', element: <SWrapper><Feed /></SWrapper> },
          { path: '/feed/following', element: <SWrapper><Feed /></SWrapper> },
          { path: '/feed/bud-press', element: <SWrapper><Feed /></SWrapper> },
          { path: '/feed/communities', element: <SWrapper><Feed /></SWrapper> },
          { path: '/create', element: <SWrapper><CreateStudio /></SWrapper> },
          { path: '/videos', element: <SWrapper><FullScreenVideoFeed /></SWrapper> },
          { path: '/discover', element: <SWrapper><Discover /></SWrapper> },
          { path: '/lives', element: <SWrapper><Lives /></SWrapper> },
          { path: '/lives/:category', element: <SWrapper><Lives /></SWrapper> },
          { path: '/gyms', element: <SWrapper><Gyms /></SWrapper> },
          { path: '/gyms/create', element: <SWrapper><CreateGymPage /></SWrapper> },
          { path: '/gyms/:slug/manage', element: <SWrapper><GymManage /></SWrapper> },
          { path: '/gyms/:slug/coaches/:coachId/respond', element: <SWrapper><CoachInviteRespond /></SWrapper> },
          { path: '/my-gyms', element: <SWrapper><ManagedGymsPage /></SWrapper> },
          { path: '/gyms/:slug', element: <SWrapper><GymDetail /></SWrapper> },
          { path: '/trainers', element: <SWrapper><Trainers /></SWrapper> },
          { path: '/trainers/:slug', element: <SWrapper><TrainerProfile /></SWrapper> },
          { path: '/marketplace', element: <SWrapper><Marketplace /></SWrapper> },
          { path: '/marketplace/creator', element: <SWrapper><CreatorStudio /></SWrapper> },
          { path: '/marketplace/creator/discount-codes', element: <SWrapper><DiscountCodes /></SWrapper> },

          { path: '/marketplace/creator/discount-codes/:codeId/analytics', element: <SWrapper><DiscountCodeAnalyticsPage /></SWrapper> },
          { path: '/marketplace/cart', element: <SWrapper><CartPage /></SWrapper> },
          { path: '/marketplace/checkout', element: <SWrapper><CheckoutPage /></SWrapper> },
          { path: '/marketplace/orders', element: <SWrapper><OrderHistory /></SWrapper> },
          { path: '/marketplace/orders/:orderId', element: <SWrapper><OrderDetail /></SWrapper> },
          // Seller shop management. `CreatorStudio` navigated to
          // `/marketplace/shops/create`, which had no route at all — both of
          // these pages existed but were unreachable.
          { path: '/marketplace/shops', element: <SWrapper><MyShops /></SWrapper> },
          { path: '/marketplace/shops/:handle/manage', element: <SWrapper><ShopManage /></SWrapper> },
          { path: '/marketplace/shops/create', element: <SWrapper><CreateShop /></SWrapper> },
          // Role dashboards. Declared before the `:eventId` sibling so the
          // organiser hub is never swallowed by the event detail route.
          { path: '/marketplace/events', element: <SWrapper><EventOrganiser /></SWrapper> },
          { path: '/marketplace/events/create', element: <SWrapper><CreateEvent /></SWrapper> },
          { path: '/marketplace/events/my-tickets', element: <SWrapper><MyEventTickets /></SWrapper> },
          { path: '/marketplace/events/:eventId', element: <SWrapper><EventDetail /></SWrapper> },
          { path: '/marketplace/stations', element: <SWrapper><StationManage /></SWrapper> },
          { path: '/marketplace/delivery', element: <SWrapper><CourierDashboard /></SWrapper> },
          { path: '/marketplace/delivery/register', element: <SWrapper><CourierRegister /></SWrapper> },
          { path: '/marketplace/meal-plans/create', element: <SWrapper><CreateMealPlan /></SWrapper> },
          { path: '/marketplace/meal-plans/:planId', element: <SWrapper><MealPlanDetail /></SWrapper> },
          { path: '/marketplace/programmes/create', element: <SWrapper><CreateProgramme /></SWrapper> },
          { path: '/marketplace/programmes/:programmeId', element: <SWrapper><ProgrammeDetail /></SWrapper> },
          { path: '/marketplace/programmes/:programmeId/activity/:weekKey/:dayKey/:activityIndex', element: <SWrapper><ProgrammeActivityFocus /></SWrapper> },
          { path: '/marketplace/products/create', element: <SWrapper><CreateProduct /></SWrapper> },
          { path: '/marketplace/products/:productId', element: <SWrapper><ProductDetail /></SWrapper> },
          { path: '/schedule', element: <SWrapper><Schedule /></SWrapper> },
          { path: '/routines', element: <SWrapper><Routines /></SWrapper> },
          { path: '/sessions', element: <SWrapper><Sessions /></SWrapper> },
          { path: '/sessions/offering', element: <SWrapper><CreateSessionOffering /></SWrapper> },
          { path: '/sessions/:bookingId', element: <SWrapper><SessionDetail /></SWrapper> },
          { path: '/messages', element: <SWrapper><Messages /></SWrapper> },
          { path: '/messages/:conversationId', element: <SWrapper><Messages /></SWrapper> },
          { path: '/communities', element: <SWrapper><Communities /></SWrapper> },
          { path: '/communities/:communityId', element: <SWrapper><CommunityDetail /></SWrapper> },
          { path: '/wallet', element: <SWrapper><Wallet /></SWrapper> },
          { path: '/notifications', element: <SWrapper><Notifications /></SWrapper> },
          { path: '/profile', element: <SWrapper><Profile /></SWrapper> },
          { path: '/profile/edit', element: <SWrapper><EditProfile /></SWrapper> },
          { path: '/buddies', element: <SWrapper><BuddiesPage /></SWrapper> },
          { path: '/buddies/find', element: <SWrapper><FindBuddy /></SWrapper> },
          { path: '/buddies/find/:username', element: <SWrapper><FindBuddyProfile /></SWrapper> },
          { path: '/buddies/messages', element: <SWrapper><BuddyMessages /></SWrapper> },
          { path: '/buddies/messages/:conversationId', element: <SWrapper><BuddyMessages /></SWrapper> },
          { path: '/settings', element: <SWrapper><Settings /></SWrapper> },
          { path: '/settings/:section', element: <SWrapper><SettingsSection /></SWrapper> },
          { path: '/settings/family/accept', element: <SWrapper><FamilyAccept /></SWrapper> },
          { path: '/health-insights', element: <SWrapper><HealthInsights /></SWrapper> },
          { path: '/workout-form', element: <SWrapper><WorkoutForm /></SWrapper> },
          { path: '/verification', element: <SWrapper><Verification /></SWrapper> },
          // Where "sign up as a trainer" moved: a professional role is granted
          // by a two-person verification decision, not chosen at registration.
          { path: '/verification/categories', element: <SWrapper><CategoryApplication /></SWrapper> },
          { path: '/applications', element: <SWrapper><ApplicationsPage /></SWrapper> },
          { path: '/analytics', element: <SWrapper><AnalyticsPage /></SWrapper> },
          { path: '/creator-insights', element: <SWrapper><CreatorInsightsPage /></SWrapper> },
          { path: '/countdowns', element: <SWrapper><CountdownsPage /></SWrapper> },
          { path: '/activities', element: <SWrapper><ActivitiesPage /></SWrapper> },
          { path: '/activities/new', element: <SWrapper><NewActivity /></SWrapper> },
          // Follow lists live inside the shell so they keep the sidebar, and
          // outrank the bare `/:username` profile route below by specificity.
          { path: '/:username/following', element: <SWrapper><FollowListScreen /></SWrapper> },
          { path: '/:username/followers', element: <SWrapper><FollowListScreen /></SWrapper> },
          // Canonical share deep-link for workout/activity rows.
          { path: '/app/analytics', element: <Navigate to="/analytics" replace /> },
        ],
      },
      { path: '/live/:liveId', element: <SWrapper><LiveRoom /></SWrapper> },
      { path: '/shops/:handle', element: <SWrapper><ShopDetail /></SWrapper> },
      { path: '/:username', element: <SWrapper><UserProfile /></SWrapper> },
      {
        element: <AdminGuard />,
        children: [
          {
            element: <AdminLayout />,
            children: [
              // `/admin` is the console's front door and now lands on the
              // overview. The platform-model console moved to /admin/models;
              // /admin/overview is kept because Sidebar deep-links to it.
              { path: '/admin', element: <SWrapper><AdminHome /></SWrapper> },
              { path: '/admin/overview', element: <SWrapper><AdminHome /></SWrapper> },
              { path: '/admin/models', element: <SWrapper><AdminDashboard /></SWrapper> },
              { path: '/admin/analytics', element: <SWrapper><AdminAnalytics /></SWrapper> },
              { path: '/admin/users', element: <SWrapper><AdminUsers /></SWrapper> },
              { path: '/admin/shops', element: <SWrapper><AdminShops /></SWrapper> },
              { path: '/admin/orders', element: <SWrapper><AdminOrders /></SWrapper> },
              { path: '/admin/order-cases', element: <SWrapper><AdminOrderCases /></SWrapper> },
              { path: '/admin/gyms', element: <SWrapper><AdminGyms /></SWrapper> },
              { path: '/admin/communities', element: <SWrapper><AdminCommunities /></SWrapper> },
              { path: '/admin/stations', element: <SWrapper><AdminStations /></SWrapper> },
              { path: '/admin/delivery', element: <SWrapper><AdminDelivery /></SWrapper> },
              { path: '/admin/wallet', element: <SWrapper><AdminWallet /></SWrapper> },
              { path: '/admin/moderation', element: <SWrapper><AdminModeration /></SWrapper> },
              { path: '/admin/appeals', element: <SWrapper><ModerationQueue initialTab="appeals" /></SWrapper> },
              { path: '/admin/approvals', element: <SWrapper><AdminApprovals /></SWrapper> },
              { path: '/admin/audit', element: <SWrapper><AdminAudit /></SWrapper> },
              { path: '/admin/email', element: <SWrapper><AdminEmail /></SWrapper> },
              { path: '/admin/staff', element: <SWrapper><AdminStaff /></SWrapper> },
              { path: '/admin/verification', element: <SWrapper><AdminVerification /></SWrapper> },
              { path: '/admin/event-organisers', element: <SWrapper><AdminEventOrganisers /></SWrapper> },
              { path: '/admin/guardians', element: <SWrapper><AdminGuardians /></SWrapper> },
            ],
          },
        ],
      },
    ],
  },
  { path: '*', element: <Navigate to="/" replace /> },
]);
