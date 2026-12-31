"""Country → currency resolution for location-aware pricing.

``Profile.location_country`` (set only when the user grants location consent)
drives which local currency wallet amounts are displayed and charged in. The
canonical token value is always USD internally; these helpers only control the
*display / charge* currency and the conversion rate applied at the boundary.

Africa-first map, with USD as the global fallback. Rates are configured
server-side via environment so they can be adjusted without a code deploy.
"""
from __future__ import annotations

from django.conf import settings

#: ISO 3166-1 alpha-2 country code → ISO 4217 currency code.
COUNTRY_CURRENCY_MAP: dict[str, str] = {
    'KE': 'KES', 'UG': 'UGX', 'TZ': 'TZS', 'RW': 'RWF', 'ET': 'ETB',
    'NG': 'NGN', 'GH': 'GHS', 'ZA': 'ZAR', 'EG': 'EGP', 'MA': 'MAD',
    'CM': 'XAF', 'CI': 'XOF', 'SN': 'XOF', 'ML': 'XOF', 'BF': 'XOF',
    'AO': 'AOA', 'MZ': 'MZN',
    'IN': 'INR', 'PK': 'PKR', 'BD': 'BDT', 'AE': 'AED', 'SA': 'SAR',
    'IL': 'ILS', 'TR': 'TRY',
    'GB': 'GBP', 'IE': 'EUR', 'DE': 'EUR', 'FR': 'EUR', 'ES': 'EUR',
    'IT': 'EUR', 'NL': 'EUR', 'BE': 'EUR', 'AT': 'EUR', 'PT': 'EUR',
    'SE': 'SEK', 'NO': 'NOK', 'DK': 'DKK', 'FI': 'EUR', 'PL': 'PLN',
    'US': 'USD', 'CA': 'CAD', 'MX': 'MXN', 'BR': 'BRL', 'AR': 'ARS',
    'AU': 'AUD', 'NZ': 'NZD', 'JP': 'JPY', 'SG': 'SGD', 'HK': 'HKD',
    'CN': 'CNY', 'KR': 'KRW', 'TW': 'TWD',
}

#: Fallback when the user has not granted location consent or the country is
#: unknown. Matches the historical default (KES first market, USD otherwise).
DEFAULT_LOCAL_CURRENCY = 'KES'


def currency_for_country(country: str | None) -> str:
    """Return the display currency for a country code (USD fallback)."""
    if not country:
        return 'USD'
    return COUNTRY_CURRENCY_MAP.get(country.strip().upper(), 'USD')


def local_currency_for_profile(profile) -> tuple[str, str | None]:
    """(currency, country_code) for a profile, honouring location consent.

    Location is only used when ``location_consent`` is True — otherwise we
    fall back to USD display rather than assuming a silently-tracked country.
    """
    country = getattr(profile, 'location_country', '') or ''
    consent = bool(getattr(profile, 'location_consent', False))
    if not (consent and country):
        return 'USD', None
    return currency_for_country(country), country.upper()


def conversion_rate_for(currency: str) -> float:
    """USD → local currency rate for the given currency code."""
    rates_env = getattr(settings, 'CURRENCY_RATES_USD', '') or ''
    if rates_env:
        for pair in str(rates_env).split(','):
            if '=' in pair:
                code, value = pair.split('=', 1)
                if code.strip().upper() == currency.upper():
                    try:
                        return float(value.strip())
                    except ValueError:
                        break
    cur = (currency or 'USD').upper()
    if cur == 'KES':
        return float(getattr(settings, 'KES_PER_USD', 129.5))
    if cur in ('USD', 'EUR', 'GBP'):
        return 1.0
    # Unknown currency: present USD figures rather than guessing a rate.
    return 1.0