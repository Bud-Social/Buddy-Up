/// <reference types="vite/client" />
/// <reference types="vite-plugin-pwa/client" />

declare const __BUILD_TIME__: string;

interface ImportMetaEnv {
  readonly VITE_API_BASE_URL: string;
  readonly VITE_API_BASE_URL_2: string;
  readonly VITE_WS_BASE_URL: string;
  readonly VITE_WS_BASE_URL_2: string;
  readonly VITE_AGORA_APP_ID: string;
  readonly VITE_GOOGLE_MAPS_KEY: string;
  readonly VITE_CLOUDINARY_CLOUD_NAME: string;
  readonly VITE_FLUTTERWAVE_PUBLIC_KEY: string;
  readonly VITE_FUNDRAISER_URL?: string;
  readonly VITE_PLEDGE_FORM_URL?: string;
  readonly VITE_GYM_SUITE_FORM_URL?: string;
  readonly VITE_TRAINER_INTAKE_FORM_URL?: string;
  readonly VITE_PARTNERSHIP_FORM_URL?: string;
  readonly VITE_INVESTOR_FORM_URL?: string;
  /** Two-letter country code of the visitor (see useVisitorCountry). */
  readonly VITE_USER_COUNTRY?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}

interface FlutterwaveCheckoutConfig {
  public_key: string;
  tx_ref: string;
  amount: number;
  currency: string;
  payment_options: string;
  /** Present when the gym bought a recurring monthly plan — Flutterwave bills the card automatically. */
  payment_plan?: string;
  customer: {
    email: string;
    phone_number?: string;
    name: string;
  };
  callback: (response: { transaction_id: string; tx_ref: string; status: string }) => void;
  onclose: () => void;
  customizations: {
    title: string;
    description: string;
    logo: string;
  };
}

interface Window {
  FlutterwaveCheckout: (config: FlutterwaveCheckoutConfig) => void;
}
