// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'messaging.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ParticipantData {

@JsonKey(name: 'user_id') String get userId; String get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;@JsonKey(name: 'verification_status') String get verificationStatus; String get role;
/// Create a copy of ParticipantData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ParticipantDataCopyWith<ParticipantData> get copyWith => _$ParticipantDataCopyWithImpl<ParticipantData>(this as ParticipantData, _$identity);

  /// Serializes this ParticipantData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ParticipantData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.role, role) || other.role == role));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus,role);

@override
String toString() {
  return 'ParticipantData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus, role: $role)';
}


}

/// @nodoc
abstract mixin class $ParticipantDataCopyWith<$Res>  {
  factory $ParticipantDataCopyWith(ParticipantData value, $Res Function(ParticipantData) _then) = _$ParticipantDataCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus, String role
});




}
/// @nodoc
class _$ParticipantDataCopyWithImpl<$Res>
    implements $ParticipantDataCopyWith<$Res> {
  _$ParticipantDataCopyWithImpl(this._self, this._then);

  final ParticipantData _self;
  final $Res Function(ParticipantData) _then;

/// Create a copy of ParticipantData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,Object? role = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ParticipantData].
extension ParticipantDataPatterns on ParticipantData {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ParticipantData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ParticipantData() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ParticipantData value)  $default,){
final _that = this;
switch (_that) {
case _ParticipantData():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ParticipantData value)?  $default,){
final _that = this;
switch (_that) {
case _ParticipantData() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus,  String role)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ParticipantData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.role);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus,  String role)  $default,) {final _that = this;
switch (_that) {
case _ParticipantData():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.role);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus,  String role)?  $default,) {final _that = this;
switch (_that) {
case _ParticipantData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.role);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ParticipantData implements ParticipantData {
  const _ParticipantData({@JsonKey(name: 'user_id') this.userId = '', required this.username, @JsonKey(name: 'display_name') required this.displayName, @JsonKey(name: 'avatar_url') this.avatarUrl = '', @JsonKey(name: 'verification_status') this.verificationStatus = 'none', this.role = ''});
  factory _ParticipantData.fromJson(Map<String, dynamic> json) => _$ParticipantDataFromJson(json);

@override@JsonKey(name: 'user_id') final  String userId;
@override final  String username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey(name: 'verification_status') final  String verificationStatus;
@override@JsonKey() final  String role;

/// Create a copy of ParticipantData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ParticipantDataCopyWith<_ParticipantData> get copyWith => __$ParticipantDataCopyWithImpl<_ParticipantData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ParticipantDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ParticipantData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.role, role) || other.role == role));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus,role);

@override
String toString() {
  return 'ParticipantData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus, role: $role)';
}


}

/// @nodoc
abstract mixin class _$ParticipantDataCopyWith<$Res> implements $ParticipantDataCopyWith<$Res> {
  factory _$ParticipantDataCopyWith(_ParticipantData value, $Res Function(_ParticipantData) _then) = __$ParticipantDataCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus, String role
});




}
/// @nodoc
class __$ParticipantDataCopyWithImpl<$Res>
    implements _$ParticipantDataCopyWith<$Res> {
  __$ParticipantDataCopyWithImpl(this._self, this._then);

  final _ParticipantData _self;
  final $Res Function(_ParticipantData) _then;

/// Create a copy of ParticipantData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,Object? role = null,}) {
  return _then(_ParticipantData(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LastMessageData {

 String get body;@JsonKey(name: 'message_type') String get messageType;@JsonKey(name: 'media_url') String get mediaUrl;@JsonKey(name: 'sender_name') String get senderName;
/// Create a copy of LastMessageData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LastMessageDataCopyWith<LastMessageData> get copyWith => _$LastMessageDataCopyWithImpl<LastMessageData>(this as LastMessageData, _$identity);

  /// Serializes this LastMessageData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LastMessageData&&(identical(other.body, body) || other.body == body)&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.senderName, senderName) || other.senderName == senderName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,body,messageType,mediaUrl,senderName);

@override
String toString() {
  return 'LastMessageData(body: $body, messageType: $messageType, mediaUrl: $mediaUrl, senderName: $senderName)';
}


}

/// @nodoc
abstract mixin class $LastMessageDataCopyWith<$Res>  {
  factory $LastMessageDataCopyWith(LastMessageData value, $Res Function(LastMessageData) _then) = _$LastMessageDataCopyWithImpl;
@useResult
$Res call({
 String body,@JsonKey(name: 'message_type') String messageType,@JsonKey(name: 'media_url') String mediaUrl,@JsonKey(name: 'sender_name') String senderName
});




}
/// @nodoc
class _$LastMessageDataCopyWithImpl<$Res>
    implements $LastMessageDataCopyWith<$Res> {
  _$LastMessageDataCopyWithImpl(this._self, this._then);

  final LastMessageData _self;
  final $Res Function(LastMessageData) _then;

/// Create a copy of LastMessageData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? body = null,Object? messageType = null,Object? mediaUrl = null,Object? senderName = null,}) {
  return _then(_self.copyWith(
body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LastMessageData].
extension LastMessageDataPatterns on LastMessageData {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LastMessageData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LastMessageData() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LastMessageData value)  $default,){
final _that = this;
switch (_that) {
case _LastMessageData():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LastMessageData value)?  $default,){
final _that = this;
switch (_that) {
case _LastMessageData() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String body, @JsonKey(name: 'message_type')  String messageType, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'sender_name')  String senderName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LastMessageData() when $default != null:
return $default(_that.body,_that.messageType,_that.mediaUrl,_that.senderName);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String body, @JsonKey(name: 'message_type')  String messageType, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'sender_name')  String senderName)  $default,) {final _that = this;
switch (_that) {
case _LastMessageData():
return $default(_that.body,_that.messageType,_that.mediaUrl,_that.senderName);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String body, @JsonKey(name: 'message_type')  String messageType, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'sender_name')  String senderName)?  $default,) {final _that = this;
switch (_that) {
case _LastMessageData() when $default != null:
return $default(_that.body,_that.messageType,_that.mediaUrl,_that.senderName);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LastMessageData implements LastMessageData {
  const _LastMessageData({this.body = '', @JsonKey(name: 'message_type') this.messageType = 'text', @JsonKey(name: 'media_url') this.mediaUrl = '', @JsonKey(name: 'sender_name') this.senderName = ''});
  factory _LastMessageData.fromJson(Map<String, dynamic> json) => _$LastMessageDataFromJson(json);

@override@JsonKey() final  String body;
@override@JsonKey(name: 'message_type') final  String messageType;
@override@JsonKey(name: 'media_url') final  String mediaUrl;
@override@JsonKey(name: 'sender_name') final  String senderName;

/// Create a copy of LastMessageData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LastMessageDataCopyWith<_LastMessageData> get copyWith => __$LastMessageDataCopyWithImpl<_LastMessageData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LastMessageDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LastMessageData&&(identical(other.body, body) || other.body == body)&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.senderName, senderName) || other.senderName == senderName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,body,messageType,mediaUrl,senderName);

@override
String toString() {
  return 'LastMessageData(body: $body, messageType: $messageType, mediaUrl: $mediaUrl, senderName: $senderName)';
}


}

/// @nodoc
abstract mixin class _$LastMessageDataCopyWith<$Res> implements $LastMessageDataCopyWith<$Res> {
  factory _$LastMessageDataCopyWith(_LastMessageData value, $Res Function(_LastMessageData) _then) = __$LastMessageDataCopyWithImpl;
@override @useResult
$Res call({
 String body,@JsonKey(name: 'message_type') String messageType,@JsonKey(name: 'media_url') String mediaUrl,@JsonKey(name: 'sender_name') String senderName
});




}
/// @nodoc
class __$LastMessageDataCopyWithImpl<$Res>
    implements _$LastMessageDataCopyWith<$Res> {
  __$LastMessageDataCopyWithImpl(this._self, this._then);

  final _LastMessageData _self;
  final $Res Function(_LastMessageData) _then;

/// Create a copy of LastMessageData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? body = null,Object? messageType = null,Object? mediaUrl = null,Object? senderName = null,}) {
  return _then(_LastMessageData(
body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$Conversation {

 String get id;@JsonKey(name: 'is_group') bool get isGroup;@JsonKey(name: 'is_community') bool get isCommunity;@JsonKey(name: 'group_name') String get groupName;@JsonKey(name: 'group_avatar_url') String get groupAvatarUrl;@JsonKey(name: 'group_gym_id') String? get groupGymId;@JsonKey(name: 'sub_channel') String get subChannel;@JsonKey(name: 'call_in_progress') bool get callInProgress;@JsonKey(name: 'is_archived') bool get isArchived;@JsonKey(name: 'is_muted') bool get isMuted;@JsonKey(name: 'is_pinned') bool get isPinned; String get description;@JsonKey(name: 'cover_url') String get coverUrl;@JsonKey(name: 'invite_code') String get inviteCode;@JsonKey(name: 'is_public') bool get isPublic;@JsonKey(name: 'participants_data') List<ParticipantData> get participantsData;/// Roster size. Always exposed — it is the only member signal a non-member
/// gets, because `participants_data` comes back empty for them. Never infer
/// the count from `participantsData.length`.
@JsonKey(name: 'member_count') int get memberCount;@JsonKey(name: 'unread_count') int get unreadCount;@JsonKey(name: 'membership_role') String? get membershipRole;@JsonKey(name: 'last_message') LastMessageData? get lastMessage;@JsonKey(name: 'last_message_at') String? get lastMessageAt;/// Where the thread came from: 'direct' | 'discovery' | 'buddy' |
/// 'group' | 'community'.
 String get origin;/// Set once the thread has been promoted to a buddy relationship.
@JsonKey(name: 'promoted_at') String? get promotedAt;/// Whether the viewer may still turn this DM into a buddy relationship.
 bool get promotable;/// Pending | accepted | declined — null when no promotion was ever asked for.
@JsonKey(name: 'promotion_status') String? get promotionStatus;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConversationCopyWith<Conversation> get copyWith => _$ConversationCopyWithImpl<Conversation>(this as Conversation, _$identity);

  /// Serializes this Conversation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.isGroup, isGroup) || other.isGroup == isGroup)&&(identical(other.isCommunity, isCommunity) || other.isCommunity == isCommunity)&&(identical(other.groupName, groupName) || other.groupName == groupName)&&(identical(other.groupAvatarUrl, groupAvatarUrl) || other.groupAvatarUrl == groupAvatarUrl)&&(identical(other.groupGymId, groupGymId) || other.groupGymId == groupGymId)&&(identical(other.subChannel, subChannel) || other.subChannel == subChannel)&&(identical(other.callInProgress, callInProgress) || other.callInProgress == callInProgress)&&(identical(other.isArchived, isArchived) || other.isArchived == isArchived)&&(identical(other.isMuted, isMuted) || other.isMuted == isMuted)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.description, description) || other.description == description)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.inviteCode, inviteCode) || other.inviteCode == inviteCode)&&(identical(other.isPublic, isPublic) || other.isPublic == isPublic)&&const DeepCollectionEquality().equals(other.participantsData, participantsData)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.membershipRole, membershipRole) || other.membershipRole == membershipRole)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.promotedAt, promotedAt) || other.promotedAt == promotedAt)&&(identical(other.promotable, promotable) || other.promotable == promotable)&&(identical(other.promotionStatus, promotionStatus) || other.promotionStatus == promotionStatus)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,isGroup,isCommunity,groupName,groupAvatarUrl,groupGymId,subChannel,callInProgress,isArchived,isMuted,isPinned,description,coverUrl,inviteCode,isPublic,const DeepCollectionEquality().hash(participantsData),memberCount,unreadCount,membershipRole,lastMessage,lastMessageAt,origin,promotedAt,promotable,promotionStatus,createdAt]);

@override
String toString() {
  return 'Conversation(id: $id, isGroup: $isGroup, isCommunity: $isCommunity, groupName: $groupName, groupAvatarUrl: $groupAvatarUrl, groupGymId: $groupGymId, subChannel: $subChannel, callInProgress: $callInProgress, isArchived: $isArchived, isMuted: $isMuted, isPinned: $isPinned, description: $description, coverUrl: $coverUrl, inviteCode: $inviteCode, isPublic: $isPublic, participantsData: $participantsData, memberCount: $memberCount, unreadCount: $unreadCount, membershipRole: $membershipRole, lastMessage: $lastMessage, lastMessageAt: $lastMessageAt, origin: $origin, promotedAt: $promotedAt, promotable: $promotable, promotionStatus: $promotionStatus, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $ConversationCopyWith<$Res>  {
  factory $ConversationCopyWith(Conversation value, $Res Function(Conversation) _then) = _$ConversationCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'is_group') bool isGroup,@JsonKey(name: 'is_community') bool isCommunity,@JsonKey(name: 'group_name') String groupName,@JsonKey(name: 'group_avatar_url') String groupAvatarUrl,@JsonKey(name: 'group_gym_id') String? groupGymId,@JsonKey(name: 'sub_channel') String subChannel,@JsonKey(name: 'call_in_progress') bool callInProgress,@JsonKey(name: 'is_archived') bool isArchived,@JsonKey(name: 'is_muted') bool isMuted,@JsonKey(name: 'is_pinned') bool isPinned, String description,@JsonKey(name: 'cover_url') String coverUrl,@JsonKey(name: 'invite_code') String inviteCode,@JsonKey(name: 'is_public') bool isPublic,@JsonKey(name: 'participants_data') List<ParticipantData> participantsData,@JsonKey(name: 'member_count') int memberCount,@JsonKey(name: 'unread_count') int unreadCount,@JsonKey(name: 'membership_role') String? membershipRole,@JsonKey(name: 'last_message') LastMessageData? lastMessage,@JsonKey(name: 'last_message_at') String? lastMessageAt, String origin,@JsonKey(name: 'promoted_at') String? promotedAt, bool promotable,@JsonKey(name: 'promotion_status') String? promotionStatus,@JsonKey(name: 'created_at') String createdAt
});


$LastMessageDataCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class _$ConversationCopyWithImpl<$Res>
    implements $ConversationCopyWith<$Res> {
  _$ConversationCopyWithImpl(this._self, this._then);

  final Conversation _self;
  final $Res Function(Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? isGroup = null,Object? isCommunity = null,Object? groupName = null,Object? groupAvatarUrl = null,Object? groupGymId = freezed,Object? subChannel = null,Object? callInProgress = null,Object? isArchived = null,Object? isMuted = null,Object? isPinned = null,Object? description = null,Object? coverUrl = null,Object? inviteCode = null,Object? isPublic = null,Object? participantsData = null,Object? memberCount = null,Object? unreadCount = null,Object? membershipRole = freezed,Object? lastMessage = freezed,Object? lastMessageAt = freezed,Object? origin = null,Object? promotedAt = freezed,Object? promotable = null,Object? promotionStatus = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,isGroup: null == isGroup ? _self.isGroup : isGroup // ignore: cast_nullable_to_non_nullable
as bool,isCommunity: null == isCommunity ? _self.isCommunity : isCommunity // ignore: cast_nullable_to_non_nullable
as bool,groupName: null == groupName ? _self.groupName : groupName // ignore: cast_nullable_to_non_nullable
as String,groupAvatarUrl: null == groupAvatarUrl ? _self.groupAvatarUrl : groupAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,groupGymId: freezed == groupGymId ? _self.groupGymId : groupGymId // ignore: cast_nullable_to_non_nullable
as String?,subChannel: null == subChannel ? _self.subChannel : subChannel // ignore: cast_nullable_to_non_nullable
as String,callInProgress: null == callInProgress ? _self.callInProgress : callInProgress // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isMuted: null == isMuted ? _self.isMuted : isMuted // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,inviteCode: null == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String,isPublic: null == isPublic ? _self.isPublic : isPublic // ignore: cast_nullable_to_non_nullable
as bool,participantsData: null == participantsData ? _self.participantsData : participantsData // ignore: cast_nullable_to_non_nullable
as List<ParticipantData>,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,membershipRole: freezed == membershipRole ? _self.membershipRole : membershipRole // ignore: cast_nullable_to_non_nullable
as String?,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as LastMessageData?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as String?,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as String,promotedAt: freezed == promotedAt ? _self.promotedAt : promotedAt // ignore: cast_nullable_to_non_nullable
as String?,promotable: null == promotable ? _self.promotable : promotable // ignore: cast_nullable_to_non_nullable
as bool,promotionStatus: freezed == promotionStatus ? _self.promotionStatus : promotionStatus // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LastMessageDataCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $LastMessageDataCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// Adds pattern-matching-related methods to [Conversation].
extension ConversationPatterns on Conversation {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Conversation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Conversation value)  $default,){
final _that = this;
switch (_that) {
case _Conversation():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Conversation value)?  $default,){
final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'is_group')  bool isGroup, @JsonKey(name: 'is_community')  bool isCommunity, @JsonKey(name: 'group_name')  String groupName, @JsonKey(name: 'group_avatar_url')  String groupAvatarUrl, @JsonKey(name: 'group_gym_id')  String? groupGymId, @JsonKey(name: 'sub_channel')  String subChannel, @JsonKey(name: 'call_in_progress')  bool callInProgress, @JsonKey(name: 'is_archived')  bool isArchived, @JsonKey(name: 'is_muted')  bool isMuted, @JsonKey(name: 'is_pinned')  bool isPinned,  String description, @JsonKey(name: 'cover_url')  String coverUrl, @JsonKey(name: 'invite_code')  String inviteCode, @JsonKey(name: 'is_public')  bool isPublic, @JsonKey(name: 'participants_data')  List<ParticipantData> participantsData, @JsonKey(name: 'member_count')  int memberCount, @JsonKey(name: 'unread_count')  int unreadCount, @JsonKey(name: 'membership_role')  String? membershipRole, @JsonKey(name: 'last_message')  LastMessageData? lastMessage, @JsonKey(name: 'last_message_at')  String? lastMessageAt,  String origin, @JsonKey(name: 'promoted_at')  String? promotedAt,  bool promotable, @JsonKey(name: 'promotion_status')  String? promotionStatus, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.isGroup,_that.isCommunity,_that.groupName,_that.groupAvatarUrl,_that.groupGymId,_that.subChannel,_that.callInProgress,_that.isArchived,_that.isMuted,_that.isPinned,_that.description,_that.coverUrl,_that.inviteCode,_that.isPublic,_that.participantsData,_that.memberCount,_that.unreadCount,_that.membershipRole,_that.lastMessage,_that.lastMessageAt,_that.origin,_that.promotedAt,_that.promotable,_that.promotionStatus,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'is_group')  bool isGroup, @JsonKey(name: 'is_community')  bool isCommunity, @JsonKey(name: 'group_name')  String groupName, @JsonKey(name: 'group_avatar_url')  String groupAvatarUrl, @JsonKey(name: 'group_gym_id')  String? groupGymId, @JsonKey(name: 'sub_channel')  String subChannel, @JsonKey(name: 'call_in_progress')  bool callInProgress, @JsonKey(name: 'is_archived')  bool isArchived, @JsonKey(name: 'is_muted')  bool isMuted, @JsonKey(name: 'is_pinned')  bool isPinned,  String description, @JsonKey(name: 'cover_url')  String coverUrl, @JsonKey(name: 'invite_code')  String inviteCode, @JsonKey(name: 'is_public')  bool isPublic, @JsonKey(name: 'participants_data')  List<ParticipantData> participantsData, @JsonKey(name: 'member_count')  int memberCount, @JsonKey(name: 'unread_count')  int unreadCount, @JsonKey(name: 'membership_role')  String? membershipRole, @JsonKey(name: 'last_message')  LastMessageData? lastMessage, @JsonKey(name: 'last_message_at')  String? lastMessageAt,  String origin, @JsonKey(name: 'promoted_at')  String? promotedAt,  bool promotable, @JsonKey(name: 'promotion_status')  String? promotionStatus, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _Conversation():
return $default(_that.id,_that.isGroup,_that.isCommunity,_that.groupName,_that.groupAvatarUrl,_that.groupGymId,_that.subChannel,_that.callInProgress,_that.isArchived,_that.isMuted,_that.isPinned,_that.description,_that.coverUrl,_that.inviteCode,_that.isPublic,_that.participantsData,_that.memberCount,_that.unreadCount,_that.membershipRole,_that.lastMessage,_that.lastMessageAt,_that.origin,_that.promotedAt,_that.promotable,_that.promotionStatus,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'is_group')  bool isGroup, @JsonKey(name: 'is_community')  bool isCommunity, @JsonKey(name: 'group_name')  String groupName, @JsonKey(name: 'group_avatar_url')  String groupAvatarUrl, @JsonKey(name: 'group_gym_id')  String? groupGymId, @JsonKey(name: 'sub_channel')  String subChannel, @JsonKey(name: 'call_in_progress')  bool callInProgress, @JsonKey(name: 'is_archived')  bool isArchived, @JsonKey(name: 'is_muted')  bool isMuted, @JsonKey(name: 'is_pinned')  bool isPinned,  String description, @JsonKey(name: 'cover_url')  String coverUrl, @JsonKey(name: 'invite_code')  String inviteCode, @JsonKey(name: 'is_public')  bool isPublic, @JsonKey(name: 'participants_data')  List<ParticipantData> participantsData, @JsonKey(name: 'member_count')  int memberCount, @JsonKey(name: 'unread_count')  int unreadCount, @JsonKey(name: 'membership_role')  String? membershipRole, @JsonKey(name: 'last_message')  LastMessageData? lastMessage, @JsonKey(name: 'last_message_at')  String? lastMessageAt,  String origin, @JsonKey(name: 'promoted_at')  String? promotedAt,  bool promotable, @JsonKey(name: 'promotion_status')  String? promotionStatus, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Conversation() when $default != null:
return $default(_that.id,_that.isGroup,_that.isCommunity,_that.groupName,_that.groupAvatarUrl,_that.groupGymId,_that.subChannel,_that.callInProgress,_that.isArchived,_that.isMuted,_that.isPinned,_that.description,_that.coverUrl,_that.inviteCode,_that.isPublic,_that.participantsData,_that.memberCount,_that.unreadCount,_that.membershipRole,_that.lastMessage,_that.lastMessageAt,_that.origin,_that.promotedAt,_that.promotable,_that.promotionStatus,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Conversation implements Conversation {
  const _Conversation({required this.id, @JsonKey(name: 'is_group') this.isGroup = false, @JsonKey(name: 'is_community') this.isCommunity = false, @JsonKey(name: 'group_name') this.groupName = '', @JsonKey(name: 'group_avatar_url') this.groupAvatarUrl = '', @JsonKey(name: 'group_gym_id') this.groupGymId, @JsonKey(name: 'sub_channel') this.subChannel = '', @JsonKey(name: 'call_in_progress') this.callInProgress = false, @JsonKey(name: 'is_archived') this.isArchived = false, @JsonKey(name: 'is_muted') this.isMuted = false, @JsonKey(name: 'is_pinned') this.isPinned = false, this.description = '', @JsonKey(name: 'cover_url') this.coverUrl = '', @JsonKey(name: 'invite_code') this.inviteCode = '', @JsonKey(name: 'is_public') this.isPublic = false, @JsonKey(name: 'participants_data') final  List<ParticipantData> participantsData = const <ParticipantData>[], @JsonKey(name: 'member_count') this.memberCount = 0, @JsonKey(name: 'unread_count') this.unreadCount = 0, @JsonKey(name: 'membership_role') this.membershipRole, @JsonKey(name: 'last_message') this.lastMessage, @JsonKey(name: 'last_message_at') this.lastMessageAt, this.origin = 'direct', @JsonKey(name: 'promoted_at') this.promotedAt, this.promotable = false, @JsonKey(name: 'promotion_status') this.promotionStatus, @JsonKey(name: 'created_at') this.createdAt = ''}): _participantsData = participantsData;
  factory _Conversation.fromJson(Map<String, dynamic> json) => _$ConversationFromJson(json);

@override final  String id;
@override@JsonKey(name: 'is_group') final  bool isGroup;
@override@JsonKey(name: 'is_community') final  bool isCommunity;
@override@JsonKey(name: 'group_name') final  String groupName;
@override@JsonKey(name: 'group_avatar_url') final  String groupAvatarUrl;
@override@JsonKey(name: 'group_gym_id') final  String? groupGymId;
@override@JsonKey(name: 'sub_channel') final  String subChannel;
@override@JsonKey(name: 'call_in_progress') final  bool callInProgress;
@override@JsonKey(name: 'is_archived') final  bool isArchived;
@override@JsonKey(name: 'is_muted') final  bool isMuted;
@override@JsonKey(name: 'is_pinned') final  bool isPinned;
@override@JsonKey() final  String description;
@override@JsonKey(name: 'cover_url') final  String coverUrl;
@override@JsonKey(name: 'invite_code') final  String inviteCode;
@override@JsonKey(name: 'is_public') final  bool isPublic;
 final  List<ParticipantData> _participantsData;
@override@JsonKey(name: 'participants_data') List<ParticipantData> get participantsData {
  if (_participantsData is EqualUnmodifiableListView) return _participantsData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_participantsData);
}

/// Roster size. Always exposed — it is the only member signal a non-member
/// gets, because `participants_data` comes back empty for them. Never infer
/// the count from `participantsData.length`.
@override@JsonKey(name: 'member_count') final  int memberCount;
@override@JsonKey(name: 'unread_count') final  int unreadCount;
@override@JsonKey(name: 'membership_role') final  String? membershipRole;
@override@JsonKey(name: 'last_message') final  LastMessageData? lastMessage;
@override@JsonKey(name: 'last_message_at') final  String? lastMessageAt;
/// Where the thread came from: 'direct' | 'discovery' | 'buddy' |
/// 'group' | 'community'.
@override@JsonKey() final  String origin;
/// Set once the thread has been promoted to a buddy relationship.
@override@JsonKey(name: 'promoted_at') final  String? promotedAt;
/// Whether the viewer may still turn this DM into a buddy relationship.
@override@JsonKey() final  bool promotable;
/// Pending | accepted | declined — null when no promotion was ever asked for.
@override@JsonKey(name: 'promotion_status') final  String? promotionStatus;
@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConversationCopyWith<_Conversation> get copyWith => __$ConversationCopyWithImpl<_Conversation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConversationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Conversation&&(identical(other.id, id) || other.id == id)&&(identical(other.isGroup, isGroup) || other.isGroup == isGroup)&&(identical(other.isCommunity, isCommunity) || other.isCommunity == isCommunity)&&(identical(other.groupName, groupName) || other.groupName == groupName)&&(identical(other.groupAvatarUrl, groupAvatarUrl) || other.groupAvatarUrl == groupAvatarUrl)&&(identical(other.groupGymId, groupGymId) || other.groupGymId == groupGymId)&&(identical(other.subChannel, subChannel) || other.subChannel == subChannel)&&(identical(other.callInProgress, callInProgress) || other.callInProgress == callInProgress)&&(identical(other.isArchived, isArchived) || other.isArchived == isArchived)&&(identical(other.isMuted, isMuted) || other.isMuted == isMuted)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.description, description) || other.description == description)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.inviteCode, inviteCode) || other.inviteCode == inviteCode)&&(identical(other.isPublic, isPublic) || other.isPublic == isPublic)&&const DeepCollectionEquality().equals(other._participantsData, _participantsData)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.membershipRole, membershipRole) || other.membershipRole == membershipRole)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.origin, origin) || other.origin == origin)&&(identical(other.promotedAt, promotedAt) || other.promotedAt == promotedAt)&&(identical(other.promotable, promotable) || other.promotable == promotable)&&(identical(other.promotionStatus, promotionStatus) || other.promotionStatus == promotionStatus)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,isGroup,isCommunity,groupName,groupAvatarUrl,groupGymId,subChannel,callInProgress,isArchived,isMuted,isPinned,description,coverUrl,inviteCode,isPublic,const DeepCollectionEquality().hash(_participantsData),memberCount,unreadCount,membershipRole,lastMessage,lastMessageAt,origin,promotedAt,promotable,promotionStatus,createdAt]);

@override
String toString() {
  return 'Conversation(id: $id, isGroup: $isGroup, isCommunity: $isCommunity, groupName: $groupName, groupAvatarUrl: $groupAvatarUrl, groupGymId: $groupGymId, subChannel: $subChannel, callInProgress: $callInProgress, isArchived: $isArchived, isMuted: $isMuted, isPinned: $isPinned, description: $description, coverUrl: $coverUrl, inviteCode: $inviteCode, isPublic: $isPublic, participantsData: $participantsData, memberCount: $memberCount, unreadCount: $unreadCount, membershipRole: $membershipRole, lastMessage: $lastMessage, lastMessageAt: $lastMessageAt, origin: $origin, promotedAt: $promotedAt, promotable: $promotable, promotionStatus: $promotionStatus, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$ConversationCopyWith<$Res> implements $ConversationCopyWith<$Res> {
  factory _$ConversationCopyWith(_Conversation value, $Res Function(_Conversation) _then) = __$ConversationCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'is_group') bool isGroup,@JsonKey(name: 'is_community') bool isCommunity,@JsonKey(name: 'group_name') String groupName,@JsonKey(name: 'group_avatar_url') String groupAvatarUrl,@JsonKey(name: 'group_gym_id') String? groupGymId,@JsonKey(name: 'sub_channel') String subChannel,@JsonKey(name: 'call_in_progress') bool callInProgress,@JsonKey(name: 'is_archived') bool isArchived,@JsonKey(name: 'is_muted') bool isMuted,@JsonKey(name: 'is_pinned') bool isPinned, String description,@JsonKey(name: 'cover_url') String coverUrl,@JsonKey(name: 'invite_code') String inviteCode,@JsonKey(name: 'is_public') bool isPublic,@JsonKey(name: 'participants_data') List<ParticipantData> participantsData,@JsonKey(name: 'member_count') int memberCount,@JsonKey(name: 'unread_count') int unreadCount,@JsonKey(name: 'membership_role') String? membershipRole,@JsonKey(name: 'last_message') LastMessageData? lastMessage,@JsonKey(name: 'last_message_at') String? lastMessageAt, String origin,@JsonKey(name: 'promoted_at') String? promotedAt, bool promotable,@JsonKey(name: 'promotion_status') String? promotionStatus,@JsonKey(name: 'created_at') String createdAt
});


@override $LastMessageDataCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class __$ConversationCopyWithImpl<$Res>
    implements _$ConversationCopyWith<$Res> {
  __$ConversationCopyWithImpl(this._self, this._then);

  final _Conversation _self;
  final $Res Function(_Conversation) _then;

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? isGroup = null,Object? isCommunity = null,Object? groupName = null,Object? groupAvatarUrl = null,Object? groupGymId = freezed,Object? subChannel = null,Object? callInProgress = null,Object? isArchived = null,Object? isMuted = null,Object? isPinned = null,Object? description = null,Object? coverUrl = null,Object? inviteCode = null,Object? isPublic = null,Object? participantsData = null,Object? memberCount = null,Object? unreadCount = null,Object? membershipRole = freezed,Object? lastMessage = freezed,Object? lastMessageAt = freezed,Object? origin = null,Object? promotedAt = freezed,Object? promotable = null,Object? promotionStatus = freezed,Object? createdAt = null,}) {
  return _then(_Conversation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,isGroup: null == isGroup ? _self.isGroup : isGroup // ignore: cast_nullable_to_non_nullable
as bool,isCommunity: null == isCommunity ? _self.isCommunity : isCommunity // ignore: cast_nullable_to_non_nullable
as bool,groupName: null == groupName ? _self.groupName : groupName // ignore: cast_nullable_to_non_nullable
as String,groupAvatarUrl: null == groupAvatarUrl ? _self.groupAvatarUrl : groupAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,groupGymId: freezed == groupGymId ? _self.groupGymId : groupGymId // ignore: cast_nullable_to_non_nullable
as String?,subChannel: null == subChannel ? _self.subChannel : subChannel // ignore: cast_nullable_to_non_nullable
as String,callInProgress: null == callInProgress ? _self.callInProgress : callInProgress // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isMuted: null == isMuted ? _self.isMuted : isMuted // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,inviteCode: null == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String,isPublic: null == isPublic ? _self.isPublic : isPublic // ignore: cast_nullable_to_non_nullable
as bool,participantsData: null == participantsData ? _self._participantsData : participantsData // ignore: cast_nullable_to_non_nullable
as List<ParticipantData>,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,membershipRole: freezed == membershipRole ? _self.membershipRole : membershipRole // ignore: cast_nullable_to_non_nullable
as String?,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as LastMessageData?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as String?,origin: null == origin ? _self.origin : origin // ignore: cast_nullable_to_non_nullable
as String,promotedAt: freezed == promotedAt ? _self.promotedAt : promotedAt // ignore: cast_nullable_to_non_nullable
as String?,promotable: null == promotable ? _self.promotable : promotable // ignore: cast_nullable_to_non_nullable
as bool,promotionStatus: freezed == promotionStatus ? _self.promotionStatus : promotionStatus // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of Conversation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LastMessageDataCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $LastMessageDataCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// @nodoc
mixin _$CommunityMember {

@JsonKey(name: 'user_id') String get userId; String get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;@JsonKey(name: 'verification_status') String get verificationStatus; String get role;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityMemberCopyWith<CommunityMember> get copyWith => _$CommunityMemberCopyWithImpl<CommunityMember>(this as CommunityMember, _$identity);

  /// Serializes this CommunityMember to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.role, role) || other.role == role)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus,role,createdAt);

@override
String toString() {
  return 'CommunityMember(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus, role: $role, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $CommunityMemberCopyWith<$Res>  {
  factory $CommunityMemberCopyWith(CommunityMember value, $Res Function(CommunityMember) _then) = _$CommunityMemberCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus, String role,@JsonKey(name: 'created_at') String createdAt
});




}
/// @nodoc
class _$CommunityMemberCopyWithImpl<$Res>
    implements $CommunityMemberCopyWith<$Res> {
  _$CommunityMemberCopyWithImpl(this._self, this._then);

  final CommunityMember _self;
  final $Res Function(CommunityMember) _then;

/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,Object? role = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityMember].
extension CommunityMemberPatterns on CommunityMember {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityMember value)  $default,){
final _that = this;
switch (_that) {
case _CommunityMember():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityMember value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus,  String role, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.role,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus,  String role, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _CommunityMember():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.role,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus,  String role, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _CommunityMember() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.role,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityMember implements CommunityMember {
  const _CommunityMember({@JsonKey(name: 'user_id') this.userId = '', this.username = '', @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = '', @JsonKey(name: 'verification_status') this.verificationStatus = 'none', this.role = 'member', @JsonKey(name: 'created_at') this.createdAt = ''});
  factory _CommunityMember.fromJson(Map<String, dynamic> json) => _$CommunityMemberFromJson(json);

@override@JsonKey(name: 'user_id') final  String userId;
@override@JsonKey() final  String username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey(name: 'verification_status') final  String verificationStatus;
@override@JsonKey() final  String role;
@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityMemberCopyWith<_CommunityMember> get copyWith => __$CommunityMemberCopyWithImpl<_CommunityMember>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityMemberToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.role, role) || other.role == role)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus,role,createdAt);

@override
String toString() {
  return 'CommunityMember(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus, role: $role, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$CommunityMemberCopyWith<$Res> implements $CommunityMemberCopyWith<$Res> {
  factory _$CommunityMemberCopyWith(_CommunityMember value, $Res Function(_CommunityMember) _then) = __$CommunityMemberCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus, String role,@JsonKey(name: 'created_at') String createdAt
});




}
/// @nodoc
class __$CommunityMemberCopyWithImpl<$Res>
    implements _$CommunityMemberCopyWith<$Res> {
  __$CommunityMemberCopyWithImpl(this._self, this._then);

  final _CommunityMember _self;
  final $Res Function(_CommunityMember) _then;

/// Create a copy of CommunityMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,Object? role = null,Object? createdAt = null,}) {
  return _then(_CommunityMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$CommunityPostComment {

 String get id;@JsonKey(name: 'post_id') String get postId; String get body;@JsonKey(name: 'reply_to_id') String? get replyToId;@JsonKey(name: 'reply_count') int get replyCount;@JsonKey(name: 'author_data') ProfileBrief get authorData;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of CommunityPostComment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityPostCommentCopyWith<CommunityPostComment> get copyWith => _$CommunityPostCommentCopyWithImpl<CommunityPostComment>(this as CommunityPostComment, _$identity);

  /// Serializes this CommunityPostComment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityPostComment&&(identical(other.id, id) || other.id == id)&&(identical(other.postId, postId) || other.postId == postId)&&(identical(other.body, body) || other.body == body)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&(identical(other.replyCount, replyCount) || other.replyCount == replyCount)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,postId,body,replyToId,replyCount,authorData,createdAt);

@override
String toString() {
  return 'CommunityPostComment(id: $id, postId: $postId, body: $body, replyToId: $replyToId, replyCount: $replyCount, authorData: $authorData, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $CommunityPostCommentCopyWith<$Res>  {
  factory $CommunityPostCommentCopyWith(CommunityPostComment value, $Res Function(CommunityPostComment) _then) = _$CommunityPostCommentCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'post_id') String postId, String body,@JsonKey(name: 'reply_to_id') String? replyToId,@JsonKey(name: 'reply_count') int replyCount,@JsonKey(name: 'author_data') ProfileBrief authorData,@JsonKey(name: 'created_at') String createdAt
});


$ProfileBriefCopyWith<$Res> get authorData;

}
/// @nodoc
class _$CommunityPostCommentCopyWithImpl<$Res>
    implements $CommunityPostCommentCopyWith<$Res> {
  _$CommunityPostCommentCopyWithImpl(this._self, this._then);

  final CommunityPostComment _self;
  final $Res Function(CommunityPostComment) _then;

/// Create a copy of CommunityPostComment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? postId = null,Object? body = null,Object? replyToId = freezed,Object? replyCount = null,Object? authorData = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,postId: null == postId ? _self.postId : postId // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,replyCount: null == replyCount ? _self.replyCount : replyCount // ignore: cast_nullable_to_non_nullable
as int,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as ProfileBrief,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of CommunityPostComment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProfileBriefCopyWith<$Res> get authorData {
  
  return $ProfileBriefCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}
}


/// Adds pattern-matching-related methods to [CommunityPostComment].
extension CommunityPostCommentPatterns on CommunityPostComment {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityPostComment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityPostComment() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityPostComment value)  $default,){
final _that = this;
switch (_that) {
case _CommunityPostComment():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityPostComment value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityPostComment() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'post_id')  String postId,  String body, @JsonKey(name: 'reply_to_id')  String? replyToId, @JsonKey(name: 'reply_count')  int replyCount, @JsonKey(name: 'author_data')  ProfileBrief authorData, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityPostComment() when $default != null:
return $default(_that.id,_that.postId,_that.body,_that.replyToId,_that.replyCount,_that.authorData,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'post_id')  String postId,  String body, @JsonKey(name: 'reply_to_id')  String? replyToId, @JsonKey(name: 'reply_count')  int replyCount, @JsonKey(name: 'author_data')  ProfileBrief authorData, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _CommunityPostComment():
return $default(_that.id,_that.postId,_that.body,_that.replyToId,_that.replyCount,_that.authorData,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'post_id')  String postId,  String body, @JsonKey(name: 'reply_to_id')  String? replyToId, @JsonKey(name: 'reply_count')  int replyCount, @JsonKey(name: 'author_data')  ProfileBrief authorData, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _CommunityPostComment() when $default != null:
return $default(_that.id,_that.postId,_that.body,_that.replyToId,_that.replyCount,_that.authorData,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityPostComment implements CommunityPostComment {
  const _CommunityPostComment({required this.id, @JsonKey(name: 'post_id') this.postId = '', this.body = '', @JsonKey(name: 'reply_to_id') this.replyToId, @JsonKey(name: 'reply_count') this.replyCount = 0, @JsonKey(name: 'author_data') this.authorData = const ProfileBrief(), @JsonKey(name: 'created_at') this.createdAt = ''});
  factory _CommunityPostComment.fromJson(Map<String, dynamic> json) => _$CommunityPostCommentFromJson(json);

@override final  String id;
@override@JsonKey(name: 'post_id') final  String postId;
@override@JsonKey() final  String body;
@override@JsonKey(name: 'reply_to_id') final  String? replyToId;
@override@JsonKey(name: 'reply_count') final  int replyCount;
@override@JsonKey(name: 'author_data') final  ProfileBrief authorData;
@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of CommunityPostComment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityPostCommentCopyWith<_CommunityPostComment> get copyWith => __$CommunityPostCommentCopyWithImpl<_CommunityPostComment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityPostCommentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityPostComment&&(identical(other.id, id) || other.id == id)&&(identical(other.postId, postId) || other.postId == postId)&&(identical(other.body, body) || other.body == body)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&(identical(other.replyCount, replyCount) || other.replyCount == replyCount)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,postId,body,replyToId,replyCount,authorData,createdAt);

@override
String toString() {
  return 'CommunityPostComment(id: $id, postId: $postId, body: $body, replyToId: $replyToId, replyCount: $replyCount, authorData: $authorData, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$CommunityPostCommentCopyWith<$Res> implements $CommunityPostCommentCopyWith<$Res> {
  factory _$CommunityPostCommentCopyWith(_CommunityPostComment value, $Res Function(_CommunityPostComment) _then) = __$CommunityPostCommentCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'post_id') String postId, String body,@JsonKey(name: 'reply_to_id') String? replyToId,@JsonKey(name: 'reply_count') int replyCount,@JsonKey(name: 'author_data') ProfileBrief authorData,@JsonKey(name: 'created_at') String createdAt
});


@override $ProfileBriefCopyWith<$Res> get authorData;

}
/// @nodoc
class __$CommunityPostCommentCopyWithImpl<$Res>
    implements _$CommunityPostCommentCopyWith<$Res> {
  __$CommunityPostCommentCopyWithImpl(this._self, this._then);

  final _CommunityPostComment _self;
  final $Res Function(_CommunityPostComment) _then;

/// Create a copy of CommunityPostComment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? postId = null,Object? body = null,Object? replyToId = freezed,Object? replyCount = null,Object? authorData = null,Object? createdAt = null,}) {
  return _then(_CommunityPostComment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,postId: null == postId ? _self.postId : postId // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,replyCount: null == replyCount ? _self.replyCount : replyCount // ignore: cast_nullable_to_non_nullable
as int,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as ProfileBrief,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of CommunityPostComment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProfileBriefCopyWith<$Res> get authorData {
  
  return $ProfileBriefCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}
}


/// @nodoc
mixin _$ProfileBrief {

@JsonKey(name: 'user_id') String get userId; String get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl; String get role;@JsonKey(name: 'verification_status') String get verificationStatus;
/// Create a copy of ProfileBrief
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProfileBriefCopyWith<ProfileBrief> get copyWith => _$ProfileBriefCopyWithImpl<ProfileBrief>(this as ProfileBrief, _$identity);

  /// Serializes this ProfileBrief to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProfileBrief&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.role, role) || other.role == role)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,role,verificationStatus);

@override
String toString() {
  return 'ProfileBrief(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, role: $role, verificationStatus: $verificationStatus)';
}


}

/// @nodoc
abstract mixin class $ProfileBriefCopyWith<$Res>  {
  factory $ProfileBriefCopyWith(ProfileBrief value, $Res Function(ProfileBrief) _then) = _$ProfileBriefCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl, String role,@JsonKey(name: 'verification_status') String verificationStatus
});




}
/// @nodoc
class _$ProfileBriefCopyWithImpl<$Res>
    implements $ProfileBriefCopyWith<$Res> {
  _$ProfileBriefCopyWithImpl(this._self, this._then);

  final ProfileBrief _self;
  final $Res Function(ProfileBrief) _then;

/// Create a copy of ProfileBrief
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? role = null,Object? verificationStatus = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ProfileBrief].
extension ProfileBriefPatterns on ProfileBrief {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProfileBrief value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProfileBrief() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProfileBrief value)  $default,){
final _that = this;
switch (_that) {
case _ProfileBrief():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProfileBrief value)?  $default,){
final _that = this;
switch (_that) {
case _ProfileBrief() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl,  String role, @JsonKey(name: 'verification_status')  String verificationStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProfileBrief() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.role,_that.verificationStatus);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl,  String role, @JsonKey(name: 'verification_status')  String verificationStatus)  $default,) {final _that = this;
switch (_that) {
case _ProfileBrief():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.role,_that.verificationStatus);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl,  String role, @JsonKey(name: 'verification_status')  String verificationStatus)?  $default,) {final _that = this;
switch (_that) {
case _ProfileBrief() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.role,_that.verificationStatus);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProfileBrief implements ProfileBrief {
  const _ProfileBrief({@JsonKey(name: 'user_id') this.userId = '', this.username = '', @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = '', this.role = '', @JsonKey(name: 'verification_status') this.verificationStatus = ''});
  factory _ProfileBrief.fromJson(Map<String, dynamic> json) => _$ProfileBriefFromJson(json);

@override@JsonKey(name: 'user_id') final  String userId;
@override@JsonKey() final  String username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey() final  String role;
@override@JsonKey(name: 'verification_status') final  String verificationStatus;

/// Create a copy of ProfileBrief
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProfileBriefCopyWith<_ProfileBrief> get copyWith => __$ProfileBriefCopyWithImpl<_ProfileBrief>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProfileBriefToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProfileBrief&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.role, role) || other.role == role)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,role,verificationStatus);

@override
String toString() {
  return 'ProfileBrief(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, role: $role, verificationStatus: $verificationStatus)';
}


}

/// @nodoc
abstract mixin class _$ProfileBriefCopyWith<$Res> implements $ProfileBriefCopyWith<$Res> {
  factory _$ProfileBriefCopyWith(_ProfileBrief value, $Res Function(_ProfileBrief) _then) = __$ProfileBriefCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl, String role,@JsonKey(name: 'verification_status') String verificationStatus
});




}
/// @nodoc
class __$ProfileBriefCopyWithImpl<$Res>
    implements _$ProfileBriefCopyWith<$Res> {
  __$ProfileBriefCopyWithImpl(this._self, this._then);

  final _ProfileBrief _self;
  final $Res Function(_ProfileBrief) _then;

/// Create a copy of ProfileBrief
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? role = null,Object? verificationStatus = null,}) {
  return _then(_ProfileBrief(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$ModerationBadge {

 String get reason;@JsonKey(name: 'bias_assessed') bool get biasAssessed;
/// Create a copy of ModerationBadge
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ModerationBadgeCopyWith<ModerationBadge> get copyWith => _$ModerationBadgeCopyWithImpl<ModerationBadge>(this as ModerationBadge, _$identity);

  /// Serializes this ModerationBadge to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModerationBadge&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.biasAssessed, biasAssessed) || other.biasAssessed == biasAssessed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,reason,biasAssessed);

@override
String toString() {
  return 'ModerationBadge(reason: $reason, biasAssessed: $biasAssessed)';
}


}

/// @nodoc
abstract mixin class $ModerationBadgeCopyWith<$Res>  {
  factory $ModerationBadgeCopyWith(ModerationBadge value, $Res Function(ModerationBadge) _then) = _$ModerationBadgeCopyWithImpl;
@useResult
$Res call({
 String reason,@JsonKey(name: 'bias_assessed') bool biasAssessed
});




}
/// @nodoc
class _$ModerationBadgeCopyWithImpl<$Res>
    implements $ModerationBadgeCopyWith<$Res> {
  _$ModerationBadgeCopyWithImpl(this._self, this._then);

  final ModerationBadge _self;
  final $Res Function(ModerationBadge) _then;

/// Create a copy of ModerationBadge
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? reason = null,Object? biasAssessed = null,}) {
  return _then(_self.copyWith(
reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,biasAssessed: null == biasAssessed ? _self.biasAssessed : biasAssessed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ModerationBadge].
extension ModerationBadgePatterns on ModerationBadge {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ModerationBadge value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ModerationBadge() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ModerationBadge value)  $default,){
final _that = this;
switch (_that) {
case _ModerationBadge():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ModerationBadge value)?  $default,){
final _that = this;
switch (_that) {
case _ModerationBadge() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String reason, @JsonKey(name: 'bias_assessed')  bool biasAssessed)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ModerationBadge() when $default != null:
return $default(_that.reason,_that.biasAssessed);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String reason, @JsonKey(name: 'bias_assessed')  bool biasAssessed)  $default,) {final _that = this;
switch (_that) {
case _ModerationBadge():
return $default(_that.reason,_that.biasAssessed);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String reason, @JsonKey(name: 'bias_assessed')  bool biasAssessed)?  $default,) {final _that = this;
switch (_that) {
case _ModerationBadge() when $default != null:
return $default(_that.reason,_that.biasAssessed);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ModerationBadge implements ModerationBadge {
  const _ModerationBadge({this.reason = '', @JsonKey(name: 'bias_assessed') this.biasAssessed = false});
  factory _ModerationBadge.fromJson(Map<String, dynamic> json) => _$ModerationBadgeFromJson(json);

@override@JsonKey() final  String reason;
@override@JsonKey(name: 'bias_assessed') final  bool biasAssessed;

/// Create a copy of ModerationBadge
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ModerationBadgeCopyWith<_ModerationBadge> get copyWith => __$ModerationBadgeCopyWithImpl<_ModerationBadge>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ModerationBadgeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModerationBadge&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.biasAssessed, biasAssessed) || other.biasAssessed == biasAssessed));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,reason,biasAssessed);

@override
String toString() {
  return 'ModerationBadge(reason: $reason, biasAssessed: $biasAssessed)';
}


}

/// @nodoc
abstract mixin class _$ModerationBadgeCopyWith<$Res> implements $ModerationBadgeCopyWith<$Res> {
  factory _$ModerationBadgeCopyWith(_ModerationBadge value, $Res Function(_ModerationBadge) _then) = __$ModerationBadgeCopyWithImpl;
@override @useResult
$Res call({
 String reason,@JsonKey(name: 'bias_assessed') bool biasAssessed
});




}
/// @nodoc
class __$ModerationBadgeCopyWithImpl<$Res>
    implements _$ModerationBadgeCopyWith<$Res> {
  __$ModerationBadgeCopyWithImpl(this._self, this._then);

  final _ModerationBadge _self;
  final $Res Function(_ModerationBadge) _then;

/// Create a copy of ModerationBadge
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? reason = null,Object? biasAssessed = null,}) {
  return _then(_ModerationBadge(
reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,biasAssessed: null == biasAssessed ? _self.biasAssessed : biasAssessed // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$ModerationNotice {

 String get status; String get reason; String get message;@JsonKey(name: 'appeal_path') String get appealPath;@JsonKey(name: 'can_appeal') bool get canAppeal;
/// Create a copy of ModerationNotice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ModerationNoticeCopyWith<ModerationNotice> get copyWith => _$ModerationNoticeCopyWithImpl<ModerationNotice>(this as ModerationNotice, _$identity);

  /// Serializes this ModerationNotice to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ModerationNotice&&(identical(other.status, status) || other.status == status)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.message, message) || other.message == message)&&(identical(other.appealPath, appealPath) || other.appealPath == appealPath)&&(identical(other.canAppeal, canAppeal) || other.canAppeal == canAppeal));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,status,reason,message,appealPath,canAppeal);

@override
String toString() {
  return 'ModerationNotice(status: $status, reason: $reason, message: $message, appealPath: $appealPath, canAppeal: $canAppeal)';
}


}

/// @nodoc
abstract mixin class $ModerationNoticeCopyWith<$Res>  {
  factory $ModerationNoticeCopyWith(ModerationNotice value, $Res Function(ModerationNotice) _then) = _$ModerationNoticeCopyWithImpl;
@useResult
$Res call({
 String status, String reason, String message,@JsonKey(name: 'appeal_path') String appealPath,@JsonKey(name: 'can_appeal') bool canAppeal
});




}
/// @nodoc
class _$ModerationNoticeCopyWithImpl<$Res>
    implements $ModerationNoticeCopyWith<$Res> {
  _$ModerationNoticeCopyWithImpl(this._self, this._then);

  final ModerationNotice _self;
  final $Res Function(ModerationNotice) _then;

/// Create a copy of ModerationNotice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? reason = null,Object? message = null,Object? appealPath = null,Object? canAppeal = null,}) {
  return _then(_self.copyWith(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,appealPath: null == appealPath ? _self.appealPath : appealPath // ignore: cast_nullable_to_non_nullable
as String,canAppeal: null == canAppeal ? _self.canAppeal : canAppeal // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [ModerationNotice].
extension ModerationNoticePatterns on ModerationNotice {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ModerationNotice value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ModerationNotice() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ModerationNotice value)  $default,){
final _that = this;
switch (_that) {
case _ModerationNotice():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ModerationNotice value)?  $default,){
final _that = this;
switch (_that) {
case _ModerationNotice() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String status,  String reason,  String message, @JsonKey(name: 'appeal_path')  String appealPath, @JsonKey(name: 'can_appeal')  bool canAppeal)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ModerationNotice() when $default != null:
return $default(_that.status,_that.reason,_that.message,_that.appealPath,_that.canAppeal);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String status,  String reason,  String message, @JsonKey(name: 'appeal_path')  String appealPath, @JsonKey(name: 'can_appeal')  bool canAppeal)  $default,) {final _that = this;
switch (_that) {
case _ModerationNotice():
return $default(_that.status,_that.reason,_that.message,_that.appealPath,_that.canAppeal);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String status,  String reason,  String message, @JsonKey(name: 'appeal_path')  String appealPath, @JsonKey(name: 'can_appeal')  bool canAppeal)?  $default,) {final _that = this;
switch (_that) {
case _ModerationNotice() when $default != null:
return $default(_that.status,_that.reason,_that.message,_that.appealPath,_that.canAppeal);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ModerationNotice implements ModerationNotice {
  const _ModerationNotice({this.status = '', this.reason = '', this.message = '', @JsonKey(name: 'appeal_path') this.appealPath = '', @JsonKey(name: 'can_appeal') this.canAppeal = false});
  factory _ModerationNotice.fromJson(Map<String, dynamic> json) => _$ModerationNoticeFromJson(json);

@override@JsonKey() final  String status;
@override@JsonKey() final  String reason;
@override@JsonKey() final  String message;
@override@JsonKey(name: 'appeal_path') final  String appealPath;
@override@JsonKey(name: 'can_appeal') final  bool canAppeal;

/// Create a copy of ModerationNotice
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ModerationNoticeCopyWith<_ModerationNotice> get copyWith => __$ModerationNoticeCopyWithImpl<_ModerationNotice>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ModerationNoticeToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ModerationNotice&&(identical(other.status, status) || other.status == status)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.message, message) || other.message == message)&&(identical(other.appealPath, appealPath) || other.appealPath == appealPath)&&(identical(other.canAppeal, canAppeal) || other.canAppeal == canAppeal));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,status,reason,message,appealPath,canAppeal);

@override
String toString() {
  return 'ModerationNotice(status: $status, reason: $reason, message: $message, appealPath: $appealPath, canAppeal: $canAppeal)';
}


}

/// @nodoc
abstract mixin class _$ModerationNoticeCopyWith<$Res> implements $ModerationNoticeCopyWith<$Res> {
  factory _$ModerationNoticeCopyWith(_ModerationNotice value, $Res Function(_ModerationNotice) _then) = __$ModerationNoticeCopyWithImpl;
@override @useResult
$Res call({
 String status, String reason, String message,@JsonKey(name: 'appeal_path') String appealPath,@JsonKey(name: 'can_appeal') bool canAppeal
});




}
/// @nodoc
class __$ModerationNoticeCopyWithImpl<$Res>
    implements _$ModerationNoticeCopyWith<$Res> {
  __$ModerationNoticeCopyWithImpl(this._self, this._then);

  final _ModerationNotice _self;
  final $Res Function(_ModerationNotice) _then;

/// Create a copy of ModerationNotice
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? reason = null,Object? message = null,Object? appealPath = null,Object? canAppeal = null,}) {
  return _then(_ModerationNotice(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,appealPath: null == appealPath ? _self.appealPath : appealPath // ignore: cast_nullable_to_non_nullable
as String,canAppeal: null == canAppeal ? _self.canAppeal : canAppeal // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$CommunityPost {

 String get id;@JsonKey(name: 'conversation_id') String get conversationId;@JsonKey(name: 'author_id') String get authorId; String get body;@JsonKey(name: 'media_url') String get mediaUrl;@JsonKey(name: 'media_mime') String get mediaMime;@JsonKey(name: 'is_pinned') bool get isPinned;@JsonKey(name: 'like_count') int get likeCount;@JsonKey(name: 'comment_count') int get commentCount;@JsonKey(name: 'author_data') ProfileBrief get authorData;@JsonKey(name: 'is_liked') bool get isLiked;/// `null` unless the request passed `include_comments`, so the default has
/// to swallow an explicit null rather than throw.
 List<CommunityPostComment> get comments;@JsonKey(name: 'created_at') String get createdAt; int get viewCount; int get repostCount; int get shareCount; int get saveCount; bool get isRepost; bool get isAnonymous;@JsonKey(name: 'moderation_status') String get moderationStatus;@JsonKey(name: 'moderation_reason') String get moderationReason;@JsonKey(name: 'moderation_notice') ModerationNotice? get moderationNotice;@JsonKey(name: 'moderation_badges') List<ModerationBadge> get moderationBadges;@JsonKey(name: 'is_personal_experience') bool get isPersonalExperience;@JsonKey(name: 'evidence_links') List<String> get evidenceLinks;
/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityPostCopyWith<CommunityPost> get copyWith => _$CommunityPostCopyWithImpl<CommunityPost>(this as CommunityPost, _$identity);

  /// Serializes this CommunityPost to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityPost&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaMime, mediaMime) || other.mediaMime == mediaMime)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.isLiked, isLiked) || other.isLiked == isLiked)&&const DeepCollectionEquality().equals(other.comments, comments)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&(identical(other.repostCount, repostCount) || other.repostCount == repostCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.saveCount, saveCount) || other.saveCount == saveCount)&&(identical(other.isRepost, isRepost) || other.isRepost == isRepost)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&(identical(other.moderationStatus, moderationStatus) || other.moderationStatus == moderationStatus)&&(identical(other.moderationReason, moderationReason) || other.moderationReason == moderationReason)&&(identical(other.moderationNotice, moderationNotice) || other.moderationNotice == moderationNotice)&&const DeepCollectionEquality().equals(other.moderationBadges, moderationBadges)&&(identical(other.isPersonalExperience, isPersonalExperience) || other.isPersonalExperience == isPersonalExperience)&&const DeepCollectionEquality().equals(other.evidenceLinks, evidenceLinks));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,conversationId,authorId,body,mediaUrl,mediaMime,isPinned,likeCount,commentCount,authorData,isLiked,const DeepCollectionEquality().hash(comments),createdAt,viewCount,repostCount,shareCount,saveCount,isRepost,isAnonymous,moderationStatus,moderationReason,moderationNotice,const DeepCollectionEquality().hash(moderationBadges),isPersonalExperience,const DeepCollectionEquality().hash(evidenceLinks)]);

@override
String toString() {
  return 'CommunityPost(id: $id, conversationId: $conversationId, authorId: $authorId, body: $body, mediaUrl: $mediaUrl, mediaMime: $mediaMime, isPinned: $isPinned, likeCount: $likeCount, commentCount: $commentCount, authorData: $authorData, isLiked: $isLiked, comments: $comments, createdAt: $createdAt, viewCount: $viewCount, repostCount: $repostCount, shareCount: $shareCount, saveCount: $saveCount, isRepost: $isRepost, isAnonymous: $isAnonymous, moderationStatus: $moderationStatus, moderationReason: $moderationReason, moderationNotice: $moderationNotice, moderationBadges: $moderationBadges, isPersonalExperience: $isPersonalExperience, evidenceLinks: $evidenceLinks)';
}


}

/// @nodoc
abstract mixin class $CommunityPostCopyWith<$Res>  {
  factory $CommunityPostCopyWith(CommunityPost value, $Res Function(CommunityPost) _then) = _$CommunityPostCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'author_id') String authorId, String body,@JsonKey(name: 'media_url') String mediaUrl,@JsonKey(name: 'media_mime') String mediaMime,@JsonKey(name: 'is_pinned') bool isPinned,@JsonKey(name: 'like_count') int likeCount,@JsonKey(name: 'comment_count') int commentCount,@JsonKey(name: 'author_data') ProfileBrief authorData,@JsonKey(name: 'is_liked') bool isLiked, List<CommunityPostComment> comments,@JsonKey(name: 'created_at') String createdAt, int viewCount, int repostCount, int shareCount, int saveCount, bool isRepost, bool isAnonymous,@JsonKey(name: 'moderation_status') String moderationStatus,@JsonKey(name: 'moderation_reason') String moderationReason,@JsonKey(name: 'moderation_notice') ModerationNotice? moderationNotice,@JsonKey(name: 'moderation_badges') List<ModerationBadge> moderationBadges,@JsonKey(name: 'is_personal_experience') bool isPersonalExperience,@JsonKey(name: 'evidence_links') List<String> evidenceLinks
});


$ProfileBriefCopyWith<$Res> get authorData;$ModerationNoticeCopyWith<$Res>? get moderationNotice;

}
/// @nodoc
class _$CommunityPostCopyWithImpl<$Res>
    implements $CommunityPostCopyWith<$Res> {
  _$CommunityPostCopyWithImpl(this._self, this._then);

  final CommunityPost _self;
  final $Res Function(CommunityPost) _then;

/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? authorId = null,Object? body = null,Object? mediaUrl = null,Object? mediaMime = null,Object? isPinned = null,Object? likeCount = null,Object? commentCount = null,Object? authorData = null,Object? isLiked = null,Object? comments = null,Object? createdAt = null,Object? viewCount = null,Object? repostCount = null,Object? shareCount = null,Object? saveCount = null,Object? isRepost = null,Object? isAnonymous = null,Object? moderationStatus = null,Object? moderationReason = null,Object? moderationNotice = freezed,Object? moderationBadges = null,Object? isPersonalExperience = null,Object? evidenceLinks = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,mediaMime: null == mediaMime ? _self.mediaMime : mediaMime // ignore: cast_nullable_to_non_nullable
as String,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as ProfileBrief,isLiked: null == isLiked ? _self.isLiked : isLiked // ignore: cast_nullable_to_non_nullable
as bool,comments: null == comments ? _self.comments : comments // ignore: cast_nullable_to_non_nullable
as List<CommunityPostComment>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,repostCount: null == repostCount ? _self.repostCount : repostCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,saveCount: null == saveCount ? _self.saveCount : saveCount // ignore: cast_nullable_to_non_nullable
as int,isRepost: null == isRepost ? _self.isRepost : isRepost // ignore: cast_nullable_to_non_nullable
as bool,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,moderationStatus: null == moderationStatus ? _self.moderationStatus : moderationStatus // ignore: cast_nullable_to_non_nullable
as String,moderationReason: null == moderationReason ? _self.moderationReason : moderationReason // ignore: cast_nullable_to_non_nullable
as String,moderationNotice: freezed == moderationNotice ? _self.moderationNotice : moderationNotice // ignore: cast_nullable_to_non_nullable
as ModerationNotice?,moderationBadges: null == moderationBadges ? _self.moderationBadges : moderationBadges // ignore: cast_nullable_to_non_nullable
as List<ModerationBadge>,isPersonalExperience: null == isPersonalExperience ? _self.isPersonalExperience : isPersonalExperience // ignore: cast_nullable_to_non_nullable
as bool,evidenceLinks: null == evidenceLinks ? _self.evidenceLinks : evidenceLinks // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}
/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProfileBriefCopyWith<$Res> get authorData {
  
  return $ProfileBriefCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ModerationNoticeCopyWith<$Res>? get moderationNotice {
    if (_self.moderationNotice == null) {
    return null;
  }

  return $ModerationNoticeCopyWith<$Res>(_self.moderationNotice!, (value) {
    return _then(_self.copyWith(moderationNotice: value));
  });
}
}


/// Adds pattern-matching-related methods to [CommunityPost].
extension CommunityPostPatterns on CommunityPost {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityPost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityPost() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityPost value)  $default,){
final _that = this;
switch (_that) {
case _CommunityPost():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityPost value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityPost() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'author_id')  String authorId,  String body, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'media_mime')  String mediaMime, @JsonKey(name: 'is_pinned')  bool isPinned, @JsonKey(name: 'like_count')  int likeCount, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'author_data')  ProfileBrief authorData, @JsonKey(name: 'is_liked')  bool isLiked,  List<CommunityPostComment> comments, @JsonKey(name: 'created_at')  String createdAt,  int viewCount,  int repostCount,  int shareCount,  int saveCount,  bool isRepost,  bool isAnonymous, @JsonKey(name: 'moderation_status')  String moderationStatus, @JsonKey(name: 'moderation_reason')  String moderationReason, @JsonKey(name: 'moderation_notice')  ModerationNotice? moderationNotice, @JsonKey(name: 'moderation_badges')  List<ModerationBadge> moderationBadges, @JsonKey(name: 'is_personal_experience')  bool isPersonalExperience, @JsonKey(name: 'evidence_links')  List<String> evidenceLinks)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityPost() when $default != null:
return $default(_that.id,_that.conversationId,_that.authorId,_that.body,_that.mediaUrl,_that.mediaMime,_that.isPinned,_that.likeCount,_that.commentCount,_that.authorData,_that.isLiked,_that.comments,_that.createdAt,_that.viewCount,_that.repostCount,_that.shareCount,_that.saveCount,_that.isRepost,_that.isAnonymous,_that.moderationStatus,_that.moderationReason,_that.moderationNotice,_that.moderationBadges,_that.isPersonalExperience,_that.evidenceLinks);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'author_id')  String authorId,  String body, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'media_mime')  String mediaMime, @JsonKey(name: 'is_pinned')  bool isPinned, @JsonKey(name: 'like_count')  int likeCount, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'author_data')  ProfileBrief authorData, @JsonKey(name: 'is_liked')  bool isLiked,  List<CommunityPostComment> comments, @JsonKey(name: 'created_at')  String createdAt,  int viewCount,  int repostCount,  int shareCount,  int saveCount,  bool isRepost,  bool isAnonymous, @JsonKey(name: 'moderation_status')  String moderationStatus, @JsonKey(name: 'moderation_reason')  String moderationReason, @JsonKey(name: 'moderation_notice')  ModerationNotice? moderationNotice, @JsonKey(name: 'moderation_badges')  List<ModerationBadge> moderationBadges, @JsonKey(name: 'is_personal_experience')  bool isPersonalExperience, @JsonKey(name: 'evidence_links')  List<String> evidenceLinks)  $default,) {final _that = this;
switch (_that) {
case _CommunityPost():
return $default(_that.id,_that.conversationId,_that.authorId,_that.body,_that.mediaUrl,_that.mediaMime,_that.isPinned,_that.likeCount,_that.commentCount,_that.authorData,_that.isLiked,_that.comments,_that.createdAt,_that.viewCount,_that.repostCount,_that.shareCount,_that.saveCount,_that.isRepost,_that.isAnonymous,_that.moderationStatus,_that.moderationReason,_that.moderationNotice,_that.moderationBadges,_that.isPersonalExperience,_that.evidenceLinks);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'author_id')  String authorId,  String body, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'media_mime')  String mediaMime, @JsonKey(name: 'is_pinned')  bool isPinned, @JsonKey(name: 'like_count')  int likeCount, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'author_data')  ProfileBrief authorData, @JsonKey(name: 'is_liked')  bool isLiked,  List<CommunityPostComment> comments, @JsonKey(name: 'created_at')  String createdAt,  int viewCount,  int repostCount,  int shareCount,  int saveCount,  bool isRepost,  bool isAnonymous, @JsonKey(name: 'moderation_status')  String moderationStatus, @JsonKey(name: 'moderation_reason')  String moderationReason, @JsonKey(name: 'moderation_notice')  ModerationNotice? moderationNotice, @JsonKey(name: 'moderation_badges')  List<ModerationBadge> moderationBadges, @JsonKey(name: 'is_personal_experience')  bool isPersonalExperience, @JsonKey(name: 'evidence_links')  List<String> evidenceLinks)?  $default,) {final _that = this;
switch (_that) {
case _CommunityPost() when $default != null:
return $default(_that.id,_that.conversationId,_that.authorId,_that.body,_that.mediaUrl,_that.mediaMime,_that.isPinned,_that.likeCount,_that.commentCount,_that.authorData,_that.isLiked,_that.comments,_that.createdAt,_that.viewCount,_that.repostCount,_that.shareCount,_that.saveCount,_that.isRepost,_that.isAnonymous,_that.moderationStatus,_that.moderationReason,_that.moderationNotice,_that.moderationBadges,_that.isPersonalExperience,_that.evidenceLinks);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityPost implements CommunityPost {
  const _CommunityPost({required this.id, @JsonKey(name: 'conversation_id') this.conversationId = '', @JsonKey(name: 'author_id') this.authorId = '', this.body = '', @JsonKey(name: 'media_url') this.mediaUrl = '', @JsonKey(name: 'media_mime') this.mediaMime = '', @JsonKey(name: 'is_pinned') this.isPinned = false, @JsonKey(name: 'like_count') this.likeCount = 0, @JsonKey(name: 'comment_count') this.commentCount = 0, @JsonKey(name: 'author_data') this.authorData = const ProfileBrief(), @JsonKey(name: 'is_liked') this.isLiked = false, final  List<CommunityPostComment> comments = const <CommunityPostComment>[], @JsonKey(name: 'created_at') this.createdAt = '', this.viewCount = 0, this.repostCount = 0, this.shareCount = 0, this.saveCount = 0, this.isRepost = false, this.isAnonymous = false, @JsonKey(name: 'moderation_status') this.moderationStatus = 'clean', @JsonKey(name: 'moderation_reason') this.moderationReason = '', @JsonKey(name: 'moderation_notice') this.moderationNotice, @JsonKey(name: 'moderation_badges') final  List<ModerationBadge> moderationBadges = const <ModerationBadge>[], @JsonKey(name: 'is_personal_experience') this.isPersonalExperience = false, @JsonKey(name: 'evidence_links') final  List<String> evidenceLinks = const <String>[]}): _comments = comments,_moderationBadges = moderationBadges,_evidenceLinks = evidenceLinks;
  factory _CommunityPost.fromJson(Map<String, dynamic> json) => _$CommunityPostFromJson(json);

@override final  String id;
@override@JsonKey(name: 'conversation_id') final  String conversationId;
@override@JsonKey(name: 'author_id') final  String authorId;
@override@JsonKey() final  String body;
@override@JsonKey(name: 'media_url') final  String mediaUrl;
@override@JsonKey(name: 'media_mime') final  String mediaMime;
@override@JsonKey(name: 'is_pinned') final  bool isPinned;
@override@JsonKey(name: 'like_count') final  int likeCount;
@override@JsonKey(name: 'comment_count') final  int commentCount;
@override@JsonKey(name: 'author_data') final  ProfileBrief authorData;
@override@JsonKey(name: 'is_liked') final  bool isLiked;
/// `null` unless the request passed `include_comments`, so the default has
/// to swallow an explicit null rather than throw.
 final  List<CommunityPostComment> _comments;
/// `null` unless the request passed `include_comments`, so the default has
/// to swallow an explicit null rather than throw.
@override@JsonKey() List<CommunityPostComment> get comments {
  if (_comments is EqualUnmodifiableListView) return _comments;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_comments);
}

@override@JsonKey(name: 'created_at') final  String createdAt;
@override@JsonKey() final  int viewCount;
@override@JsonKey() final  int repostCount;
@override@JsonKey() final  int shareCount;
@override@JsonKey() final  int saveCount;
@override@JsonKey() final  bool isRepost;
@override@JsonKey() final  bool isAnonymous;
@override@JsonKey(name: 'moderation_status') final  String moderationStatus;
@override@JsonKey(name: 'moderation_reason') final  String moderationReason;
@override@JsonKey(name: 'moderation_notice') final  ModerationNotice? moderationNotice;
 final  List<ModerationBadge> _moderationBadges;
@override@JsonKey(name: 'moderation_badges') List<ModerationBadge> get moderationBadges {
  if (_moderationBadges is EqualUnmodifiableListView) return _moderationBadges;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_moderationBadges);
}

@override@JsonKey(name: 'is_personal_experience') final  bool isPersonalExperience;
 final  List<String> _evidenceLinks;
@override@JsonKey(name: 'evidence_links') List<String> get evidenceLinks {
  if (_evidenceLinks is EqualUnmodifiableListView) return _evidenceLinks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_evidenceLinks);
}


/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityPostCopyWith<_CommunityPost> get copyWith => __$CommunityPostCopyWithImpl<_CommunityPost>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityPostToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityPost&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.authorId, authorId) || other.authorId == authorId)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaMime, mediaMime) || other.mediaMime == mediaMime)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.isLiked, isLiked) || other.isLiked == isLiked)&&const DeepCollectionEquality().equals(other._comments, _comments)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&(identical(other.repostCount, repostCount) || other.repostCount == repostCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.saveCount, saveCount) || other.saveCount == saveCount)&&(identical(other.isRepost, isRepost) || other.isRepost == isRepost)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&(identical(other.moderationStatus, moderationStatus) || other.moderationStatus == moderationStatus)&&(identical(other.moderationReason, moderationReason) || other.moderationReason == moderationReason)&&(identical(other.moderationNotice, moderationNotice) || other.moderationNotice == moderationNotice)&&const DeepCollectionEquality().equals(other._moderationBadges, _moderationBadges)&&(identical(other.isPersonalExperience, isPersonalExperience) || other.isPersonalExperience == isPersonalExperience)&&const DeepCollectionEquality().equals(other._evidenceLinks, _evidenceLinks));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,conversationId,authorId,body,mediaUrl,mediaMime,isPinned,likeCount,commentCount,authorData,isLiked,const DeepCollectionEquality().hash(_comments),createdAt,viewCount,repostCount,shareCount,saveCount,isRepost,isAnonymous,moderationStatus,moderationReason,moderationNotice,const DeepCollectionEquality().hash(_moderationBadges),isPersonalExperience,const DeepCollectionEquality().hash(_evidenceLinks)]);

@override
String toString() {
  return 'CommunityPost(id: $id, conversationId: $conversationId, authorId: $authorId, body: $body, mediaUrl: $mediaUrl, mediaMime: $mediaMime, isPinned: $isPinned, likeCount: $likeCount, commentCount: $commentCount, authorData: $authorData, isLiked: $isLiked, comments: $comments, createdAt: $createdAt, viewCount: $viewCount, repostCount: $repostCount, shareCount: $shareCount, saveCount: $saveCount, isRepost: $isRepost, isAnonymous: $isAnonymous, moderationStatus: $moderationStatus, moderationReason: $moderationReason, moderationNotice: $moderationNotice, moderationBadges: $moderationBadges, isPersonalExperience: $isPersonalExperience, evidenceLinks: $evidenceLinks)';
}


}

/// @nodoc
abstract mixin class _$CommunityPostCopyWith<$Res> implements $CommunityPostCopyWith<$Res> {
  factory _$CommunityPostCopyWith(_CommunityPost value, $Res Function(_CommunityPost) _then) = __$CommunityPostCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'author_id') String authorId, String body,@JsonKey(name: 'media_url') String mediaUrl,@JsonKey(name: 'media_mime') String mediaMime,@JsonKey(name: 'is_pinned') bool isPinned,@JsonKey(name: 'like_count') int likeCount,@JsonKey(name: 'comment_count') int commentCount,@JsonKey(name: 'author_data') ProfileBrief authorData,@JsonKey(name: 'is_liked') bool isLiked, List<CommunityPostComment> comments,@JsonKey(name: 'created_at') String createdAt, int viewCount, int repostCount, int shareCount, int saveCount, bool isRepost, bool isAnonymous,@JsonKey(name: 'moderation_status') String moderationStatus,@JsonKey(name: 'moderation_reason') String moderationReason,@JsonKey(name: 'moderation_notice') ModerationNotice? moderationNotice,@JsonKey(name: 'moderation_badges') List<ModerationBadge> moderationBadges,@JsonKey(name: 'is_personal_experience') bool isPersonalExperience,@JsonKey(name: 'evidence_links') List<String> evidenceLinks
});


@override $ProfileBriefCopyWith<$Res> get authorData;@override $ModerationNoticeCopyWith<$Res>? get moderationNotice;

}
/// @nodoc
class __$CommunityPostCopyWithImpl<$Res>
    implements _$CommunityPostCopyWith<$Res> {
  __$CommunityPostCopyWithImpl(this._self, this._then);

  final _CommunityPost _self;
  final $Res Function(_CommunityPost) _then;

/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? authorId = null,Object? body = null,Object? mediaUrl = null,Object? mediaMime = null,Object? isPinned = null,Object? likeCount = null,Object? commentCount = null,Object? authorData = null,Object? isLiked = null,Object? comments = null,Object? createdAt = null,Object? viewCount = null,Object? repostCount = null,Object? shareCount = null,Object? saveCount = null,Object? isRepost = null,Object? isAnonymous = null,Object? moderationStatus = null,Object? moderationReason = null,Object? moderationNotice = freezed,Object? moderationBadges = null,Object? isPersonalExperience = null,Object? evidenceLinks = null,}) {
  return _then(_CommunityPost(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,authorId: null == authorId ? _self.authorId : authorId // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,mediaMime: null == mediaMime ? _self.mediaMime : mediaMime // ignore: cast_nullable_to_non_nullable
as String,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as ProfileBrief,isLiked: null == isLiked ? _self.isLiked : isLiked // ignore: cast_nullable_to_non_nullable
as bool,comments: null == comments ? _self._comments : comments // ignore: cast_nullable_to_non_nullable
as List<CommunityPostComment>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,repostCount: null == repostCount ? _self.repostCount : repostCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,saveCount: null == saveCount ? _self.saveCount : saveCount // ignore: cast_nullable_to_non_nullable
as int,isRepost: null == isRepost ? _self.isRepost : isRepost // ignore: cast_nullable_to_non_nullable
as bool,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,moderationStatus: null == moderationStatus ? _self.moderationStatus : moderationStatus // ignore: cast_nullable_to_non_nullable
as String,moderationReason: null == moderationReason ? _self.moderationReason : moderationReason // ignore: cast_nullable_to_non_nullable
as String,moderationNotice: freezed == moderationNotice ? _self.moderationNotice : moderationNotice // ignore: cast_nullable_to_non_nullable
as ModerationNotice?,moderationBadges: null == moderationBadges ? _self._moderationBadges : moderationBadges // ignore: cast_nullable_to_non_nullable
as List<ModerationBadge>,isPersonalExperience: null == isPersonalExperience ? _self.isPersonalExperience : isPersonalExperience // ignore: cast_nullable_to_non_nullable
as bool,evidenceLinks: null == evidenceLinks ? _self._evidenceLinks : evidenceLinks // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ProfileBriefCopyWith<$Res> get authorData {
  
  return $ProfileBriefCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}/// Create a copy of CommunityPost
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ModerationNoticeCopyWith<$Res>? get moderationNotice {
    if (_self.moderationNotice == null) {
    return null;
  }

  return $ModerationNoticeCopyWith<$Res>(_self.moderationNotice!, (value) {
    return _then(_self.copyWith(moderationNotice: value));
  });
}
}


/// @nodoc
mixin _$CommunityListData {

 List<Conversation> get mine; List<Conversation> get discover;
/// Create a copy of CommunityListData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityListDataCopyWith<CommunityListData> get copyWith => _$CommunityListDataCopyWithImpl<CommunityListData>(this as CommunityListData, _$identity);

  /// Serializes this CommunityListData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityListData&&const DeepCollectionEquality().equals(other.mine, mine)&&const DeepCollectionEquality().equals(other.discover, discover));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(mine),const DeepCollectionEquality().hash(discover));

@override
String toString() {
  return 'CommunityListData(mine: $mine, discover: $discover)';
}


}

/// @nodoc
abstract mixin class $CommunityListDataCopyWith<$Res>  {
  factory $CommunityListDataCopyWith(CommunityListData value, $Res Function(CommunityListData) _then) = _$CommunityListDataCopyWithImpl;
@useResult
$Res call({
 List<Conversation> mine, List<Conversation> discover
});




}
/// @nodoc
class _$CommunityListDataCopyWithImpl<$Res>
    implements $CommunityListDataCopyWith<$Res> {
  _$CommunityListDataCopyWithImpl(this._self, this._then);

  final CommunityListData _self;
  final $Res Function(CommunityListData) _then;

/// Create a copy of CommunityListData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? mine = null,Object? discover = null,}) {
  return _then(_self.copyWith(
mine: null == mine ? _self.mine : mine // ignore: cast_nullable_to_non_nullable
as List<Conversation>,discover: null == discover ? _self.discover : discover // ignore: cast_nullable_to_non_nullable
as List<Conversation>,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityListData].
extension CommunityListDataPatterns on CommunityListData {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityListData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityListData() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityListData value)  $default,){
final _that = this;
switch (_that) {
case _CommunityListData():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityListData value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityListData() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<Conversation> mine,  List<Conversation> discover)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityListData() when $default != null:
return $default(_that.mine,_that.discover);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<Conversation> mine,  List<Conversation> discover)  $default,) {final _that = this;
switch (_that) {
case _CommunityListData():
return $default(_that.mine,_that.discover);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<Conversation> mine,  List<Conversation> discover)?  $default,) {final _that = this;
switch (_that) {
case _CommunityListData() when $default != null:
return $default(_that.mine,_that.discover);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityListData implements CommunityListData {
  const _CommunityListData({final  List<Conversation> mine = const <Conversation>[], final  List<Conversation> discover = const <Conversation>[]}): _mine = mine,_discover = discover;
  factory _CommunityListData.fromJson(Map<String, dynamic> json) => _$CommunityListDataFromJson(json);

 final  List<Conversation> _mine;
@override@JsonKey() List<Conversation> get mine {
  if (_mine is EqualUnmodifiableListView) return _mine;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mine);
}

 final  List<Conversation> _discover;
@override@JsonKey() List<Conversation> get discover {
  if (_discover is EqualUnmodifiableListView) return _discover;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_discover);
}


/// Create a copy of CommunityListData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityListDataCopyWith<_CommunityListData> get copyWith => __$CommunityListDataCopyWithImpl<_CommunityListData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityListDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityListData&&const DeepCollectionEquality().equals(other._mine, _mine)&&const DeepCollectionEquality().equals(other._discover, _discover));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_mine),const DeepCollectionEquality().hash(_discover));

@override
String toString() {
  return 'CommunityListData(mine: $mine, discover: $discover)';
}


}

/// @nodoc
abstract mixin class _$CommunityListDataCopyWith<$Res> implements $CommunityListDataCopyWith<$Res> {
  factory _$CommunityListDataCopyWith(_CommunityListData value, $Res Function(_CommunityListData) _then) = __$CommunityListDataCopyWithImpl;
@override @useResult
$Res call({
 List<Conversation> mine, List<Conversation> discover
});




}
/// @nodoc
class __$CommunityListDataCopyWithImpl<$Res>
    implements _$CommunityListDataCopyWith<$Res> {
  __$CommunityListDataCopyWithImpl(this._self, this._then);

  final _CommunityListData _self;
  final $Res Function(_CommunityListData) _then;

/// Create a copy of CommunityListData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? mine = null,Object? discover = null,}) {
  return _then(_CommunityListData(
mine: null == mine ? _self._mine : mine // ignore: cast_nullable_to_non_nullable
as List<Conversation>,discover: null == discover ? _self._discover : discover // ignore: cast_nullable_to_non_nullable
as List<Conversation>,
  ));
}


}


/// @nodoc
mixin _$CommunityDetail {

 String get id;@JsonKey(name: 'is_group') bool get isGroup;@JsonKey(name: 'is_community') bool get isCommunity;@JsonKey(name: 'group_name') String get groupName;@JsonKey(name: 'group_avatar_url') String get groupAvatarUrl;@JsonKey(name: 'group_gym_id') String? get groupGymId;@JsonKey(name: 'sub_channel') String get subChannel;@JsonKey(name: 'call_in_progress') bool get callInProgress;@JsonKey(name: 'is_archived') bool get isArchived;@JsonKey(name: 'is_muted') bool get isMuted;@JsonKey(name: 'is_pinned') bool get isPinned; String get description;@JsonKey(name: 'cover_url') String get coverUrl;@JsonKey(name: 'invite_code') String get inviteCode;@JsonKey(name: 'is_public') bool get isPublic;@JsonKey(name: 'membership_role') String? get membershipRole;@JsonKey(name: 'my_role') String? get myRole;@JsonKey(name: 'member_count') int get memberCount;@JsonKey(name: 'participants_data') List<ParticipantData> get participantsData; List<CommunityMember> get members;@JsonKey(name: 'unread_count') int get unreadCount;@JsonKey(name: 'last_message') LastMessageData? get lastMessage;@JsonKey(name: 'last_message_at') String? get lastMessageAt;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of CommunityDetail
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityDetailCopyWith<CommunityDetail> get copyWith => _$CommunityDetailCopyWithImpl<CommunityDetail>(this as CommunityDetail, _$identity);

  /// Serializes this CommunityDetail to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityDetail&&(identical(other.id, id) || other.id == id)&&(identical(other.isGroup, isGroup) || other.isGroup == isGroup)&&(identical(other.isCommunity, isCommunity) || other.isCommunity == isCommunity)&&(identical(other.groupName, groupName) || other.groupName == groupName)&&(identical(other.groupAvatarUrl, groupAvatarUrl) || other.groupAvatarUrl == groupAvatarUrl)&&(identical(other.groupGymId, groupGymId) || other.groupGymId == groupGymId)&&(identical(other.subChannel, subChannel) || other.subChannel == subChannel)&&(identical(other.callInProgress, callInProgress) || other.callInProgress == callInProgress)&&(identical(other.isArchived, isArchived) || other.isArchived == isArchived)&&(identical(other.isMuted, isMuted) || other.isMuted == isMuted)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.description, description) || other.description == description)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.inviteCode, inviteCode) || other.inviteCode == inviteCode)&&(identical(other.isPublic, isPublic) || other.isPublic == isPublic)&&(identical(other.membershipRole, membershipRole) || other.membershipRole == membershipRole)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&const DeepCollectionEquality().equals(other.participantsData, participantsData)&&const DeepCollectionEquality().equals(other.members, members)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,isGroup,isCommunity,groupName,groupAvatarUrl,groupGymId,subChannel,callInProgress,isArchived,isMuted,isPinned,description,coverUrl,inviteCode,isPublic,membershipRole,myRole,memberCount,const DeepCollectionEquality().hash(participantsData),const DeepCollectionEquality().hash(members),unreadCount,lastMessage,lastMessageAt,createdAt]);

@override
String toString() {
  return 'CommunityDetail(id: $id, isGroup: $isGroup, isCommunity: $isCommunity, groupName: $groupName, groupAvatarUrl: $groupAvatarUrl, groupGymId: $groupGymId, subChannel: $subChannel, callInProgress: $callInProgress, isArchived: $isArchived, isMuted: $isMuted, isPinned: $isPinned, description: $description, coverUrl: $coverUrl, inviteCode: $inviteCode, isPublic: $isPublic, membershipRole: $membershipRole, myRole: $myRole, memberCount: $memberCount, participantsData: $participantsData, members: $members, unreadCount: $unreadCount, lastMessage: $lastMessage, lastMessageAt: $lastMessageAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $CommunityDetailCopyWith<$Res>  {
  factory $CommunityDetailCopyWith(CommunityDetail value, $Res Function(CommunityDetail) _then) = _$CommunityDetailCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'is_group') bool isGroup,@JsonKey(name: 'is_community') bool isCommunity,@JsonKey(name: 'group_name') String groupName,@JsonKey(name: 'group_avatar_url') String groupAvatarUrl,@JsonKey(name: 'group_gym_id') String? groupGymId,@JsonKey(name: 'sub_channel') String subChannel,@JsonKey(name: 'call_in_progress') bool callInProgress,@JsonKey(name: 'is_archived') bool isArchived,@JsonKey(name: 'is_muted') bool isMuted,@JsonKey(name: 'is_pinned') bool isPinned, String description,@JsonKey(name: 'cover_url') String coverUrl,@JsonKey(name: 'invite_code') String inviteCode,@JsonKey(name: 'is_public') bool isPublic,@JsonKey(name: 'membership_role') String? membershipRole,@JsonKey(name: 'my_role') String? myRole,@JsonKey(name: 'member_count') int memberCount,@JsonKey(name: 'participants_data') List<ParticipantData> participantsData, List<CommunityMember> members,@JsonKey(name: 'unread_count') int unreadCount,@JsonKey(name: 'last_message') LastMessageData? lastMessage,@JsonKey(name: 'last_message_at') String? lastMessageAt,@JsonKey(name: 'created_at') String createdAt
});


$LastMessageDataCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class _$CommunityDetailCopyWithImpl<$Res>
    implements $CommunityDetailCopyWith<$Res> {
  _$CommunityDetailCopyWithImpl(this._self, this._then);

  final CommunityDetail _self;
  final $Res Function(CommunityDetail) _then;

/// Create a copy of CommunityDetail
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? isGroup = null,Object? isCommunity = null,Object? groupName = null,Object? groupAvatarUrl = null,Object? groupGymId = freezed,Object? subChannel = null,Object? callInProgress = null,Object? isArchived = null,Object? isMuted = null,Object? isPinned = null,Object? description = null,Object? coverUrl = null,Object? inviteCode = null,Object? isPublic = null,Object? membershipRole = freezed,Object? myRole = freezed,Object? memberCount = null,Object? participantsData = null,Object? members = null,Object? unreadCount = null,Object? lastMessage = freezed,Object? lastMessageAt = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,isGroup: null == isGroup ? _self.isGroup : isGroup // ignore: cast_nullable_to_non_nullable
as bool,isCommunity: null == isCommunity ? _self.isCommunity : isCommunity // ignore: cast_nullable_to_non_nullable
as bool,groupName: null == groupName ? _self.groupName : groupName // ignore: cast_nullable_to_non_nullable
as String,groupAvatarUrl: null == groupAvatarUrl ? _self.groupAvatarUrl : groupAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,groupGymId: freezed == groupGymId ? _self.groupGymId : groupGymId // ignore: cast_nullable_to_non_nullable
as String?,subChannel: null == subChannel ? _self.subChannel : subChannel // ignore: cast_nullable_to_non_nullable
as String,callInProgress: null == callInProgress ? _self.callInProgress : callInProgress // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isMuted: null == isMuted ? _self.isMuted : isMuted // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,inviteCode: null == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String,isPublic: null == isPublic ? _self.isPublic : isPublic // ignore: cast_nullable_to_non_nullable
as bool,membershipRole: freezed == membershipRole ? _self.membershipRole : membershipRole // ignore: cast_nullable_to_non_nullable
as String?,myRole: freezed == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,participantsData: null == participantsData ? _self.participantsData : participantsData // ignore: cast_nullable_to_non_nullable
as List<ParticipantData>,members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as List<CommunityMember>,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as LastMessageData?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of CommunityDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LastMessageDataCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $LastMessageDataCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// Adds pattern-matching-related methods to [CommunityDetail].
extension CommunityDetailPatterns on CommunityDetail {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityDetail value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityDetail() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityDetail value)  $default,){
final _that = this;
switch (_that) {
case _CommunityDetail():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityDetail value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityDetail() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'is_group')  bool isGroup, @JsonKey(name: 'is_community')  bool isCommunity, @JsonKey(name: 'group_name')  String groupName, @JsonKey(name: 'group_avatar_url')  String groupAvatarUrl, @JsonKey(name: 'group_gym_id')  String? groupGymId, @JsonKey(name: 'sub_channel')  String subChannel, @JsonKey(name: 'call_in_progress')  bool callInProgress, @JsonKey(name: 'is_archived')  bool isArchived, @JsonKey(name: 'is_muted')  bool isMuted, @JsonKey(name: 'is_pinned')  bool isPinned,  String description, @JsonKey(name: 'cover_url')  String coverUrl, @JsonKey(name: 'invite_code')  String inviteCode, @JsonKey(name: 'is_public')  bool isPublic, @JsonKey(name: 'membership_role')  String? membershipRole, @JsonKey(name: 'my_role')  String? myRole, @JsonKey(name: 'member_count')  int memberCount, @JsonKey(name: 'participants_data')  List<ParticipantData> participantsData,  List<CommunityMember> members, @JsonKey(name: 'unread_count')  int unreadCount, @JsonKey(name: 'last_message')  LastMessageData? lastMessage, @JsonKey(name: 'last_message_at')  String? lastMessageAt, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityDetail() when $default != null:
return $default(_that.id,_that.isGroup,_that.isCommunity,_that.groupName,_that.groupAvatarUrl,_that.groupGymId,_that.subChannel,_that.callInProgress,_that.isArchived,_that.isMuted,_that.isPinned,_that.description,_that.coverUrl,_that.inviteCode,_that.isPublic,_that.membershipRole,_that.myRole,_that.memberCount,_that.participantsData,_that.members,_that.unreadCount,_that.lastMessage,_that.lastMessageAt,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'is_group')  bool isGroup, @JsonKey(name: 'is_community')  bool isCommunity, @JsonKey(name: 'group_name')  String groupName, @JsonKey(name: 'group_avatar_url')  String groupAvatarUrl, @JsonKey(name: 'group_gym_id')  String? groupGymId, @JsonKey(name: 'sub_channel')  String subChannel, @JsonKey(name: 'call_in_progress')  bool callInProgress, @JsonKey(name: 'is_archived')  bool isArchived, @JsonKey(name: 'is_muted')  bool isMuted, @JsonKey(name: 'is_pinned')  bool isPinned,  String description, @JsonKey(name: 'cover_url')  String coverUrl, @JsonKey(name: 'invite_code')  String inviteCode, @JsonKey(name: 'is_public')  bool isPublic, @JsonKey(name: 'membership_role')  String? membershipRole, @JsonKey(name: 'my_role')  String? myRole, @JsonKey(name: 'member_count')  int memberCount, @JsonKey(name: 'participants_data')  List<ParticipantData> participantsData,  List<CommunityMember> members, @JsonKey(name: 'unread_count')  int unreadCount, @JsonKey(name: 'last_message')  LastMessageData? lastMessage, @JsonKey(name: 'last_message_at')  String? lastMessageAt, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _CommunityDetail():
return $default(_that.id,_that.isGroup,_that.isCommunity,_that.groupName,_that.groupAvatarUrl,_that.groupGymId,_that.subChannel,_that.callInProgress,_that.isArchived,_that.isMuted,_that.isPinned,_that.description,_that.coverUrl,_that.inviteCode,_that.isPublic,_that.membershipRole,_that.myRole,_that.memberCount,_that.participantsData,_that.members,_that.unreadCount,_that.lastMessage,_that.lastMessageAt,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'is_group')  bool isGroup, @JsonKey(name: 'is_community')  bool isCommunity, @JsonKey(name: 'group_name')  String groupName, @JsonKey(name: 'group_avatar_url')  String groupAvatarUrl, @JsonKey(name: 'group_gym_id')  String? groupGymId, @JsonKey(name: 'sub_channel')  String subChannel, @JsonKey(name: 'call_in_progress')  bool callInProgress, @JsonKey(name: 'is_archived')  bool isArchived, @JsonKey(name: 'is_muted')  bool isMuted, @JsonKey(name: 'is_pinned')  bool isPinned,  String description, @JsonKey(name: 'cover_url')  String coverUrl, @JsonKey(name: 'invite_code')  String inviteCode, @JsonKey(name: 'is_public')  bool isPublic, @JsonKey(name: 'membership_role')  String? membershipRole, @JsonKey(name: 'my_role')  String? myRole, @JsonKey(name: 'member_count')  int memberCount, @JsonKey(name: 'participants_data')  List<ParticipantData> participantsData,  List<CommunityMember> members, @JsonKey(name: 'unread_count')  int unreadCount, @JsonKey(name: 'last_message')  LastMessageData? lastMessage, @JsonKey(name: 'last_message_at')  String? lastMessageAt, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _CommunityDetail() when $default != null:
return $default(_that.id,_that.isGroup,_that.isCommunity,_that.groupName,_that.groupAvatarUrl,_that.groupGymId,_that.subChannel,_that.callInProgress,_that.isArchived,_that.isMuted,_that.isPinned,_that.description,_that.coverUrl,_that.inviteCode,_that.isPublic,_that.membershipRole,_that.myRole,_that.memberCount,_that.participantsData,_that.members,_that.unreadCount,_that.lastMessage,_that.lastMessageAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityDetail implements CommunityDetail {
  const _CommunityDetail({required this.id, @JsonKey(name: 'is_group') this.isGroup = false, @JsonKey(name: 'is_community') this.isCommunity = true, @JsonKey(name: 'group_name') this.groupName = '', @JsonKey(name: 'group_avatar_url') this.groupAvatarUrl = '', @JsonKey(name: 'group_gym_id') this.groupGymId, @JsonKey(name: 'sub_channel') this.subChannel = '', @JsonKey(name: 'call_in_progress') this.callInProgress = false, @JsonKey(name: 'is_archived') this.isArchived = false, @JsonKey(name: 'is_muted') this.isMuted = false, @JsonKey(name: 'is_pinned') this.isPinned = false, this.description = '', @JsonKey(name: 'cover_url') this.coverUrl = '', @JsonKey(name: 'invite_code') this.inviteCode = '', @JsonKey(name: 'is_public') this.isPublic = false, @JsonKey(name: 'membership_role') this.membershipRole, @JsonKey(name: 'my_role') this.myRole, @JsonKey(name: 'member_count') this.memberCount = 0, @JsonKey(name: 'participants_data') final  List<ParticipantData> participantsData = const <ParticipantData>[], final  List<CommunityMember> members = const <CommunityMember>[], @JsonKey(name: 'unread_count') this.unreadCount = 0, @JsonKey(name: 'last_message') this.lastMessage, @JsonKey(name: 'last_message_at') this.lastMessageAt, @JsonKey(name: 'created_at') this.createdAt = ''}): _participantsData = participantsData,_members = members;
  factory _CommunityDetail.fromJson(Map<String, dynamic> json) => _$CommunityDetailFromJson(json);

@override final  String id;
@override@JsonKey(name: 'is_group') final  bool isGroup;
@override@JsonKey(name: 'is_community') final  bool isCommunity;
@override@JsonKey(name: 'group_name') final  String groupName;
@override@JsonKey(name: 'group_avatar_url') final  String groupAvatarUrl;
@override@JsonKey(name: 'group_gym_id') final  String? groupGymId;
@override@JsonKey(name: 'sub_channel') final  String subChannel;
@override@JsonKey(name: 'call_in_progress') final  bool callInProgress;
@override@JsonKey(name: 'is_archived') final  bool isArchived;
@override@JsonKey(name: 'is_muted') final  bool isMuted;
@override@JsonKey(name: 'is_pinned') final  bool isPinned;
@override@JsonKey() final  String description;
@override@JsonKey(name: 'cover_url') final  String coverUrl;
@override@JsonKey(name: 'invite_code') final  String inviteCode;
@override@JsonKey(name: 'is_public') final  bool isPublic;
@override@JsonKey(name: 'membership_role') final  String? membershipRole;
@override@JsonKey(name: 'my_role') final  String? myRole;
@override@JsonKey(name: 'member_count') final  int memberCount;
 final  List<ParticipantData> _participantsData;
@override@JsonKey(name: 'participants_data') List<ParticipantData> get participantsData {
  if (_participantsData is EqualUnmodifiableListView) return _participantsData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_participantsData);
}

 final  List<CommunityMember> _members;
@override@JsonKey() List<CommunityMember> get members {
  if (_members is EqualUnmodifiableListView) return _members;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_members);
}

@override@JsonKey(name: 'unread_count') final  int unreadCount;
@override@JsonKey(name: 'last_message') final  LastMessageData? lastMessage;
@override@JsonKey(name: 'last_message_at') final  String? lastMessageAt;
@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of CommunityDetail
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityDetailCopyWith<_CommunityDetail> get copyWith => __$CommunityDetailCopyWithImpl<_CommunityDetail>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityDetailToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityDetail&&(identical(other.id, id) || other.id == id)&&(identical(other.isGroup, isGroup) || other.isGroup == isGroup)&&(identical(other.isCommunity, isCommunity) || other.isCommunity == isCommunity)&&(identical(other.groupName, groupName) || other.groupName == groupName)&&(identical(other.groupAvatarUrl, groupAvatarUrl) || other.groupAvatarUrl == groupAvatarUrl)&&(identical(other.groupGymId, groupGymId) || other.groupGymId == groupGymId)&&(identical(other.subChannel, subChannel) || other.subChannel == subChannel)&&(identical(other.callInProgress, callInProgress) || other.callInProgress == callInProgress)&&(identical(other.isArchived, isArchived) || other.isArchived == isArchived)&&(identical(other.isMuted, isMuted) || other.isMuted == isMuted)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.description, description) || other.description == description)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.inviteCode, inviteCode) || other.inviteCode == inviteCode)&&(identical(other.isPublic, isPublic) || other.isPublic == isPublic)&&(identical(other.membershipRole, membershipRole) || other.membershipRole == membershipRole)&&(identical(other.myRole, myRole) || other.myRole == myRole)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&const DeepCollectionEquality().equals(other._participantsData, _participantsData)&&const DeepCollectionEquality().equals(other._members, _members)&&(identical(other.unreadCount, unreadCount) || other.unreadCount == unreadCount)&&(identical(other.lastMessage, lastMessage) || other.lastMessage == lastMessage)&&(identical(other.lastMessageAt, lastMessageAt) || other.lastMessageAt == lastMessageAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,isGroup,isCommunity,groupName,groupAvatarUrl,groupGymId,subChannel,callInProgress,isArchived,isMuted,isPinned,description,coverUrl,inviteCode,isPublic,membershipRole,myRole,memberCount,const DeepCollectionEquality().hash(_participantsData),const DeepCollectionEquality().hash(_members),unreadCount,lastMessage,lastMessageAt,createdAt]);

@override
String toString() {
  return 'CommunityDetail(id: $id, isGroup: $isGroup, isCommunity: $isCommunity, groupName: $groupName, groupAvatarUrl: $groupAvatarUrl, groupGymId: $groupGymId, subChannel: $subChannel, callInProgress: $callInProgress, isArchived: $isArchived, isMuted: $isMuted, isPinned: $isPinned, description: $description, coverUrl: $coverUrl, inviteCode: $inviteCode, isPublic: $isPublic, membershipRole: $membershipRole, myRole: $myRole, memberCount: $memberCount, participantsData: $participantsData, members: $members, unreadCount: $unreadCount, lastMessage: $lastMessage, lastMessageAt: $lastMessageAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$CommunityDetailCopyWith<$Res> implements $CommunityDetailCopyWith<$Res> {
  factory _$CommunityDetailCopyWith(_CommunityDetail value, $Res Function(_CommunityDetail) _then) = __$CommunityDetailCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'is_group') bool isGroup,@JsonKey(name: 'is_community') bool isCommunity,@JsonKey(name: 'group_name') String groupName,@JsonKey(name: 'group_avatar_url') String groupAvatarUrl,@JsonKey(name: 'group_gym_id') String? groupGymId,@JsonKey(name: 'sub_channel') String subChannel,@JsonKey(name: 'call_in_progress') bool callInProgress,@JsonKey(name: 'is_archived') bool isArchived,@JsonKey(name: 'is_muted') bool isMuted,@JsonKey(name: 'is_pinned') bool isPinned, String description,@JsonKey(name: 'cover_url') String coverUrl,@JsonKey(name: 'invite_code') String inviteCode,@JsonKey(name: 'is_public') bool isPublic,@JsonKey(name: 'membership_role') String? membershipRole,@JsonKey(name: 'my_role') String? myRole,@JsonKey(name: 'member_count') int memberCount,@JsonKey(name: 'participants_data') List<ParticipantData> participantsData, List<CommunityMember> members,@JsonKey(name: 'unread_count') int unreadCount,@JsonKey(name: 'last_message') LastMessageData? lastMessage,@JsonKey(name: 'last_message_at') String? lastMessageAt,@JsonKey(name: 'created_at') String createdAt
});


@override $LastMessageDataCopyWith<$Res>? get lastMessage;

}
/// @nodoc
class __$CommunityDetailCopyWithImpl<$Res>
    implements _$CommunityDetailCopyWith<$Res> {
  __$CommunityDetailCopyWithImpl(this._self, this._then);

  final _CommunityDetail _self;
  final $Res Function(_CommunityDetail) _then;

/// Create a copy of CommunityDetail
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? isGroup = null,Object? isCommunity = null,Object? groupName = null,Object? groupAvatarUrl = null,Object? groupGymId = freezed,Object? subChannel = null,Object? callInProgress = null,Object? isArchived = null,Object? isMuted = null,Object? isPinned = null,Object? description = null,Object? coverUrl = null,Object? inviteCode = null,Object? isPublic = null,Object? membershipRole = freezed,Object? myRole = freezed,Object? memberCount = null,Object? participantsData = null,Object? members = null,Object? unreadCount = null,Object? lastMessage = freezed,Object? lastMessageAt = freezed,Object? createdAt = null,}) {
  return _then(_CommunityDetail(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,isGroup: null == isGroup ? _self.isGroup : isGroup // ignore: cast_nullable_to_non_nullable
as bool,isCommunity: null == isCommunity ? _self.isCommunity : isCommunity // ignore: cast_nullable_to_non_nullable
as bool,groupName: null == groupName ? _self.groupName : groupName // ignore: cast_nullable_to_non_nullable
as String,groupAvatarUrl: null == groupAvatarUrl ? _self.groupAvatarUrl : groupAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,groupGymId: freezed == groupGymId ? _self.groupGymId : groupGymId // ignore: cast_nullable_to_non_nullable
as String?,subChannel: null == subChannel ? _self.subChannel : subChannel // ignore: cast_nullable_to_non_nullable
as String,callInProgress: null == callInProgress ? _self.callInProgress : callInProgress // ignore: cast_nullable_to_non_nullable
as bool,isArchived: null == isArchived ? _self.isArchived : isArchived // ignore: cast_nullable_to_non_nullable
as bool,isMuted: null == isMuted ? _self.isMuted : isMuted // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,inviteCode: null == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String,isPublic: null == isPublic ? _self.isPublic : isPublic // ignore: cast_nullable_to_non_nullable
as bool,membershipRole: freezed == membershipRole ? _self.membershipRole : membershipRole // ignore: cast_nullable_to_non_nullable
as String?,myRole: freezed == myRole ? _self.myRole : myRole // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,participantsData: null == participantsData ? _self._participantsData : participantsData // ignore: cast_nullable_to_non_nullable
as List<ParticipantData>,members: null == members ? _self._members : members // ignore: cast_nullable_to_non_nullable
as List<CommunityMember>,unreadCount: null == unreadCount ? _self.unreadCount : unreadCount // ignore: cast_nullable_to_non_nullable
as int,lastMessage: freezed == lastMessage ? _self.lastMessage : lastMessage // ignore: cast_nullable_to_non_nullable
as LastMessageData?,lastMessageAt: freezed == lastMessageAt ? _self.lastMessageAt : lastMessageAt // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of CommunityDetail
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LastMessageDataCopyWith<$Res>? get lastMessage {
    if (_self.lastMessage == null) {
    return null;
  }

  return $LastMessageDataCopyWith<$Res>(_self.lastMessage!, (value) {
    return _then(_self.copyWith(lastMessage: value));
  });
}
}


/// @nodoc
mixin _$ReplyData {

 String get id; String get body;@JsonKey(name: 'sender_name') String get senderName;@JsonKey(name: 'message_type') String get messageType;@JsonKey(name: 'media_url') String get mediaUrl;
/// Create a copy of ReplyData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReplyDataCopyWith<ReplyData> get copyWith => _$ReplyDataCopyWithImpl<ReplyData>(this as ReplyData, _$identity);

  /// Serializes this ReplyData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReplyData&&(identical(other.id, id) || other.id == id)&&(identical(other.body, body) || other.body == body)&&(identical(other.senderName, senderName) || other.senderName == senderName)&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,body,senderName,messageType,mediaUrl);

@override
String toString() {
  return 'ReplyData(id: $id, body: $body, senderName: $senderName, messageType: $messageType, mediaUrl: $mediaUrl)';
}


}

/// @nodoc
abstract mixin class $ReplyDataCopyWith<$Res>  {
  factory $ReplyDataCopyWith(ReplyData value, $Res Function(ReplyData) _then) = _$ReplyDataCopyWithImpl;
@useResult
$Res call({
 String id, String body,@JsonKey(name: 'sender_name') String senderName,@JsonKey(name: 'message_type') String messageType,@JsonKey(name: 'media_url') String mediaUrl
});




}
/// @nodoc
class _$ReplyDataCopyWithImpl<$Res>
    implements $ReplyDataCopyWith<$Res> {
  _$ReplyDataCopyWithImpl(this._self, this._then);

  final ReplyData _self;
  final $Res Function(ReplyData) _then;

/// Create a copy of ReplyData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? body = null,Object? senderName = null,Object? messageType = null,Object? mediaUrl = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ReplyData].
extension ReplyDataPatterns on ReplyData {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReplyData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReplyData() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReplyData value)  $default,){
final _that = this;
switch (_that) {
case _ReplyData():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReplyData value)?  $default,){
final _that = this;
switch (_that) {
case _ReplyData() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String body, @JsonKey(name: 'sender_name')  String senderName, @JsonKey(name: 'message_type')  String messageType, @JsonKey(name: 'media_url')  String mediaUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReplyData() when $default != null:
return $default(_that.id,_that.body,_that.senderName,_that.messageType,_that.mediaUrl);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String body, @JsonKey(name: 'sender_name')  String senderName, @JsonKey(name: 'message_type')  String messageType, @JsonKey(name: 'media_url')  String mediaUrl)  $default,) {final _that = this;
switch (_that) {
case _ReplyData():
return $default(_that.id,_that.body,_that.senderName,_that.messageType,_that.mediaUrl);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String body, @JsonKey(name: 'sender_name')  String senderName, @JsonKey(name: 'message_type')  String messageType, @JsonKey(name: 'media_url')  String mediaUrl)?  $default,) {final _that = this;
switch (_that) {
case _ReplyData() when $default != null:
return $default(_that.id,_that.body,_that.senderName,_that.messageType,_that.mediaUrl);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReplyData implements ReplyData {
  const _ReplyData({required this.id, this.body = '', @JsonKey(name: 'sender_name') this.senderName = '', @JsonKey(name: 'message_type') this.messageType = 'text', @JsonKey(name: 'media_url') this.mediaUrl = ''});
  factory _ReplyData.fromJson(Map<String, dynamic> json) => _$ReplyDataFromJson(json);

@override final  String id;
@override@JsonKey() final  String body;
@override@JsonKey(name: 'sender_name') final  String senderName;
@override@JsonKey(name: 'message_type') final  String messageType;
@override@JsonKey(name: 'media_url') final  String mediaUrl;

/// Create a copy of ReplyData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReplyDataCopyWith<_ReplyData> get copyWith => __$ReplyDataCopyWithImpl<_ReplyData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReplyDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReplyData&&(identical(other.id, id) || other.id == id)&&(identical(other.body, body) || other.body == body)&&(identical(other.senderName, senderName) || other.senderName == senderName)&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,body,senderName,messageType,mediaUrl);

@override
String toString() {
  return 'ReplyData(id: $id, body: $body, senderName: $senderName, messageType: $messageType, mediaUrl: $mediaUrl)';
}


}

/// @nodoc
abstract mixin class _$ReplyDataCopyWith<$Res> implements $ReplyDataCopyWith<$Res> {
  factory _$ReplyDataCopyWith(_ReplyData value, $Res Function(_ReplyData) _then) = __$ReplyDataCopyWithImpl;
@override @useResult
$Res call({
 String id, String body,@JsonKey(name: 'sender_name') String senderName,@JsonKey(name: 'message_type') String messageType,@JsonKey(name: 'media_url') String mediaUrl
});




}
/// @nodoc
class __$ReplyDataCopyWithImpl<$Res>
    implements _$ReplyDataCopyWith<$Res> {
  __$ReplyDataCopyWithImpl(this._self, this._then);

  final _ReplyData _self;
  final $Res Function(_ReplyData) _then;

/// Create a copy of ReplyData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? body = null,Object? senderName = null,Object? messageType = null,Object? mediaUrl = null,}) {
  return _then(_ReplyData(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$Message {

 String get id;@JsonKey(name: 'conversation_id') String get conversationId;@JsonKey(name: 'sender_id') String get senderId;@JsonKey(name: 'message_type') String get messageType; String get body;@JsonKey(name: 'media_url') String get mediaUrl;@JsonKey(name: 'media_mime') String get mediaMime;@JsonKey(name: 'file_name') String get fileName;@JsonKey(name: 'reply_to_id') String? get replyToId; Map<String, dynamic> get metadata;@JsonKey(name: 'is_read') bool get isRead;@JsonKey(name: 'deleted_for') List<String> get deletedFor;/// View-once media: the recipient may open the payload exactly once,
/// after which the serializer withholds the media URL from them.
@JsonKey(name: 'view_once') bool get viewOnce;@JsonKey(name: 'view_once_opened_at') String? get viewOnceOpenedAt;@JsonKey(name: 'sender_data') ParticipantData get senderData;@JsonKey(name: 'reply_data') ReplyData? get replyData; Map<String, int> get reactions;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MessageCopyWith<Message> get copyWith => _$MessageCopyWithImpl<Message>(this as Message, _$identity);

  /// Serializes this Message to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Message&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaMime, mediaMime) || other.mediaMime == mediaMime)&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&const DeepCollectionEquality().equals(other.metadata, metadata)&&(identical(other.isRead, isRead) || other.isRead == isRead)&&const DeepCollectionEquality().equals(other.deletedFor, deletedFor)&&(identical(other.viewOnce, viewOnce) || other.viewOnce == viewOnce)&&(identical(other.viewOnceOpenedAt, viewOnceOpenedAt) || other.viewOnceOpenedAt == viewOnceOpenedAt)&&(identical(other.senderData, senderData) || other.senderData == senderData)&&(identical(other.replyData, replyData) || other.replyData == replyData)&&const DeepCollectionEquality().equals(other.reactions, reactions)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,senderId,messageType,body,mediaUrl,mediaMime,fileName,replyToId,const DeepCollectionEquality().hash(metadata),isRead,const DeepCollectionEquality().hash(deletedFor),viewOnce,viewOnceOpenedAt,senderData,replyData,const DeepCollectionEquality().hash(reactions),createdAt);

@override
String toString() {
  return 'Message(id: $id, conversationId: $conversationId, senderId: $senderId, messageType: $messageType, body: $body, mediaUrl: $mediaUrl, mediaMime: $mediaMime, fileName: $fileName, replyToId: $replyToId, metadata: $metadata, isRead: $isRead, deletedFor: $deletedFor, viewOnce: $viewOnce, viewOnceOpenedAt: $viewOnceOpenedAt, senderData: $senderData, replyData: $replyData, reactions: $reactions, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $MessageCopyWith<$Res>  {
  factory $MessageCopyWith(Message value, $Res Function(Message) _then) = _$MessageCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'sender_id') String senderId,@JsonKey(name: 'message_type') String messageType, String body,@JsonKey(name: 'media_url') String mediaUrl,@JsonKey(name: 'media_mime') String mediaMime,@JsonKey(name: 'file_name') String fileName,@JsonKey(name: 'reply_to_id') String? replyToId, Map<String, dynamic> metadata,@JsonKey(name: 'is_read') bool isRead,@JsonKey(name: 'deleted_for') List<String> deletedFor,@JsonKey(name: 'view_once') bool viewOnce,@JsonKey(name: 'view_once_opened_at') String? viewOnceOpenedAt,@JsonKey(name: 'sender_data') ParticipantData senderData,@JsonKey(name: 'reply_data') ReplyData? replyData, Map<String, int> reactions,@JsonKey(name: 'created_at') String createdAt
});


$ParticipantDataCopyWith<$Res> get senderData;$ReplyDataCopyWith<$Res>? get replyData;

}
/// @nodoc
class _$MessageCopyWithImpl<$Res>
    implements $MessageCopyWith<$Res> {
  _$MessageCopyWithImpl(this._self, this._then);

  final Message _self;
  final $Res Function(Message) _then;

/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? senderId = null,Object? messageType = null,Object? body = null,Object? mediaUrl = null,Object? mediaMime = null,Object? fileName = null,Object? replyToId = freezed,Object? metadata = null,Object? isRead = null,Object? deletedFor = null,Object? viewOnce = null,Object? viewOnceOpenedAt = freezed,Object? senderData = null,Object? replyData = freezed,Object? reactions = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,mediaMime: null == mediaMime ? _self.mediaMime : mediaMime // ignore: cast_nullable_to_non_nullable
as String,fileName: null == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,metadata: null == metadata ? _self.metadata : metadata // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,isRead: null == isRead ? _self.isRead : isRead // ignore: cast_nullable_to_non_nullable
as bool,deletedFor: null == deletedFor ? _self.deletedFor : deletedFor // ignore: cast_nullable_to_non_nullable
as List<String>,viewOnce: null == viewOnce ? _self.viewOnce : viewOnce // ignore: cast_nullable_to_non_nullable
as bool,viewOnceOpenedAt: freezed == viewOnceOpenedAt ? _self.viewOnceOpenedAt : viewOnceOpenedAt // ignore: cast_nullable_to_non_nullable
as String?,senderData: null == senderData ? _self.senderData : senderData // ignore: cast_nullable_to_non_nullable
as ParticipantData,replyData: freezed == replyData ? _self.replyData : replyData // ignore: cast_nullable_to_non_nullable
as ReplyData?,reactions: null == reactions ? _self.reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, int>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ParticipantDataCopyWith<$Res> get senderData {
  
  return $ParticipantDataCopyWith<$Res>(_self.senderData, (value) {
    return _then(_self.copyWith(senderData: value));
  });
}/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReplyDataCopyWith<$Res>? get replyData {
    if (_self.replyData == null) {
    return null;
  }

  return $ReplyDataCopyWith<$Res>(_self.replyData!, (value) {
    return _then(_self.copyWith(replyData: value));
  });
}
}


/// Adds pattern-matching-related methods to [Message].
extension MessagePatterns on Message {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Message value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Message() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Message value)  $default,){
final _that = this;
switch (_that) {
case _Message():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Message value)?  $default,){
final _that = this;
switch (_that) {
case _Message() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'sender_id')  String senderId, @JsonKey(name: 'message_type')  String messageType,  String body, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'media_mime')  String mediaMime, @JsonKey(name: 'file_name')  String fileName, @JsonKey(name: 'reply_to_id')  String? replyToId,  Map<String, dynamic> metadata, @JsonKey(name: 'is_read')  bool isRead, @JsonKey(name: 'deleted_for')  List<String> deletedFor, @JsonKey(name: 'view_once')  bool viewOnce, @JsonKey(name: 'view_once_opened_at')  String? viewOnceOpenedAt, @JsonKey(name: 'sender_data')  ParticipantData senderData, @JsonKey(name: 'reply_data')  ReplyData? replyData,  Map<String, int> reactions, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Message() when $default != null:
return $default(_that.id,_that.conversationId,_that.senderId,_that.messageType,_that.body,_that.mediaUrl,_that.mediaMime,_that.fileName,_that.replyToId,_that.metadata,_that.isRead,_that.deletedFor,_that.viewOnce,_that.viewOnceOpenedAt,_that.senderData,_that.replyData,_that.reactions,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'sender_id')  String senderId, @JsonKey(name: 'message_type')  String messageType,  String body, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'media_mime')  String mediaMime, @JsonKey(name: 'file_name')  String fileName, @JsonKey(name: 'reply_to_id')  String? replyToId,  Map<String, dynamic> metadata, @JsonKey(name: 'is_read')  bool isRead, @JsonKey(name: 'deleted_for')  List<String> deletedFor, @JsonKey(name: 'view_once')  bool viewOnce, @JsonKey(name: 'view_once_opened_at')  String? viewOnceOpenedAt, @JsonKey(name: 'sender_data')  ParticipantData senderData, @JsonKey(name: 'reply_data')  ReplyData? replyData,  Map<String, int> reactions, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _Message():
return $default(_that.id,_that.conversationId,_that.senderId,_that.messageType,_that.body,_that.mediaUrl,_that.mediaMime,_that.fileName,_that.replyToId,_that.metadata,_that.isRead,_that.deletedFor,_that.viewOnce,_that.viewOnceOpenedAt,_that.senderData,_that.replyData,_that.reactions,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'sender_id')  String senderId, @JsonKey(name: 'message_type')  String messageType,  String body, @JsonKey(name: 'media_url')  String mediaUrl, @JsonKey(name: 'media_mime')  String mediaMime, @JsonKey(name: 'file_name')  String fileName, @JsonKey(name: 'reply_to_id')  String? replyToId,  Map<String, dynamic> metadata, @JsonKey(name: 'is_read')  bool isRead, @JsonKey(name: 'deleted_for')  List<String> deletedFor, @JsonKey(name: 'view_once')  bool viewOnce, @JsonKey(name: 'view_once_opened_at')  String? viewOnceOpenedAt, @JsonKey(name: 'sender_data')  ParticipantData senderData, @JsonKey(name: 'reply_data')  ReplyData? replyData,  Map<String, int> reactions, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _Message() when $default != null:
return $default(_that.id,_that.conversationId,_that.senderId,_that.messageType,_that.body,_that.mediaUrl,_that.mediaMime,_that.fileName,_that.replyToId,_that.metadata,_that.isRead,_that.deletedFor,_that.viewOnce,_that.viewOnceOpenedAt,_that.senderData,_that.replyData,_that.reactions,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Message implements Message {
  const _Message({required this.id, @JsonKey(name: 'conversation_id') required this.conversationId, @JsonKey(name: 'sender_id') required this.senderId, @JsonKey(name: 'message_type') this.messageType = 'text', this.body = '', @JsonKey(name: 'media_url') this.mediaUrl = '', @JsonKey(name: 'media_mime') this.mediaMime = '', @JsonKey(name: 'file_name') this.fileName = '', @JsonKey(name: 'reply_to_id') this.replyToId, final  Map<String, dynamic> metadata = const <String, dynamic>{}, @JsonKey(name: 'is_read') this.isRead = false, @JsonKey(name: 'deleted_for') final  List<String> deletedFor = const <String>[], @JsonKey(name: 'view_once') this.viewOnce = false, @JsonKey(name: 'view_once_opened_at') this.viewOnceOpenedAt, @JsonKey(name: 'sender_data') required this.senderData, @JsonKey(name: 'reply_data') this.replyData, final  Map<String, int> reactions = const <String, int>{}, @JsonKey(name: 'created_at') this.createdAt = ''}): _metadata = metadata,_deletedFor = deletedFor,_reactions = reactions;
  factory _Message.fromJson(Map<String, dynamic> json) => _$MessageFromJson(json);

@override final  String id;
@override@JsonKey(name: 'conversation_id') final  String conversationId;
@override@JsonKey(name: 'sender_id') final  String senderId;
@override@JsonKey(name: 'message_type') final  String messageType;
@override@JsonKey() final  String body;
@override@JsonKey(name: 'media_url') final  String mediaUrl;
@override@JsonKey(name: 'media_mime') final  String mediaMime;
@override@JsonKey(name: 'file_name') final  String fileName;
@override@JsonKey(name: 'reply_to_id') final  String? replyToId;
 final  Map<String, dynamic> _metadata;
@override@JsonKey() Map<String, dynamic> get metadata {
  if (_metadata is EqualUnmodifiableMapView) return _metadata;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_metadata);
}

@override@JsonKey(name: 'is_read') final  bool isRead;
 final  List<String> _deletedFor;
@override@JsonKey(name: 'deleted_for') List<String> get deletedFor {
  if (_deletedFor is EqualUnmodifiableListView) return _deletedFor;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_deletedFor);
}

/// View-once media: the recipient may open the payload exactly once,
/// after which the serializer withholds the media URL from them.
@override@JsonKey(name: 'view_once') final  bool viewOnce;
@override@JsonKey(name: 'view_once_opened_at') final  String? viewOnceOpenedAt;
@override@JsonKey(name: 'sender_data') final  ParticipantData senderData;
@override@JsonKey(name: 'reply_data') final  ReplyData? replyData;
 final  Map<String, int> _reactions;
@override@JsonKey() Map<String, int> get reactions {
  if (_reactions is EqualUnmodifiableMapView) return _reactions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactions);
}

@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MessageCopyWith<_Message> get copyWith => __$MessageCopyWithImpl<_Message>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MessageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Message&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaMime, mediaMime) || other.mediaMime == mediaMime)&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&const DeepCollectionEquality().equals(other._metadata, _metadata)&&(identical(other.isRead, isRead) || other.isRead == isRead)&&const DeepCollectionEquality().equals(other._deletedFor, _deletedFor)&&(identical(other.viewOnce, viewOnce) || other.viewOnce == viewOnce)&&(identical(other.viewOnceOpenedAt, viewOnceOpenedAt) || other.viewOnceOpenedAt == viewOnceOpenedAt)&&(identical(other.senderData, senderData) || other.senderData == senderData)&&(identical(other.replyData, replyData) || other.replyData == replyData)&&const DeepCollectionEquality().equals(other._reactions, _reactions)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,senderId,messageType,body,mediaUrl,mediaMime,fileName,replyToId,const DeepCollectionEquality().hash(_metadata),isRead,const DeepCollectionEquality().hash(_deletedFor),viewOnce,viewOnceOpenedAt,senderData,replyData,const DeepCollectionEquality().hash(_reactions),createdAt);

@override
String toString() {
  return 'Message(id: $id, conversationId: $conversationId, senderId: $senderId, messageType: $messageType, body: $body, mediaUrl: $mediaUrl, mediaMime: $mediaMime, fileName: $fileName, replyToId: $replyToId, metadata: $metadata, isRead: $isRead, deletedFor: $deletedFor, viewOnce: $viewOnce, viewOnceOpenedAt: $viewOnceOpenedAt, senderData: $senderData, replyData: $replyData, reactions: $reactions, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$MessageCopyWith<$Res> implements $MessageCopyWith<$Res> {
  factory _$MessageCopyWith(_Message value, $Res Function(_Message) _then) = __$MessageCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'sender_id') String senderId,@JsonKey(name: 'message_type') String messageType, String body,@JsonKey(name: 'media_url') String mediaUrl,@JsonKey(name: 'media_mime') String mediaMime,@JsonKey(name: 'file_name') String fileName,@JsonKey(name: 'reply_to_id') String? replyToId, Map<String, dynamic> metadata,@JsonKey(name: 'is_read') bool isRead,@JsonKey(name: 'deleted_for') List<String> deletedFor,@JsonKey(name: 'view_once') bool viewOnce,@JsonKey(name: 'view_once_opened_at') String? viewOnceOpenedAt,@JsonKey(name: 'sender_data') ParticipantData senderData,@JsonKey(name: 'reply_data') ReplyData? replyData, Map<String, int> reactions,@JsonKey(name: 'created_at') String createdAt
});


@override $ParticipantDataCopyWith<$Res> get senderData;@override $ReplyDataCopyWith<$Res>? get replyData;

}
/// @nodoc
class __$MessageCopyWithImpl<$Res>
    implements _$MessageCopyWith<$Res> {
  __$MessageCopyWithImpl(this._self, this._then);

  final _Message _self;
  final $Res Function(_Message) _then;

/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? senderId = null,Object? messageType = null,Object? body = null,Object? mediaUrl = null,Object? mediaMime = null,Object? fileName = null,Object? replyToId = freezed,Object? metadata = null,Object? isRead = null,Object? deletedFor = null,Object? viewOnce = null,Object? viewOnceOpenedAt = freezed,Object? senderData = null,Object? replyData = freezed,Object? reactions = null,Object? createdAt = null,}) {
  return _then(_Message(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: null == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String,mediaMime: null == mediaMime ? _self.mediaMime : mediaMime // ignore: cast_nullable_to_non_nullable
as String,fileName: null == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,metadata: null == metadata ? _self._metadata : metadata // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,isRead: null == isRead ? _self.isRead : isRead // ignore: cast_nullable_to_non_nullable
as bool,deletedFor: null == deletedFor ? _self._deletedFor : deletedFor // ignore: cast_nullable_to_non_nullable
as List<String>,viewOnce: null == viewOnce ? _self.viewOnce : viewOnce // ignore: cast_nullable_to_non_nullable
as bool,viewOnceOpenedAt: freezed == viewOnceOpenedAt ? _self.viewOnceOpenedAt : viewOnceOpenedAt // ignore: cast_nullable_to_non_nullable
as String?,senderData: null == senderData ? _self.senderData : senderData // ignore: cast_nullable_to_non_nullable
as ParticipantData,replyData: freezed == replyData ? _self.replyData : replyData // ignore: cast_nullable_to_non_nullable
as ReplyData?,reactions: null == reactions ? _self._reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, int>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ParticipantDataCopyWith<$Res> get senderData {
  
  return $ParticipantDataCopyWith<$Res>(_self.senderData, (value) {
    return _then(_self.copyWith(senderData: value));
  });
}/// Create a copy of Message
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReplyDataCopyWith<$Res>? get replyData {
    if (_self.replyData == null) {
    return null;
  }

  return $ReplyDataCopyWith<$Res>(_self.replyData!, (value) {
    return _then(_self.copyWith(replyData: value));
  });
}
}


/// @nodoc
mixin _$CallLog {

 String get id;@JsonKey(name: 'conversation_id') String get conversationId;@JsonKey(name: 'call_type') String get callType; String get status;@JsonKey(name: 'duration_seconds') int get durationSeconds;/// `{username, display_name, avatar_url}` — a computed dict, not a
/// nested serializer, so it stays a raw map.
@JsonKey(name: 'caller_data') Map<String, dynamic> get callerData;@JsonKey(name: 'callee_data') Map<String, dynamic> get calleeData;@JsonKey(name: 'created_at') String get createdAt;@JsonKey(name: 'ended_at') String? get endedAt;
/// Create a copy of CallLog
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallLogCopyWith<CallLog> get copyWith => _$CallLogCopyWithImpl<CallLog>(this as CallLog, _$identity);

  /// Serializes this CallLog to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallLog&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.callType, callType) || other.callType == callType)&&(identical(other.status, status) || other.status == status)&&(identical(other.durationSeconds, durationSeconds) || other.durationSeconds == durationSeconds)&&const DeepCollectionEquality().equals(other.callerData, callerData)&&const DeepCollectionEquality().equals(other.calleeData, calleeData)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,callType,status,durationSeconds,const DeepCollectionEquality().hash(callerData),const DeepCollectionEquality().hash(calleeData),createdAt,endedAt);

@override
String toString() {
  return 'CallLog(id: $id, conversationId: $conversationId, callType: $callType, status: $status, durationSeconds: $durationSeconds, callerData: $callerData, calleeData: $calleeData, createdAt: $createdAt, endedAt: $endedAt)';
}


}

/// @nodoc
abstract mixin class $CallLogCopyWith<$Res>  {
  factory $CallLogCopyWith(CallLog value, $Res Function(CallLog) _then) = _$CallLogCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'call_type') String callType, String status,@JsonKey(name: 'duration_seconds') int durationSeconds,@JsonKey(name: 'caller_data') Map<String, dynamic> callerData,@JsonKey(name: 'callee_data') Map<String, dynamic> calleeData,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'ended_at') String? endedAt
});




}
/// @nodoc
class _$CallLogCopyWithImpl<$Res>
    implements $CallLogCopyWith<$Res> {
  _$CallLogCopyWithImpl(this._self, this._then);

  final CallLog _self;
  final $Res Function(CallLog) _then;

/// Create a copy of CallLog
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? callType = null,Object? status = null,Object? durationSeconds = null,Object? callerData = null,Object? calleeData = null,Object? createdAt = null,Object? endedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,callerData: null == callerData ? _self.callerData : callerData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,calleeData: null == calleeData ? _self.calleeData : calleeData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CallLog].
extension CallLogPatterns on CallLog {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CallLog value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CallLog() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CallLog value)  $default,){
final _that = this;
switch (_that) {
case _CallLog():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CallLog value)?  $default,){
final _that = this;
switch (_that) {
case _CallLog() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'call_type')  String callType,  String status, @JsonKey(name: 'duration_seconds')  int durationSeconds, @JsonKey(name: 'caller_data')  Map<String, dynamic> callerData, @JsonKey(name: 'callee_data')  Map<String, dynamic> calleeData, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'ended_at')  String? endedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CallLog() when $default != null:
return $default(_that.id,_that.conversationId,_that.callType,_that.status,_that.durationSeconds,_that.callerData,_that.calleeData,_that.createdAt,_that.endedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'call_type')  String callType,  String status, @JsonKey(name: 'duration_seconds')  int durationSeconds, @JsonKey(name: 'caller_data')  Map<String, dynamic> callerData, @JsonKey(name: 'callee_data')  Map<String, dynamic> calleeData, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'ended_at')  String? endedAt)  $default,) {final _that = this;
switch (_that) {
case _CallLog():
return $default(_that.id,_that.conversationId,_that.callType,_that.status,_that.durationSeconds,_that.callerData,_that.calleeData,_that.createdAt,_that.endedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'call_type')  String callType,  String status, @JsonKey(name: 'duration_seconds')  int durationSeconds, @JsonKey(name: 'caller_data')  Map<String, dynamic> callerData, @JsonKey(name: 'callee_data')  Map<String, dynamic> calleeData, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'ended_at')  String? endedAt)?  $default,) {final _that = this;
switch (_that) {
case _CallLog() when $default != null:
return $default(_that.id,_that.conversationId,_that.callType,_that.status,_that.durationSeconds,_that.callerData,_that.calleeData,_that.createdAt,_that.endedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CallLog implements CallLog {
  const _CallLog({required this.id, @JsonKey(name: 'conversation_id') this.conversationId = '', @JsonKey(name: 'call_type') this.callType = 'audio', this.status = '', @JsonKey(name: 'duration_seconds') this.durationSeconds = 0, @JsonKey(name: 'caller_data') final  Map<String, dynamic> callerData = const <String, dynamic>{}, @JsonKey(name: 'callee_data') final  Map<String, dynamic> calleeData = const <String, dynamic>{}, @JsonKey(name: 'created_at') this.createdAt = '', @JsonKey(name: 'ended_at') this.endedAt}): _callerData = callerData,_calleeData = calleeData;
  factory _CallLog.fromJson(Map<String, dynamic> json) => _$CallLogFromJson(json);

@override final  String id;
@override@JsonKey(name: 'conversation_id') final  String conversationId;
@override@JsonKey(name: 'call_type') final  String callType;
@override@JsonKey() final  String status;
@override@JsonKey(name: 'duration_seconds') final  int durationSeconds;
/// `{username, display_name, avatar_url}` — a computed dict, not a
/// nested serializer, so it stays a raw map.
 final  Map<String, dynamic> _callerData;
/// `{username, display_name, avatar_url}` — a computed dict, not a
/// nested serializer, so it stays a raw map.
@override@JsonKey(name: 'caller_data') Map<String, dynamic> get callerData {
  if (_callerData is EqualUnmodifiableMapView) return _callerData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_callerData);
}

 final  Map<String, dynamic> _calleeData;
@override@JsonKey(name: 'callee_data') Map<String, dynamic> get calleeData {
  if (_calleeData is EqualUnmodifiableMapView) return _calleeData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_calleeData);
}

@override@JsonKey(name: 'created_at') final  String createdAt;
@override@JsonKey(name: 'ended_at') final  String? endedAt;

/// Create a copy of CallLog
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CallLogCopyWith<_CallLog> get copyWith => __$CallLogCopyWithImpl<_CallLog>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CallLogToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CallLog&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.callType, callType) || other.callType == callType)&&(identical(other.status, status) || other.status == status)&&(identical(other.durationSeconds, durationSeconds) || other.durationSeconds == durationSeconds)&&const DeepCollectionEquality().equals(other._callerData, _callerData)&&const DeepCollectionEquality().equals(other._calleeData, _calleeData)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,callType,status,durationSeconds,const DeepCollectionEquality().hash(_callerData),const DeepCollectionEquality().hash(_calleeData),createdAt,endedAt);

@override
String toString() {
  return 'CallLog(id: $id, conversationId: $conversationId, callType: $callType, status: $status, durationSeconds: $durationSeconds, callerData: $callerData, calleeData: $calleeData, createdAt: $createdAt, endedAt: $endedAt)';
}


}

/// @nodoc
abstract mixin class _$CallLogCopyWith<$Res> implements $CallLogCopyWith<$Res> {
  factory _$CallLogCopyWith(_CallLog value, $Res Function(_CallLog) _then) = __$CallLogCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'call_type') String callType, String status,@JsonKey(name: 'duration_seconds') int durationSeconds,@JsonKey(name: 'caller_data') Map<String, dynamic> callerData,@JsonKey(name: 'callee_data') Map<String, dynamic> calleeData,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'ended_at') String? endedAt
});




}
/// @nodoc
class __$CallLogCopyWithImpl<$Res>
    implements _$CallLogCopyWith<$Res> {
  __$CallLogCopyWithImpl(this._self, this._then);

  final _CallLog _self;
  final $Res Function(_CallLog) _then;

/// Create a copy of CallLog
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? callType = null,Object? status = null,Object? durationSeconds = null,Object? callerData = null,Object? calleeData = null,Object? createdAt = null,Object? endedAt = freezed,}) {
  return _then(_CallLog(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,callerData: null == callerData ? _self._callerData : callerData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,calleeData: null == calleeData ? _self._calleeData : calleeData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$Story {

 String get id; String get body;@JsonKey(name: 'media_urls') List<String> get mediaUrls; String get visibility;@JsonKey(name: 'created_at') String get createdAt;@JsonKey(name: 'like_count') int get likeCount;@JsonKey(name: 'liked_by_me') bool get likedByMe;
/// Create a copy of Story
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StoryCopyWith<Story> get copyWith => _$StoryCopyWithImpl<Story>(this as Story, _$identity);

  /// Serializes this Story to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Story&&(identical(other.id, id) || other.id == id)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other.mediaUrls, mediaUrls)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.likedByMe, likedByMe) || other.likedByMe == likedByMe));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,body,const DeepCollectionEquality().hash(mediaUrls),visibility,createdAt,likeCount,likedByMe);

@override
String toString() {
  return 'Story(id: $id, body: $body, mediaUrls: $mediaUrls, visibility: $visibility, createdAt: $createdAt, likeCount: $likeCount, likedByMe: $likedByMe)';
}


}

/// @nodoc
abstract mixin class $StoryCopyWith<$Res>  {
  factory $StoryCopyWith(Story value, $Res Function(Story) _then) = _$StoryCopyWithImpl;
@useResult
$Res call({
 String id, String body,@JsonKey(name: 'media_urls') List<String> mediaUrls, String visibility,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'like_count') int likeCount,@JsonKey(name: 'liked_by_me') bool likedByMe
});




}
/// @nodoc
class _$StoryCopyWithImpl<$Res>
    implements $StoryCopyWith<$Res> {
  _$StoryCopyWithImpl(this._self, this._then);

  final Story _self;
  final $Res Function(Story) _then;

/// Create a copy of Story
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? body = null,Object? mediaUrls = null,Object? visibility = null,Object? createdAt = null,Object? likeCount = null,Object? likedByMe = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrls: null == mediaUrls ? _self.mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,likedByMe: null == likedByMe ? _self.likedByMe : likedByMe // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Story].
extension StoryPatterns on Story {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Story value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Story() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Story value)  $default,){
final _that = this;
switch (_that) {
case _Story():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Story value)?  $default,){
final _that = this;
switch (_that) {
case _Story() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String body, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  String visibility, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'like_count')  int likeCount, @JsonKey(name: 'liked_by_me')  bool likedByMe)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Story() when $default != null:
return $default(_that.id,_that.body,_that.mediaUrls,_that.visibility,_that.createdAt,_that.likeCount,_that.likedByMe);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String body, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  String visibility, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'like_count')  int likeCount, @JsonKey(name: 'liked_by_me')  bool likedByMe)  $default,) {final _that = this;
switch (_that) {
case _Story():
return $default(_that.id,_that.body,_that.mediaUrls,_that.visibility,_that.createdAt,_that.likeCount,_that.likedByMe);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String body, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  String visibility, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'like_count')  int likeCount, @JsonKey(name: 'liked_by_me')  bool likedByMe)?  $default,) {final _that = this;
switch (_that) {
case _Story() when $default != null:
return $default(_that.id,_that.body,_that.mediaUrls,_that.visibility,_that.createdAt,_that.likeCount,_that.likedByMe);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Story implements Story {
  const _Story({required this.id, this.body = '', @JsonKey(name: 'media_urls') final  List<String> mediaUrls = const <String>[], this.visibility = 'public', @JsonKey(name: 'created_at') this.createdAt = '', @JsonKey(name: 'like_count') this.likeCount = 0, @JsonKey(name: 'liked_by_me') this.likedByMe = false}): _mediaUrls = mediaUrls;
  factory _Story.fromJson(Map<String, dynamic> json) => _$StoryFromJson(json);

@override final  String id;
@override@JsonKey() final  String body;
 final  List<String> _mediaUrls;
@override@JsonKey(name: 'media_urls') List<String> get mediaUrls {
  if (_mediaUrls is EqualUnmodifiableListView) return _mediaUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mediaUrls);
}

@override@JsonKey() final  String visibility;
@override@JsonKey(name: 'created_at') final  String createdAt;
@override@JsonKey(name: 'like_count') final  int likeCount;
@override@JsonKey(name: 'liked_by_me') final  bool likedByMe;

/// Create a copy of Story
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StoryCopyWith<_Story> get copyWith => __$StoryCopyWithImpl<_Story>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StoryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Story&&(identical(other.id, id) || other.id == id)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other._mediaUrls, _mediaUrls)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.likeCount, likeCount) || other.likeCount == likeCount)&&(identical(other.likedByMe, likedByMe) || other.likedByMe == likedByMe));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,body,const DeepCollectionEquality().hash(_mediaUrls),visibility,createdAt,likeCount,likedByMe);

@override
String toString() {
  return 'Story(id: $id, body: $body, mediaUrls: $mediaUrls, visibility: $visibility, createdAt: $createdAt, likeCount: $likeCount, likedByMe: $likedByMe)';
}


}

/// @nodoc
abstract mixin class _$StoryCopyWith<$Res> implements $StoryCopyWith<$Res> {
  factory _$StoryCopyWith(_Story value, $Res Function(_Story) _then) = __$StoryCopyWithImpl;
@override @useResult
$Res call({
 String id, String body,@JsonKey(name: 'media_urls') List<String> mediaUrls, String visibility,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'like_count') int likeCount,@JsonKey(name: 'liked_by_me') bool likedByMe
});




}
/// @nodoc
class __$StoryCopyWithImpl<$Res>
    implements _$StoryCopyWith<$Res> {
  __$StoryCopyWithImpl(this._self, this._then);

  final _Story _self;
  final $Res Function(_Story) _then;

/// Create a copy of Story
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? body = null,Object? mediaUrls = null,Object? visibility = null,Object? createdAt = null,Object? likeCount = null,Object? likedByMe = null,}) {
  return _then(_Story(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrls: null == mediaUrls ? _self._mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,likeCount: null == likeCount ? _self.likeCount : likeCount // ignore: cast_nullable_to_non_nullable
as int,likedByMe: null == likedByMe ? _self.likedByMe : likedByMe // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$StoryAuthor {

@JsonKey(name: 'user_id') String get userId; String get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;@JsonKey(name: 'verification_status') String get verificationStatus;
/// Create a copy of StoryAuthor
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StoryAuthorCopyWith<StoryAuthor> get copyWith => _$StoryAuthorCopyWithImpl<StoryAuthor>(this as StoryAuthor, _$identity);

  /// Serializes this StoryAuthor to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StoryAuthor&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus);

@override
String toString() {
  return 'StoryAuthor(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus)';
}


}

/// @nodoc
abstract mixin class $StoryAuthorCopyWith<$Res>  {
  factory $StoryAuthorCopyWith(StoryAuthor value, $Res Function(StoryAuthor) _then) = _$StoryAuthorCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus
});




}
/// @nodoc
class _$StoryAuthorCopyWithImpl<$Res>
    implements $StoryAuthorCopyWith<$Res> {
  _$StoryAuthorCopyWithImpl(this._self, this._then);

  final StoryAuthor _self;
  final $Res Function(StoryAuthor) _then;

/// Create a copy of StoryAuthor
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [StoryAuthor].
extension StoryAuthorPatterns on StoryAuthor {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StoryAuthor value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StoryAuthor() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StoryAuthor value)  $default,){
final _that = this;
switch (_that) {
case _StoryAuthor():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StoryAuthor value)?  $default,){
final _that = this;
switch (_that) {
case _StoryAuthor() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StoryAuthor() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus)  $default,) {final _that = this;
switch (_that) {
case _StoryAuthor():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus)?  $default,) {final _that = this;
switch (_that) {
case _StoryAuthor() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StoryAuthor implements StoryAuthor {
  const _StoryAuthor({@JsonKey(name: 'user_id') this.userId = '', this.username = '', @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = '', @JsonKey(name: 'verification_status') this.verificationStatus = 'none'});
  factory _StoryAuthor.fromJson(Map<String, dynamic> json) => _$StoryAuthorFromJson(json);

@override@JsonKey(name: 'user_id') final  String userId;
@override@JsonKey() final  String username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey(name: 'verification_status') final  String verificationStatus;

/// Create a copy of StoryAuthor
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StoryAuthorCopyWith<_StoryAuthor> get copyWith => __$StoryAuthorCopyWithImpl<_StoryAuthor>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StoryAuthorToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StoryAuthor&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus);

@override
String toString() {
  return 'StoryAuthor(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus)';
}


}

/// @nodoc
abstract mixin class _$StoryAuthorCopyWith<$Res> implements $StoryAuthorCopyWith<$Res> {
  factory _$StoryAuthorCopyWith(_StoryAuthor value, $Res Function(_StoryAuthor) _then) = __$StoryAuthorCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus
});




}
/// @nodoc
class __$StoryAuthorCopyWithImpl<$Res>
    implements _$StoryAuthorCopyWith<$Res> {
  __$StoryAuthorCopyWithImpl(this._self, this._then);

  final _StoryAuthor _self;
  final $Res Function(_StoryAuthor) _then;

/// Create a copy of StoryAuthor
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,}) {
  return _then(_StoryAuthor(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$StoryReel {

 StoryAuthor get user; List<Story> get stories;@JsonKey(name: 'latest_at') String get latestAt;
/// Create a copy of StoryReel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StoryReelCopyWith<StoryReel> get copyWith => _$StoryReelCopyWithImpl<StoryReel>(this as StoryReel, _$identity);

  /// Serializes this StoryReel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StoryReel&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other.stories, stories)&&(identical(other.latestAt, latestAt) || other.latestAt == latestAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,user,const DeepCollectionEquality().hash(stories),latestAt);

@override
String toString() {
  return 'StoryReel(user: $user, stories: $stories, latestAt: $latestAt)';
}


}

/// @nodoc
abstract mixin class $StoryReelCopyWith<$Res>  {
  factory $StoryReelCopyWith(StoryReel value, $Res Function(StoryReel) _then) = _$StoryReelCopyWithImpl;
@useResult
$Res call({
 StoryAuthor user, List<Story> stories,@JsonKey(name: 'latest_at') String latestAt
});


$StoryAuthorCopyWith<$Res> get user;

}
/// @nodoc
class _$StoryReelCopyWithImpl<$Res>
    implements $StoryReelCopyWith<$Res> {
  _$StoryReelCopyWithImpl(this._self, this._then);

  final StoryReel _self;
  final $Res Function(StoryReel) _then;

/// Create a copy of StoryReel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? user = null,Object? stories = null,Object? latestAt = null,}) {
  return _then(_self.copyWith(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as StoryAuthor,stories: null == stories ? _self.stories : stories // ignore: cast_nullable_to_non_nullable
as List<Story>,latestAt: null == latestAt ? _self.latestAt : latestAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of StoryReel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$StoryAuthorCopyWith<$Res> get user {
  
  return $StoryAuthorCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// Adds pattern-matching-related methods to [StoryReel].
extension StoryReelPatterns on StoryReel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StoryReel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StoryReel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StoryReel value)  $default,){
final _that = this;
switch (_that) {
case _StoryReel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StoryReel value)?  $default,){
final _that = this;
switch (_that) {
case _StoryReel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( StoryAuthor user,  List<Story> stories, @JsonKey(name: 'latest_at')  String latestAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StoryReel() when $default != null:
return $default(_that.user,_that.stories,_that.latestAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( StoryAuthor user,  List<Story> stories, @JsonKey(name: 'latest_at')  String latestAt)  $default,) {final _that = this;
switch (_that) {
case _StoryReel():
return $default(_that.user,_that.stories,_that.latestAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( StoryAuthor user,  List<Story> stories, @JsonKey(name: 'latest_at')  String latestAt)?  $default,) {final _that = this;
switch (_that) {
case _StoryReel() when $default != null:
return $default(_that.user,_that.stories,_that.latestAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StoryReel implements StoryReel {
  const _StoryReel({required this.user, final  List<Story> stories = const <Story>[], @JsonKey(name: 'latest_at') this.latestAt = ''}): _stories = stories;
  factory _StoryReel.fromJson(Map<String, dynamic> json) => _$StoryReelFromJson(json);

@override final  StoryAuthor user;
 final  List<Story> _stories;
@override@JsonKey() List<Story> get stories {
  if (_stories is EqualUnmodifiableListView) return _stories;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_stories);
}

@override@JsonKey(name: 'latest_at') final  String latestAt;

/// Create a copy of StoryReel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StoryReelCopyWith<_StoryReel> get copyWith => __$StoryReelCopyWithImpl<_StoryReel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StoryReelToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StoryReel&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other._stories, _stories)&&(identical(other.latestAt, latestAt) || other.latestAt == latestAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,user,const DeepCollectionEquality().hash(_stories),latestAt);

@override
String toString() {
  return 'StoryReel(user: $user, stories: $stories, latestAt: $latestAt)';
}


}

/// @nodoc
abstract mixin class _$StoryReelCopyWith<$Res> implements $StoryReelCopyWith<$Res> {
  factory _$StoryReelCopyWith(_StoryReel value, $Res Function(_StoryReel) _then) = __$StoryReelCopyWithImpl;
@override @useResult
$Res call({
 StoryAuthor user, List<Story> stories,@JsonKey(name: 'latest_at') String latestAt
});


@override $StoryAuthorCopyWith<$Res> get user;

}
/// @nodoc
class __$StoryReelCopyWithImpl<$Res>
    implements _$StoryReelCopyWith<$Res> {
  __$StoryReelCopyWithImpl(this._self, this._then);

  final _StoryReel _self;
  final $Res Function(_StoryReel) _then;

/// Create a copy of StoryReel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? user = null,Object? stories = null,Object? latestAt = null,}) {
  return _then(_StoryReel(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as StoryAuthor,stories: null == stories ? _self._stories : stories // ignore: cast_nullable_to_non_nullable
as List<Story>,latestAt: null == latestAt ? _self.latestAt : latestAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of StoryReel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$StoryAuthorCopyWith<$Res> get user {
  
  return $StoryAuthorCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// @nodoc
mixin _$CallHistoryEntry {

 String get id;@JsonKey(name: 'conversation_id') String get conversationId;@JsonKey(name: 'conversation_label') String get conversationLabel;@JsonKey(name: 'counterpart_name') String get counterpartName;@JsonKey(name: 'counterpart_username') String get counterpartUsername;@JsonKey(name: 'counterpart_avatar_url') String get counterpartAvatarUrl;@JsonKey(name: 'call_type') String get callType; String get status;@JsonKey(name: 'duration_seconds') int get durationSeconds;@JsonKey(name: 'is_outgoing') bool get isOutgoing;@JsonKey(name: 'active_call') Map<String, dynamic>? get activeCall;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CallHistoryEntryCopyWith<CallHistoryEntry> get copyWith => _$CallHistoryEntryCopyWithImpl<CallHistoryEntry>(this as CallHistoryEntry, _$identity);

  /// Serializes this CallHistoryEntry to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CallHistoryEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.conversationLabel, conversationLabel) || other.conversationLabel == conversationLabel)&&(identical(other.counterpartName, counterpartName) || other.counterpartName == counterpartName)&&(identical(other.counterpartUsername, counterpartUsername) || other.counterpartUsername == counterpartUsername)&&(identical(other.counterpartAvatarUrl, counterpartAvatarUrl) || other.counterpartAvatarUrl == counterpartAvatarUrl)&&(identical(other.callType, callType) || other.callType == callType)&&(identical(other.status, status) || other.status == status)&&(identical(other.durationSeconds, durationSeconds) || other.durationSeconds == durationSeconds)&&(identical(other.isOutgoing, isOutgoing) || other.isOutgoing == isOutgoing)&&const DeepCollectionEquality().equals(other.activeCall, activeCall)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,conversationLabel,counterpartName,counterpartUsername,counterpartAvatarUrl,callType,status,durationSeconds,isOutgoing,const DeepCollectionEquality().hash(activeCall),createdAt);

@override
String toString() {
  return 'CallHistoryEntry(id: $id, conversationId: $conversationId, conversationLabel: $conversationLabel, counterpartName: $counterpartName, counterpartUsername: $counterpartUsername, counterpartAvatarUrl: $counterpartAvatarUrl, callType: $callType, status: $status, durationSeconds: $durationSeconds, isOutgoing: $isOutgoing, activeCall: $activeCall, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $CallHistoryEntryCopyWith<$Res>  {
  factory $CallHistoryEntryCopyWith(CallHistoryEntry value, $Res Function(CallHistoryEntry) _then) = _$CallHistoryEntryCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'conversation_label') String conversationLabel,@JsonKey(name: 'counterpart_name') String counterpartName,@JsonKey(name: 'counterpart_username') String counterpartUsername,@JsonKey(name: 'counterpart_avatar_url') String counterpartAvatarUrl,@JsonKey(name: 'call_type') String callType, String status,@JsonKey(name: 'duration_seconds') int durationSeconds,@JsonKey(name: 'is_outgoing') bool isOutgoing,@JsonKey(name: 'active_call') Map<String, dynamic>? activeCall,@JsonKey(name: 'created_at') String createdAt
});




}
/// @nodoc
class _$CallHistoryEntryCopyWithImpl<$Res>
    implements $CallHistoryEntryCopyWith<$Res> {
  _$CallHistoryEntryCopyWithImpl(this._self, this._then);

  final CallHistoryEntry _self;
  final $Res Function(CallHistoryEntry) _then;

/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? conversationId = null,Object? conversationLabel = null,Object? counterpartName = null,Object? counterpartUsername = null,Object? counterpartAvatarUrl = null,Object? callType = null,Object? status = null,Object? durationSeconds = null,Object? isOutgoing = null,Object? activeCall = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,conversationLabel: null == conversationLabel ? _self.conversationLabel : conversationLabel // ignore: cast_nullable_to_non_nullable
as String,counterpartName: null == counterpartName ? _self.counterpartName : counterpartName // ignore: cast_nullable_to_non_nullable
as String,counterpartUsername: null == counterpartUsername ? _self.counterpartUsername : counterpartUsername // ignore: cast_nullable_to_non_nullable
as String,counterpartAvatarUrl: null == counterpartAvatarUrl ? _self.counterpartAvatarUrl : counterpartAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,isOutgoing: null == isOutgoing ? _self.isOutgoing : isOutgoing // ignore: cast_nullable_to_non_nullable
as bool,activeCall: freezed == activeCall ? _self.activeCall : activeCall // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CallHistoryEntry].
extension CallHistoryEntryPatterns on CallHistoryEntry {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CallHistoryEntry value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CallHistoryEntry value)  $default,){
final _that = this;
switch (_that) {
case _CallHistoryEntry():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CallHistoryEntry value)?  $default,){
final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'conversation_label')  String conversationLabel, @JsonKey(name: 'counterpart_name')  String counterpartName, @JsonKey(name: 'counterpart_username')  String counterpartUsername, @JsonKey(name: 'counterpart_avatar_url')  String counterpartAvatarUrl, @JsonKey(name: 'call_type')  String callType,  String status, @JsonKey(name: 'duration_seconds')  int durationSeconds, @JsonKey(name: 'is_outgoing')  bool isOutgoing, @JsonKey(name: 'active_call')  Map<String, dynamic>? activeCall, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
return $default(_that.id,_that.conversationId,_that.conversationLabel,_that.counterpartName,_that.counterpartUsername,_that.counterpartAvatarUrl,_that.callType,_that.status,_that.durationSeconds,_that.isOutgoing,_that.activeCall,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'conversation_label')  String conversationLabel, @JsonKey(name: 'counterpart_name')  String counterpartName, @JsonKey(name: 'counterpart_username')  String counterpartUsername, @JsonKey(name: 'counterpart_avatar_url')  String counterpartAvatarUrl, @JsonKey(name: 'call_type')  String callType,  String status, @JsonKey(name: 'duration_seconds')  int durationSeconds, @JsonKey(name: 'is_outgoing')  bool isOutgoing, @JsonKey(name: 'active_call')  Map<String, dynamic>? activeCall, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _CallHistoryEntry():
return $default(_that.id,_that.conversationId,_that.conversationLabel,_that.counterpartName,_that.counterpartUsername,_that.counterpartAvatarUrl,_that.callType,_that.status,_that.durationSeconds,_that.isOutgoing,_that.activeCall,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'conversation_label')  String conversationLabel, @JsonKey(name: 'counterpart_name')  String counterpartName, @JsonKey(name: 'counterpart_username')  String counterpartUsername, @JsonKey(name: 'counterpart_avatar_url')  String counterpartAvatarUrl, @JsonKey(name: 'call_type')  String callType,  String status, @JsonKey(name: 'duration_seconds')  int durationSeconds, @JsonKey(name: 'is_outgoing')  bool isOutgoing, @JsonKey(name: 'active_call')  Map<String, dynamic>? activeCall, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _CallHistoryEntry() when $default != null:
return $default(_that.id,_that.conversationId,_that.conversationLabel,_that.counterpartName,_that.counterpartUsername,_that.counterpartAvatarUrl,_that.callType,_that.status,_that.durationSeconds,_that.isOutgoing,_that.activeCall,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CallHistoryEntry implements CallHistoryEntry {
  const _CallHistoryEntry({required this.id, @JsonKey(name: 'conversation_id') this.conversationId = '', @JsonKey(name: 'conversation_label') this.conversationLabel = 'Conversation', @JsonKey(name: 'counterpart_name') this.counterpartName = '', @JsonKey(name: 'counterpart_username') this.counterpartUsername = '', @JsonKey(name: 'counterpart_avatar_url') this.counterpartAvatarUrl = '', @JsonKey(name: 'call_type') this.callType = 'audio', this.status = '', @JsonKey(name: 'duration_seconds') this.durationSeconds = 0, @JsonKey(name: 'is_outgoing') this.isOutgoing = false, @JsonKey(name: 'active_call') final  Map<String, dynamic>? activeCall, @JsonKey(name: 'created_at') this.createdAt = ''}): _activeCall = activeCall;
  factory _CallHistoryEntry.fromJson(Map<String, dynamic> json) => _$CallHistoryEntryFromJson(json);

@override final  String id;
@override@JsonKey(name: 'conversation_id') final  String conversationId;
@override@JsonKey(name: 'conversation_label') final  String conversationLabel;
@override@JsonKey(name: 'counterpart_name') final  String counterpartName;
@override@JsonKey(name: 'counterpart_username') final  String counterpartUsername;
@override@JsonKey(name: 'counterpart_avatar_url') final  String counterpartAvatarUrl;
@override@JsonKey(name: 'call_type') final  String callType;
@override@JsonKey() final  String status;
@override@JsonKey(name: 'duration_seconds') final  int durationSeconds;
@override@JsonKey(name: 'is_outgoing') final  bool isOutgoing;
 final  Map<String, dynamic>? _activeCall;
@override@JsonKey(name: 'active_call') Map<String, dynamic>? get activeCall {
  final value = _activeCall;
  if (value == null) return null;
  if (_activeCall is EqualUnmodifiableMapView) return _activeCall;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CallHistoryEntryCopyWith<_CallHistoryEntry> get copyWith => __$CallHistoryEntryCopyWithImpl<_CallHistoryEntry>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CallHistoryEntryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CallHistoryEntry&&(identical(other.id, id) || other.id == id)&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.conversationLabel, conversationLabel) || other.conversationLabel == conversationLabel)&&(identical(other.counterpartName, counterpartName) || other.counterpartName == counterpartName)&&(identical(other.counterpartUsername, counterpartUsername) || other.counterpartUsername == counterpartUsername)&&(identical(other.counterpartAvatarUrl, counterpartAvatarUrl) || other.counterpartAvatarUrl == counterpartAvatarUrl)&&(identical(other.callType, callType) || other.callType == callType)&&(identical(other.status, status) || other.status == status)&&(identical(other.durationSeconds, durationSeconds) || other.durationSeconds == durationSeconds)&&(identical(other.isOutgoing, isOutgoing) || other.isOutgoing == isOutgoing)&&const DeepCollectionEquality().equals(other._activeCall, _activeCall)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,conversationId,conversationLabel,counterpartName,counterpartUsername,counterpartAvatarUrl,callType,status,durationSeconds,isOutgoing,const DeepCollectionEquality().hash(_activeCall),createdAt);

@override
String toString() {
  return 'CallHistoryEntry(id: $id, conversationId: $conversationId, conversationLabel: $conversationLabel, counterpartName: $counterpartName, counterpartUsername: $counterpartUsername, counterpartAvatarUrl: $counterpartAvatarUrl, callType: $callType, status: $status, durationSeconds: $durationSeconds, isOutgoing: $isOutgoing, activeCall: $activeCall, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$CallHistoryEntryCopyWith<$Res> implements $CallHistoryEntryCopyWith<$Res> {
  factory _$CallHistoryEntryCopyWith(_CallHistoryEntry value, $Res Function(_CallHistoryEntry) _then) = __$CallHistoryEntryCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'conversation_label') String conversationLabel,@JsonKey(name: 'counterpart_name') String counterpartName,@JsonKey(name: 'counterpart_username') String counterpartUsername,@JsonKey(name: 'counterpart_avatar_url') String counterpartAvatarUrl,@JsonKey(name: 'call_type') String callType, String status,@JsonKey(name: 'duration_seconds') int durationSeconds,@JsonKey(name: 'is_outgoing') bool isOutgoing,@JsonKey(name: 'active_call') Map<String, dynamic>? activeCall,@JsonKey(name: 'created_at') String createdAt
});




}
/// @nodoc
class __$CallHistoryEntryCopyWithImpl<$Res>
    implements _$CallHistoryEntryCopyWith<$Res> {
  __$CallHistoryEntryCopyWithImpl(this._self, this._then);

  final _CallHistoryEntry _self;
  final $Res Function(_CallHistoryEntry) _then;

/// Create a copy of CallHistoryEntry
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? conversationId = null,Object? conversationLabel = null,Object? counterpartName = null,Object? counterpartUsername = null,Object? counterpartAvatarUrl = null,Object? callType = null,Object? status = null,Object? durationSeconds = null,Object? isOutgoing = null,Object? activeCall = freezed,Object? createdAt = null,}) {
  return _then(_CallHistoryEntry(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,conversationLabel: null == conversationLabel ? _self.conversationLabel : conversationLabel // ignore: cast_nullable_to_non_nullable
as String,counterpartName: null == counterpartName ? _self.counterpartName : counterpartName // ignore: cast_nullable_to_non_nullable
as String,counterpartUsername: null == counterpartUsername ? _self.counterpartUsername : counterpartUsername // ignore: cast_nullable_to_non_nullable
as String,counterpartAvatarUrl: null == counterpartAvatarUrl ? _self.counterpartAvatarUrl : counterpartAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,durationSeconds: null == durationSeconds ? _self.durationSeconds : durationSeconds // ignore: cast_nullable_to_non_nullable
as int,isOutgoing: null == isOutgoing ? _self.isOutgoing : isOutgoing // ignore: cast_nullable_to_non_nullable
as bool,activeCall: freezed == activeCall ? _self._activeCall : activeCall // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LinkPreviewData {

 String get url; String get title; String get description; String get image; String get domain;
/// Create a copy of LinkPreviewData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LinkPreviewDataCopyWith<LinkPreviewData> get copyWith => _$LinkPreviewDataCopyWithImpl<LinkPreviewData>(this as LinkPreviewData, _$identity);

  /// Serializes this LinkPreviewData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LinkPreviewData&&(identical(other.url, url) || other.url == url)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.image, image) || other.image == image)&&(identical(other.domain, domain) || other.domain == domain));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,title,description,image,domain);

@override
String toString() {
  return 'LinkPreviewData(url: $url, title: $title, description: $description, image: $image, domain: $domain)';
}


}

/// @nodoc
abstract mixin class $LinkPreviewDataCopyWith<$Res>  {
  factory $LinkPreviewDataCopyWith(LinkPreviewData value, $Res Function(LinkPreviewData) _then) = _$LinkPreviewDataCopyWithImpl;
@useResult
$Res call({
 String url, String title, String description, String image, String domain
});




}
/// @nodoc
class _$LinkPreviewDataCopyWithImpl<$Res>
    implements $LinkPreviewDataCopyWith<$Res> {
  _$LinkPreviewDataCopyWithImpl(this._self, this._then);

  final LinkPreviewData _self;
  final $Res Function(LinkPreviewData) _then;

/// Create a copy of LinkPreviewData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? url = null,Object? title = null,Object? description = null,Object? image = null,Object? domain = null,}) {
  return _then(_self.copyWith(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,image: null == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String,domain: null == domain ? _self.domain : domain // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LinkPreviewData].
extension LinkPreviewDataPatterns on LinkPreviewData {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LinkPreviewData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LinkPreviewData() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LinkPreviewData value)  $default,){
final _that = this;
switch (_that) {
case _LinkPreviewData():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LinkPreviewData value)?  $default,){
final _that = this;
switch (_that) {
case _LinkPreviewData() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String url,  String title,  String description,  String image,  String domain)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LinkPreviewData() when $default != null:
return $default(_that.url,_that.title,_that.description,_that.image,_that.domain);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String url,  String title,  String description,  String image,  String domain)  $default,) {final _that = this;
switch (_that) {
case _LinkPreviewData():
return $default(_that.url,_that.title,_that.description,_that.image,_that.domain);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String url,  String title,  String description,  String image,  String domain)?  $default,) {final _that = this;
switch (_that) {
case _LinkPreviewData() when $default != null:
return $default(_that.url,_that.title,_that.description,_that.image,_that.domain);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LinkPreviewData implements LinkPreviewData {
  const _LinkPreviewData({required this.url, this.title = '', this.description = '', this.image = '', this.domain = ''});
  factory _LinkPreviewData.fromJson(Map<String, dynamic> json) => _$LinkPreviewDataFromJson(json);

@override final  String url;
@override@JsonKey() final  String title;
@override@JsonKey() final  String description;
@override@JsonKey() final  String image;
@override@JsonKey() final  String domain;

/// Create a copy of LinkPreviewData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LinkPreviewDataCopyWith<_LinkPreviewData> get copyWith => __$LinkPreviewDataCopyWithImpl<_LinkPreviewData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LinkPreviewDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LinkPreviewData&&(identical(other.url, url) || other.url == url)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.image, image) || other.image == image)&&(identical(other.domain, domain) || other.domain == domain));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,title,description,image,domain);

@override
String toString() {
  return 'LinkPreviewData(url: $url, title: $title, description: $description, image: $image, domain: $domain)';
}


}

/// @nodoc
abstract mixin class _$LinkPreviewDataCopyWith<$Res> implements $LinkPreviewDataCopyWith<$Res> {
  factory _$LinkPreviewDataCopyWith(_LinkPreviewData value, $Res Function(_LinkPreviewData) _then) = __$LinkPreviewDataCopyWithImpl;
@override @useResult
$Res call({
 String url, String title, String description, String image, String domain
});




}
/// @nodoc
class __$LinkPreviewDataCopyWithImpl<$Res>
    implements _$LinkPreviewDataCopyWith<$Res> {
  __$LinkPreviewDataCopyWithImpl(this._self, this._then);

  final _LinkPreviewData _self;
  final $Res Function(_LinkPreviewData) _then;

/// Create a copy of LinkPreviewData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? url = null,Object? title = null,Object? description = null,Object? image = null,Object? domain = null,}) {
  return _then(_LinkPreviewData(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,image: null == image ? _self.image : image // ignore: cast_nullable_to_non_nullable
as String,domain: null == domain ? _self.domain : domain // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$PendingCall {

@JsonKey(name: 'conversation_id') String get conversationId;@JsonKey(name: 'from_user_id') String get fromUserId;@JsonKey(name: 'from_username') String get fromUsername;@JsonKey(name: 'from_display_name') String get fromDisplayName;@JsonKey(name: 'from_avatar_url') String get fromAvatarUrl;@JsonKey(name: 'call_type') String get callType; Map<String, dynamic> get data;
/// Create a copy of PendingCall
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PendingCallCopyWith<PendingCall> get copyWith => _$PendingCallCopyWithImpl<PendingCall>(this as PendingCall, _$identity);

  /// Serializes this PendingCall to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PendingCall&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.fromUserId, fromUserId) || other.fromUserId == fromUserId)&&(identical(other.fromUsername, fromUsername) || other.fromUsername == fromUsername)&&(identical(other.fromDisplayName, fromDisplayName) || other.fromDisplayName == fromDisplayName)&&(identical(other.fromAvatarUrl, fromAvatarUrl) || other.fromAvatarUrl == fromAvatarUrl)&&(identical(other.callType, callType) || other.callType == callType)&&const DeepCollectionEquality().equals(other.data, data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId,fromUserId,fromUsername,fromDisplayName,fromAvatarUrl,callType,const DeepCollectionEquality().hash(data));

@override
String toString() {
  return 'PendingCall(conversationId: $conversationId, fromUserId: $fromUserId, fromUsername: $fromUsername, fromDisplayName: $fromDisplayName, fromAvatarUrl: $fromAvatarUrl, callType: $callType, data: $data)';
}


}

/// @nodoc
abstract mixin class $PendingCallCopyWith<$Res>  {
  factory $PendingCallCopyWith(PendingCall value, $Res Function(PendingCall) _then) = _$PendingCallCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'from_user_id') String fromUserId,@JsonKey(name: 'from_username') String fromUsername,@JsonKey(name: 'from_display_name') String fromDisplayName,@JsonKey(name: 'from_avatar_url') String fromAvatarUrl,@JsonKey(name: 'call_type') String callType, Map<String, dynamic> data
});




}
/// @nodoc
class _$PendingCallCopyWithImpl<$Res>
    implements $PendingCallCopyWith<$Res> {
  _$PendingCallCopyWithImpl(this._self, this._then);

  final PendingCall _self;
  final $Res Function(PendingCall) _then;

/// Create a copy of PendingCall
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversationId = null,Object? fromUserId = null,Object? fromUsername = null,Object? fromDisplayName = null,Object? fromAvatarUrl = null,Object? callType = null,Object? data = null,}) {
  return _then(_self.copyWith(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,fromUserId: null == fromUserId ? _self.fromUserId : fromUserId // ignore: cast_nullable_to_non_nullable
as String,fromUsername: null == fromUsername ? _self.fromUsername : fromUsername // ignore: cast_nullable_to_non_nullable
as String,fromDisplayName: null == fromDisplayName ? _self.fromDisplayName : fromDisplayName // ignore: cast_nullable_to_non_nullable
as String,fromAvatarUrl: null == fromAvatarUrl ? _self.fromAvatarUrl : fromAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}

}


/// Adds pattern-matching-related methods to [PendingCall].
extension PendingCallPatterns on PendingCall {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PendingCall value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PendingCall() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PendingCall value)  $default,){
final _that = this;
switch (_that) {
case _PendingCall():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PendingCall value)?  $default,){
final _that = this;
switch (_that) {
case _PendingCall() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'from_user_id')  String fromUserId, @JsonKey(name: 'from_username')  String fromUsername, @JsonKey(name: 'from_display_name')  String fromDisplayName, @JsonKey(name: 'from_avatar_url')  String fromAvatarUrl, @JsonKey(name: 'call_type')  String callType,  Map<String, dynamic> data)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PendingCall() when $default != null:
return $default(_that.conversationId,_that.fromUserId,_that.fromUsername,_that.fromDisplayName,_that.fromAvatarUrl,_that.callType,_that.data);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'from_user_id')  String fromUserId, @JsonKey(name: 'from_username')  String fromUsername, @JsonKey(name: 'from_display_name')  String fromDisplayName, @JsonKey(name: 'from_avatar_url')  String fromAvatarUrl, @JsonKey(name: 'call_type')  String callType,  Map<String, dynamic> data)  $default,) {final _that = this;
switch (_that) {
case _PendingCall():
return $default(_that.conversationId,_that.fromUserId,_that.fromUsername,_that.fromDisplayName,_that.fromAvatarUrl,_that.callType,_that.data);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'conversation_id')  String conversationId, @JsonKey(name: 'from_user_id')  String fromUserId, @JsonKey(name: 'from_username')  String fromUsername, @JsonKey(name: 'from_display_name')  String fromDisplayName, @JsonKey(name: 'from_avatar_url')  String fromAvatarUrl, @JsonKey(name: 'call_type')  String callType,  Map<String, dynamic> data)?  $default,) {final _that = this;
switch (_that) {
case _PendingCall() when $default != null:
return $default(_that.conversationId,_that.fromUserId,_that.fromUsername,_that.fromDisplayName,_that.fromAvatarUrl,_that.callType,_that.data);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PendingCall implements PendingCall {
  const _PendingCall({@JsonKey(name: 'conversation_id') this.conversationId = '', @JsonKey(name: 'from_user_id') this.fromUserId = '', @JsonKey(name: 'from_username') this.fromUsername = '', @JsonKey(name: 'from_display_name') this.fromDisplayName = '', @JsonKey(name: 'from_avatar_url') this.fromAvatarUrl = '', @JsonKey(name: 'call_type') this.callType = 'audio', final  Map<String, dynamic> data = const <String, dynamic>{}}): _data = data;
  factory _PendingCall.fromJson(Map<String, dynamic> json) => _$PendingCallFromJson(json);

@override@JsonKey(name: 'conversation_id') final  String conversationId;
@override@JsonKey(name: 'from_user_id') final  String fromUserId;
@override@JsonKey(name: 'from_username') final  String fromUsername;
@override@JsonKey(name: 'from_display_name') final  String fromDisplayName;
@override@JsonKey(name: 'from_avatar_url') final  String fromAvatarUrl;
@override@JsonKey(name: 'call_type') final  String callType;
 final  Map<String, dynamic> _data;
@override@JsonKey() Map<String, dynamic> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}


/// Create a copy of PendingCall
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PendingCallCopyWith<_PendingCall> get copyWith => __$PendingCallCopyWithImpl<_PendingCall>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PendingCallToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PendingCall&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.fromUserId, fromUserId) || other.fromUserId == fromUserId)&&(identical(other.fromUsername, fromUsername) || other.fromUsername == fromUsername)&&(identical(other.fromDisplayName, fromDisplayName) || other.fromDisplayName == fromDisplayName)&&(identical(other.fromAvatarUrl, fromAvatarUrl) || other.fromAvatarUrl == fromAvatarUrl)&&(identical(other.callType, callType) || other.callType == callType)&&const DeepCollectionEquality().equals(other._data, _data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId,fromUserId,fromUsername,fromDisplayName,fromAvatarUrl,callType,const DeepCollectionEquality().hash(_data));

@override
String toString() {
  return 'PendingCall(conversationId: $conversationId, fromUserId: $fromUserId, fromUsername: $fromUsername, fromDisplayName: $fromDisplayName, fromAvatarUrl: $fromAvatarUrl, callType: $callType, data: $data)';
}


}

/// @nodoc
abstract mixin class _$PendingCallCopyWith<$Res> implements $PendingCallCopyWith<$Res> {
  factory _$PendingCallCopyWith(_PendingCall value, $Res Function(_PendingCall) _then) = __$PendingCallCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'conversation_id') String conversationId,@JsonKey(name: 'from_user_id') String fromUserId,@JsonKey(name: 'from_username') String fromUsername,@JsonKey(name: 'from_display_name') String fromDisplayName,@JsonKey(name: 'from_avatar_url') String fromAvatarUrl,@JsonKey(name: 'call_type') String callType, Map<String, dynamic> data
});




}
/// @nodoc
class __$PendingCallCopyWithImpl<$Res>
    implements _$PendingCallCopyWith<$Res> {
  __$PendingCallCopyWithImpl(this._self, this._then);

  final _PendingCall _self;
  final $Res Function(_PendingCall) _then;

/// Create a copy of PendingCall
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversationId = null,Object? fromUserId = null,Object? fromUsername = null,Object? fromDisplayName = null,Object? fromAvatarUrl = null,Object? callType = null,Object? data = null,}) {
  return _then(_PendingCall(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,fromUserId: null == fromUserId ? _self.fromUserId : fromUserId // ignore: cast_nullable_to_non_nullable
as String,fromUsername: null == fromUsername ? _self.fromUsername : fromUsername // ignore: cast_nullable_to_non_nullable
as String,fromDisplayName: null == fromDisplayName ? _self.fromDisplayName : fromDisplayName // ignore: cast_nullable_to_non_nullable
as String,fromAvatarUrl: null == fromAvatarUrl ? _self.fromAvatarUrl : fromAvatarUrl // ignore: cast_nullable_to_non_nullable
as String,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}


}


/// @nodoc
mixin _$SendMessagePayload {

 String get messageType; String? get body; String? get mediaUrl; String? get mediaMime; String? get fileName; String? get replyToId;@JsonKey(name: 'view_once') bool get viewOnce; Map<String, dynamic> get metadata;
/// Create a copy of SendMessagePayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SendMessagePayloadCopyWith<SendMessagePayload> get copyWith => _$SendMessagePayloadCopyWithImpl<SendMessagePayload>(this as SendMessagePayload, _$identity);

  /// Serializes this SendMessagePayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SendMessagePayload&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaMime, mediaMime) || other.mediaMime == mediaMime)&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&(identical(other.viewOnce, viewOnce) || other.viewOnce == viewOnce)&&const DeepCollectionEquality().equals(other.metadata, metadata));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,messageType,body,mediaUrl,mediaMime,fileName,replyToId,viewOnce,const DeepCollectionEquality().hash(metadata));

@override
String toString() {
  return 'SendMessagePayload(messageType: $messageType, body: $body, mediaUrl: $mediaUrl, mediaMime: $mediaMime, fileName: $fileName, replyToId: $replyToId, viewOnce: $viewOnce, metadata: $metadata)';
}


}

/// @nodoc
abstract mixin class $SendMessagePayloadCopyWith<$Res>  {
  factory $SendMessagePayloadCopyWith(SendMessagePayload value, $Res Function(SendMessagePayload) _then) = _$SendMessagePayloadCopyWithImpl;
@useResult
$Res call({
 String messageType, String? body, String? mediaUrl, String? mediaMime, String? fileName, String? replyToId,@JsonKey(name: 'view_once') bool viewOnce, Map<String, dynamic> metadata
});




}
/// @nodoc
class _$SendMessagePayloadCopyWithImpl<$Res>
    implements $SendMessagePayloadCopyWith<$Res> {
  _$SendMessagePayloadCopyWithImpl(this._self, this._then);

  final SendMessagePayload _self;
  final $Res Function(SendMessagePayload) _then;

/// Create a copy of SendMessagePayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? messageType = null,Object? body = freezed,Object? mediaUrl = freezed,Object? mediaMime = freezed,Object? fileName = freezed,Object? replyToId = freezed,Object? viewOnce = null,Object? metadata = null,}) {
  return _then(_self.copyWith(
messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,mediaUrl: freezed == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String?,mediaMime: freezed == mediaMime ? _self.mediaMime : mediaMime // ignore: cast_nullable_to_non_nullable
as String?,fileName: freezed == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String?,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,viewOnce: null == viewOnce ? _self.viewOnce : viewOnce // ignore: cast_nullable_to_non_nullable
as bool,metadata: null == metadata ? _self.metadata : metadata // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}

}


/// Adds pattern-matching-related methods to [SendMessagePayload].
extension SendMessagePayloadPatterns on SendMessagePayload {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SendMessagePayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SendMessagePayload() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SendMessagePayload value)  $default,){
final _that = this;
switch (_that) {
case _SendMessagePayload():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SendMessagePayload value)?  $default,){
final _that = this;
switch (_that) {
case _SendMessagePayload() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String messageType,  String? body,  String? mediaUrl,  String? mediaMime,  String? fileName,  String? replyToId, @JsonKey(name: 'view_once')  bool viewOnce,  Map<String, dynamic> metadata)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SendMessagePayload() when $default != null:
return $default(_that.messageType,_that.body,_that.mediaUrl,_that.mediaMime,_that.fileName,_that.replyToId,_that.viewOnce,_that.metadata);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String messageType,  String? body,  String? mediaUrl,  String? mediaMime,  String? fileName,  String? replyToId, @JsonKey(name: 'view_once')  bool viewOnce,  Map<String, dynamic> metadata)  $default,) {final _that = this;
switch (_that) {
case _SendMessagePayload():
return $default(_that.messageType,_that.body,_that.mediaUrl,_that.mediaMime,_that.fileName,_that.replyToId,_that.viewOnce,_that.metadata);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String messageType,  String? body,  String? mediaUrl,  String? mediaMime,  String? fileName,  String? replyToId, @JsonKey(name: 'view_once')  bool viewOnce,  Map<String, dynamic> metadata)?  $default,) {final _that = this;
switch (_that) {
case _SendMessagePayload() when $default != null:
return $default(_that.messageType,_that.body,_that.mediaUrl,_that.mediaMime,_that.fileName,_that.replyToId,_that.viewOnce,_that.metadata);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SendMessagePayload implements SendMessagePayload {
  const _SendMessagePayload({this.messageType = 'text', this.body, this.mediaUrl, this.mediaMime, this.fileName, this.replyToId, @JsonKey(name: 'view_once') this.viewOnce = false, final  Map<String, dynamic> metadata = const <String, dynamic>{}}): _metadata = metadata;
  factory _SendMessagePayload.fromJson(Map<String, dynamic> json) => _$SendMessagePayloadFromJson(json);

@override@JsonKey() final  String messageType;
@override final  String? body;
@override final  String? mediaUrl;
@override final  String? mediaMime;
@override final  String? fileName;
@override final  String? replyToId;
@override@JsonKey(name: 'view_once') final  bool viewOnce;
 final  Map<String, dynamic> _metadata;
@override@JsonKey() Map<String, dynamic> get metadata {
  if (_metadata is EqualUnmodifiableMapView) return _metadata;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_metadata);
}


/// Create a copy of SendMessagePayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SendMessagePayloadCopyWith<_SendMessagePayload> get copyWith => __$SendMessagePayloadCopyWithImpl<_SendMessagePayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SendMessagePayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SendMessagePayload&&(identical(other.messageType, messageType) || other.messageType == messageType)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.mediaMime, mediaMime) || other.mediaMime == mediaMime)&&(identical(other.fileName, fileName) || other.fileName == fileName)&&(identical(other.replyToId, replyToId) || other.replyToId == replyToId)&&(identical(other.viewOnce, viewOnce) || other.viewOnce == viewOnce)&&const DeepCollectionEquality().equals(other._metadata, _metadata));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,messageType,body,mediaUrl,mediaMime,fileName,replyToId,viewOnce,const DeepCollectionEquality().hash(_metadata));

@override
String toString() {
  return 'SendMessagePayload(messageType: $messageType, body: $body, mediaUrl: $mediaUrl, mediaMime: $mediaMime, fileName: $fileName, replyToId: $replyToId, viewOnce: $viewOnce, metadata: $metadata)';
}


}

/// @nodoc
abstract mixin class _$SendMessagePayloadCopyWith<$Res> implements $SendMessagePayloadCopyWith<$Res> {
  factory _$SendMessagePayloadCopyWith(_SendMessagePayload value, $Res Function(_SendMessagePayload) _then) = __$SendMessagePayloadCopyWithImpl;
@override @useResult
$Res call({
 String messageType, String? body, String? mediaUrl, String? mediaMime, String? fileName, String? replyToId,@JsonKey(name: 'view_once') bool viewOnce, Map<String, dynamic> metadata
});




}
/// @nodoc
class __$SendMessagePayloadCopyWithImpl<$Res>
    implements _$SendMessagePayloadCopyWith<$Res> {
  __$SendMessagePayloadCopyWithImpl(this._self, this._then);

  final _SendMessagePayload _self;
  final $Res Function(_SendMessagePayload) _then;

/// Create a copy of SendMessagePayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? messageType = null,Object? body = freezed,Object? mediaUrl = freezed,Object? mediaMime = freezed,Object? fileName = freezed,Object? replyToId = freezed,Object? viewOnce = null,Object? metadata = null,}) {
  return _then(_SendMessagePayload(
messageType: null == messageType ? _self.messageType : messageType // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,mediaUrl: freezed == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String?,mediaMime: freezed == mediaMime ? _self.mediaMime : mediaMime // ignore: cast_nullable_to_non_nullable
as String?,fileName: freezed == fileName ? _self.fileName : fileName // ignore: cast_nullable_to_non_nullable
as String?,replyToId: freezed == replyToId ? _self.replyToId : replyToId // ignore: cast_nullable_to_non_nullable
as String?,viewOnce: null == viewOnce ? _self.viewOnce : viewOnce // ignore: cast_nullable_to_non_nullable
as bool,metadata: null == metadata ? _self._metadata : metadata // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}


}


/// @nodoc
mixin _$ForwardPayload {

 String get conversationId;
/// Create a copy of ForwardPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ForwardPayloadCopyWith<ForwardPayload> get copyWith => _$ForwardPayloadCopyWithImpl<ForwardPayload>(this as ForwardPayload, _$identity);

  /// Serializes this ForwardPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ForwardPayload&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId);

@override
String toString() {
  return 'ForwardPayload(conversationId: $conversationId)';
}


}

/// @nodoc
abstract mixin class $ForwardPayloadCopyWith<$Res>  {
  factory $ForwardPayloadCopyWith(ForwardPayload value, $Res Function(ForwardPayload) _then) = _$ForwardPayloadCopyWithImpl;
@useResult
$Res call({
 String conversationId
});




}
/// @nodoc
class _$ForwardPayloadCopyWithImpl<$Res>
    implements $ForwardPayloadCopyWith<$Res> {
  _$ForwardPayloadCopyWithImpl(this._self, this._then);

  final ForwardPayload _self;
  final $Res Function(ForwardPayload) _then;

/// Create a copy of ForwardPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? conversationId = null,}) {
  return _then(_self.copyWith(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ForwardPayload].
extension ForwardPayloadPatterns on ForwardPayload {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ForwardPayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ForwardPayload() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ForwardPayload value)  $default,){
final _that = this;
switch (_that) {
case _ForwardPayload():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ForwardPayload value)?  $default,){
final _that = this;
switch (_that) {
case _ForwardPayload() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String conversationId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ForwardPayload() when $default != null:
return $default(_that.conversationId);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String conversationId)  $default,) {final _that = this;
switch (_that) {
case _ForwardPayload():
return $default(_that.conversationId);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String conversationId)?  $default,) {final _that = this;
switch (_that) {
case _ForwardPayload() when $default != null:
return $default(_that.conversationId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ForwardPayload implements ForwardPayload {
  const _ForwardPayload({required this.conversationId});
  factory _ForwardPayload.fromJson(Map<String, dynamic> json) => _$ForwardPayloadFromJson(json);

@override final  String conversationId;

/// Create a copy of ForwardPayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ForwardPayloadCopyWith<_ForwardPayload> get copyWith => __$ForwardPayloadCopyWithImpl<_ForwardPayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ForwardPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ForwardPayload&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId);

@override
String toString() {
  return 'ForwardPayload(conversationId: $conversationId)';
}


}

/// @nodoc
abstract mixin class _$ForwardPayloadCopyWith<$Res> implements $ForwardPayloadCopyWith<$Res> {
  factory _$ForwardPayloadCopyWith(_ForwardPayload value, $Res Function(_ForwardPayload) _then) = __$ForwardPayloadCopyWithImpl;
@override @useResult
$Res call({
 String conversationId
});




}
/// @nodoc
class __$ForwardPayloadCopyWithImpl<$Res>
    implements _$ForwardPayloadCopyWith<$Res> {
  __$ForwardPayloadCopyWithImpl(this._self, this._then);

  final _ForwardPayload _self;
  final $Res Function(_ForwardPayload) _then;

/// Create a copy of ForwardPayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? conversationId = null,}) {
  return _then(_ForwardPayload(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$MessageReactionPayload {

 String get emoji;
/// Create a copy of MessageReactionPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MessageReactionPayloadCopyWith<MessageReactionPayload> get copyWith => _$MessageReactionPayloadCopyWithImpl<MessageReactionPayload>(this as MessageReactionPayload, _$identity);

  /// Serializes this MessageReactionPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MessageReactionPayload&&(identical(other.emoji, emoji) || other.emoji == emoji));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,emoji);

@override
String toString() {
  return 'MessageReactionPayload(emoji: $emoji)';
}


}

/// @nodoc
abstract mixin class $MessageReactionPayloadCopyWith<$Res>  {
  factory $MessageReactionPayloadCopyWith(MessageReactionPayload value, $Res Function(MessageReactionPayload) _then) = _$MessageReactionPayloadCopyWithImpl;
@useResult
$Res call({
 String emoji
});




}
/// @nodoc
class _$MessageReactionPayloadCopyWithImpl<$Res>
    implements $MessageReactionPayloadCopyWith<$Res> {
  _$MessageReactionPayloadCopyWithImpl(this._self, this._then);

  final MessageReactionPayload _self;
  final $Res Function(MessageReactionPayload) _then;

/// Create a copy of MessageReactionPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? emoji = null,}) {
  return _then(_self.copyWith(
emoji: null == emoji ? _self.emoji : emoji // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [MessageReactionPayload].
extension MessageReactionPayloadPatterns on MessageReactionPayload {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MessageReactionPayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MessageReactionPayload() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MessageReactionPayload value)  $default,){
final _that = this;
switch (_that) {
case _MessageReactionPayload():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MessageReactionPayload value)?  $default,){
final _that = this;
switch (_that) {
case _MessageReactionPayload() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String emoji)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MessageReactionPayload() when $default != null:
return $default(_that.emoji);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String emoji)  $default,) {final _that = this;
switch (_that) {
case _MessageReactionPayload():
return $default(_that.emoji);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String emoji)?  $default,) {final _that = this;
switch (_that) {
case _MessageReactionPayload() when $default != null:
return $default(_that.emoji);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MessageReactionPayload implements MessageReactionPayload {
  const _MessageReactionPayload({required this.emoji});
  factory _MessageReactionPayload.fromJson(Map<String, dynamic> json) => _$MessageReactionPayloadFromJson(json);

@override final  String emoji;

/// Create a copy of MessageReactionPayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MessageReactionPayloadCopyWith<_MessageReactionPayload> get copyWith => __$MessageReactionPayloadCopyWithImpl<_MessageReactionPayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MessageReactionPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MessageReactionPayload&&(identical(other.emoji, emoji) || other.emoji == emoji));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,emoji);

@override
String toString() {
  return 'MessageReactionPayload(emoji: $emoji)';
}


}

/// @nodoc
abstract mixin class _$MessageReactionPayloadCopyWith<$Res> implements $MessageReactionPayloadCopyWith<$Res> {
  factory _$MessageReactionPayloadCopyWith(_MessageReactionPayload value, $Res Function(_MessageReactionPayload) _then) = __$MessageReactionPayloadCopyWithImpl;
@override @useResult
$Res call({
 String emoji
});




}
/// @nodoc
class __$MessageReactionPayloadCopyWithImpl<$Res>
    implements _$MessageReactionPayloadCopyWith<$Res> {
  __$MessageReactionPayloadCopyWithImpl(this._self, this._then);

  final _MessageReactionPayload _self;
  final $Res Function(_MessageReactionPayload) _then;

/// Create a copy of MessageReactionPayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? emoji = null,}) {
  return _then(_MessageReactionPayload(
emoji: null == emoji ? _self.emoji : emoji // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

ChatEvent _$ChatEventFromJson(
  Map<String, dynamic> json
) {
        switch (json['runtimeType']) {
                  case 'message':
          return ChatEventMessage.fromJson(
            json
          );
                case 'typingStart':
          return ChatEventTypingStart.fromJson(
            json
          );
                case 'typingStop':
          return ChatEventTypingStop.fromJson(
            json
          );
                case 'read':
          return ChatEventRead.fromJson(
            json
          );
                case 'react':
          return ChatEventReact.fromJson(
            json
          );
                case 'callSignal':
          return ChatEventCallSignal.fromJson(
            json
          );
        
          default:
            throw CheckedFromJsonException(
  json,
  'runtimeType',
  'ChatEvent',
  'Invalid union type "${json['runtimeType']}"!'
);
        }
      
}

/// @nodoc
mixin _$ChatEvent {



  /// Serializes this ChatEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEvent);
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'ChatEvent()';
}


}

/// @nodoc
class $ChatEventCopyWith<$Res>  {
$ChatEventCopyWith(ChatEvent _, $Res Function(ChatEvent) __);
}


/// Adds pattern-matching-related methods to [ChatEvent].
extension ChatEventPatterns on ChatEvent {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ChatEventMessage value)?  message,TResult Function( ChatEventTypingStart value)?  typingStart,TResult Function( ChatEventTypingStop value)?  typingStop,TResult Function( ChatEventRead value)?  read,TResult Function( ChatEventReact value)?  react,TResult Function( ChatEventCallSignal value)?  callSignal,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ChatEventMessage() when message != null:
return message(_that);case ChatEventTypingStart() when typingStart != null:
return typingStart(_that);case ChatEventTypingStop() when typingStop != null:
return typingStop(_that);case ChatEventRead() when read != null:
return read(_that);case ChatEventReact() when react != null:
return react(_that);case ChatEventCallSignal() when callSignal != null:
return callSignal(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ChatEventMessage value)  message,required TResult Function( ChatEventTypingStart value)  typingStart,required TResult Function( ChatEventTypingStop value)  typingStop,required TResult Function( ChatEventRead value)  read,required TResult Function( ChatEventReact value)  react,required TResult Function( ChatEventCallSignal value)  callSignal,}){
final _that = this;
switch (_that) {
case ChatEventMessage():
return message(_that);case ChatEventTypingStart():
return typingStart(_that);case ChatEventTypingStop():
return typingStop(_that);case ChatEventRead():
return read(_that);case ChatEventReact():
return react(_that);case ChatEventCallSignal():
return callSignal(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ChatEventMessage value)?  message,TResult? Function( ChatEventTypingStart value)?  typingStart,TResult? Function( ChatEventTypingStop value)?  typingStop,TResult? Function( ChatEventRead value)?  read,TResult? Function( ChatEventReact value)?  react,TResult? Function( ChatEventCallSignal value)?  callSignal,}){
final _that = this;
switch (_that) {
case ChatEventMessage() when message != null:
return message(_that);case ChatEventTypingStart() when typingStart != null:
return typingStart(_that);case ChatEventTypingStop() when typingStop != null:
return typingStop(_that);case ChatEventRead() when read != null:
return read(_that);case ChatEventReact() when react != null:
return react(_that);case ChatEventCallSignal() when callSignal != null:
return callSignal(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( Map<String, dynamic> data)?  message,TResult Function( String userId,  String username,  String displayName,  String avatarUrl)?  typingStart,TResult Function( String userId,  String username)?  typingStop,TResult Function( String conversationId,  String readerId,  String? messageId,  int count)?  read,TResult Function( String conversationId,  String messageId,  Map<String, int> reactions)?  react,TResult Function( String signalType,  Map<String, dynamic> data,  String callType)?  callSignal,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ChatEventMessage() when message != null:
return message(_that.data);case ChatEventTypingStart() when typingStart != null:
return typingStart(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case ChatEventTypingStop() when typingStop != null:
return typingStop(_that.userId,_that.username);case ChatEventRead() when read != null:
return read(_that.conversationId,_that.readerId,_that.messageId,_that.count);case ChatEventReact() when react != null:
return react(_that.conversationId,_that.messageId,_that.reactions);case ChatEventCallSignal() when callSignal != null:
return callSignal(_that.signalType,_that.data,_that.callType);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( Map<String, dynamic> data)  message,required TResult Function( String userId,  String username,  String displayName,  String avatarUrl)  typingStart,required TResult Function( String userId,  String username)  typingStop,required TResult Function( String conversationId,  String readerId,  String? messageId,  int count)  read,required TResult Function( String conversationId,  String messageId,  Map<String, int> reactions)  react,required TResult Function( String signalType,  Map<String, dynamic> data,  String callType)  callSignal,}) {final _that = this;
switch (_that) {
case ChatEventMessage():
return message(_that.data);case ChatEventTypingStart():
return typingStart(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case ChatEventTypingStop():
return typingStop(_that.userId,_that.username);case ChatEventRead():
return read(_that.conversationId,_that.readerId,_that.messageId,_that.count);case ChatEventReact():
return react(_that.conversationId,_that.messageId,_that.reactions);case ChatEventCallSignal():
return callSignal(_that.signalType,_that.data,_that.callType);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( Map<String, dynamic> data)?  message,TResult? Function( String userId,  String username,  String displayName,  String avatarUrl)?  typingStart,TResult? Function( String userId,  String username)?  typingStop,TResult? Function( String conversationId,  String readerId,  String? messageId,  int count)?  read,TResult? Function( String conversationId,  String messageId,  Map<String, int> reactions)?  react,TResult? Function( String signalType,  Map<String, dynamic> data,  String callType)?  callSignal,}) {final _that = this;
switch (_that) {
case ChatEventMessage() when message != null:
return message(_that.data);case ChatEventTypingStart() when typingStart != null:
return typingStart(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case ChatEventTypingStop() when typingStop != null:
return typingStop(_that.userId,_that.username);case ChatEventRead() when read != null:
return read(_that.conversationId,_that.readerId,_that.messageId,_that.count);case ChatEventReact() when react != null:
return react(_that.conversationId,_that.messageId,_that.reactions);case ChatEventCallSignal() when callSignal != null:
return callSignal(_that.signalType,_that.data,_that.callType);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class ChatEventMessage implements ChatEvent {
  const ChatEventMessage({required final  Map<String, dynamic> data, final  String? $type}): _data = data,$type = $type ?? 'message';
  factory ChatEventMessage.fromJson(Map<String, dynamic> json) => _$ChatEventMessageFromJson(json);

 final  Map<String, dynamic> _data;
 Map<String, dynamic> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}


@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatEventMessageCopyWith<ChatEventMessage> get copyWith => _$ChatEventMessageCopyWithImpl<ChatEventMessage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatEventMessageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEventMessage&&const DeepCollectionEquality().equals(other._data, _data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_data));

@override
String toString() {
  return 'ChatEvent.message(data: $data)';
}


}

/// @nodoc
abstract mixin class $ChatEventMessageCopyWith<$Res> implements $ChatEventCopyWith<$Res> {
  factory $ChatEventMessageCopyWith(ChatEventMessage value, $Res Function(ChatEventMessage) _then) = _$ChatEventMessageCopyWithImpl;
@useResult
$Res call({
 Map<String, dynamic> data
});




}
/// @nodoc
class _$ChatEventMessageCopyWithImpl<$Res>
    implements $ChatEventMessageCopyWith<$Res> {
  _$ChatEventMessageCopyWithImpl(this._self, this._then);

  final ChatEventMessage _self;
  final $Res Function(ChatEventMessage) _then;

/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? data = null,}) {
  return _then(ChatEventMessage(
data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}


}

/// @nodoc
@JsonSerializable()

class ChatEventTypingStart implements ChatEvent {
  const ChatEventTypingStart({required this.userId, required this.username, required this.displayName, required this.avatarUrl, final  String? $type}): $type = $type ?? 'typingStart';
  factory ChatEventTypingStart.fromJson(Map<String, dynamic> json) => _$ChatEventTypingStartFromJson(json);

 final  String userId;
 final  String username;
 final  String displayName;
 final  String avatarUrl;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatEventTypingStartCopyWith<ChatEventTypingStart> get copyWith => _$ChatEventTypingStartCopyWithImpl<ChatEventTypingStart>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatEventTypingStartToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEventTypingStart&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl);

@override
String toString() {
  return 'ChatEvent.typingStart(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class $ChatEventTypingStartCopyWith<$Res> implements $ChatEventCopyWith<$Res> {
  factory $ChatEventTypingStartCopyWith(ChatEventTypingStart value, $Res Function(ChatEventTypingStart) _then) = _$ChatEventTypingStartCopyWithImpl;
@useResult
$Res call({
 String userId, String username, String displayName, String avatarUrl
});




}
/// @nodoc
class _$ChatEventTypingStartCopyWithImpl<$Res>
    implements $ChatEventTypingStartCopyWith<$Res> {
  _$ChatEventTypingStartCopyWithImpl(this._self, this._then);

  final ChatEventTypingStart _self;
  final $Res Function(ChatEventTypingStart) _then;

/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,}) {
  return _then(ChatEventTypingStart(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
@JsonSerializable()

class ChatEventTypingStop implements ChatEvent {
  const ChatEventTypingStop({required this.userId, required this.username, final  String? $type}): $type = $type ?? 'typingStop';
  factory ChatEventTypingStop.fromJson(Map<String, dynamic> json) => _$ChatEventTypingStopFromJson(json);

 final  String userId;
 final  String username;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatEventTypingStopCopyWith<ChatEventTypingStop> get copyWith => _$ChatEventTypingStopCopyWithImpl<ChatEventTypingStop>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatEventTypingStopToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEventTypingStop&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username);

@override
String toString() {
  return 'ChatEvent.typingStop(userId: $userId, username: $username)';
}


}

/// @nodoc
abstract mixin class $ChatEventTypingStopCopyWith<$Res> implements $ChatEventCopyWith<$Res> {
  factory $ChatEventTypingStopCopyWith(ChatEventTypingStop value, $Res Function(ChatEventTypingStop) _then) = _$ChatEventTypingStopCopyWithImpl;
@useResult
$Res call({
 String userId, String username
});




}
/// @nodoc
class _$ChatEventTypingStopCopyWithImpl<$Res>
    implements $ChatEventTypingStopCopyWith<$Res> {
  _$ChatEventTypingStopCopyWithImpl(this._self, this._then);

  final ChatEventTypingStop _self;
  final $Res Function(ChatEventTypingStop) _then;

/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,}) {
  return _then(ChatEventTypingStop(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc
@JsonSerializable()

class ChatEventRead implements ChatEvent {
  const ChatEventRead({required this.conversationId, required this.readerId, this.messageId, this.count = 0, final  String? $type}): $type = $type ?? 'read';
  factory ChatEventRead.fromJson(Map<String, dynamic> json) => _$ChatEventReadFromJson(json);

 final  String conversationId;
 final  String readerId;
 final  String? messageId;
@JsonKey() final  int count;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatEventReadCopyWith<ChatEventRead> get copyWith => _$ChatEventReadCopyWithImpl<ChatEventRead>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatEventReadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEventRead&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.readerId, readerId) || other.readerId == readerId)&&(identical(other.messageId, messageId) || other.messageId == messageId)&&(identical(other.count, count) || other.count == count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId,readerId,messageId,count);

@override
String toString() {
  return 'ChatEvent.read(conversationId: $conversationId, readerId: $readerId, messageId: $messageId, count: $count)';
}


}

/// @nodoc
abstract mixin class $ChatEventReadCopyWith<$Res> implements $ChatEventCopyWith<$Res> {
  factory $ChatEventReadCopyWith(ChatEventRead value, $Res Function(ChatEventRead) _then) = _$ChatEventReadCopyWithImpl;
@useResult
$Res call({
 String conversationId, String readerId, String? messageId, int count
});




}
/// @nodoc
class _$ChatEventReadCopyWithImpl<$Res>
    implements $ChatEventReadCopyWith<$Res> {
  _$ChatEventReadCopyWithImpl(this._self, this._then);

  final ChatEventRead _self;
  final $Res Function(ChatEventRead) _then;

/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? conversationId = null,Object? readerId = null,Object? messageId = freezed,Object? count = null,}) {
  return _then(ChatEventRead(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,readerId: null == readerId ? _self.readerId : readerId // ignore: cast_nullable_to_non_nullable
as String,messageId: freezed == messageId ? _self.messageId : messageId // ignore: cast_nullable_to_non_nullable
as String?,count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
@JsonSerializable()

class ChatEventReact implements ChatEvent {
  const ChatEventReact({required this.conversationId, required this.messageId, final  Map<String, int> reactions = const <String, int>{}, final  String? $type}): _reactions = reactions,$type = $type ?? 'react';
  factory ChatEventReact.fromJson(Map<String, dynamic> json) => _$ChatEventReactFromJson(json);

 final  String conversationId;
 final  String messageId;
 final  Map<String, int> _reactions;
@JsonKey() Map<String, int> get reactions {
  if (_reactions is EqualUnmodifiableMapView) return _reactions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactions);
}


@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatEventReactCopyWith<ChatEventReact> get copyWith => _$ChatEventReactCopyWithImpl<ChatEventReact>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatEventReactToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEventReact&&(identical(other.conversationId, conversationId) || other.conversationId == conversationId)&&(identical(other.messageId, messageId) || other.messageId == messageId)&&const DeepCollectionEquality().equals(other._reactions, _reactions));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,conversationId,messageId,const DeepCollectionEquality().hash(_reactions));

@override
String toString() {
  return 'ChatEvent.react(conversationId: $conversationId, messageId: $messageId, reactions: $reactions)';
}


}

/// @nodoc
abstract mixin class $ChatEventReactCopyWith<$Res> implements $ChatEventCopyWith<$Res> {
  factory $ChatEventReactCopyWith(ChatEventReact value, $Res Function(ChatEventReact) _then) = _$ChatEventReactCopyWithImpl;
@useResult
$Res call({
 String conversationId, String messageId, Map<String, int> reactions
});




}
/// @nodoc
class _$ChatEventReactCopyWithImpl<$Res>
    implements $ChatEventReactCopyWith<$Res> {
  _$ChatEventReactCopyWithImpl(this._self, this._then);

  final ChatEventReact _self;
  final $Res Function(ChatEventReact) _then;

/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? conversationId = null,Object? messageId = null,Object? reactions = null,}) {
  return _then(ChatEventReact(
conversationId: null == conversationId ? _self.conversationId : conversationId // ignore: cast_nullable_to_non_nullable
as String,messageId: null == messageId ? _self.messageId : messageId // ignore: cast_nullable_to_non_nullable
as String,reactions: null == reactions ? _self._reactions : reactions // ignore: cast_nullable_to_non_nullable
as Map<String, int>,
  ));
}


}

/// @nodoc
@JsonSerializable()

class ChatEventCallSignal implements ChatEvent {
  const ChatEventCallSignal({required this.signalType, required final  Map<String, dynamic> data, this.callType = 'audio', final  String? $type}): _data = data,$type = $type ?? 'callSignal';
  factory ChatEventCallSignal.fromJson(Map<String, dynamic> json) => _$ChatEventCallSignalFromJson(json);

 final  String signalType;
 final  Map<String, dynamic> _data;
 Map<String, dynamic> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}

@JsonKey() final  String callType;

@JsonKey(name: 'runtimeType')
final String $type;


/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChatEventCallSignalCopyWith<ChatEventCallSignal> get copyWith => _$ChatEventCallSignalCopyWithImpl<ChatEventCallSignal>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChatEventCallSignalToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChatEventCallSignal&&(identical(other.signalType, signalType) || other.signalType == signalType)&&const DeepCollectionEquality().equals(other._data, _data)&&(identical(other.callType, callType) || other.callType == callType));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,signalType,const DeepCollectionEquality().hash(_data),callType);

@override
String toString() {
  return 'ChatEvent.callSignal(signalType: $signalType, data: $data, callType: $callType)';
}


}

/// @nodoc
abstract mixin class $ChatEventCallSignalCopyWith<$Res> implements $ChatEventCopyWith<$Res> {
  factory $ChatEventCallSignalCopyWith(ChatEventCallSignal value, $Res Function(ChatEventCallSignal) _then) = _$ChatEventCallSignalCopyWithImpl;
@useResult
$Res call({
 String signalType, Map<String, dynamic> data, String callType
});




}
/// @nodoc
class _$ChatEventCallSignalCopyWithImpl<$Res>
    implements $ChatEventCallSignalCopyWith<$Res> {
  _$ChatEventCallSignalCopyWithImpl(this._self, this._then);

  final ChatEventCallSignal _self;
  final $Res Function(ChatEventCallSignal) _then;

/// Create a copy of ChatEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? signalType = null,Object? data = null,Object? callType = null,}) {
  return _then(ChatEventCallSignal(
signalType: null == signalType ? _self.signalType : signalType // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,callType: null == callType ? _self.callType : callType // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$CommunityEvent {

 String get id;@JsonKey(name: 'community_id') String? get communityId;@JsonKey(name: 'community_name') String get communityName; String get title; String get description;@JsonKey(name: 'gym_id') String? get gymId;@JsonKey(name: 'event_type') String get eventType; String get location;@JsonKey(name: 'online_url') String get onlineUrl;@JsonKey(name: 'start_datetime') String get startDatetime;@JsonKey(name: 'end_datetime') String get endDatetime;@JsonKey(name: 'cover_image_url') String get coverImageUrl;@JsonKey(name: 'is_free') bool get isFree; int get capacity;@JsonKey(name: 'spots_remaining') int? get spotsRemaining;@JsonKey(name: 'is_published') bool get isPublished;@JsonKey(name: 'is_cancelled') bool get isCancelled;
/// Create a copy of CommunityEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityEventCopyWith<CommunityEvent> get copyWith => _$CommunityEventCopyWithImpl<CommunityEvent>(this as CommunityEvent, _$identity);

  /// Serializes this CommunityEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.communityName, communityName) || other.communityName == communityName)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.eventType, eventType) || other.eventType == eventType)&&(identical(other.location, location) || other.location == location)&&(identical(other.onlineUrl, onlineUrl) || other.onlineUrl == onlineUrl)&&(identical(other.startDatetime, startDatetime) || other.startDatetime == startDatetime)&&(identical(other.endDatetime, endDatetime) || other.endDatetime == endDatetime)&&(identical(other.coverImageUrl, coverImageUrl) || other.coverImageUrl == coverImageUrl)&&(identical(other.isFree, isFree) || other.isFree == isFree)&&(identical(other.capacity, capacity) || other.capacity == capacity)&&(identical(other.spotsRemaining, spotsRemaining) || other.spotsRemaining == spotsRemaining)&&(identical(other.isPublished, isPublished) || other.isPublished == isPublished)&&(identical(other.isCancelled, isCancelled) || other.isCancelled == isCancelled));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,communityId,communityName,title,description,gymId,eventType,location,onlineUrl,startDatetime,endDatetime,coverImageUrl,isFree,capacity,spotsRemaining,isPublished,isCancelled);

@override
String toString() {
  return 'CommunityEvent(id: $id, communityId: $communityId, communityName: $communityName, title: $title, description: $description, gymId: $gymId, eventType: $eventType, location: $location, onlineUrl: $onlineUrl, startDatetime: $startDatetime, endDatetime: $endDatetime, coverImageUrl: $coverImageUrl, isFree: $isFree, capacity: $capacity, spotsRemaining: $spotsRemaining, isPublished: $isPublished, isCancelled: $isCancelled)';
}


}

/// @nodoc
abstract mixin class $CommunityEventCopyWith<$Res>  {
  factory $CommunityEventCopyWith(CommunityEvent value, $Res Function(CommunityEvent) _then) = _$CommunityEventCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'community_id') String? communityId,@JsonKey(name: 'community_name') String communityName, String title, String description,@JsonKey(name: 'gym_id') String? gymId,@JsonKey(name: 'event_type') String eventType, String location,@JsonKey(name: 'online_url') String onlineUrl,@JsonKey(name: 'start_datetime') String startDatetime,@JsonKey(name: 'end_datetime') String endDatetime,@JsonKey(name: 'cover_image_url') String coverImageUrl,@JsonKey(name: 'is_free') bool isFree, int capacity,@JsonKey(name: 'spots_remaining') int? spotsRemaining,@JsonKey(name: 'is_published') bool isPublished,@JsonKey(name: 'is_cancelled') bool isCancelled
});




}
/// @nodoc
class _$CommunityEventCopyWithImpl<$Res>
    implements $CommunityEventCopyWith<$Res> {
  _$CommunityEventCopyWithImpl(this._self, this._then);

  final CommunityEvent _self;
  final $Res Function(CommunityEvent) _then;

/// Create a copy of CommunityEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? communityId = freezed,Object? communityName = null,Object? title = null,Object? description = null,Object? gymId = freezed,Object? eventType = null,Object? location = null,Object? onlineUrl = null,Object? startDatetime = null,Object? endDatetime = null,Object? coverImageUrl = null,Object? isFree = null,Object? capacity = null,Object? spotsRemaining = freezed,Object? isPublished = null,Object? isCancelled = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,communityId: freezed == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String?,communityName: null == communityName ? _self.communityName : communityName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,eventType: null == eventType ? _self.eventType : eventType // ignore: cast_nullable_to_non_nullable
as String,location: null == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String,onlineUrl: null == onlineUrl ? _self.onlineUrl : onlineUrl // ignore: cast_nullable_to_non_nullable
as String,startDatetime: null == startDatetime ? _self.startDatetime : startDatetime // ignore: cast_nullable_to_non_nullable
as String,endDatetime: null == endDatetime ? _self.endDatetime : endDatetime // ignore: cast_nullable_to_non_nullable
as String,coverImageUrl: null == coverImageUrl ? _self.coverImageUrl : coverImageUrl // ignore: cast_nullable_to_non_nullable
as String,isFree: null == isFree ? _self.isFree : isFree // ignore: cast_nullable_to_non_nullable
as bool,capacity: null == capacity ? _self.capacity : capacity // ignore: cast_nullable_to_non_nullable
as int,spotsRemaining: freezed == spotsRemaining ? _self.spotsRemaining : spotsRemaining // ignore: cast_nullable_to_non_nullable
as int?,isPublished: null == isPublished ? _self.isPublished : isPublished // ignore: cast_nullable_to_non_nullable
as bool,isCancelled: null == isCancelled ? _self.isCancelled : isCancelled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityEvent].
extension CommunityEventPatterns on CommunityEvent {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityEvent() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityEvent value)  $default,){
final _that = this;
switch (_that) {
case _CommunityEvent():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityEvent value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityEvent() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName,  String title,  String description, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'event_type')  String eventType,  String location, @JsonKey(name: 'online_url')  String onlineUrl, @JsonKey(name: 'start_datetime')  String startDatetime, @JsonKey(name: 'end_datetime')  String endDatetime, @JsonKey(name: 'cover_image_url')  String coverImageUrl, @JsonKey(name: 'is_free')  bool isFree,  int capacity, @JsonKey(name: 'spots_remaining')  int? spotsRemaining, @JsonKey(name: 'is_published')  bool isPublished, @JsonKey(name: 'is_cancelled')  bool isCancelled)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityEvent() when $default != null:
return $default(_that.id,_that.communityId,_that.communityName,_that.title,_that.description,_that.gymId,_that.eventType,_that.location,_that.onlineUrl,_that.startDatetime,_that.endDatetime,_that.coverImageUrl,_that.isFree,_that.capacity,_that.spotsRemaining,_that.isPublished,_that.isCancelled);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName,  String title,  String description, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'event_type')  String eventType,  String location, @JsonKey(name: 'online_url')  String onlineUrl, @JsonKey(name: 'start_datetime')  String startDatetime, @JsonKey(name: 'end_datetime')  String endDatetime, @JsonKey(name: 'cover_image_url')  String coverImageUrl, @JsonKey(name: 'is_free')  bool isFree,  int capacity, @JsonKey(name: 'spots_remaining')  int? spotsRemaining, @JsonKey(name: 'is_published')  bool isPublished, @JsonKey(name: 'is_cancelled')  bool isCancelled)  $default,) {final _that = this;
switch (_that) {
case _CommunityEvent():
return $default(_that.id,_that.communityId,_that.communityName,_that.title,_that.description,_that.gymId,_that.eventType,_that.location,_that.onlineUrl,_that.startDatetime,_that.endDatetime,_that.coverImageUrl,_that.isFree,_that.capacity,_that.spotsRemaining,_that.isPublished,_that.isCancelled);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName,  String title,  String description, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'event_type')  String eventType,  String location, @JsonKey(name: 'online_url')  String onlineUrl, @JsonKey(name: 'start_datetime')  String startDatetime, @JsonKey(name: 'end_datetime')  String endDatetime, @JsonKey(name: 'cover_image_url')  String coverImageUrl, @JsonKey(name: 'is_free')  bool isFree,  int capacity, @JsonKey(name: 'spots_remaining')  int? spotsRemaining, @JsonKey(name: 'is_published')  bool isPublished, @JsonKey(name: 'is_cancelled')  bool isCancelled)?  $default,) {final _that = this;
switch (_that) {
case _CommunityEvent() when $default != null:
return $default(_that.id,_that.communityId,_that.communityName,_that.title,_that.description,_that.gymId,_that.eventType,_that.location,_that.onlineUrl,_that.startDatetime,_that.endDatetime,_that.coverImageUrl,_that.isFree,_that.capacity,_that.spotsRemaining,_that.isPublished,_that.isCancelled);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityEvent implements CommunityEvent {
  const _CommunityEvent({required this.id, @JsonKey(name: 'community_id') this.communityId, @JsonKey(name: 'community_name') this.communityName = '', required this.title, this.description = '', @JsonKey(name: 'gym_id') this.gymId, @JsonKey(name: 'event_type') this.eventType = 'in_person', this.location = '', @JsonKey(name: 'online_url') this.onlineUrl = '', @JsonKey(name: 'start_datetime') required this.startDatetime, @JsonKey(name: 'end_datetime') required this.endDatetime, @JsonKey(name: 'cover_image_url') this.coverImageUrl = '', @JsonKey(name: 'is_free') this.isFree = true, this.capacity = 0, @JsonKey(name: 'spots_remaining') this.spotsRemaining, @JsonKey(name: 'is_published') this.isPublished = true, @JsonKey(name: 'is_cancelled') this.isCancelled = false});
  factory _CommunityEvent.fromJson(Map<String, dynamic> json) => _$CommunityEventFromJson(json);

@override final  String id;
@override@JsonKey(name: 'community_id') final  String? communityId;
@override@JsonKey(name: 'community_name') final  String communityName;
@override final  String title;
@override@JsonKey() final  String description;
@override@JsonKey(name: 'gym_id') final  String? gymId;
@override@JsonKey(name: 'event_type') final  String eventType;
@override@JsonKey() final  String location;
@override@JsonKey(name: 'online_url') final  String onlineUrl;
@override@JsonKey(name: 'start_datetime') final  String startDatetime;
@override@JsonKey(name: 'end_datetime') final  String endDatetime;
@override@JsonKey(name: 'cover_image_url') final  String coverImageUrl;
@override@JsonKey(name: 'is_free') final  bool isFree;
@override@JsonKey() final  int capacity;
@override@JsonKey(name: 'spots_remaining') final  int? spotsRemaining;
@override@JsonKey(name: 'is_published') final  bool isPublished;
@override@JsonKey(name: 'is_cancelled') final  bool isCancelled;

/// Create a copy of CommunityEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityEventCopyWith<_CommunityEvent> get copyWith => __$CommunityEventCopyWithImpl<_CommunityEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityEventToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.communityName, communityName) || other.communityName == communityName)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.eventType, eventType) || other.eventType == eventType)&&(identical(other.location, location) || other.location == location)&&(identical(other.onlineUrl, onlineUrl) || other.onlineUrl == onlineUrl)&&(identical(other.startDatetime, startDatetime) || other.startDatetime == startDatetime)&&(identical(other.endDatetime, endDatetime) || other.endDatetime == endDatetime)&&(identical(other.coverImageUrl, coverImageUrl) || other.coverImageUrl == coverImageUrl)&&(identical(other.isFree, isFree) || other.isFree == isFree)&&(identical(other.capacity, capacity) || other.capacity == capacity)&&(identical(other.spotsRemaining, spotsRemaining) || other.spotsRemaining == spotsRemaining)&&(identical(other.isPublished, isPublished) || other.isPublished == isPublished)&&(identical(other.isCancelled, isCancelled) || other.isCancelled == isCancelled));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,communityId,communityName,title,description,gymId,eventType,location,onlineUrl,startDatetime,endDatetime,coverImageUrl,isFree,capacity,spotsRemaining,isPublished,isCancelled);

@override
String toString() {
  return 'CommunityEvent(id: $id, communityId: $communityId, communityName: $communityName, title: $title, description: $description, gymId: $gymId, eventType: $eventType, location: $location, onlineUrl: $onlineUrl, startDatetime: $startDatetime, endDatetime: $endDatetime, coverImageUrl: $coverImageUrl, isFree: $isFree, capacity: $capacity, spotsRemaining: $spotsRemaining, isPublished: $isPublished, isCancelled: $isCancelled)';
}


}

/// @nodoc
abstract mixin class _$CommunityEventCopyWith<$Res> implements $CommunityEventCopyWith<$Res> {
  factory _$CommunityEventCopyWith(_CommunityEvent value, $Res Function(_CommunityEvent) _then) = __$CommunityEventCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'community_id') String? communityId,@JsonKey(name: 'community_name') String communityName, String title, String description,@JsonKey(name: 'gym_id') String? gymId,@JsonKey(name: 'event_type') String eventType, String location,@JsonKey(name: 'online_url') String onlineUrl,@JsonKey(name: 'start_datetime') String startDatetime,@JsonKey(name: 'end_datetime') String endDatetime,@JsonKey(name: 'cover_image_url') String coverImageUrl,@JsonKey(name: 'is_free') bool isFree, int capacity,@JsonKey(name: 'spots_remaining') int? spotsRemaining,@JsonKey(name: 'is_published') bool isPublished,@JsonKey(name: 'is_cancelled') bool isCancelled
});




}
/// @nodoc
class __$CommunityEventCopyWithImpl<$Res>
    implements _$CommunityEventCopyWith<$Res> {
  __$CommunityEventCopyWithImpl(this._self, this._then);

  final _CommunityEvent _self;
  final $Res Function(_CommunityEvent) _then;

/// Create a copy of CommunityEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? communityId = freezed,Object? communityName = null,Object? title = null,Object? description = null,Object? gymId = freezed,Object? eventType = null,Object? location = null,Object? onlineUrl = null,Object? startDatetime = null,Object? endDatetime = null,Object? coverImageUrl = null,Object? isFree = null,Object? capacity = null,Object? spotsRemaining = freezed,Object? isPublished = null,Object? isCancelled = null,}) {
  return _then(_CommunityEvent(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,communityId: freezed == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String?,communityName: null == communityName ? _self.communityName : communityName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,eventType: null == eventType ? _self.eventType : eventType // ignore: cast_nullable_to_non_nullable
as String,location: null == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String,onlineUrl: null == onlineUrl ? _self.onlineUrl : onlineUrl // ignore: cast_nullable_to_non_nullable
as String,startDatetime: null == startDatetime ? _self.startDatetime : startDatetime // ignore: cast_nullable_to_non_nullable
as String,endDatetime: null == endDatetime ? _self.endDatetime : endDatetime // ignore: cast_nullable_to_non_nullable
as String,coverImageUrl: null == coverImageUrl ? _self.coverImageUrl : coverImageUrl // ignore: cast_nullable_to_non_nullable
as String,isFree: null == isFree ? _self.isFree : isFree // ignore: cast_nullable_to_non_nullable
as bool,capacity: null == capacity ? _self.capacity : capacity // ignore: cast_nullable_to_non_nullable
as int,spotsRemaining: freezed == spotsRemaining ? _self.spotsRemaining : spotsRemaining // ignore: cast_nullable_to_non_nullable
as int?,isPublished: null == isPublished ? _self.isPublished : isPublished // ignore: cast_nullable_to_non_nullable
as bool,isCancelled: null == isCancelled ? _self.isCancelled : isCancelled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$CommunityLive {

 String get id;@JsonKey(name: 'community_id') String? get communityId;@JsonKey(name: 'community_name') String get communityName; String get title;@JsonKey(name: 'live_type') String get liveType; String get category; String get access; String get status;@JsonKey(name: 'scheduled_for') String? get scheduledFor;
/// Create a copy of CommunityLive
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityLiveCopyWith<CommunityLive> get copyWith => _$CommunityLiveCopyWithImpl<CommunityLive>(this as CommunityLive, _$identity);

  /// Serializes this CommunityLive to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunityLive&&(identical(other.id, id) || other.id == id)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.communityName, communityName) || other.communityName == communityName)&&(identical(other.title, title) || other.title == title)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.category, category) || other.category == category)&&(identical(other.access, access) || other.access == access)&&(identical(other.status, status) || other.status == status)&&(identical(other.scheduledFor, scheduledFor) || other.scheduledFor == scheduledFor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,communityId,communityName,title,liveType,category,access,status,scheduledFor);

@override
String toString() {
  return 'CommunityLive(id: $id, communityId: $communityId, communityName: $communityName, title: $title, liveType: $liveType, category: $category, access: $access, status: $status, scheduledFor: $scheduledFor)';
}


}

/// @nodoc
abstract mixin class $CommunityLiveCopyWith<$Res>  {
  factory $CommunityLiveCopyWith(CommunityLive value, $Res Function(CommunityLive) _then) = _$CommunityLiveCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'community_id') String? communityId,@JsonKey(name: 'community_name') String communityName, String title,@JsonKey(name: 'live_type') String liveType, String category, String access, String status,@JsonKey(name: 'scheduled_for') String? scheduledFor
});




}
/// @nodoc
class _$CommunityLiveCopyWithImpl<$Res>
    implements $CommunityLiveCopyWith<$Res> {
  _$CommunityLiveCopyWithImpl(this._self, this._then);

  final CommunityLive _self;
  final $Res Function(CommunityLive) _then;

/// Create a copy of CommunityLive
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? communityId = freezed,Object? communityName = null,Object? title = null,Object? liveType = null,Object? category = null,Object? access = null,Object? status = null,Object? scheduledFor = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,communityId: freezed == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String?,communityName: null == communityName ? _self.communityName : communityName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,access: null == access ? _self.access : access // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,scheduledFor: freezed == scheduledFor ? _self.scheduledFor : scheduledFor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunityLive].
extension CommunityLivePatterns on CommunityLive {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunityLive value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunityLive() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunityLive value)  $default,){
final _that = this;
switch (_that) {
case _CommunityLive():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunityLive value)?  $default,){
final _that = this;
switch (_that) {
case _CommunityLive() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName,  String title, @JsonKey(name: 'live_type')  String liveType,  String category,  String access,  String status, @JsonKey(name: 'scheduled_for')  String? scheduledFor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunityLive() when $default != null:
return $default(_that.id,_that.communityId,_that.communityName,_that.title,_that.liveType,_that.category,_that.access,_that.status,_that.scheduledFor);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName,  String title, @JsonKey(name: 'live_type')  String liveType,  String category,  String access,  String status, @JsonKey(name: 'scheduled_for')  String? scheduledFor)  $default,) {final _that = this;
switch (_that) {
case _CommunityLive():
return $default(_that.id,_that.communityId,_that.communityName,_that.title,_that.liveType,_that.category,_that.access,_that.status,_that.scheduledFor);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName,  String title, @JsonKey(name: 'live_type')  String liveType,  String category,  String access,  String status, @JsonKey(name: 'scheduled_for')  String? scheduledFor)?  $default,) {final _that = this;
switch (_that) {
case _CommunityLive() when $default != null:
return $default(_that.id,_that.communityId,_that.communityName,_that.title,_that.liveType,_that.category,_that.access,_that.status,_that.scheduledFor);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunityLive implements CommunityLive {
  const _CommunityLive({required this.id, @JsonKey(name: 'community_id') this.communityId, @JsonKey(name: 'community_name') this.communityName = '', required this.title, @JsonKey(name: 'live_type') this.liveType = 'buddy_circle', this.category = '', this.access = 'public', this.status = 'scheduled', @JsonKey(name: 'scheduled_for') this.scheduledFor});
  factory _CommunityLive.fromJson(Map<String, dynamic> json) => _$CommunityLiveFromJson(json);

@override final  String id;
@override@JsonKey(name: 'community_id') final  String? communityId;
@override@JsonKey(name: 'community_name') final  String communityName;
@override final  String title;
@override@JsonKey(name: 'live_type') final  String liveType;
@override@JsonKey() final  String category;
@override@JsonKey() final  String access;
@override@JsonKey() final  String status;
@override@JsonKey(name: 'scheduled_for') final  String? scheduledFor;

/// Create a copy of CommunityLive
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityLiveCopyWith<_CommunityLive> get copyWith => __$CommunityLiveCopyWithImpl<_CommunityLive>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityLiveToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunityLive&&(identical(other.id, id) || other.id == id)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.communityName, communityName) || other.communityName == communityName)&&(identical(other.title, title) || other.title == title)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.category, category) || other.category == category)&&(identical(other.access, access) || other.access == access)&&(identical(other.status, status) || other.status == status)&&(identical(other.scheduledFor, scheduledFor) || other.scheduledFor == scheduledFor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,communityId,communityName,title,liveType,category,access,status,scheduledFor);

@override
String toString() {
  return 'CommunityLive(id: $id, communityId: $communityId, communityName: $communityName, title: $title, liveType: $liveType, category: $category, access: $access, status: $status, scheduledFor: $scheduledFor)';
}


}

/// @nodoc
abstract mixin class _$CommunityLiveCopyWith<$Res> implements $CommunityLiveCopyWith<$Res> {
  factory _$CommunityLiveCopyWith(_CommunityLive value, $Res Function(_CommunityLive) _then) = __$CommunityLiveCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'community_id') String? communityId,@JsonKey(name: 'community_name') String communityName, String title,@JsonKey(name: 'live_type') String liveType, String category, String access, String status,@JsonKey(name: 'scheduled_for') String? scheduledFor
});




}
/// @nodoc
class __$CommunityLiveCopyWithImpl<$Res>
    implements _$CommunityLiveCopyWith<$Res> {
  __$CommunityLiveCopyWithImpl(this._self, this._then);

  final _CommunityLive _self;
  final $Res Function(_CommunityLive) _then;

/// Create a copy of CommunityLive
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? communityId = freezed,Object? communityName = null,Object? title = null,Object? liveType = null,Object? category = null,Object? access = null,Object? status = null,Object? scheduledFor = freezed,}) {
  return _then(_CommunityLive(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,communityId: freezed == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String?,communityName: null == communityName ? _self.communityName : communityName // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,access: null == access ? _self.access : access // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,scheduledFor: freezed == scheduledFor ? _self.scheduledFor : scheduledFor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$CommunitySchedule {

 String get id;@JsonKey(name: 'community_id') String? get communityId;@JsonKey(name: 'community_name') String get communityName;@JsonKey(name: 'gym_id') String? get gymId; String get title; String get content;@JsonKey(name: 'activity_type') String get activityType;@JsonKey(name: 'custom_activity_type') String get customActivityType;@JsonKey(name: 'location_mode') String get locationMode;@JsonKey(name: 'start_time') String? get startTime;@JsonKey(name: 'end_time') String? get endTime; String get recurrence;@JsonKey(name: 'recurrence_days') List<int> get recurrenceDays;@JsonKey(name: 'max_slots') int get maxSlots;@JsonKey(name: 'enrollment_count') int get enrollmentCount;
/// Create a copy of CommunitySchedule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommunityScheduleCopyWith<CommunitySchedule> get copyWith => _$CommunityScheduleCopyWithImpl<CommunitySchedule>(this as CommunitySchedule, _$identity);

  /// Serializes this CommunitySchedule to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommunitySchedule&&(identical(other.id, id) || other.id == id)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.communityName, communityName) || other.communityName == communityName)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.title, title) || other.title == title)&&(identical(other.content, content) || other.content == content)&&(identical(other.activityType, activityType) || other.activityType == activityType)&&(identical(other.customActivityType, customActivityType) || other.customActivityType == customActivityType)&&(identical(other.locationMode, locationMode) || other.locationMode == locationMode)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.endTime, endTime) || other.endTime == endTime)&&(identical(other.recurrence, recurrence) || other.recurrence == recurrence)&&const DeepCollectionEquality().equals(other.recurrenceDays, recurrenceDays)&&(identical(other.maxSlots, maxSlots) || other.maxSlots == maxSlots)&&(identical(other.enrollmentCount, enrollmentCount) || other.enrollmentCount == enrollmentCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,communityId,communityName,gymId,title,content,activityType,customActivityType,locationMode,startTime,endTime,recurrence,const DeepCollectionEquality().hash(recurrenceDays),maxSlots,enrollmentCount);

@override
String toString() {
  return 'CommunitySchedule(id: $id, communityId: $communityId, communityName: $communityName, gymId: $gymId, title: $title, content: $content, activityType: $activityType, customActivityType: $customActivityType, locationMode: $locationMode, startTime: $startTime, endTime: $endTime, recurrence: $recurrence, recurrenceDays: $recurrenceDays, maxSlots: $maxSlots, enrollmentCount: $enrollmentCount)';
}


}

/// @nodoc
abstract mixin class $CommunityScheduleCopyWith<$Res>  {
  factory $CommunityScheduleCopyWith(CommunitySchedule value, $Res Function(CommunitySchedule) _then) = _$CommunityScheduleCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'community_id') String? communityId,@JsonKey(name: 'community_name') String communityName,@JsonKey(name: 'gym_id') String? gymId, String title, String content,@JsonKey(name: 'activity_type') String activityType,@JsonKey(name: 'custom_activity_type') String customActivityType,@JsonKey(name: 'location_mode') String locationMode,@JsonKey(name: 'start_time') String? startTime,@JsonKey(name: 'end_time') String? endTime, String recurrence,@JsonKey(name: 'recurrence_days') List<int> recurrenceDays,@JsonKey(name: 'max_slots') int maxSlots,@JsonKey(name: 'enrollment_count') int enrollmentCount
});




}
/// @nodoc
class _$CommunityScheduleCopyWithImpl<$Res>
    implements $CommunityScheduleCopyWith<$Res> {
  _$CommunityScheduleCopyWithImpl(this._self, this._then);

  final CommunitySchedule _self;
  final $Res Function(CommunitySchedule) _then;

/// Create a copy of CommunitySchedule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? communityId = freezed,Object? communityName = null,Object? gymId = freezed,Object? title = null,Object? content = null,Object? activityType = null,Object? customActivityType = null,Object? locationMode = null,Object? startTime = freezed,Object? endTime = freezed,Object? recurrence = null,Object? recurrenceDays = null,Object? maxSlots = null,Object? enrollmentCount = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,communityId: freezed == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String?,communityName: null == communityName ? _self.communityName : communityName // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,activityType: null == activityType ? _self.activityType : activityType // ignore: cast_nullable_to_non_nullable
as String,customActivityType: null == customActivityType ? _self.customActivityType : customActivityType // ignore: cast_nullable_to_non_nullable
as String,locationMode: null == locationMode ? _self.locationMode : locationMode // ignore: cast_nullable_to_non_nullable
as String,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,endTime: freezed == endTime ? _self.endTime : endTime // ignore: cast_nullable_to_non_nullable
as String?,recurrence: null == recurrence ? _self.recurrence : recurrence // ignore: cast_nullable_to_non_nullable
as String,recurrenceDays: null == recurrenceDays ? _self.recurrenceDays : recurrenceDays // ignore: cast_nullable_to_non_nullable
as List<int>,maxSlots: null == maxSlots ? _self.maxSlots : maxSlots // ignore: cast_nullable_to_non_nullable
as int,enrollmentCount: null == enrollmentCount ? _self.enrollmentCount : enrollmentCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [CommunitySchedule].
extension CommunitySchedulePatterns on CommunitySchedule {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommunitySchedule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommunitySchedule() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommunitySchedule value)  $default,){
final _that = this;
switch (_that) {
case _CommunitySchedule():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommunitySchedule value)?  $default,){
final _that = this;
switch (_that) {
case _CommunitySchedule() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName, @JsonKey(name: 'gym_id')  String? gymId,  String title,  String content, @JsonKey(name: 'activity_type')  String activityType, @JsonKey(name: 'custom_activity_type')  String customActivityType, @JsonKey(name: 'location_mode')  String locationMode, @JsonKey(name: 'start_time')  String? startTime, @JsonKey(name: 'end_time')  String? endTime,  String recurrence, @JsonKey(name: 'recurrence_days')  List<int> recurrenceDays, @JsonKey(name: 'max_slots')  int maxSlots, @JsonKey(name: 'enrollment_count')  int enrollmentCount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommunitySchedule() when $default != null:
return $default(_that.id,_that.communityId,_that.communityName,_that.gymId,_that.title,_that.content,_that.activityType,_that.customActivityType,_that.locationMode,_that.startTime,_that.endTime,_that.recurrence,_that.recurrenceDays,_that.maxSlots,_that.enrollmentCount);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName, @JsonKey(name: 'gym_id')  String? gymId,  String title,  String content, @JsonKey(name: 'activity_type')  String activityType, @JsonKey(name: 'custom_activity_type')  String customActivityType, @JsonKey(name: 'location_mode')  String locationMode, @JsonKey(name: 'start_time')  String? startTime, @JsonKey(name: 'end_time')  String? endTime,  String recurrence, @JsonKey(name: 'recurrence_days')  List<int> recurrenceDays, @JsonKey(name: 'max_slots')  int maxSlots, @JsonKey(name: 'enrollment_count')  int enrollmentCount)  $default,) {final _that = this;
switch (_that) {
case _CommunitySchedule():
return $default(_that.id,_that.communityId,_that.communityName,_that.gymId,_that.title,_that.content,_that.activityType,_that.customActivityType,_that.locationMode,_that.startTime,_that.endTime,_that.recurrence,_that.recurrenceDays,_that.maxSlots,_that.enrollmentCount);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'community_id')  String? communityId, @JsonKey(name: 'community_name')  String communityName, @JsonKey(name: 'gym_id')  String? gymId,  String title,  String content, @JsonKey(name: 'activity_type')  String activityType, @JsonKey(name: 'custom_activity_type')  String customActivityType, @JsonKey(name: 'location_mode')  String locationMode, @JsonKey(name: 'start_time')  String? startTime, @JsonKey(name: 'end_time')  String? endTime,  String recurrence, @JsonKey(name: 'recurrence_days')  List<int> recurrenceDays, @JsonKey(name: 'max_slots')  int maxSlots, @JsonKey(name: 'enrollment_count')  int enrollmentCount)?  $default,) {final _that = this;
switch (_that) {
case _CommunitySchedule() when $default != null:
return $default(_that.id,_that.communityId,_that.communityName,_that.gymId,_that.title,_that.content,_that.activityType,_that.customActivityType,_that.locationMode,_that.startTime,_that.endTime,_that.recurrence,_that.recurrenceDays,_that.maxSlots,_that.enrollmentCount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommunitySchedule implements CommunitySchedule {
  const _CommunitySchedule({required this.id, @JsonKey(name: 'community_id') this.communityId, @JsonKey(name: 'community_name') this.communityName = '', @JsonKey(name: 'gym_id') this.gymId, this.title = '', this.content = '', @JsonKey(name: 'activity_type') this.activityType = 'other', @JsonKey(name: 'custom_activity_type') this.customActivityType = '', @JsonKey(name: 'location_mode') this.locationMode = 'in_house', @JsonKey(name: 'start_time') this.startTime, @JsonKey(name: 'end_time') this.endTime, this.recurrence = 'none', @JsonKey(name: 'recurrence_days') final  List<int> recurrenceDays = const <int>[], @JsonKey(name: 'max_slots') this.maxSlots = 0, @JsonKey(name: 'enrollment_count') this.enrollmentCount = 0}): _recurrenceDays = recurrenceDays;
  factory _CommunitySchedule.fromJson(Map<String, dynamic> json) => _$CommunityScheduleFromJson(json);

@override final  String id;
@override@JsonKey(name: 'community_id') final  String? communityId;
@override@JsonKey(name: 'community_name') final  String communityName;
@override@JsonKey(name: 'gym_id') final  String? gymId;
@override@JsonKey() final  String title;
@override@JsonKey() final  String content;
@override@JsonKey(name: 'activity_type') final  String activityType;
@override@JsonKey(name: 'custom_activity_type') final  String customActivityType;
@override@JsonKey(name: 'location_mode') final  String locationMode;
@override@JsonKey(name: 'start_time') final  String? startTime;
@override@JsonKey(name: 'end_time') final  String? endTime;
@override@JsonKey() final  String recurrence;
 final  List<int> _recurrenceDays;
@override@JsonKey(name: 'recurrence_days') List<int> get recurrenceDays {
  if (_recurrenceDays is EqualUnmodifiableListView) return _recurrenceDays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recurrenceDays);
}

@override@JsonKey(name: 'max_slots') final  int maxSlots;
@override@JsonKey(name: 'enrollment_count') final  int enrollmentCount;

/// Create a copy of CommunitySchedule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommunityScheduleCopyWith<_CommunitySchedule> get copyWith => __$CommunityScheduleCopyWithImpl<_CommunitySchedule>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommunityScheduleToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommunitySchedule&&(identical(other.id, id) || other.id == id)&&(identical(other.communityId, communityId) || other.communityId == communityId)&&(identical(other.communityName, communityName) || other.communityName == communityName)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.title, title) || other.title == title)&&(identical(other.content, content) || other.content == content)&&(identical(other.activityType, activityType) || other.activityType == activityType)&&(identical(other.customActivityType, customActivityType) || other.customActivityType == customActivityType)&&(identical(other.locationMode, locationMode) || other.locationMode == locationMode)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.endTime, endTime) || other.endTime == endTime)&&(identical(other.recurrence, recurrence) || other.recurrence == recurrence)&&const DeepCollectionEquality().equals(other._recurrenceDays, _recurrenceDays)&&(identical(other.maxSlots, maxSlots) || other.maxSlots == maxSlots)&&(identical(other.enrollmentCount, enrollmentCount) || other.enrollmentCount == enrollmentCount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,communityId,communityName,gymId,title,content,activityType,customActivityType,locationMode,startTime,endTime,recurrence,const DeepCollectionEquality().hash(_recurrenceDays),maxSlots,enrollmentCount);

@override
String toString() {
  return 'CommunitySchedule(id: $id, communityId: $communityId, communityName: $communityName, gymId: $gymId, title: $title, content: $content, activityType: $activityType, customActivityType: $customActivityType, locationMode: $locationMode, startTime: $startTime, endTime: $endTime, recurrence: $recurrence, recurrenceDays: $recurrenceDays, maxSlots: $maxSlots, enrollmentCount: $enrollmentCount)';
}


}

/// @nodoc
abstract mixin class _$CommunityScheduleCopyWith<$Res> implements $CommunityScheduleCopyWith<$Res> {
  factory _$CommunityScheduleCopyWith(_CommunitySchedule value, $Res Function(_CommunitySchedule) _then) = __$CommunityScheduleCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'community_id') String? communityId,@JsonKey(name: 'community_name') String communityName,@JsonKey(name: 'gym_id') String? gymId, String title, String content,@JsonKey(name: 'activity_type') String activityType,@JsonKey(name: 'custom_activity_type') String customActivityType,@JsonKey(name: 'location_mode') String locationMode,@JsonKey(name: 'start_time') String? startTime,@JsonKey(name: 'end_time') String? endTime, String recurrence,@JsonKey(name: 'recurrence_days') List<int> recurrenceDays,@JsonKey(name: 'max_slots') int maxSlots,@JsonKey(name: 'enrollment_count') int enrollmentCount
});




}
/// @nodoc
class __$CommunityScheduleCopyWithImpl<$Res>
    implements _$CommunityScheduleCopyWith<$Res> {
  __$CommunityScheduleCopyWithImpl(this._self, this._then);

  final _CommunitySchedule _self;
  final $Res Function(_CommunitySchedule) _then;

/// Create a copy of CommunitySchedule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? communityId = freezed,Object? communityName = null,Object? gymId = freezed,Object? title = null,Object? content = null,Object? activityType = null,Object? customActivityType = null,Object? locationMode = null,Object? startTime = freezed,Object? endTime = freezed,Object? recurrence = null,Object? recurrenceDays = null,Object? maxSlots = null,Object? enrollmentCount = null,}) {
  return _then(_CommunitySchedule(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,communityId: freezed == communityId ? _self.communityId : communityId // ignore: cast_nullable_to_non_nullable
as String?,communityName: null == communityName ? _self.communityName : communityName // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,activityType: null == activityType ? _self.activityType : activityType // ignore: cast_nullable_to_non_nullable
as String,customActivityType: null == customActivityType ? _self.customActivityType : customActivityType // ignore: cast_nullable_to_non_nullable
as String,locationMode: null == locationMode ? _self.locationMode : locationMode // ignore: cast_nullable_to_non_nullable
as String,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,endTime: freezed == endTime ? _self.endTime : endTime // ignore: cast_nullable_to_non_nullable
as String?,recurrence: null == recurrence ? _self.recurrence : recurrence // ignore: cast_nullable_to_non_nullable
as String,recurrenceDays: null == recurrenceDays ? _self._recurrenceDays : recurrenceDays // ignore: cast_nullable_to_non_nullable
as List<int>,maxSlots: null == maxSlots ? _self.maxSlots : maxSlots // ignore: cast_nullable_to_non_nullable
as int,enrollmentCount: null == enrollmentCount ? _self.enrollmentCount : enrollmentCount // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

// dart format on
