// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_RegisterPayload _$RegisterPayloadFromJson(Map<String, dynamic> json) =>
    _RegisterPayload(
      email: json['email'] as String,
      phone: json['phone'] as String?,
      password: json['password'] as String,
      dob: json['dob'] as String,
      username: json['username'] as String,
      displayName: json['display_name'] as String,
      acceptedTerms: json['accepted_terms'] as bool,
      acceptedPrivacy: json['accepted_privacy'] as bool,
      acceptedGuidelines: json['accepted_guidelines'] as bool,
      is16Plus: json['is_16_plus'] as bool,
      guardianName: json['guardian_name'] as String?,
      guardianEmail: json['guardian_email'] as String?,
      guardianPhone: json['guardian_phone'] as String?,
    );

Map<String, dynamic> _$RegisterPayloadToJson(_RegisterPayload instance) =>
    <String, dynamic>{
      'email': instance.email,
      'phone': ?instance.phone,
      'password': instance.password,
      'dob': instance.dob,
      'username': instance.username,
      'display_name': instance.displayName,
      'accepted_terms': instance.acceptedTerms,
      'accepted_privacy': instance.acceptedPrivacy,
      'accepted_guidelines': instance.acceptedGuidelines,
      'is_16_plus': instance.is16Plus,
      'guardian_name': ?instance.guardianName,
      'guardian_email': ?instance.guardianEmail,
      'guardian_phone': ?instance.guardianPhone,
    };

_LoginPayload _$LoginPayloadFromJson(Map<String, dynamic> json) =>
    _LoginPayload(
      email: json['email'] as String,
      password: json['password'] as String,
      rememberMe: json['remember_me'] as bool? ?? false,
      reactivate: json['reactivate'] as bool? ?? false,
    );

Map<String, dynamic> _$LoginPayloadToJson(_LoginPayload instance) =>
    <String, dynamic>{
      'email': instance.email,
      'password': instance.password,
      'remember_me': instance.rememberMe,
      'reactivate': instance.reactivate,
    };

_LoginInitResponse _$LoginInitResponseFromJson(Map<String, dynamic> json) =>
    _LoginInitResponse(
      requireOtp: json['require_otp'] as bool,
      loginToken: json['login_token'] as String,
      maskedEmail: json['masked_email'] as String,
    );

Map<String, dynamic> _$LoginInitResponseToJson(_LoginInitResponse instance) =>
    <String, dynamic>{
      'require_otp': instance.requireOtp,
      'login_token': instance.loginToken,
      'masked_email': instance.maskedEmail,
    };

_LoginOTPResponse _$LoginOTPResponseFromJson(Map<String, dynamic> json) =>
    _LoginOTPResponse(
      access: json['access'] as String?,
      refresh: json['refresh'] as String?,
      user: json['user'] == null
          ? null
          : User.fromJson(json['user'] as Map<String, dynamic>),
      profile: json['profile'] == null
          ? null
          : Profile.fromJson(json['profile'] as Map<String, dynamic>),
      newDevice: json['new_device'] as bool? ?? false,
      requireTotp: json['require_totp'] as bool? ?? false,
      tempToken: json['temp_token'] as String?,
      requireOtp: json['require_otp'] as bool? ?? false,
      loginToken: json['login_token'] as String?,
      maskedEmail: json['masked_email'] as String?,
      mfaEnrolmentPending: json['mfa_enrolment_pending'] as bool? ?? false,
      requireAgeSetup: json['require_age_setup'] as bool? ?? false,
      onboardingRequired: json['onboarding_required'] as bool? ?? false,
      requireActivation: json['require_activation'] as bool? ?? false,
      activationEmail: json['email'] as String?,
    );

Map<String, dynamic> _$LoginOTPResponseToJson(_LoginOTPResponse instance) =>
    <String, dynamic>{
      'access': instance.access,
      'refresh': instance.refresh,
      'user': instance.user,
      'profile': instance.profile,
      'new_device': instance.newDevice,
      'require_totp': instance.requireTotp,
      'temp_token': instance.tempToken,
      'require_otp': instance.requireOtp,
      'login_token': instance.loginToken,
      'masked_email': instance.maskedEmail,
      'mfa_enrolment_pending': instance.mfaEnrolmentPending,
      'require_age_setup': instance.requireAgeSetup,
      'onboarding_required': instance.onboardingRequired,
      'require_activation': instance.requireActivation,
      'email': instance.activationEmail,
    };

_RegisterResponse _$RegisterResponseFromJson(Map<String, dynamic> json) =>
    _RegisterResponse(
      registrationToken: json['registration_token'] as String,
      email: json['email'] as String,
      userId: json['user_id'] as String,
      message: json['message'] as String,
    );

Map<String, dynamic> _$RegisterResponseToJson(_RegisterResponse instance) =>
    <String, dynamic>{
      'registration_token': instance.registrationToken,
      'email': instance.email,
      'user_id': instance.userId,
      'message': instance.message,
    };

_TOTPSetupResponse _$TOTPSetupResponseFromJson(Map<String, dynamic> json) =>
    _TOTPSetupResponse(
      secret: json['secret'] as String,
      provisioningUri: json['provisioning_uri'] as String,
      qrCode: json['qr_code'] as String,
    );

Map<String, dynamic> _$TOTPSetupResponseToJson(_TOTPSetupResponse instance) =>
    <String, dynamic>{
      'secret': instance.secret,
      'provisioning_uri': instance.provisioningUri,
      'qr_code': instance.qrCode,
    };

_TOTPChallengeInitResponse _$TOTPChallengeInitResponseFromJson(
  Map<String, dynamic> json,
) => _TOTPChallengeInitResponse(
  requireTotp: json['require_totp'] as bool,
  tempToken: json['temp_token'] as String,
);

Map<String, dynamic> _$TOTPChallengeInitResponseToJson(
  _TOTPChallengeInitResponse instance,
) => <String, dynamic>{
  'require_totp': instance.requireTotp,
  'temp_token': instance.tempToken,
};

_TOTPChallengeResponse _$TOTPChallengeResponseFromJson(
  Map<String, dynamic> json,
) => _TOTPChallengeResponse(
  access: json['access'] as String,
  refresh: json['refresh'] as String,
  user: User.fromJson(json['user'] as Map<String, dynamic>),
  profile: Profile.fromJson(json['profile'] as Map<String, dynamic>),
);

Map<String, dynamic> _$TOTPChallengeResponseToJson(
  _TOTPChallengeResponse instance,
) => <String, dynamic>{
  'access': instance.access,
  'refresh': instance.refresh,
  'user': instance.user,
  'profile': instance.profile,
};

_OTPSerializer _$OTPSerializerFromJson(Map<String, dynamic> json) =>
    _OTPSerializer(
      otp: json['otp'] as String,
      channel: json['channel'] as String?,
    );

Map<String, dynamic> _$OTPSerializerToJson(_OTPSerializer instance) =>
    <String, dynamic>{'otp': instance.otp, 'channel': instance.channel};

_RegistrationOTPSerializer _$RegistrationOTPSerializerFromJson(
  Map<String, dynamic> json,
) => _RegistrationOTPSerializer(
  registrationToken: json['registrationToken'] as String,
  otp: json['otp'] as String,
);

Map<String, dynamic> _$RegistrationOTPSerializerToJson(
  _RegistrationOTPSerializer instance,
) => <String, dynamic>{
  'registrationToken': instance.registrationToken,
  'otp': instance.otp,
};

_LoginOTPSerializer _$LoginOTPSerializerFromJson(Map<String, dynamic> json) =>
    _LoginOTPSerializer(
      loginToken: json['login_token'] as String,
      otp: json['otp'] as String,
      rememberMe: json['remember_me'] as bool? ?? false,
    );

Map<String, dynamic> _$LoginOTPSerializerToJson(_LoginOTPSerializer instance) =>
    <String, dynamic>{
      'login_token': instance.loginToken,
      'otp': instance.otp,
      'remember_me': instance.rememberMe,
    };

_PasswordResetRequest _$PasswordResetRequestFromJson(
  Map<String, dynamic> json,
) => _PasswordResetRequest(email: json['email'] as String);

Map<String, dynamic> _$PasswordResetRequestToJson(
  _PasswordResetRequest instance,
) => <String, dynamic>{'email': instance.email};

_PasswordResetConfirm _$PasswordResetConfirmFromJson(
  Map<String, dynamic> json,
) => _PasswordResetConfirm(
  email: json['email'] as String,
  token: json['token'] as String,
  newPassword: json['new_password'] as String,
);

Map<String, dynamic> _$PasswordResetConfirmToJson(
  _PasswordResetConfirm instance,
) => <String, dynamic>{
  'email': instance.email,
  'token': instance.token,
  'new_password': instance.newPassword,
};

_ChangePasswordPayload _$ChangePasswordPayloadFromJson(
  Map<String, dynamic> json,
) => _ChangePasswordPayload(
  currentPassword: json['currentPassword'] as String,
  newPassword: json['newPassword'] as String,
);

Map<String, dynamic> _$ChangePasswordPayloadToJson(
  _ChangePasswordPayload instance,
) => <String, dynamic>{
  'currentPassword': instance.currentPassword,
  'newPassword': instance.newPassword,
};

_VerifyAgeResponse _$VerifyAgeResponseFromJson(Map<String, dynamic> json) =>
    _VerifyAgeResponse(
      age: (json['age'] as num?)?.toInt() ?? 0,
      isAdult: json['isAdult'] as bool? ?? false,
      is16Plus: json['is16Plus'] as bool? ?? false,
      doBHash: json['dob_hash'] as String? ?? '',
    );

Map<String, dynamic> _$VerifyAgeResponseToJson(_VerifyAgeResponse instance) =>
    <String, dynamic>{
      'age': instance.age,
      'isAdult': instance.isAdult,
      'is16Plus': instance.is16Plus,
      'dob_hash': instance.doBHash,
    };
