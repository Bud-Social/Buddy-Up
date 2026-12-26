// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'live.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$AgoraCredentials {

@JsonKey(name: 'app_id') String get appId; String get channel; String? get token;
/// Create a copy of AgoraCredentials
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AgoraCredentialsCopyWith<AgoraCredentials> get copyWith => _$AgoraCredentialsCopyWithImpl<AgoraCredentials>(this as AgoraCredentials, _$identity);

  /// Serializes this AgoraCredentials to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AgoraCredentials&&(identical(other.appId, appId) || other.appId == appId)&&(identical(other.channel, channel) || other.channel == channel)&&(identical(other.token, token) || other.token == token));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,appId,channel,token);

@override
String toString() {
  return 'AgoraCredentials(appId: $appId, channel: $channel, token: $token)';
}


}

/// @nodoc
abstract mixin class $AgoraCredentialsCopyWith<$Res>  {
  factory $AgoraCredentialsCopyWith(AgoraCredentials value, $Res Function(AgoraCredentials) _then) = _$AgoraCredentialsCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'app_id') String appId, String channel, String? token
});




}
/// @nodoc
class _$AgoraCredentialsCopyWithImpl<$Res>
    implements $AgoraCredentialsCopyWith<$Res> {
  _$AgoraCredentialsCopyWithImpl(this._self, this._then);

  final AgoraCredentials _self;
  final $Res Function(AgoraCredentials) _then;

/// Create a copy of AgoraCredentials
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? appId = null,Object? channel = null,Object? token = freezed,}) {
  return _then(_self.copyWith(
appId: null == appId ? _self.appId : appId // ignore: cast_nullable_to_non_nullable
as String,channel: null == channel ? _self.channel : channel // ignore: cast_nullable_to_non_nullable
as String,token: freezed == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [AgoraCredentials].
extension AgoraCredentialsPatterns on AgoraCredentials {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AgoraCredentials value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AgoraCredentials() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AgoraCredentials value)  $default,){
final _that = this;
switch (_that) {
case _AgoraCredentials():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AgoraCredentials value)?  $default,){
final _that = this;
switch (_that) {
case _AgoraCredentials() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'app_id')  String appId,  String channel,  String? token)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AgoraCredentials() when $default != null:
return $default(_that.appId,_that.channel,_that.token);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'app_id')  String appId,  String channel,  String? token)  $default,) {final _that = this;
switch (_that) {
case _AgoraCredentials():
return $default(_that.appId,_that.channel,_that.token);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'app_id')  String appId,  String channel,  String? token)?  $default,) {final _that = this;
switch (_that) {
case _AgoraCredentials() when $default != null:
return $default(_that.appId,_that.channel,_that.token);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AgoraCredentials implements AgoraCredentials {
  const _AgoraCredentials({@JsonKey(name: 'app_id') required this.appId, required this.channel, this.token});
  factory _AgoraCredentials.fromJson(Map<String, dynamic> json) => _$AgoraCredentialsFromJson(json);

@override@JsonKey(name: 'app_id') final  String appId;
@override final  String channel;
@override final  String? token;

/// Create a copy of AgoraCredentials
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AgoraCredentialsCopyWith<_AgoraCredentials> get copyWith => __$AgoraCredentialsCopyWithImpl<_AgoraCredentials>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AgoraCredentialsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AgoraCredentials&&(identical(other.appId, appId) || other.appId == appId)&&(identical(other.channel, channel) || other.channel == channel)&&(identical(other.token, token) || other.token == token));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,appId,channel,token);

@override
String toString() {
  return 'AgoraCredentials(appId: $appId, channel: $channel, token: $token)';
}


}

/// @nodoc
abstract mixin class _$AgoraCredentialsCopyWith<$Res> implements $AgoraCredentialsCopyWith<$Res> {
  factory _$AgoraCredentialsCopyWith(_AgoraCredentials value, $Res Function(_AgoraCredentials) _then) = __$AgoraCredentialsCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'app_id') String appId, String channel, String? token
});




}
/// @nodoc
class __$AgoraCredentialsCopyWithImpl<$Res>
    implements _$AgoraCredentialsCopyWith<$Res> {
  __$AgoraCredentialsCopyWithImpl(this._self, this._then);

  final _AgoraCredentials _self;
  final $Res Function(_AgoraCredentials) _then;

/// Create a copy of AgoraCredentials
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? appId = null,Object? channel = null,Object? token = freezed,}) {
  return _then(_AgoraCredentials(
appId: null == appId ? _self.appId : appId // ignore: cast_nullable_to_non_nullable
as String,channel: null == channel ? _self.channel : channel // ignore: cast_nullable_to_non_nullable
as String,token: freezed == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$LiveKitCredentials {

 String get url; String get room; String get token;@JsonKey(name: 'can_publish') bool get canPublish;
/// Create a copy of LiveKitCredentials
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveKitCredentialsCopyWith<LiveKitCredentials> get copyWith => _$LiveKitCredentialsCopyWithImpl<LiveKitCredentials>(this as LiveKitCredentials, _$identity);

  /// Serializes this LiveKitCredentials to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveKitCredentials&&(identical(other.url, url) || other.url == url)&&(identical(other.room, room) || other.room == room)&&(identical(other.token, token) || other.token == token)&&(identical(other.canPublish, canPublish) || other.canPublish == canPublish));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,room,token,canPublish);

@override
String toString() {
  return 'LiveKitCredentials(url: $url, room: $room, token: $token, canPublish: $canPublish)';
}


}

/// @nodoc
abstract mixin class $LiveKitCredentialsCopyWith<$Res>  {
  factory $LiveKitCredentialsCopyWith(LiveKitCredentials value, $Res Function(LiveKitCredentials) _then) = _$LiveKitCredentialsCopyWithImpl;
@useResult
$Res call({
 String url, String room, String token,@JsonKey(name: 'can_publish') bool canPublish
});




}
/// @nodoc
class _$LiveKitCredentialsCopyWithImpl<$Res>
    implements $LiveKitCredentialsCopyWith<$Res> {
  _$LiveKitCredentialsCopyWithImpl(this._self, this._then);

  final LiveKitCredentials _self;
  final $Res Function(LiveKitCredentials) _then;

/// Create a copy of LiveKitCredentials
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? url = null,Object? room = null,Object? token = null,Object? canPublish = null,}) {
  return _then(_self.copyWith(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,room: null == room ? _self.room : room // ignore: cast_nullable_to_non_nullable
as String,token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String,canPublish: null == canPublish ? _self.canPublish : canPublish // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [LiveKitCredentials].
extension LiveKitCredentialsPatterns on LiveKitCredentials {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LiveKitCredentials value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LiveKitCredentials() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LiveKitCredentials value)  $default,){
final _that = this;
switch (_that) {
case _LiveKitCredentials():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LiveKitCredentials value)?  $default,){
final _that = this;
switch (_that) {
case _LiveKitCredentials() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String url,  String room,  String token, @JsonKey(name: 'can_publish')  bool canPublish)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LiveKitCredentials() when $default != null:
return $default(_that.url,_that.room,_that.token,_that.canPublish);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String url,  String room,  String token, @JsonKey(name: 'can_publish')  bool canPublish)  $default,) {final _that = this;
switch (_that) {
case _LiveKitCredentials():
return $default(_that.url,_that.room,_that.token,_that.canPublish);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String url,  String room,  String token, @JsonKey(name: 'can_publish')  bool canPublish)?  $default,) {final _that = this;
switch (_that) {
case _LiveKitCredentials() when $default != null:
return $default(_that.url,_that.room,_that.token,_that.canPublish);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LiveKitCredentials implements LiveKitCredentials {
  const _LiveKitCredentials({required this.url, required this.room, required this.token, @JsonKey(name: 'can_publish') this.canPublish = false});
  factory _LiveKitCredentials.fromJson(Map<String, dynamic> json) => _$LiveKitCredentialsFromJson(json);

@override final  String url;
@override final  String room;
@override final  String token;
@override@JsonKey(name: 'can_publish') final  bool canPublish;

/// Create a copy of LiveKitCredentials
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LiveKitCredentialsCopyWith<_LiveKitCredentials> get copyWith => __$LiveKitCredentialsCopyWithImpl<_LiveKitCredentials>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LiveKitCredentialsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LiveKitCredentials&&(identical(other.url, url) || other.url == url)&&(identical(other.room, room) || other.room == room)&&(identical(other.token, token) || other.token == token)&&(identical(other.canPublish, canPublish) || other.canPublish == canPublish));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,room,token,canPublish);

@override
String toString() {
  return 'LiveKitCredentials(url: $url, room: $room, token: $token, canPublish: $canPublish)';
}


}

/// @nodoc
abstract mixin class _$LiveKitCredentialsCopyWith<$Res> implements $LiveKitCredentialsCopyWith<$Res> {
  factory _$LiveKitCredentialsCopyWith(_LiveKitCredentials value, $Res Function(_LiveKitCredentials) _then) = __$LiveKitCredentialsCopyWithImpl;
@override @useResult
$Res call({
 String url, String room, String token,@JsonKey(name: 'can_publish') bool canPublish
});




}
/// @nodoc
class __$LiveKitCredentialsCopyWithImpl<$Res>
    implements _$LiveKitCredentialsCopyWith<$Res> {
  __$LiveKitCredentialsCopyWithImpl(this._self, this._then);

  final _LiveKitCredentials _self;
  final $Res Function(_LiveKitCredentials) _then;

/// Create a copy of LiveKitCredentials
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? url = null,Object? room = null,Object? token = null,Object? canPublish = null,}) {
  return _then(_LiveKitCredentials(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,room: null == room ? _self.room : room // ignore: cast_nullable_to_non_nullable
as String,token: null == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String,canPublish: null == canPublish ? _self.canPublish : canPublish // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$LiveCredentials {

 AgoraCredentials get agora; LiveKitCredentials get livekit;
/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<LiveCredentials> get copyWith => _$LiveCredentialsCopyWithImpl<LiveCredentials>(this as LiveCredentials, _$identity);

  /// Serializes this LiveCredentials to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveCredentials&&(identical(other.agora, agora) || other.agora == agora)&&(identical(other.livekit, livekit) || other.livekit == livekit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,agora,livekit);

@override
String toString() {
  return 'LiveCredentials(agora: $agora, livekit: $livekit)';
}


}

/// @nodoc
abstract mixin class $LiveCredentialsCopyWith<$Res>  {
  factory $LiveCredentialsCopyWith(LiveCredentials value, $Res Function(LiveCredentials) _then) = _$LiveCredentialsCopyWithImpl;
@useResult
$Res call({
 AgoraCredentials agora, LiveKitCredentials livekit
});


$AgoraCredentialsCopyWith<$Res> get agora;$LiveKitCredentialsCopyWith<$Res> get livekit;

}
/// @nodoc
class _$LiveCredentialsCopyWithImpl<$Res>
    implements $LiveCredentialsCopyWith<$Res> {
  _$LiveCredentialsCopyWithImpl(this._self, this._then);

  final LiveCredentials _self;
  final $Res Function(LiveCredentials) _then;

/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? agora = null,Object? livekit = null,}) {
  return _then(_self.copyWith(
agora: null == agora ? _self.agora : agora // ignore: cast_nullable_to_non_nullable
as AgoraCredentials,livekit: null == livekit ? _self.livekit : livekit // ignore: cast_nullable_to_non_nullable
as LiveKitCredentials,
  ));
}
/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AgoraCredentialsCopyWith<$Res> get agora {
  
  return $AgoraCredentialsCopyWith<$Res>(_self.agora, (value) {
    return _then(_self.copyWith(agora: value));
  });
}/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveKitCredentialsCopyWith<$Res> get livekit {
  
  return $LiveKitCredentialsCopyWith<$Res>(_self.livekit, (value) {
    return _then(_self.copyWith(livekit: value));
  });
}
}


/// Adds pattern-matching-related methods to [LiveCredentials].
extension LiveCredentialsPatterns on LiveCredentials {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LiveCredentials value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LiveCredentials() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LiveCredentials value)  $default,){
final _that = this;
switch (_that) {
case _LiveCredentials():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LiveCredentials value)?  $default,){
final _that = this;
switch (_that) {
case _LiveCredentials() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( AgoraCredentials agora,  LiveKitCredentials livekit)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LiveCredentials() when $default != null:
return $default(_that.agora,_that.livekit);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( AgoraCredentials agora,  LiveKitCredentials livekit)  $default,) {final _that = this;
switch (_that) {
case _LiveCredentials():
return $default(_that.agora,_that.livekit);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( AgoraCredentials agora,  LiveKitCredentials livekit)?  $default,) {final _that = this;
switch (_that) {
case _LiveCredentials() when $default != null:
return $default(_that.agora,_that.livekit);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LiveCredentials implements LiveCredentials {
  const _LiveCredentials({required this.agora, required this.livekit});
  factory _LiveCredentials.fromJson(Map<String, dynamic> json) => _$LiveCredentialsFromJson(json);

@override final  AgoraCredentials agora;
@override final  LiveKitCredentials livekit;

/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LiveCredentialsCopyWith<_LiveCredentials> get copyWith => __$LiveCredentialsCopyWithImpl<_LiveCredentials>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LiveCredentialsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LiveCredentials&&(identical(other.agora, agora) || other.agora == agora)&&(identical(other.livekit, livekit) || other.livekit == livekit));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,agora,livekit);

@override
String toString() {
  return 'LiveCredentials(agora: $agora, livekit: $livekit)';
}


}

/// @nodoc
abstract mixin class _$LiveCredentialsCopyWith<$Res> implements $LiveCredentialsCopyWith<$Res> {
  factory _$LiveCredentialsCopyWith(_LiveCredentials value, $Res Function(_LiveCredentials) _then) = __$LiveCredentialsCopyWithImpl;
@override @useResult
$Res call({
 AgoraCredentials agora, LiveKitCredentials livekit
});


@override $AgoraCredentialsCopyWith<$Res> get agora;@override $LiveKitCredentialsCopyWith<$Res> get livekit;

}
/// @nodoc
class __$LiveCredentialsCopyWithImpl<$Res>
    implements _$LiveCredentialsCopyWith<$Res> {
  __$LiveCredentialsCopyWithImpl(this._self, this._then);

  final _LiveCredentials _self;
  final $Res Function(_LiveCredentials) _then;

/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? agora = null,Object? livekit = null,}) {
  return _then(_LiveCredentials(
agora: null == agora ? _self.agora : agora // ignore: cast_nullable_to_non_nullable
as AgoraCredentials,livekit: null == livekit ? _self.livekit : livekit // ignore: cast_nullable_to_non_nullable
as LiveKitCredentials,
  ));
}

/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AgoraCredentialsCopyWith<$Res> get agora {
  
  return $AgoraCredentialsCopyWith<$Res>(_self.agora, (value) {
    return _then(_self.copyWith(agora: value));
  });
}/// Create a copy of LiveCredentials
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveKitCredentialsCopyWith<$Res> get livekit {
  
  return $LiveKitCredentialsCopyWith<$Res>(_self.livekit, (value) {
    return _then(_self.copyWith(livekit: value));
  });
}
}


/// @nodoc
mixin _$BuddyLiveHost {

@JsonKey(name: 'user_id') String get userId; String get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;
/// Create a copy of BuddyLiveHost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BuddyLiveHostCopyWith<BuddyLiveHost> get copyWith => _$BuddyLiveHostCopyWithImpl<BuddyLiveHost>(this as BuddyLiveHost, _$identity);

  /// Serializes this BuddyLiveHost to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BuddyLiveHost&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl);

@override
String toString() {
  return 'BuddyLiveHost(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class $BuddyLiveHostCopyWith<$Res>  {
  factory $BuddyLiveHostCopyWith(BuddyLiveHost value, $Res Function(BuddyLiveHost) _then) = _$BuddyLiveHostCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl
});




}
/// @nodoc
class _$BuddyLiveHostCopyWithImpl<$Res>
    implements $BuddyLiveHostCopyWith<$Res> {
  _$BuddyLiveHostCopyWithImpl(this._self, this._then);

  final BuddyLiveHost _self;
  final $Res Function(BuddyLiveHost) _then;

/// Create a copy of BuddyLiveHost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BuddyLiveHost].
extension BuddyLiveHostPatterns on BuddyLiveHost {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BuddyLiveHost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BuddyLiveHost() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BuddyLiveHost value)  $default,){
final _that = this;
switch (_that) {
case _BuddyLiveHost():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BuddyLiveHost value)?  $default,){
final _that = this;
switch (_that) {
case _BuddyLiveHost() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BuddyLiveHost() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl)  $default,) {final _that = this;
switch (_that) {
case _BuddyLiveHost():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl)?  $default,) {final _that = this;
switch (_that) {
case _BuddyLiveHost() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BuddyLiveHost implements BuddyLiveHost {
  const _BuddyLiveHost({@JsonKey(name: 'user_id') this.userId = '', this.username = '', @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = ''});
  factory _BuddyLiveHost.fromJson(Map<String, dynamic> json) => _$BuddyLiveHostFromJson(json);

@override@JsonKey(name: 'user_id') final  String userId;
@override@JsonKey() final  String username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;

/// Create a copy of BuddyLiveHost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BuddyLiveHostCopyWith<_BuddyLiveHost> get copyWith => __$BuddyLiveHostCopyWithImpl<_BuddyLiveHost>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BuddyLiveHostToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BuddyLiveHost&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl);

@override
String toString() {
  return 'BuddyLiveHost(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class _$BuddyLiveHostCopyWith<$Res> implements $BuddyLiveHostCopyWith<$Res> {
  factory _$BuddyLiveHostCopyWith(_BuddyLiveHost value, $Res Function(_BuddyLiveHost) _then) = __$BuddyLiveHostCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl
});




}
/// @nodoc
class __$BuddyLiveHostCopyWithImpl<$Res>
    implements _$BuddyLiveHostCopyWith<$Res> {
  __$BuddyLiveHostCopyWithImpl(this._self, this._then);

  final _BuddyLiveHost _self;
  final $Res Function(_BuddyLiveHost) _then;

/// Create a copy of BuddyLiveHost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,}) {
  return _then(_BuddyLiveHost(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LiveCategory {

 String get value; String get label; String get icon; String get color;
/// Create a copy of LiveCategory
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveCategoryCopyWith<LiveCategory> get copyWith => _$LiveCategoryCopyWithImpl<LiveCategory>(this as LiveCategory, _$identity);

  /// Serializes this LiveCategory to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveCategory&&(identical(other.value, value) || other.value == value)&&(identical(other.label, label) || other.label == label)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.color, color) || other.color == color));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,value,label,icon,color);

@override
String toString() {
  return 'LiveCategory(value: $value, label: $label, icon: $icon, color: $color)';
}


}

/// @nodoc
abstract mixin class $LiveCategoryCopyWith<$Res>  {
  factory $LiveCategoryCopyWith(LiveCategory value, $Res Function(LiveCategory) _then) = _$LiveCategoryCopyWithImpl;
@useResult
$Res call({
 String value, String label, String icon, String color
});




}
/// @nodoc
class _$LiveCategoryCopyWithImpl<$Res>
    implements $LiveCategoryCopyWith<$Res> {
  _$LiveCategoryCopyWithImpl(this._self, this._then);

  final LiveCategory _self;
  final $Res Function(LiveCategory) _then;

/// Create a copy of LiveCategory
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? value = null,Object? label = null,Object? icon = null,Object? color = null,}) {
  return _then(_self.copyWith(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,icon: null == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String,color: null == color ? _self.color : color // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LiveCategory].
extension LiveCategoryPatterns on LiveCategory {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LiveCategory value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LiveCategory() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LiveCategory value)  $default,){
final _that = this;
switch (_that) {
case _LiveCategory():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LiveCategory value)?  $default,){
final _that = this;
switch (_that) {
case _LiveCategory() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String value,  String label,  String icon,  String color)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LiveCategory() when $default != null:
return $default(_that.value,_that.label,_that.icon,_that.color);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String value,  String label,  String icon,  String color)  $default,) {final _that = this;
switch (_that) {
case _LiveCategory():
return $default(_that.value,_that.label,_that.icon,_that.color);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String value,  String label,  String icon,  String color)?  $default,) {final _that = this;
switch (_that) {
case _LiveCategory() when $default != null:
return $default(_that.value,_that.label,_that.icon,_that.color);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LiveCategory implements LiveCategory {
  const _LiveCategory({this.value = '', this.label = '', this.icon = '', this.color = ''});
  factory _LiveCategory.fromJson(Map<String, dynamic> json) => _$LiveCategoryFromJson(json);

@override@JsonKey() final  String value;
@override@JsonKey() final  String label;
@override@JsonKey() final  String icon;
@override@JsonKey() final  String color;

/// Create a copy of LiveCategory
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LiveCategoryCopyWith<_LiveCategory> get copyWith => __$LiveCategoryCopyWithImpl<_LiveCategory>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LiveCategoryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LiveCategory&&(identical(other.value, value) || other.value == value)&&(identical(other.label, label) || other.label == label)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.color, color) || other.color == color));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,value,label,icon,color);

@override
String toString() {
  return 'LiveCategory(value: $value, label: $label, icon: $icon, color: $color)';
}


}

/// @nodoc
abstract mixin class _$LiveCategoryCopyWith<$Res> implements $LiveCategoryCopyWith<$Res> {
  factory _$LiveCategoryCopyWith(_LiveCategory value, $Res Function(_LiveCategory) _then) = __$LiveCategoryCopyWithImpl;
@override @useResult
$Res call({
 String value, String label, String icon, String color
});




}
/// @nodoc
class __$LiveCategoryCopyWithImpl<$Res>
    implements _$LiveCategoryCopyWith<$Res> {
  __$LiveCategoryCopyWithImpl(this._self, this._then);

  final _LiveCategory _self;
  final $Res Function(_LiveCategory) _then;

/// Create a copy of LiveCategory
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? value = null,Object? label = null,Object? icon = null,Object? color = null,}) {
  return _then(_LiveCategory(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,icon: null == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String,color: null == color ? _self.color : color // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$BuddyLive {

 String get id; BuddyLiveHost get host; String get title;@JsonKey(name: 'audience_note') String get audienceNote;@JsonKey(name: 'live_type') String get liveType;@JsonKey(name: 'media_mode') String get mediaMode; String get category;@JsonKey(name: 'content_rating') String get contentRating; String get access; String get status;@JsonKey(name: 'started_at') String? get startedAt;@JsonKey(name: 'ended_at') String? get endedAt;@JsonKey(name: 'viewer_peak') int get viewerPeak;@JsonKey(name: 'viewer_count') int get viewerCount;@JsonKey(name: 'replay_url') String get replayUrl;@JsonKey(name: 'replay_saved') bool get replaySaved;@JsonKey(name: 'mux_playback_id') String? get muxPlaybackId;@JsonKey(name: 'scheduled_for') String? get scheduledFor;@JsonKey(name: 'is_recurring') bool get isRecurring;@JsonKey(name: 'equipment_list') List<String> get equipmentList;@JsonKey(name: 'has_rsvped') bool get hasRsvped;@JsonKey(name: 'rsvp_count') int get rsvpCount;@JsonKey(name: 'rsvp_reminder_minutes') int? get rsvpReminderMinutes;@JsonKey(name: 'artifact_fee') Map<String, dynamic>? get artifactFee;@JsonKey(name: 'recording_consent') String? get recordingConsent;@JsonKey(name: 'recording_status') String get recordingStatus;@JsonKey(name: 'mux_status') String get muxStatus;@JsonKey(name: 'watermarked_replay_url') String get watermarkedReplayUrl;@JsonKey(name: 'watermark_status') String get watermarkStatus;@JsonKey(name: 'gym_id') String? get gymId;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of BuddyLive
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BuddyLiveCopyWith<BuddyLive> get copyWith => _$BuddyLiveCopyWithImpl<BuddyLive>(this as BuddyLive, _$identity);

  /// Serializes this BuddyLive to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BuddyLive&&(identical(other.id, id) || other.id == id)&&(identical(other.host, host) || other.host == host)&&(identical(other.title, title) || other.title == title)&&(identical(other.audienceNote, audienceNote) || other.audienceNote == audienceNote)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.mediaMode, mediaMode) || other.mediaMode == mediaMode)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.access, access) || other.access == access)&&(identical(other.status, status) || other.status == status)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt)&&(identical(other.viewerPeak, viewerPeak) || other.viewerPeak == viewerPeak)&&(identical(other.viewerCount, viewerCount) || other.viewerCount == viewerCount)&&(identical(other.replayUrl, replayUrl) || other.replayUrl == replayUrl)&&(identical(other.replaySaved, replaySaved) || other.replaySaved == replaySaved)&&(identical(other.muxPlaybackId, muxPlaybackId) || other.muxPlaybackId == muxPlaybackId)&&(identical(other.scheduledFor, scheduledFor) || other.scheduledFor == scheduledFor)&&(identical(other.isRecurring, isRecurring) || other.isRecurring == isRecurring)&&const DeepCollectionEquality().equals(other.equipmentList, equipmentList)&&(identical(other.hasRsvped, hasRsvped) || other.hasRsvped == hasRsvped)&&(identical(other.rsvpCount, rsvpCount) || other.rsvpCount == rsvpCount)&&(identical(other.rsvpReminderMinutes, rsvpReminderMinutes) || other.rsvpReminderMinutes == rsvpReminderMinutes)&&const DeepCollectionEquality().equals(other.artifactFee, artifactFee)&&(identical(other.recordingConsent, recordingConsent) || other.recordingConsent == recordingConsent)&&(identical(other.recordingStatus, recordingStatus) || other.recordingStatus == recordingStatus)&&(identical(other.muxStatus, muxStatus) || other.muxStatus == muxStatus)&&(identical(other.watermarkedReplayUrl, watermarkedReplayUrl) || other.watermarkedReplayUrl == watermarkedReplayUrl)&&(identical(other.watermarkStatus, watermarkStatus) || other.watermarkStatus == watermarkStatus)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,host,title,audienceNote,liveType,mediaMode,category,contentRating,access,status,startedAt,endedAt,viewerPeak,viewerCount,replayUrl,replaySaved,muxPlaybackId,scheduledFor,isRecurring,const DeepCollectionEquality().hash(equipmentList),hasRsvped,rsvpCount,rsvpReminderMinutes,const DeepCollectionEquality().hash(artifactFee),recordingConsent,recordingStatus,muxStatus,watermarkedReplayUrl,watermarkStatus,gymId,createdAt]);

@override
String toString() {
  return 'BuddyLive(id: $id, host: $host, title: $title, audienceNote: $audienceNote, liveType: $liveType, mediaMode: $mediaMode, category: $category, contentRating: $contentRating, access: $access, status: $status, startedAt: $startedAt, endedAt: $endedAt, viewerPeak: $viewerPeak, viewerCount: $viewerCount, replayUrl: $replayUrl, replaySaved: $replaySaved, muxPlaybackId: $muxPlaybackId, scheduledFor: $scheduledFor, isRecurring: $isRecurring, equipmentList: $equipmentList, hasRsvped: $hasRsvped, rsvpCount: $rsvpCount, rsvpReminderMinutes: $rsvpReminderMinutes, artifactFee: $artifactFee, recordingConsent: $recordingConsent, recordingStatus: $recordingStatus, muxStatus: $muxStatus, watermarkedReplayUrl: $watermarkedReplayUrl, watermarkStatus: $watermarkStatus, gymId: $gymId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $BuddyLiveCopyWith<$Res>  {
  factory $BuddyLiveCopyWith(BuddyLive value, $Res Function(BuddyLive) _then) = _$BuddyLiveCopyWithImpl;
@useResult
$Res call({
 String id, BuddyLiveHost host, String title,@JsonKey(name: 'audience_note') String audienceNote,@JsonKey(name: 'live_type') String liveType,@JsonKey(name: 'media_mode') String mediaMode, String category,@JsonKey(name: 'content_rating') String contentRating, String access, String status,@JsonKey(name: 'started_at') String? startedAt,@JsonKey(name: 'ended_at') String? endedAt,@JsonKey(name: 'viewer_peak') int viewerPeak,@JsonKey(name: 'viewer_count') int viewerCount,@JsonKey(name: 'replay_url') String replayUrl,@JsonKey(name: 'replay_saved') bool replaySaved,@JsonKey(name: 'mux_playback_id') String? muxPlaybackId,@JsonKey(name: 'scheduled_for') String? scheduledFor,@JsonKey(name: 'is_recurring') bool isRecurring,@JsonKey(name: 'equipment_list') List<String> equipmentList,@JsonKey(name: 'has_rsvped') bool hasRsvped,@JsonKey(name: 'rsvp_count') int rsvpCount,@JsonKey(name: 'rsvp_reminder_minutes') int? rsvpReminderMinutes,@JsonKey(name: 'artifact_fee') Map<String, dynamic>? artifactFee,@JsonKey(name: 'recording_consent') String? recordingConsent,@JsonKey(name: 'recording_status') String recordingStatus,@JsonKey(name: 'mux_status') String muxStatus,@JsonKey(name: 'watermarked_replay_url') String watermarkedReplayUrl,@JsonKey(name: 'watermark_status') String watermarkStatus,@JsonKey(name: 'gym_id') String? gymId,@JsonKey(name: 'created_at') String createdAt
});


$BuddyLiveHostCopyWith<$Res> get host;

}
/// @nodoc
class _$BuddyLiveCopyWithImpl<$Res>
    implements $BuddyLiveCopyWith<$Res> {
  _$BuddyLiveCopyWithImpl(this._self, this._then);

  final BuddyLive _self;
  final $Res Function(BuddyLive) _then;

/// Create a copy of BuddyLive
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? host = null,Object? title = null,Object? audienceNote = null,Object? liveType = null,Object? mediaMode = null,Object? category = null,Object? contentRating = null,Object? access = null,Object? status = null,Object? startedAt = freezed,Object? endedAt = freezed,Object? viewerPeak = null,Object? viewerCount = null,Object? replayUrl = null,Object? replaySaved = null,Object? muxPlaybackId = freezed,Object? scheduledFor = freezed,Object? isRecurring = null,Object? equipmentList = null,Object? hasRsvped = null,Object? rsvpCount = null,Object? rsvpReminderMinutes = freezed,Object? artifactFee = freezed,Object? recordingConsent = freezed,Object? recordingStatus = null,Object? muxStatus = null,Object? watermarkedReplayUrl = null,Object? watermarkStatus = null,Object? gymId = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as BuddyLiveHost,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,audienceNote: null == audienceNote ? _self.audienceNote : audienceNote // ignore: cast_nullable_to_non_nullable
as String,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,mediaMode: null == mediaMode ? _self.mediaMode : mediaMode // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,access: null == access ? _self.access : access // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as String?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as String?,viewerPeak: null == viewerPeak ? _self.viewerPeak : viewerPeak // ignore: cast_nullable_to_non_nullable
as int,viewerCount: null == viewerCount ? _self.viewerCount : viewerCount // ignore: cast_nullable_to_non_nullable
as int,replayUrl: null == replayUrl ? _self.replayUrl : replayUrl // ignore: cast_nullable_to_non_nullable
as String,replaySaved: null == replaySaved ? _self.replaySaved : replaySaved // ignore: cast_nullable_to_non_nullable
as bool,muxPlaybackId: freezed == muxPlaybackId ? _self.muxPlaybackId : muxPlaybackId // ignore: cast_nullable_to_non_nullable
as String?,scheduledFor: freezed == scheduledFor ? _self.scheduledFor : scheduledFor // ignore: cast_nullable_to_non_nullable
as String?,isRecurring: null == isRecurring ? _self.isRecurring : isRecurring // ignore: cast_nullable_to_non_nullable
as bool,equipmentList: null == equipmentList ? _self.equipmentList : equipmentList // ignore: cast_nullable_to_non_nullable
as List<String>,hasRsvped: null == hasRsvped ? _self.hasRsvped : hasRsvped // ignore: cast_nullable_to_non_nullable
as bool,rsvpCount: null == rsvpCount ? _self.rsvpCount : rsvpCount // ignore: cast_nullable_to_non_nullable
as int,rsvpReminderMinutes: freezed == rsvpReminderMinutes ? _self.rsvpReminderMinutes : rsvpReminderMinutes // ignore: cast_nullable_to_non_nullable
as int?,artifactFee: freezed == artifactFee ? _self.artifactFee : artifactFee // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,recordingConsent: freezed == recordingConsent ? _self.recordingConsent : recordingConsent // ignore: cast_nullable_to_non_nullable
as String?,recordingStatus: null == recordingStatus ? _self.recordingStatus : recordingStatus // ignore: cast_nullable_to_non_nullable
as String,muxStatus: null == muxStatus ? _self.muxStatus : muxStatus // ignore: cast_nullable_to_non_nullable
as String,watermarkedReplayUrl: null == watermarkedReplayUrl ? _self.watermarkedReplayUrl : watermarkedReplayUrl // ignore: cast_nullable_to_non_nullable
as String,watermarkStatus: null == watermarkStatus ? _self.watermarkStatus : watermarkStatus // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of BuddyLive
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BuddyLiveHostCopyWith<$Res> get host {
  
  return $BuddyLiveHostCopyWith<$Res>(_self.host, (value) {
    return _then(_self.copyWith(host: value));
  });
}
}


/// Adds pattern-matching-related methods to [BuddyLive].
extension BuddyLivePatterns on BuddyLive {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BuddyLive value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BuddyLive() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BuddyLive value)  $default,){
final _that = this;
switch (_that) {
case _BuddyLive():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BuddyLive value)?  $default,){
final _that = this;
switch (_that) {
case _BuddyLive() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  BuddyLiveHost host,  String title, @JsonKey(name: 'audience_note')  String audienceNote, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode,  String category, @JsonKey(name: 'content_rating')  String contentRating,  String access,  String status, @JsonKey(name: 'started_at')  String? startedAt, @JsonKey(name: 'ended_at')  String? endedAt, @JsonKey(name: 'viewer_peak')  int viewerPeak, @JsonKey(name: 'viewer_count')  int viewerCount, @JsonKey(name: 'replay_url')  String replayUrl, @JsonKey(name: 'replay_saved')  bool replaySaved, @JsonKey(name: 'mux_playback_id')  String? muxPlaybackId, @JsonKey(name: 'scheduled_for')  String? scheduledFor, @JsonKey(name: 'is_recurring')  bool isRecurring, @JsonKey(name: 'equipment_list')  List<String> equipmentList, @JsonKey(name: 'has_rsvped')  bool hasRsvped, @JsonKey(name: 'rsvp_count')  int rsvpCount, @JsonKey(name: 'rsvp_reminder_minutes')  int? rsvpReminderMinutes, @JsonKey(name: 'artifact_fee')  Map<String, dynamic>? artifactFee, @JsonKey(name: 'recording_consent')  String? recordingConsent, @JsonKey(name: 'recording_status')  String recordingStatus, @JsonKey(name: 'mux_status')  String muxStatus, @JsonKey(name: 'watermarked_replay_url')  String watermarkedReplayUrl, @JsonKey(name: 'watermark_status')  String watermarkStatus, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BuddyLive() when $default != null:
return $default(_that.id,_that.host,_that.title,_that.audienceNote,_that.liveType,_that.mediaMode,_that.category,_that.contentRating,_that.access,_that.status,_that.startedAt,_that.endedAt,_that.viewerPeak,_that.viewerCount,_that.replayUrl,_that.replaySaved,_that.muxPlaybackId,_that.scheduledFor,_that.isRecurring,_that.equipmentList,_that.hasRsvped,_that.rsvpCount,_that.rsvpReminderMinutes,_that.artifactFee,_that.recordingConsent,_that.recordingStatus,_that.muxStatus,_that.watermarkedReplayUrl,_that.watermarkStatus,_that.gymId,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  BuddyLiveHost host,  String title, @JsonKey(name: 'audience_note')  String audienceNote, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode,  String category, @JsonKey(name: 'content_rating')  String contentRating,  String access,  String status, @JsonKey(name: 'started_at')  String? startedAt, @JsonKey(name: 'ended_at')  String? endedAt, @JsonKey(name: 'viewer_peak')  int viewerPeak, @JsonKey(name: 'viewer_count')  int viewerCount, @JsonKey(name: 'replay_url')  String replayUrl, @JsonKey(name: 'replay_saved')  bool replaySaved, @JsonKey(name: 'mux_playback_id')  String? muxPlaybackId, @JsonKey(name: 'scheduled_for')  String? scheduledFor, @JsonKey(name: 'is_recurring')  bool isRecurring, @JsonKey(name: 'equipment_list')  List<String> equipmentList, @JsonKey(name: 'has_rsvped')  bool hasRsvped, @JsonKey(name: 'rsvp_count')  int rsvpCount, @JsonKey(name: 'rsvp_reminder_minutes')  int? rsvpReminderMinutes, @JsonKey(name: 'artifact_fee')  Map<String, dynamic>? artifactFee, @JsonKey(name: 'recording_consent')  String? recordingConsent, @JsonKey(name: 'recording_status')  String recordingStatus, @JsonKey(name: 'mux_status')  String muxStatus, @JsonKey(name: 'watermarked_replay_url')  String watermarkedReplayUrl, @JsonKey(name: 'watermark_status')  String watermarkStatus, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _BuddyLive():
return $default(_that.id,_that.host,_that.title,_that.audienceNote,_that.liveType,_that.mediaMode,_that.category,_that.contentRating,_that.access,_that.status,_that.startedAt,_that.endedAt,_that.viewerPeak,_that.viewerCount,_that.replayUrl,_that.replaySaved,_that.muxPlaybackId,_that.scheduledFor,_that.isRecurring,_that.equipmentList,_that.hasRsvped,_that.rsvpCount,_that.rsvpReminderMinutes,_that.artifactFee,_that.recordingConsent,_that.recordingStatus,_that.muxStatus,_that.watermarkedReplayUrl,_that.watermarkStatus,_that.gymId,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  BuddyLiveHost host,  String title, @JsonKey(name: 'audience_note')  String audienceNote, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode,  String category, @JsonKey(name: 'content_rating')  String contentRating,  String access,  String status, @JsonKey(name: 'started_at')  String? startedAt, @JsonKey(name: 'ended_at')  String? endedAt, @JsonKey(name: 'viewer_peak')  int viewerPeak, @JsonKey(name: 'viewer_count')  int viewerCount, @JsonKey(name: 'replay_url')  String replayUrl, @JsonKey(name: 'replay_saved')  bool replaySaved, @JsonKey(name: 'mux_playback_id')  String? muxPlaybackId, @JsonKey(name: 'scheduled_for')  String? scheduledFor, @JsonKey(name: 'is_recurring')  bool isRecurring, @JsonKey(name: 'equipment_list')  List<String> equipmentList, @JsonKey(name: 'has_rsvped')  bool hasRsvped, @JsonKey(name: 'rsvp_count')  int rsvpCount, @JsonKey(name: 'rsvp_reminder_minutes')  int? rsvpReminderMinutes, @JsonKey(name: 'artifact_fee')  Map<String, dynamic>? artifactFee, @JsonKey(name: 'recording_consent')  String? recordingConsent, @JsonKey(name: 'recording_status')  String recordingStatus, @JsonKey(name: 'mux_status')  String muxStatus, @JsonKey(name: 'watermarked_replay_url')  String watermarkedReplayUrl, @JsonKey(name: 'watermark_status')  String watermarkStatus, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _BuddyLive() when $default != null:
return $default(_that.id,_that.host,_that.title,_that.audienceNote,_that.liveType,_that.mediaMode,_that.category,_that.contentRating,_that.access,_that.status,_that.startedAt,_that.endedAt,_that.viewerPeak,_that.viewerCount,_that.replayUrl,_that.replaySaved,_that.muxPlaybackId,_that.scheduledFor,_that.isRecurring,_that.equipmentList,_that.hasRsvped,_that.rsvpCount,_that.rsvpReminderMinutes,_that.artifactFee,_that.recordingConsent,_that.recordingStatus,_that.muxStatus,_that.watermarkedReplayUrl,_that.watermarkStatus,_that.gymId,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BuddyLive implements BuddyLive {
  const _BuddyLive({required this.id, required this.host, this.title = '', @JsonKey(name: 'audience_note') this.audienceNote = '', @JsonKey(name: 'live_type') this.liveType = 'open_sweat', @JsonKey(name: 'media_mode') this.mediaMode = 'host_video', this.category = '', @JsonKey(name: 'content_rating') this.contentRating = 'general', this.access = 'public', this.status = 'scheduled', @JsonKey(name: 'started_at') this.startedAt, @JsonKey(name: 'ended_at') this.endedAt, @JsonKey(name: 'viewer_peak') this.viewerPeak = 0, @JsonKey(name: 'viewer_count') this.viewerCount = 0, @JsonKey(name: 'replay_url') this.replayUrl = '', @JsonKey(name: 'replay_saved') this.replaySaved = false, @JsonKey(name: 'mux_playback_id') this.muxPlaybackId, @JsonKey(name: 'scheduled_for') this.scheduledFor, @JsonKey(name: 'is_recurring') this.isRecurring = false, @JsonKey(name: 'equipment_list') final  List<String> equipmentList = const <String>[], @JsonKey(name: 'has_rsvped') this.hasRsvped = false, @JsonKey(name: 'rsvp_count') this.rsvpCount = 0, @JsonKey(name: 'rsvp_reminder_minutes') this.rsvpReminderMinutes, @JsonKey(name: 'artifact_fee') final  Map<String, dynamic>? artifactFee, @JsonKey(name: 'recording_consent') this.recordingConsent, @JsonKey(name: 'recording_status') this.recordingStatus = '', @JsonKey(name: 'mux_status') this.muxStatus = '', @JsonKey(name: 'watermarked_replay_url') this.watermarkedReplayUrl = '', @JsonKey(name: 'watermark_status') this.watermarkStatus = '', @JsonKey(name: 'gym_id') this.gymId, @JsonKey(name: 'created_at') this.createdAt = ''}): _equipmentList = equipmentList,_artifactFee = artifactFee;
  factory _BuddyLive.fromJson(Map<String, dynamic> json) => _$BuddyLiveFromJson(json);

@override final  String id;
@override final  BuddyLiveHost host;
@override@JsonKey() final  String title;
@override@JsonKey(name: 'audience_note') final  String audienceNote;
@override@JsonKey(name: 'live_type') final  String liveType;
@override@JsonKey(name: 'media_mode') final  String mediaMode;
@override@JsonKey() final  String category;
@override@JsonKey(name: 'content_rating') final  String contentRating;
@override@JsonKey() final  String access;
@override@JsonKey() final  String status;
@override@JsonKey(name: 'started_at') final  String? startedAt;
@override@JsonKey(name: 'ended_at') final  String? endedAt;
@override@JsonKey(name: 'viewer_peak') final  int viewerPeak;
@override@JsonKey(name: 'viewer_count') final  int viewerCount;
@override@JsonKey(name: 'replay_url') final  String replayUrl;
@override@JsonKey(name: 'replay_saved') final  bool replaySaved;
@override@JsonKey(name: 'mux_playback_id') final  String? muxPlaybackId;
@override@JsonKey(name: 'scheduled_for') final  String? scheduledFor;
@override@JsonKey(name: 'is_recurring') final  bool isRecurring;
 final  List<String> _equipmentList;
@override@JsonKey(name: 'equipment_list') List<String> get equipmentList {
  if (_equipmentList is EqualUnmodifiableListView) return _equipmentList;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_equipmentList);
}

@override@JsonKey(name: 'has_rsvped') final  bool hasRsvped;
@override@JsonKey(name: 'rsvp_count') final  int rsvpCount;
@override@JsonKey(name: 'rsvp_reminder_minutes') final  int? rsvpReminderMinutes;
 final  Map<String, dynamic>? _artifactFee;
@override@JsonKey(name: 'artifact_fee') Map<String, dynamic>? get artifactFee {
  final value = _artifactFee;
  if (value == null) return null;
  if (_artifactFee is EqualUnmodifiableMapView) return _artifactFee;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey(name: 'recording_consent') final  String? recordingConsent;
@override@JsonKey(name: 'recording_status') final  String recordingStatus;
@override@JsonKey(name: 'mux_status') final  String muxStatus;
@override@JsonKey(name: 'watermarked_replay_url') final  String watermarkedReplayUrl;
@override@JsonKey(name: 'watermark_status') final  String watermarkStatus;
@override@JsonKey(name: 'gym_id') final  String? gymId;
@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of BuddyLive
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BuddyLiveCopyWith<_BuddyLive> get copyWith => __$BuddyLiveCopyWithImpl<_BuddyLive>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BuddyLiveToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BuddyLive&&(identical(other.id, id) || other.id == id)&&(identical(other.host, host) || other.host == host)&&(identical(other.title, title) || other.title == title)&&(identical(other.audienceNote, audienceNote) || other.audienceNote == audienceNote)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.mediaMode, mediaMode) || other.mediaMode == mediaMode)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.access, access) || other.access == access)&&(identical(other.status, status) || other.status == status)&&(identical(other.startedAt, startedAt) || other.startedAt == startedAt)&&(identical(other.endedAt, endedAt) || other.endedAt == endedAt)&&(identical(other.viewerPeak, viewerPeak) || other.viewerPeak == viewerPeak)&&(identical(other.viewerCount, viewerCount) || other.viewerCount == viewerCount)&&(identical(other.replayUrl, replayUrl) || other.replayUrl == replayUrl)&&(identical(other.replaySaved, replaySaved) || other.replaySaved == replaySaved)&&(identical(other.muxPlaybackId, muxPlaybackId) || other.muxPlaybackId == muxPlaybackId)&&(identical(other.scheduledFor, scheduledFor) || other.scheduledFor == scheduledFor)&&(identical(other.isRecurring, isRecurring) || other.isRecurring == isRecurring)&&const DeepCollectionEquality().equals(other._equipmentList, _equipmentList)&&(identical(other.hasRsvped, hasRsvped) || other.hasRsvped == hasRsvped)&&(identical(other.rsvpCount, rsvpCount) || other.rsvpCount == rsvpCount)&&(identical(other.rsvpReminderMinutes, rsvpReminderMinutes) || other.rsvpReminderMinutes == rsvpReminderMinutes)&&const DeepCollectionEquality().equals(other._artifactFee, _artifactFee)&&(identical(other.recordingConsent, recordingConsent) || other.recordingConsent == recordingConsent)&&(identical(other.recordingStatus, recordingStatus) || other.recordingStatus == recordingStatus)&&(identical(other.muxStatus, muxStatus) || other.muxStatus == muxStatus)&&(identical(other.watermarkedReplayUrl, watermarkedReplayUrl) || other.watermarkedReplayUrl == watermarkedReplayUrl)&&(identical(other.watermarkStatus, watermarkStatus) || other.watermarkStatus == watermarkStatus)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,host,title,audienceNote,liveType,mediaMode,category,contentRating,access,status,startedAt,endedAt,viewerPeak,viewerCount,replayUrl,replaySaved,muxPlaybackId,scheduledFor,isRecurring,const DeepCollectionEquality().hash(_equipmentList),hasRsvped,rsvpCount,rsvpReminderMinutes,const DeepCollectionEquality().hash(_artifactFee),recordingConsent,recordingStatus,muxStatus,watermarkedReplayUrl,watermarkStatus,gymId,createdAt]);

@override
String toString() {
  return 'BuddyLive(id: $id, host: $host, title: $title, audienceNote: $audienceNote, liveType: $liveType, mediaMode: $mediaMode, category: $category, contentRating: $contentRating, access: $access, status: $status, startedAt: $startedAt, endedAt: $endedAt, viewerPeak: $viewerPeak, viewerCount: $viewerCount, replayUrl: $replayUrl, replaySaved: $replaySaved, muxPlaybackId: $muxPlaybackId, scheduledFor: $scheduledFor, isRecurring: $isRecurring, equipmentList: $equipmentList, hasRsvped: $hasRsvped, rsvpCount: $rsvpCount, rsvpReminderMinutes: $rsvpReminderMinutes, artifactFee: $artifactFee, recordingConsent: $recordingConsent, recordingStatus: $recordingStatus, muxStatus: $muxStatus, watermarkedReplayUrl: $watermarkedReplayUrl, watermarkStatus: $watermarkStatus, gymId: $gymId, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$BuddyLiveCopyWith<$Res> implements $BuddyLiveCopyWith<$Res> {
  factory _$BuddyLiveCopyWith(_BuddyLive value, $Res Function(_BuddyLive) _then) = __$BuddyLiveCopyWithImpl;
@override @useResult
$Res call({
 String id, BuddyLiveHost host, String title,@JsonKey(name: 'audience_note') String audienceNote,@JsonKey(name: 'live_type') String liveType,@JsonKey(name: 'media_mode') String mediaMode, String category,@JsonKey(name: 'content_rating') String contentRating, String access, String status,@JsonKey(name: 'started_at') String? startedAt,@JsonKey(name: 'ended_at') String? endedAt,@JsonKey(name: 'viewer_peak') int viewerPeak,@JsonKey(name: 'viewer_count') int viewerCount,@JsonKey(name: 'replay_url') String replayUrl,@JsonKey(name: 'replay_saved') bool replaySaved,@JsonKey(name: 'mux_playback_id') String? muxPlaybackId,@JsonKey(name: 'scheduled_for') String? scheduledFor,@JsonKey(name: 'is_recurring') bool isRecurring,@JsonKey(name: 'equipment_list') List<String> equipmentList,@JsonKey(name: 'has_rsvped') bool hasRsvped,@JsonKey(name: 'rsvp_count') int rsvpCount,@JsonKey(name: 'rsvp_reminder_minutes') int? rsvpReminderMinutes,@JsonKey(name: 'artifact_fee') Map<String, dynamic>? artifactFee,@JsonKey(name: 'recording_consent') String? recordingConsent,@JsonKey(name: 'recording_status') String recordingStatus,@JsonKey(name: 'mux_status') String muxStatus,@JsonKey(name: 'watermarked_replay_url') String watermarkedReplayUrl,@JsonKey(name: 'watermark_status') String watermarkStatus,@JsonKey(name: 'gym_id') String? gymId,@JsonKey(name: 'created_at') String createdAt
});


@override $BuddyLiveHostCopyWith<$Res> get host;

}
/// @nodoc
class __$BuddyLiveCopyWithImpl<$Res>
    implements _$BuddyLiveCopyWith<$Res> {
  __$BuddyLiveCopyWithImpl(this._self, this._then);

  final _BuddyLive _self;
  final $Res Function(_BuddyLive) _then;

/// Create a copy of BuddyLive
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? host = null,Object? title = null,Object? audienceNote = null,Object? liveType = null,Object? mediaMode = null,Object? category = null,Object? contentRating = null,Object? access = null,Object? status = null,Object? startedAt = freezed,Object? endedAt = freezed,Object? viewerPeak = null,Object? viewerCount = null,Object? replayUrl = null,Object? replaySaved = null,Object? muxPlaybackId = freezed,Object? scheduledFor = freezed,Object? isRecurring = null,Object? equipmentList = null,Object? hasRsvped = null,Object? rsvpCount = null,Object? rsvpReminderMinutes = freezed,Object? artifactFee = freezed,Object? recordingConsent = freezed,Object? recordingStatus = null,Object? muxStatus = null,Object? watermarkedReplayUrl = null,Object? watermarkStatus = null,Object? gymId = freezed,Object? createdAt = null,}) {
  return _then(_BuddyLive(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,host: null == host ? _self.host : host // ignore: cast_nullable_to_non_nullable
as BuddyLiveHost,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,audienceNote: null == audienceNote ? _self.audienceNote : audienceNote // ignore: cast_nullable_to_non_nullable
as String,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,mediaMode: null == mediaMode ? _self.mediaMode : mediaMode // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,access: null == access ? _self.access : access // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,startedAt: freezed == startedAt ? _self.startedAt : startedAt // ignore: cast_nullable_to_non_nullable
as String?,endedAt: freezed == endedAt ? _self.endedAt : endedAt // ignore: cast_nullable_to_non_nullable
as String?,viewerPeak: null == viewerPeak ? _self.viewerPeak : viewerPeak // ignore: cast_nullable_to_non_nullable
as int,viewerCount: null == viewerCount ? _self.viewerCount : viewerCount // ignore: cast_nullable_to_non_nullable
as int,replayUrl: null == replayUrl ? _self.replayUrl : replayUrl // ignore: cast_nullable_to_non_nullable
as String,replaySaved: null == replaySaved ? _self.replaySaved : replaySaved // ignore: cast_nullable_to_non_nullable
as bool,muxPlaybackId: freezed == muxPlaybackId ? _self.muxPlaybackId : muxPlaybackId // ignore: cast_nullable_to_non_nullable
as String?,scheduledFor: freezed == scheduledFor ? _self.scheduledFor : scheduledFor // ignore: cast_nullable_to_non_nullable
as String?,isRecurring: null == isRecurring ? _self.isRecurring : isRecurring // ignore: cast_nullable_to_non_nullable
as bool,equipmentList: null == equipmentList ? _self._equipmentList : equipmentList // ignore: cast_nullable_to_non_nullable
as List<String>,hasRsvped: null == hasRsvped ? _self.hasRsvped : hasRsvped // ignore: cast_nullable_to_non_nullable
as bool,rsvpCount: null == rsvpCount ? _self.rsvpCount : rsvpCount // ignore: cast_nullable_to_non_nullable
as int,rsvpReminderMinutes: freezed == rsvpReminderMinutes ? _self.rsvpReminderMinutes : rsvpReminderMinutes // ignore: cast_nullable_to_non_nullable
as int?,artifactFee: freezed == artifactFee ? _self._artifactFee : artifactFee // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,recordingConsent: freezed == recordingConsent ? _self.recordingConsent : recordingConsent // ignore: cast_nullable_to_non_nullable
as String?,recordingStatus: null == recordingStatus ? _self.recordingStatus : recordingStatus // ignore: cast_nullable_to_non_nullable
as String,muxStatus: null == muxStatus ? _self.muxStatus : muxStatus // ignore: cast_nullable_to_non_nullable
as String,watermarkedReplayUrl: null == watermarkedReplayUrl ? _self.watermarkedReplayUrl : watermarkedReplayUrl // ignore: cast_nullable_to_non_nullable
as String,watermarkStatus: null == watermarkStatus ? _self.watermarkStatus : watermarkStatus // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of BuddyLive
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BuddyLiveHostCopyWith<$Res> get host {
  
  return $BuddyLiveHostCopyWith<$Res>(_self.host, (value) {
    return _then(_self.copyWith(host: value));
  });
}
}


/// @nodoc
mixin _$CoHost {

@JsonKey(name: 'user_id') String get userId;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;
/// Create a copy of CoHost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CoHostCopyWith<CoHost> get copyWith => _$CoHostCopyWithImpl<CoHost>(this as CoHost, _$identity);

  /// Serializes this CoHost to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CoHost&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,displayName,avatarUrl);

@override
String toString() {
  return 'CoHost(userId: $userId, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class $CoHostCopyWith<$Res>  {
  factory $CoHostCopyWith(CoHost value, $Res Function(CoHost) _then) = _$CoHostCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String userId,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl
});




}
/// @nodoc
class _$CoHostCopyWithImpl<$Res>
    implements $CoHostCopyWith<$Res> {
  _$CoHostCopyWithImpl(this._self, this._then);

  final CoHost _self;
  final $Res Function(CoHost) _then;

/// Create a copy of CoHost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? displayName = null,Object? avatarUrl = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CoHost].
extension CoHostPatterns on CoHost {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CoHost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CoHost() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CoHost value)  $default,){
final _that = this;
switch (_that) {
case _CoHost():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CoHost value)?  $default,){
final _that = this;
switch (_that) {
case _CoHost() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CoHost() when $default != null:
return $default(_that.userId,_that.displayName,_that.avatarUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String userId, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl)  $default,) {final _that = this;
switch (_that) {
case _CoHost():
return $default(_that.userId,_that.displayName,_that.avatarUrl);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String userId, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl)?  $default,) {final _that = this;
switch (_that) {
case _CoHost() when $default != null:
return $default(_that.userId,_that.displayName,_that.avatarUrl);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CoHost implements CoHost {
  const _CoHost({@JsonKey(name: 'user_id') this.userId = '', @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = ''});
  factory _CoHost.fromJson(Map<String, dynamic> json) => _$CoHostFromJson(json);

@override@JsonKey(name: 'user_id') final  String userId;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;

/// Create a copy of CoHost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CoHostCopyWith<_CoHost> get copyWith => __$CoHostCopyWithImpl<_CoHost>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CoHostToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CoHost&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,displayName,avatarUrl);

@override
String toString() {
  return 'CoHost(userId: $userId, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class _$CoHostCopyWith<$Res> implements $CoHostCopyWith<$Res> {
  factory _$CoHostCopyWith(_CoHost value, $Res Function(_CoHost) _then) = __$CoHostCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String userId,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl
});




}
/// @nodoc
class __$CoHostCopyWithImpl<$Res>
    implements _$CoHostCopyWith<$Res> {
  __$CoHostCopyWithImpl(this._self, this._then);

  final _CoHost _self;
  final $Res Function(_CoHost) _then;

/// Create a copy of CoHost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? displayName = null,Object? avatarUrl = null,}) {
  return _then(_CoHost(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$GiftInfo {

 String get txId; String get artifactType; int get quantity; String get senderId; String get senderName; int get total;
/// Create a copy of GiftInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GiftInfoCopyWith<GiftInfo> get copyWith => _$GiftInfoCopyWithImpl<GiftInfo>(this as GiftInfo, _$identity);

  /// Serializes this GiftInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GiftInfo&&(identical(other.txId, txId) || other.txId == txId)&&(identical(other.artifactType, artifactType) || other.artifactType == artifactType)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.senderName, senderName) || other.senderName == senderName)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,txId,artifactType,quantity,senderId,senderName,total);

@override
String toString() {
  return 'GiftInfo(txId: $txId, artifactType: $artifactType, quantity: $quantity, senderId: $senderId, senderName: $senderName, total: $total)';
}


}

/// @nodoc
abstract mixin class $GiftInfoCopyWith<$Res>  {
  factory $GiftInfoCopyWith(GiftInfo value, $Res Function(GiftInfo) _then) = _$GiftInfoCopyWithImpl;
@useResult
$Res call({
 String txId, String artifactType, int quantity, String senderId, String senderName, int total
});




}
/// @nodoc
class _$GiftInfoCopyWithImpl<$Res>
    implements $GiftInfoCopyWith<$Res> {
  _$GiftInfoCopyWithImpl(this._self, this._then);

  final GiftInfo _self;
  final $Res Function(GiftInfo) _then;

/// Create a copy of GiftInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? txId = null,Object? artifactType = null,Object? quantity = null,Object? senderId = null,Object? senderName = null,Object? total = null,}) {
  return _then(_self.copyWith(
txId: null == txId ? _self.txId : txId // ignore: cast_nullable_to_non_nullable
as String,artifactType: null == artifactType ? _self.artifactType : artifactType // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as int,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [GiftInfo].
extension GiftInfoPatterns on GiftInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GiftInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GiftInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GiftInfo value)  $default,){
final _that = this;
switch (_that) {
case _GiftInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GiftInfo value)?  $default,){
final _that = this;
switch (_that) {
case _GiftInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String txId,  String artifactType,  int quantity,  String senderId,  String senderName,  int total)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GiftInfo() when $default != null:
return $default(_that.txId,_that.artifactType,_that.quantity,_that.senderId,_that.senderName,_that.total);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String txId,  String artifactType,  int quantity,  String senderId,  String senderName,  int total)  $default,) {final _that = this;
switch (_that) {
case _GiftInfo():
return $default(_that.txId,_that.artifactType,_that.quantity,_that.senderId,_that.senderName,_that.total);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String txId,  String artifactType,  int quantity,  String senderId,  String senderName,  int total)?  $default,) {final _that = this;
switch (_that) {
case _GiftInfo() when $default != null:
return $default(_that.txId,_that.artifactType,_that.quantity,_that.senderId,_that.senderName,_that.total);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GiftInfo implements GiftInfo {
  const _GiftInfo({required this.txId, required this.artifactType, required this.quantity, required this.senderId, required this.senderName, required this.total});
  factory _GiftInfo.fromJson(Map<String, dynamic> json) => _$GiftInfoFromJson(json);

@override final  String txId;
@override final  String artifactType;
@override final  int quantity;
@override final  String senderId;
@override final  String senderName;
@override final  int total;

/// Create a copy of GiftInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GiftInfoCopyWith<_GiftInfo> get copyWith => __$GiftInfoCopyWithImpl<_GiftInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GiftInfoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GiftInfo&&(identical(other.txId, txId) || other.txId == txId)&&(identical(other.artifactType, artifactType) || other.artifactType == artifactType)&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.senderId, senderId) || other.senderId == senderId)&&(identical(other.senderName, senderName) || other.senderName == senderName)&&(identical(other.total, total) || other.total == total));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,txId,artifactType,quantity,senderId,senderName,total);

@override
String toString() {
  return 'GiftInfo(txId: $txId, artifactType: $artifactType, quantity: $quantity, senderId: $senderId, senderName: $senderName, total: $total)';
}


}

/// @nodoc
abstract mixin class _$GiftInfoCopyWith<$Res> implements $GiftInfoCopyWith<$Res> {
  factory _$GiftInfoCopyWith(_GiftInfo value, $Res Function(_GiftInfo) _then) = __$GiftInfoCopyWithImpl;
@override @useResult
$Res call({
 String txId, String artifactType, int quantity, String senderId, String senderName, int total
});




}
/// @nodoc
class __$GiftInfoCopyWithImpl<$Res>
    implements _$GiftInfoCopyWith<$Res> {
  __$GiftInfoCopyWithImpl(this._self, this._then);

  final _GiftInfo _self;
  final $Res Function(_GiftInfo) _then;

/// Create a copy of GiftInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? txId = null,Object? artifactType = null,Object? quantity = null,Object? senderId = null,Object? senderName = null,Object? total = null,}) {
  return _then(_GiftInfo(
txId: null == txId ? _self.txId : txId // ignore: cast_nullable_to_non_nullable
as String,artifactType: null == artifactType ? _self.artifactType : artifactType // ignore: cast_nullable_to_non_nullable
as String,quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as int,senderId: null == senderId ? _self.senderId : senderId // ignore: cast_nullable_to_non_nullable
as String,senderName: null == senderName ? _self.senderName : senderName // ignore: cast_nullable_to_non_nullable
as String,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$AttendeeInfo {

 String get id;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl; bool get isSpeaking; bool get hasMicOn; bool get hasVideoOn; bool get isLocal; double get audioLevel;
/// Create a copy of AttendeeInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AttendeeInfoCopyWith<AttendeeInfo> get copyWith => _$AttendeeInfoCopyWithImpl<AttendeeInfo>(this as AttendeeInfo, _$identity);

  /// Serializes this AttendeeInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AttendeeInfo&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.isSpeaking, isSpeaking) || other.isSpeaking == isSpeaking)&&(identical(other.hasMicOn, hasMicOn) || other.hasMicOn == hasMicOn)&&(identical(other.hasVideoOn, hasVideoOn) || other.hasVideoOn == hasVideoOn)&&(identical(other.isLocal, isLocal) || other.isLocal == isLocal)&&(identical(other.audioLevel, audioLevel) || other.audioLevel == audioLevel));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,displayName,avatarUrl,isSpeaking,hasMicOn,hasVideoOn,isLocal,audioLevel);

@override
String toString() {
  return 'AttendeeInfo(id: $id, displayName: $displayName, avatarUrl: $avatarUrl, isSpeaking: $isSpeaking, hasMicOn: $hasMicOn, hasVideoOn: $hasVideoOn, isLocal: $isLocal, audioLevel: $audioLevel)';
}


}

/// @nodoc
abstract mixin class $AttendeeInfoCopyWith<$Res>  {
  factory $AttendeeInfoCopyWith(AttendeeInfo value, $Res Function(AttendeeInfo) _then) = _$AttendeeInfoCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl, bool isSpeaking, bool hasMicOn, bool hasVideoOn, bool isLocal, double audioLevel
});




}
/// @nodoc
class _$AttendeeInfoCopyWithImpl<$Res>
    implements $AttendeeInfoCopyWith<$Res> {
  _$AttendeeInfoCopyWithImpl(this._self, this._then);

  final AttendeeInfo _self;
  final $Res Function(AttendeeInfo) _then;

/// Create a copy of AttendeeInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? displayName = null,Object? avatarUrl = null,Object? isSpeaking = null,Object? hasMicOn = null,Object? hasVideoOn = null,Object? isLocal = null,Object? audioLevel = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,isSpeaking: null == isSpeaking ? _self.isSpeaking : isSpeaking // ignore: cast_nullable_to_non_nullable
as bool,hasMicOn: null == hasMicOn ? _self.hasMicOn : hasMicOn // ignore: cast_nullable_to_non_nullable
as bool,hasVideoOn: null == hasVideoOn ? _self.hasVideoOn : hasVideoOn // ignore: cast_nullable_to_non_nullable
as bool,isLocal: null == isLocal ? _self.isLocal : isLocal // ignore: cast_nullable_to_non_nullable
as bool,audioLevel: null == audioLevel ? _self.audioLevel : audioLevel // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [AttendeeInfo].
extension AttendeeInfoPatterns on AttendeeInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AttendeeInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AttendeeInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AttendeeInfo value)  $default,){
final _that = this;
switch (_that) {
case _AttendeeInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AttendeeInfo value)?  $default,){
final _that = this;
switch (_that) {
case _AttendeeInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl,  bool isSpeaking,  bool hasMicOn,  bool hasVideoOn,  bool isLocal,  double audioLevel)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AttendeeInfo() when $default != null:
return $default(_that.id,_that.displayName,_that.avatarUrl,_that.isSpeaking,_that.hasMicOn,_that.hasVideoOn,_that.isLocal,_that.audioLevel);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl,  bool isSpeaking,  bool hasMicOn,  bool hasVideoOn,  bool isLocal,  double audioLevel)  $default,) {final _that = this;
switch (_that) {
case _AttendeeInfo():
return $default(_that.id,_that.displayName,_that.avatarUrl,_that.isSpeaking,_that.hasMicOn,_that.hasVideoOn,_that.isLocal,_that.audioLevel);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl,  bool isSpeaking,  bool hasMicOn,  bool hasVideoOn,  bool isLocal,  double audioLevel)?  $default,) {final _that = this;
switch (_that) {
case _AttendeeInfo() when $default != null:
return $default(_that.id,_that.displayName,_that.avatarUrl,_that.isSpeaking,_that.hasMicOn,_that.hasVideoOn,_that.isLocal,_that.audioLevel);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AttendeeInfo implements AttendeeInfo {
  const _AttendeeInfo({required this.id, @JsonKey(name: 'display_name') required this.displayName, @JsonKey(name: 'avatar_url') required this.avatarUrl, this.isSpeaking = false, this.hasMicOn = true, this.hasVideoOn = true, this.isLocal = false, this.audioLevel = 0});
  factory _AttendeeInfo.fromJson(Map<String, dynamic> json) => _$AttendeeInfoFromJson(json);

@override final  String id;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey() final  bool isSpeaking;
@override@JsonKey() final  bool hasMicOn;
@override@JsonKey() final  bool hasVideoOn;
@override@JsonKey() final  bool isLocal;
@override@JsonKey() final  double audioLevel;

/// Create a copy of AttendeeInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AttendeeInfoCopyWith<_AttendeeInfo> get copyWith => __$AttendeeInfoCopyWithImpl<_AttendeeInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AttendeeInfoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AttendeeInfo&&(identical(other.id, id) || other.id == id)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.isSpeaking, isSpeaking) || other.isSpeaking == isSpeaking)&&(identical(other.hasMicOn, hasMicOn) || other.hasMicOn == hasMicOn)&&(identical(other.hasVideoOn, hasVideoOn) || other.hasVideoOn == hasVideoOn)&&(identical(other.isLocal, isLocal) || other.isLocal == isLocal)&&(identical(other.audioLevel, audioLevel) || other.audioLevel == audioLevel));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,displayName,avatarUrl,isSpeaking,hasMicOn,hasVideoOn,isLocal,audioLevel);

@override
String toString() {
  return 'AttendeeInfo(id: $id, displayName: $displayName, avatarUrl: $avatarUrl, isSpeaking: $isSpeaking, hasMicOn: $hasMicOn, hasVideoOn: $hasVideoOn, isLocal: $isLocal, audioLevel: $audioLevel)';
}


}

/// @nodoc
abstract mixin class _$AttendeeInfoCopyWith<$Res> implements $AttendeeInfoCopyWith<$Res> {
  factory _$AttendeeInfoCopyWith(_AttendeeInfo value, $Res Function(_AttendeeInfo) _then) = __$AttendeeInfoCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl, bool isSpeaking, bool hasMicOn, bool hasVideoOn, bool isLocal, double audioLevel
});




}
/// @nodoc
class __$AttendeeInfoCopyWithImpl<$Res>
    implements _$AttendeeInfoCopyWith<$Res> {
  __$AttendeeInfoCopyWithImpl(this._self, this._then);

  final _AttendeeInfo _self;
  final $Res Function(_AttendeeInfo) _then;

/// Create a copy of AttendeeInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? displayName = null,Object? avatarUrl = null,Object? isSpeaking = null,Object? hasMicOn = null,Object? hasVideoOn = null,Object? isLocal = null,Object? audioLevel = null,}) {
  return _then(_AttendeeInfo(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,isSpeaking: null == isSpeaking ? _self.isSpeaking : isSpeaking // ignore: cast_nullable_to_non_nullable
as bool,hasMicOn: null == hasMicOn ? _self.hasMicOn : hasMicOn // ignore: cast_nullable_to_non_nullable
as bool,hasVideoOn: null == hasVideoOn ? _self.hasVideoOn : hasVideoOn // ignore: cast_nullable_to_non_nullable
as bool,isLocal: null == isLocal ? _self.isLocal : isLocal // ignore: cast_nullable_to_non_nullable
as bool,audioLevel: null == audioLevel ? _self.audioLevel : audioLevel // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$LiveRoomData {

 LiveCredentials get credentials;@JsonKey(name: 'live_type') String get liveType;@JsonKey(name: 'media_mode') String get mediaMode;@JsonKey(name: 'audience_note') String get audienceNote; String get title;@JsonKey(name: 'host_name') String get hostName;@JsonKey(name: 'host_user_id') String get hostUserId;@JsonKey(name: 'host_avatar') String get hostAvatar; String get status;@JsonKey(name: 'viewer_count') int get viewerCount;@JsonKey(name: 'recording_status') String get recordingStatus;@JsonKey(name: 'co_hosts') List<CoHost> get coHosts;
/// Create a copy of LiveRoomData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LiveRoomDataCopyWith<LiveRoomData> get copyWith => _$LiveRoomDataCopyWithImpl<LiveRoomData>(this as LiveRoomData, _$identity);

  /// Serializes this LiveRoomData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LiveRoomData&&(identical(other.credentials, credentials) || other.credentials == credentials)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.mediaMode, mediaMode) || other.mediaMode == mediaMode)&&(identical(other.audienceNote, audienceNote) || other.audienceNote == audienceNote)&&(identical(other.title, title) || other.title == title)&&(identical(other.hostName, hostName) || other.hostName == hostName)&&(identical(other.hostUserId, hostUserId) || other.hostUserId == hostUserId)&&(identical(other.hostAvatar, hostAvatar) || other.hostAvatar == hostAvatar)&&(identical(other.status, status) || other.status == status)&&(identical(other.viewerCount, viewerCount) || other.viewerCount == viewerCount)&&(identical(other.recordingStatus, recordingStatus) || other.recordingStatus == recordingStatus)&&const DeepCollectionEquality().equals(other.coHosts, coHosts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,credentials,liveType,mediaMode,audienceNote,title,hostName,hostUserId,hostAvatar,status,viewerCount,recordingStatus,const DeepCollectionEquality().hash(coHosts));

@override
String toString() {
  return 'LiveRoomData(credentials: $credentials, liveType: $liveType, mediaMode: $mediaMode, audienceNote: $audienceNote, title: $title, hostName: $hostName, hostUserId: $hostUserId, hostAvatar: $hostAvatar, status: $status, viewerCount: $viewerCount, recordingStatus: $recordingStatus, coHosts: $coHosts)';
}


}

/// @nodoc
abstract mixin class $LiveRoomDataCopyWith<$Res>  {
  factory $LiveRoomDataCopyWith(LiveRoomData value, $Res Function(LiveRoomData) _then) = _$LiveRoomDataCopyWithImpl;
@useResult
$Res call({
 LiveCredentials credentials,@JsonKey(name: 'live_type') String liveType,@JsonKey(name: 'media_mode') String mediaMode,@JsonKey(name: 'audience_note') String audienceNote, String title,@JsonKey(name: 'host_name') String hostName,@JsonKey(name: 'host_user_id') String hostUserId,@JsonKey(name: 'host_avatar') String hostAvatar, String status,@JsonKey(name: 'viewer_count') int viewerCount,@JsonKey(name: 'recording_status') String recordingStatus,@JsonKey(name: 'co_hosts') List<CoHost> coHosts
});


$LiveCredentialsCopyWith<$Res> get credentials;

}
/// @nodoc
class _$LiveRoomDataCopyWithImpl<$Res>
    implements $LiveRoomDataCopyWith<$Res> {
  _$LiveRoomDataCopyWithImpl(this._self, this._then);

  final LiveRoomData _self;
  final $Res Function(LiveRoomData) _then;

/// Create a copy of LiveRoomData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? credentials = null,Object? liveType = null,Object? mediaMode = null,Object? audienceNote = null,Object? title = null,Object? hostName = null,Object? hostUserId = null,Object? hostAvatar = null,Object? status = null,Object? viewerCount = null,Object? recordingStatus = null,Object? coHosts = null,}) {
  return _then(_self.copyWith(
credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,mediaMode: null == mediaMode ? _self.mediaMode : mediaMode // ignore: cast_nullable_to_non_nullable
as String,audienceNote: null == audienceNote ? _self.audienceNote : audienceNote // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,hostName: null == hostName ? _self.hostName : hostName // ignore: cast_nullable_to_non_nullable
as String,hostUserId: null == hostUserId ? _self.hostUserId : hostUserId // ignore: cast_nullable_to_non_nullable
as String,hostAvatar: null == hostAvatar ? _self.hostAvatar : hostAvatar // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,viewerCount: null == viewerCount ? _self.viewerCount : viewerCount // ignore: cast_nullable_to_non_nullable
as int,recordingStatus: null == recordingStatus ? _self.recordingStatus : recordingStatus // ignore: cast_nullable_to_non_nullable
as String,coHosts: null == coHosts ? _self.coHosts : coHosts // ignore: cast_nullable_to_non_nullable
as List<CoHost>,
  ));
}
/// Create a copy of LiveRoomData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res> get credentials {
  
  return $LiveCredentialsCopyWith<$Res>(_self.credentials, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// Adds pattern-matching-related methods to [LiveRoomData].
extension LiveRoomDataPatterns on LiveRoomData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LiveRoomData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LiveRoomData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LiveRoomData value)  $default,){
final _that = this;
switch (_that) {
case _LiveRoomData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LiveRoomData value)?  $default,){
final _that = this;
switch (_that) {
case _LiveRoomData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( LiveCredentials credentials, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode, @JsonKey(name: 'audience_note')  String audienceNote,  String title, @JsonKey(name: 'host_name')  String hostName, @JsonKey(name: 'host_user_id')  String hostUserId, @JsonKey(name: 'host_avatar')  String hostAvatar,  String status, @JsonKey(name: 'viewer_count')  int viewerCount, @JsonKey(name: 'recording_status')  String recordingStatus, @JsonKey(name: 'co_hosts')  List<CoHost> coHosts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LiveRoomData() when $default != null:
return $default(_that.credentials,_that.liveType,_that.mediaMode,_that.audienceNote,_that.title,_that.hostName,_that.hostUserId,_that.hostAvatar,_that.status,_that.viewerCount,_that.recordingStatus,_that.coHosts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( LiveCredentials credentials, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode, @JsonKey(name: 'audience_note')  String audienceNote,  String title, @JsonKey(name: 'host_name')  String hostName, @JsonKey(name: 'host_user_id')  String hostUserId, @JsonKey(name: 'host_avatar')  String hostAvatar,  String status, @JsonKey(name: 'viewer_count')  int viewerCount, @JsonKey(name: 'recording_status')  String recordingStatus, @JsonKey(name: 'co_hosts')  List<CoHost> coHosts)  $default,) {final _that = this;
switch (_that) {
case _LiveRoomData():
return $default(_that.credentials,_that.liveType,_that.mediaMode,_that.audienceNote,_that.title,_that.hostName,_that.hostUserId,_that.hostAvatar,_that.status,_that.viewerCount,_that.recordingStatus,_that.coHosts);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( LiveCredentials credentials, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode, @JsonKey(name: 'audience_note')  String audienceNote,  String title, @JsonKey(name: 'host_name')  String hostName, @JsonKey(name: 'host_user_id')  String hostUserId, @JsonKey(name: 'host_avatar')  String hostAvatar,  String status, @JsonKey(name: 'viewer_count')  int viewerCount, @JsonKey(name: 'recording_status')  String recordingStatus, @JsonKey(name: 'co_hosts')  List<CoHost> coHosts)?  $default,) {final _that = this;
switch (_that) {
case _LiveRoomData() when $default != null:
return $default(_that.credentials,_that.liveType,_that.mediaMode,_that.audienceNote,_that.title,_that.hostName,_that.hostUserId,_that.hostAvatar,_that.status,_that.viewerCount,_that.recordingStatus,_that.coHosts);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LiveRoomData implements LiveRoomData {
  const _LiveRoomData({required this.credentials, @JsonKey(name: 'live_type') this.liveType = '', @JsonKey(name: 'media_mode') this.mediaMode = 'host_video', @JsonKey(name: 'audience_note') this.audienceNote = '', this.title = '', @JsonKey(name: 'host_name') this.hostName = '', @JsonKey(name: 'host_user_id') this.hostUserId = '', @JsonKey(name: 'host_avatar') this.hostAvatar = '', this.status = '', @JsonKey(name: 'viewer_count') this.viewerCount = 0, @JsonKey(name: 'recording_status') this.recordingStatus = '', @JsonKey(name: 'co_hosts') final  List<CoHost> coHosts = const <CoHost>[]}): _coHosts = coHosts;
  factory _LiveRoomData.fromJson(Map<String, dynamic> json) => _$LiveRoomDataFromJson(json);

@override final  LiveCredentials credentials;
@override@JsonKey(name: 'live_type') final  String liveType;
@override@JsonKey(name: 'media_mode') final  String mediaMode;
@override@JsonKey(name: 'audience_note') final  String audienceNote;
@override@JsonKey() final  String title;
@override@JsonKey(name: 'host_name') final  String hostName;
@override@JsonKey(name: 'host_user_id') final  String hostUserId;
@override@JsonKey(name: 'host_avatar') final  String hostAvatar;
@override@JsonKey() final  String status;
@override@JsonKey(name: 'viewer_count') final  int viewerCount;
@override@JsonKey(name: 'recording_status') final  String recordingStatus;
 final  List<CoHost> _coHosts;
@override@JsonKey(name: 'co_hosts') List<CoHost> get coHosts {
  if (_coHosts is EqualUnmodifiableListView) return _coHosts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_coHosts);
}


/// Create a copy of LiveRoomData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LiveRoomDataCopyWith<_LiveRoomData> get copyWith => __$LiveRoomDataCopyWithImpl<_LiveRoomData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LiveRoomDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LiveRoomData&&(identical(other.credentials, credentials) || other.credentials == credentials)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.mediaMode, mediaMode) || other.mediaMode == mediaMode)&&(identical(other.audienceNote, audienceNote) || other.audienceNote == audienceNote)&&(identical(other.title, title) || other.title == title)&&(identical(other.hostName, hostName) || other.hostName == hostName)&&(identical(other.hostUserId, hostUserId) || other.hostUserId == hostUserId)&&(identical(other.hostAvatar, hostAvatar) || other.hostAvatar == hostAvatar)&&(identical(other.status, status) || other.status == status)&&(identical(other.viewerCount, viewerCount) || other.viewerCount == viewerCount)&&(identical(other.recordingStatus, recordingStatus) || other.recordingStatus == recordingStatus)&&const DeepCollectionEquality().equals(other._coHosts, _coHosts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,credentials,liveType,mediaMode,audienceNote,title,hostName,hostUserId,hostAvatar,status,viewerCount,recordingStatus,const DeepCollectionEquality().hash(_coHosts));

@override
String toString() {
  return 'LiveRoomData(credentials: $credentials, liveType: $liveType, mediaMode: $mediaMode, audienceNote: $audienceNote, title: $title, hostName: $hostName, hostUserId: $hostUserId, hostAvatar: $hostAvatar, status: $status, viewerCount: $viewerCount, recordingStatus: $recordingStatus, coHosts: $coHosts)';
}


}

/// @nodoc
abstract mixin class _$LiveRoomDataCopyWith<$Res> implements $LiveRoomDataCopyWith<$Res> {
  factory _$LiveRoomDataCopyWith(_LiveRoomData value, $Res Function(_LiveRoomData) _then) = __$LiveRoomDataCopyWithImpl;
@override @useResult
$Res call({
 LiveCredentials credentials,@JsonKey(name: 'live_type') String liveType,@JsonKey(name: 'media_mode') String mediaMode,@JsonKey(name: 'audience_note') String audienceNote, String title,@JsonKey(name: 'host_name') String hostName,@JsonKey(name: 'host_user_id') String hostUserId,@JsonKey(name: 'host_avatar') String hostAvatar, String status,@JsonKey(name: 'viewer_count') int viewerCount,@JsonKey(name: 'recording_status') String recordingStatus,@JsonKey(name: 'co_hosts') List<CoHost> coHosts
});


@override $LiveCredentialsCopyWith<$Res> get credentials;

}
/// @nodoc
class __$LiveRoomDataCopyWithImpl<$Res>
    implements _$LiveRoomDataCopyWith<$Res> {
  __$LiveRoomDataCopyWithImpl(this._self, this._then);

  final _LiveRoomData _self;
  final $Res Function(_LiveRoomData) _then;

/// Create a copy of LiveRoomData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? credentials = null,Object? liveType = null,Object? mediaMode = null,Object? audienceNote = null,Object? title = null,Object? hostName = null,Object? hostUserId = null,Object? hostAvatar = null,Object? status = null,Object? viewerCount = null,Object? recordingStatus = null,Object? coHosts = null,}) {
  return _then(_LiveRoomData(
credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,mediaMode: null == mediaMode ? _self.mediaMode : mediaMode // ignore: cast_nullable_to_non_nullable
as String,audienceNote: null == audienceNote ? _self.audienceNote : audienceNote // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,hostName: null == hostName ? _self.hostName : hostName // ignore: cast_nullable_to_non_nullable
as String,hostUserId: null == hostUserId ? _self.hostUserId : hostUserId // ignore: cast_nullable_to_non_nullable
as String,hostAvatar: null == hostAvatar ? _self.hostAvatar : hostAvatar // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,viewerCount: null == viewerCount ? _self.viewerCount : viewerCount // ignore: cast_nullable_to_non_nullable
as int,recordingStatus: null == recordingStatus ? _self.recordingStatus : recordingStatus // ignore: cast_nullable_to_non_nullable
as String,coHosts: null == coHosts ? _self._coHosts : coHosts // ignore: cast_nullable_to_non_nullable
as List<CoHost>,
  ));
}

/// Create a copy of LiveRoomData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res> get credentials {
  
  return $LiveCredentialsCopyWith<$Res>(_self.credentials, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// @nodoc
mixin _$StartLivePayload {

 String get title;@JsonKey(name: 'live_type') String get liveType;@JsonKey(name: 'media_mode') String get mediaMode;@JsonKey(name: 'audience_note') String get audienceNote; String get category;@JsonKey(name: 'content_rating') String get contentRating; String get access;@JsonKey(name: 'gym_id') String? get gymId;@JsonKey(name: 'scheduled_for') String? get scheduledFor;@JsonKey(name: 'is_recurring') bool get isRecurring;@JsonKey(name: 'equipment_list') List<String> get equipmentList;@JsonKey(name: 'co_hosts') List<String> get coHosts;@JsonKey(name: 'recording_consent') String? get recordingConsent;
/// Create a copy of StartLivePayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StartLivePayloadCopyWith<StartLivePayload> get copyWith => _$StartLivePayloadCopyWithImpl<StartLivePayload>(this as StartLivePayload, _$identity);

  /// Serializes this StartLivePayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StartLivePayload&&(identical(other.title, title) || other.title == title)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.mediaMode, mediaMode) || other.mediaMode == mediaMode)&&(identical(other.audienceNote, audienceNote) || other.audienceNote == audienceNote)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.access, access) || other.access == access)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.scheduledFor, scheduledFor) || other.scheduledFor == scheduledFor)&&(identical(other.isRecurring, isRecurring) || other.isRecurring == isRecurring)&&const DeepCollectionEquality().equals(other.equipmentList, equipmentList)&&const DeepCollectionEquality().equals(other.coHosts, coHosts)&&(identical(other.recordingConsent, recordingConsent) || other.recordingConsent == recordingConsent));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,title,liveType,mediaMode,audienceNote,category,contentRating,access,gymId,scheduledFor,isRecurring,const DeepCollectionEquality().hash(equipmentList),const DeepCollectionEquality().hash(coHosts),recordingConsent);

@override
String toString() {
  return 'StartLivePayload(title: $title, liveType: $liveType, mediaMode: $mediaMode, audienceNote: $audienceNote, category: $category, contentRating: $contentRating, access: $access, gymId: $gymId, scheduledFor: $scheduledFor, isRecurring: $isRecurring, equipmentList: $equipmentList, coHosts: $coHosts, recordingConsent: $recordingConsent)';
}


}

/// @nodoc
abstract mixin class $StartLivePayloadCopyWith<$Res>  {
  factory $StartLivePayloadCopyWith(StartLivePayload value, $Res Function(StartLivePayload) _then) = _$StartLivePayloadCopyWithImpl;
@useResult
$Res call({
 String title,@JsonKey(name: 'live_type') String liveType,@JsonKey(name: 'media_mode') String mediaMode,@JsonKey(name: 'audience_note') String audienceNote, String category,@JsonKey(name: 'content_rating') String contentRating, String access,@JsonKey(name: 'gym_id') String? gymId,@JsonKey(name: 'scheduled_for') String? scheduledFor,@JsonKey(name: 'is_recurring') bool isRecurring,@JsonKey(name: 'equipment_list') List<String> equipmentList,@JsonKey(name: 'co_hosts') List<String> coHosts,@JsonKey(name: 'recording_consent') String? recordingConsent
});




}
/// @nodoc
class _$StartLivePayloadCopyWithImpl<$Res>
    implements $StartLivePayloadCopyWith<$Res> {
  _$StartLivePayloadCopyWithImpl(this._self, this._then);

  final StartLivePayload _self;
  final $Res Function(StartLivePayload) _then;

/// Create a copy of StartLivePayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? title = null,Object? liveType = null,Object? mediaMode = null,Object? audienceNote = null,Object? category = null,Object? contentRating = null,Object? access = null,Object? gymId = freezed,Object? scheduledFor = freezed,Object? isRecurring = null,Object? equipmentList = null,Object? coHosts = null,Object? recordingConsent = freezed,}) {
  return _then(_self.copyWith(
title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,mediaMode: null == mediaMode ? _self.mediaMode : mediaMode // ignore: cast_nullable_to_non_nullable
as String,audienceNote: null == audienceNote ? _self.audienceNote : audienceNote // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,access: null == access ? _self.access : access // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,scheduledFor: freezed == scheduledFor ? _self.scheduledFor : scheduledFor // ignore: cast_nullable_to_non_nullable
as String?,isRecurring: null == isRecurring ? _self.isRecurring : isRecurring // ignore: cast_nullable_to_non_nullable
as bool,equipmentList: null == equipmentList ? _self.equipmentList : equipmentList // ignore: cast_nullable_to_non_nullable
as List<String>,coHosts: null == coHosts ? _self.coHosts : coHosts // ignore: cast_nullable_to_non_nullable
as List<String>,recordingConsent: freezed == recordingConsent ? _self.recordingConsent : recordingConsent // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [StartLivePayload].
extension StartLivePayloadPatterns on StartLivePayload {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StartLivePayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StartLivePayload() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StartLivePayload value)  $default,){
final _that = this;
switch (_that) {
case _StartLivePayload():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StartLivePayload value)?  $default,){
final _that = this;
switch (_that) {
case _StartLivePayload() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String title, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode, @JsonKey(name: 'audience_note')  String audienceNote,  String category, @JsonKey(name: 'content_rating')  String contentRating,  String access, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'scheduled_for')  String? scheduledFor, @JsonKey(name: 'is_recurring')  bool isRecurring, @JsonKey(name: 'equipment_list')  List<String> equipmentList, @JsonKey(name: 'co_hosts')  List<String> coHosts, @JsonKey(name: 'recording_consent')  String? recordingConsent)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StartLivePayload() when $default != null:
return $default(_that.title,_that.liveType,_that.mediaMode,_that.audienceNote,_that.category,_that.contentRating,_that.access,_that.gymId,_that.scheduledFor,_that.isRecurring,_that.equipmentList,_that.coHosts,_that.recordingConsent);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String title, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode, @JsonKey(name: 'audience_note')  String audienceNote,  String category, @JsonKey(name: 'content_rating')  String contentRating,  String access, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'scheduled_for')  String? scheduledFor, @JsonKey(name: 'is_recurring')  bool isRecurring, @JsonKey(name: 'equipment_list')  List<String> equipmentList, @JsonKey(name: 'co_hosts')  List<String> coHosts, @JsonKey(name: 'recording_consent')  String? recordingConsent)  $default,) {final _that = this;
switch (_that) {
case _StartLivePayload():
return $default(_that.title,_that.liveType,_that.mediaMode,_that.audienceNote,_that.category,_that.contentRating,_that.access,_that.gymId,_that.scheduledFor,_that.isRecurring,_that.equipmentList,_that.coHosts,_that.recordingConsent);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String title, @JsonKey(name: 'live_type')  String liveType, @JsonKey(name: 'media_mode')  String mediaMode, @JsonKey(name: 'audience_note')  String audienceNote,  String category, @JsonKey(name: 'content_rating')  String contentRating,  String access, @JsonKey(name: 'gym_id')  String? gymId, @JsonKey(name: 'scheduled_for')  String? scheduledFor, @JsonKey(name: 'is_recurring')  bool isRecurring, @JsonKey(name: 'equipment_list')  List<String> equipmentList, @JsonKey(name: 'co_hosts')  List<String> coHosts, @JsonKey(name: 'recording_consent')  String? recordingConsent)?  $default,) {final _that = this;
switch (_that) {
case _StartLivePayload() when $default != null:
return $default(_that.title,_that.liveType,_that.mediaMode,_that.audienceNote,_that.category,_that.contentRating,_that.access,_that.gymId,_that.scheduledFor,_that.isRecurring,_that.equipmentList,_that.coHosts,_that.recordingConsent);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StartLivePayload implements StartLivePayload {
  const _StartLivePayload({this.title = '', @JsonKey(name: 'live_type') this.liveType = 'open_sweat', @JsonKey(name: 'media_mode') this.mediaMode = 'host_video', @JsonKey(name: 'audience_note') this.audienceNote = '', this.category = 'strength', @JsonKey(name: 'content_rating') this.contentRating = 'general', this.access = 'public', @JsonKey(name: 'gym_id') this.gymId, @JsonKey(name: 'scheduled_for') this.scheduledFor, @JsonKey(name: 'is_recurring') this.isRecurring = false, @JsonKey(name: 'equipment_list') final  List<String> equipmentList = const <String>[], @JsonKey(name: 'co_hosts') final  List<String> coHosts = const <String>[], @JsonKey(name: 'recording_consent') this.recordingConsent}): _equipmentList = equipmentList,_coHosts = coHosts;
  factory _StartLivePayload.fromJson(Map<String, dynamic> json) => _$StartLivePayloadFromJson(json);

@override@JsonKey() final  String title;
@override@JsonKey(name: 'live_type') final  String liveType;
@override@JsonKey(name: 'media_mode') final  String mediaMode;
@override@JsonKey(name: 'audience_note') final  String audienceNote;
@override@JsonKey() final  String category;
@override@JsonKey(name: 'content_rating') final  String contentRating;
@override@JsonKey() final  String access;
@override@JsonKey(name: 'gym_id') final  String? gymId;
@override@JsonKey(name: 'scheduled_for') final  String? scheduledFor;
@override@JsonKey(name: 'is_recurring') final  bool isRecurring;
 final  List<String> _equipmentList;
@override@JsonKey(name: 'equipment_list') List<String> get equipmentList {
  if (_equipmentList is EqualUnmodifiableListView) return _equipmentList;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_equipmentList);
}

 final  List<String> _coHosts;
@override@JsonKey(name: 'co_hosts') List<String> get coHosts {
  if (_coHosts is EqualUnmodifiableListView) return _coHosts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_coHosts);
}

@override@JsonKey(name: 'recording_consent') final  String? recordingConsent;

/// Create a copy of StartLivePayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StartLivePayloadCopyWith<_StartLivePayload> get copyWith => __$StartLivePayloadCopyWithImpl<_StartLivePayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StartLivePayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StartLivePayload&&(identical(other.title, title) || other.title == title)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.mediaMode, mediaMode) || other.mediaMode == mediaMode)&&(identical(other.audienceNote, audienceNote) || other.audienceNote == audienceNote)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.access, access) || other.access == access)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.scheduledFor, scheduledFor) || other.scheduledFor == scheduledFor)&&(identical(other.isRecurring, isRecurring) || other.isRecurring == isRecurring)&&const DeepCollectionEquality().equals(other._equipmentList, _equipmentList)&&const DeepCollectionEquality().equals(other._coHosts, _coHosts)&&(identical(other.recordingConsent, recordingConsent) || other.recordingConsent == recordingConsent));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,title,liveType,mediaMode,audienceNote,category,contentRating,access,gymId,scheduledFor,isRecurring,const DeepCollectionEquality().hash(_equipmentList),const DeepCollectionEquality().hash(_coHosts),recordingConsent);

@override
String toString() {
  return 'StartLivePayload(title: $title, liveType: $liveType, mediaMode: $mediaMode, audienceNote: $audienceNote, category: $category, contentRating: $contentRating, access: $access, gymId: $gymId, scheduledFor: $scheduledFor, isRecurring: $isRecurring, equipmentList: $equipmentList, coHosts: $coHosts, recordingConsent: $recordingConsent)';
}


}

/// @nodoc
abstract mixin class _$StartLivePayloadCopyWith<$Res> implements $StartLivePayloadCopyWith<$Res> {
  factory _$StartLivePayloadCopyWith(_StartLivePayload value, $Res Function(_StartLivePayload) _then) = __$StartLivePayloadCopyWithImpl;
@override @useResult
$Res call({
 String title,@JsonKey(name: 'live_type') String liveType,@JsonKey(name: 'media_mode') String mediaMode,@JsonKey(name: 'audience_note') String audienceNote, String category,@JsonKey(name: 'content_rating') String contentRating, String access,@JsonKey(name: 'gym_id') String? gymId,@JsonKey(name: 'scheduled_for') String? scheduledFor,@JsonKey(name: 'is_recurring') bool isRecurring,@JsonKey(name: 'equipment_list') List<String> equipmentList,@JsonKey(name: 'co_hosts') List<String> coHosts,@JsonKey(name: 'recording_consent') String? recordingConsent
});




}
/// @nodoc
class __$StartLivePayloadCopyWithImpl<$Res>
    implements _$StartLivePayloadCopyWith<$Res> {
  __$StartLivePayloadCopyWithImpl(this._self, this._then);

  final _StartLivePayload _self;
  final $Res Function(_StartLivePayload) _then;

/// Create a copy of StartLivePayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? title = null,Object? liveType = null,Object? mediaMode = null,Object? audienceNote = null,Object? category = null,Object? contentRating = null,Object? access = null,Object? gymId = freezed,Object? scheduledFor = freezed,Object? isRecurring = null,Object? equipmentList = null,Object? coHosts = null,Object? recordingConsent = freezed,}) {
  return _then(_StartLivePayload(
title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,mediaMode: null == mediaMode ? _self.mediaMode : mediaMode // ignore: cast_nullable_to_non_nullable
as String,audienceNote: null == audienceNote ? _self.audienceNote : audienceNote // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,access: null == access ? _self.access : access // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,scheduledFor: freezed == scheduledFor ? _self.scheduledFor : scheduledFor // ignore: cast_nullable_to_non_nullable
as String?,isRecurring: null == isRecurring ? _self.isRecurring : isRecurring // ignore: cast_nullable_to_non_nullable
as bool,equipmentList: null == equipmentList ? _self._equipmentList : equipmentList // ignore: cast_nullable_to_non_nullable
as List<String>,coHosts: null == coHosts ? _self._coHosts : coHosts // ignore: cast_nullable_to_non_nullable
as List<String>,recordingConsent: freezed == recordingConsent ? _self.recordingConsent : recordingConsent // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$RandomDropPayload {

 String get activityType; int get duration; String? get fee;
/// Create a copy of RandomDropPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RandomDropPayloadCopyWith<RandomDropPayload> get copyWith => _$RandomDropPayloadCopyWithImpl<RandomDropPayload>(this as RandomDropPayload, _$identity);

  /// Serializes this RandomDropPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RandomDropPayload&&(identical(other.activityType, activityType) || other.activityType == activityType)&&(identical(other.duration, duration) || other.duration == duration)&&(identical(other.fee, fee) || other.fee == fee));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,activityType,duration,fee);

@override
String toString() {
  return 'RandomDropPayload(activityType: $activityType, duration: $duration, fee: $fee)';
}


}

/// @nodoc
abstract mixin class $RandomDropPayloadCopyWith<$Res>  {
  factory $RandomDropPayloadCopyWith(RandomDropPayload value, $Res Function(RandomDropPayload) _then) = _$RandomDropPayloadCopyWithImpl;
@useResult
$Res call({
 String activityType, int duration, String? fee
});




}
/// @nodoc
class _$RandomDropPayloadCopyWithImpl<$Res>
    implements $RandomDropPayloadCopyWith<$Res> {
  _$RandomDropPayloadCopyWithImpl(this._self, this._then);

  final RandomDropPayload _self;
  final $Res Function(RandomDropPayload) _then;

/// Create a copy of RandomDropPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? activityType = null,Object? duration = null,Object? fee = freezed,}) {
  return _then(_self.copyWith(
activityType: null == activityType ? _self.activityType : activityType // ignore: cast_nullable_to_non_nullable
as String,duration: null == duration ? _self.duration : duration // ignore: cast_nullable_to_non_nullable
as int,fee: freezed == fee ? _self.fee : fee // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [RandomDropPayload].
extension RandomDropPayloadPatterns on RandomDropPayload {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RandomDropPayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RandomDropPayload() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RandomDropPayload value)  $default,){
final _that = this;
switch (_that) {
case _RandomDropPayload():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RandomDropPayload value)?  $default,){
final _that = this;
switch (_that) {
case _RandomDropPayload() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String activityType,  int duration,  String? fee)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RandomDropPayload() when $default != null:
return $default(_that.activityType,_that.duration,_that.fee);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String activityType,  int duration,  String? fee)  $default,) {final _that = this;
switch (_that) {
case _RandomDropPayload():
return $default(_that.activityType,_that.duration,_that.fee);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String activityType,  int duration,  String? fee)?  $default,) {final _that = this;
switch (_that) {
case _RandomDropPayload() when $default != null:
return $default(_that.activityType,_that.duration,_that.fee);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RandomDropPayload implements RandomDropPayload {
  const _RandomDropPayload({required this.activityType, required this.duration, this.fee});
  factory _RandomDropPayload.fromJson(Map<String, dynamic> json) => _$RandomDropPayloadFromJson(json);

@override final  String activityType;
@override final  int duration;
@override final  String? fee;

/// Create a copy of RandomDropPayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RandomDropPayloadCopyWith<_RandomDropPayload> get copyWith => __$RandomDropPayloadCopyWithImpl<_RandomDropPayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RandomDropPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RandomDropPayload&&(identical(other.activityType, activityType) || other.activityType == activityType)&&(identical(other.duration, duration) || other.duration == duration)&&(identical(other.fee, fee) || other.fee == fee));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,activityType,duration,fee);

@override
String toString() {
  return 'RandomDropPayload(activityType: $activityType, duration: $duration, fee: $fee)';
}


}

/// @nodoc
abstract mixin class _$RandomDropPayloadCopyWith<$Res> implements $RandomDropPayloadCopyWith<$Res> {
  factory _$RandomDropPayloadCopyWith(_RandomDropPayload value, $Res Function(_RandomDropPayload) _then) = __$RandomDropPayloadCopyWithImpl;
@override @useResult
$Res call({
 String activityType, int duration, String? fee
});




}
/// @nodoc
class __$RandomDropPayloadCopyWithImpl<$Res>
    implements _$RandomDropPayloadCopyWith<$Res> {
  __$RandomDropPayloadCopyWithImpl(this._self, this._then);

  final _RandomDropPayload _self;
  final $Res Function(_RandomDropPayload) _then;

/// Create a copy of RandomDropPayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? activityType = null,Object? duration = null,Object? fee = freezed,}) {
  return _then(_RandomDropPayload(
activityType: null == activityType ? _self.activityType : activityType // ignore: cast_nullable_to_non_nullable
as String,duration: null == duration ? _self.duration : duration // ignore: cast_nullable_to_non_nullable
as int,fee: freezed == fee ? _self.fee : fee // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$RandomDropStatus {

 String get status;@JsonKey(name: 'timeout_seconds') int get timeoutSeconds;@JsonKey(name: 'live_id') String? get liveId; LiveCredentials? get credentials;
/// Create a copy of RandomDropStatus
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RandomDropStatusCopyWith<RandomDropStatus> get copyWith => _$RandomDropStatusCopyWithImpl<RandomDropStatus>(this as RandomDropStatus, _$identity);

  /// Serializes this RandomDropStatus to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RandomDropStatus&&(identical(other.status, status) || other.status == status)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds)&&(identical(other.liveId, liveId) || other.liveId == liveId)&&(identical(other.credentials, credentials) || other.credentials == credentials));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,status,timeoutSeconds,liveId,credentials);

@override
String toString() {
  return 'RandomDropStatus(status: $status, timeoutSeconds: $timeoutSeconds, liveId: $liveId, credentials: $credentials)';
}


}

/// @nodoc
abstract mixin class $RandomDropStatusCopyWith<$Res>  {
  factory $RandomDropStatusCopyWith(RandomDropStatus value, $Res Function(RandomDropStatus) _then) = _$RandomDropStatusCopyWithImpl;
@useResult
$Res call({
 String status,@JsonKey(name: 'timeout_seconds') int timeoutSeconds,@JsonKey(name: 'live_id') String? liveId, LiveCredentials? credentials
});


$LiveCredentialsCopyWith<$Res>? get credentials;

}
/// @nodoc
class _$RandomDropStatusCopyWithImpl<$Res>
    implements $RandomDropStatusCopyWith<$Res> {
  _$RandomDropStatusCopyWithImpl(this._self, this._then);

  final RandomDropStatus _self;
  final $Res Function(RandomDropStatus) _then;

/// Create a copy of RandomDropStatus
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? timeoutSeconds = null,Object? liveId = freezed,Object? credentials = freezed,}) {
  return _then(_self.copyWith(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,timeoutSeconds: null == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int,liveId: freezed == liveId ? _self.liveId : liveId // ignore: cast_nullable_to_non_nullable
as String?,credentials: freezed == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials?,
  ));
}
/// Create a copy of RandomDropStatus
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res>? get credentials {
    if (_self.credentials == null) {
    return null;
  }

  return $LiveCredentialsCopyWith<$Res>(_self.credentials!, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// Adds pattern-matching-related methods to [RandomDropStatus].
extension RandomDropStatusPatterns on RandomDropStatus {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RandomDropStatus value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RandomDropStatus() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RandomDropStatus value)  $default,){
final _that = this;
switch (_that) {
case _RandomDropStatus():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RandomDropStatus value)?  $default,){
final _that = this;
switch (_that) {
case _RandomDropStatus() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String status, @JsonKey(name: 'timeout_seconds')  int timeoutSeconds, @JsonKey(name: 'live_id')  String? liveId,  LiveCredentials? credentials)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RandomDropStatus() when $default != null:
return $default(_that.status,_that.timeoutSeconds,_that.liveId,_that.credentials);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String status, @JsonKey(name: 'timeout_seconds')  int timeoutSeconds, @JsonKey(name: 'live_id')  String? liveId,  LiveCredentials? credentials)  $default,) {final _that = this;
switch (_that) {
case _RandomDropStatus():
return $default(_that.status,_that.timeoutSeconds,_that.liveId,_that.credentials);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String status, @JsonKey(name: 'timeout_seconds')  int timeoutSeconds, @JsonKey(name: 'live_id')  String? liveId,  LiveCredentials? credentials)?  $default,) {final _that = this;
switch (_that) {
case _RandomDropStatus() when $default != null:
return $default(_that.status,_that.timeoutSeconds,_that.liveId,_that.credentials);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RandomDropStatus implements RandomDropStatus {
  const _RandomDropStatus({this.status = 'not_searching', @JsonKey(name: 'timeout_seconds') this.timeoutSeconds = 0, @JsonKey(name: 'live_id') this.liveId, this.credentials});
  factory _RandomDropStatus.fromJson(Map<String, dynamic> json) => _$RandomDropStatusFromJson(json);

@override@JsonKey() final  String status;
@override@JsonKey(name: 'timeout_seconds') final  int timeoutSeconds;
@override@JsonKey(name: 'live_id') final  String? liveId;
@override final  LiveCredentials? credentials;

/// Create a copy of RandomDropStatus
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RandomDropStatusCopyWith<_RandomDropStatus> get copyWith => __$RandomDropStatusCopyWithImpl<_RandomDropStatus>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RandomDropStatusToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RandomDropStatus&&(identical(other.status, status) || other.status == status)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds)&&(identical(other.liveId, liveId) || other.liveId == liveId)&&(identical(other.credentials, credentials) || other.credentials == credentials));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,status,timeoutSeconds,liveId,credentials);

@override
String toString() {
  return 'RandomDropStatus(status: $status, timeoutSeconds: $timeoutSeconds, liveId: $liveId, credentials: $credentials)';
}


}

/// @nodoc
abstract mixin class _$RandomDropStatusCopyWith<$Res> implements $RandomDropStatusCopyWith<$Res> {
  factory _$RandomDropStatusCopyWith(_RandomDropStatus value, $Res Function(_RandomDropStatus) _then) = __$RandomDropStatusCopyWithImpl;
@override @useResult
$Res call({
 String status,@JsonKey(name: 'timeout_seconds') int timeoutSeconds,@JsonKey(name: 'live_id') String? liveId, LiveCredentials? credentials
});


@override $LiveCredentialsCopyWith<$Res>? get credentials;

}
/// @nodoc
class __$RandomDropStatusCopyWithImpl<$Res>
    implements _$RandomDropStatusCopyWith<$Res> {
  __$RandomDropStatusCopyWithImpl(this._self, this._then);

  final _RandomDropStatus _self;
  final $Res Function(_RandomDropStatus) _then;

/// Create a copy of RandomDropStatus
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? timeoutSeconds = null,Object? liveId = freezed,Object? credentials = freezed,}) {
  return _then(_RandomDropStatus(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,timeoutSeconds: null == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int,liveId: freezed == liveId ? _self.liveId : liveId // ignore: cast_nullable_to_non_nullable
as String?,credentials: freezed == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials?,
  ));
}

/// Create a copy of RandomDropStatus
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res>? get credentials {
    if (_self.credentials == null) {
    return null;
  }

  return $LiveCredentialsCopyWith<$Res>(_self.credentials!, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// @nodoc
mixin _$JoinLiveResponse {

 LiveCredentials get credentials; String get liveType; String get hostName;
/// Create a copy of JoinLiveResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JoinLiveResponseCopyWith<JoinLiveResponse> get copyWith => _$JoinLiveResponseCopyWithImpl<JoinLiveResponse>(this as JoinLiveResponse, _$identity);

  /// Serializes this JoinLiveResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JoinLiveResponse&&(identical(other.credentials, credentials) || other.credentials == credentials)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.hostName, hostName) || other.hostName == hostName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,credentials,liveType,hostName);

@override
String toString() {
  return 'JoinLiveResponse(credentials: $credentials, liveType: $liveType, hostName: $hostName)';
}


}

/// @nodoc
abstract mixin class $JoinLiveResponseCopyWith<$Res>  {
  factory $JoinLiveResponseCopyWith(JoinLiveResponse value, $Res Function(JoinLiveResponse) _then) = _$JoinLiveResponseCopyWithImpl;
@useResult
$Res call({
 LiveCredentials credentials, String liveType, String hostName
});


$LiveCredentialsCopyWith<$Res> get credentials;

}
/// @nodoc
class _$JoinLiveResponseCopyWithImpl<$Res>
    implements $JoinLiveResponseCopyWith<$Res> {
  _$JoinLiveResponseCopyWithImpl(this._self, this._then);

  final JoinLiveResponse _self;
  final $Res Function(JoinLiveResponse) _then;

/// Create a copy of JoinLiveResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? credentials = null,Object? liveType = null,Object? hostName = null,}) {
  return _then(_self.copyWith(
credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,hostName: null == hostName ? _self.hostName : hostName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of JoinLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res> get credentials {
  
  return $LiveCredentialsCopyWith<$Res>(_self.credentials, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// Adds pattern-matching-related methods to [JoinLiveResponse].
extension JoinLiveResponsePatterns on JoinLiveResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _JoinLiveResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _JoinLiveResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _JoinLiveResponse value)  $default,){
final _that = this;
switch (_that) {
case _JoinLiveResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _JoinLiveResponse value)?  $default,){
final _that = this;
switch (_that) {
case _JoinLiveResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( LiveCredentials credentials,  String liveType,  String hostName)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _JoinLiveResponse() when $default != null:
return $default(_that.credentials,_that.liveType,_that.hostName);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( LiveCredentials credentials,  String liveType,  String hostName)  $default,) {final _that = this;
switch (_that) {
case _JoinLiveResponse():
return $default(_that.credentials,_that.liveType,_that.hostName);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( LiveCredentials credentials,  String liveType,  String hostName)?  $default,) {final _that = this;
switch (_that) {
case _JoinLiveResponse() when $default != null:
return $default(_that.credentials,_that.liveType,_that.hostName);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _JoinLiveResponse implements JoinLiveResponse {
  const _JoinLiveResponse({required this.credentials, this.liveType = '', this.hostName = ''});
  factory _JoinLiveResponse.fromJson(Map<String, dynamic> json) => _$JoinLiveResponseFromJson(json);

@override final  LiveCredentials credentials;
@override@JsonKey() final  String liveType;
@override@JsonKey() final  String hostName;

/// Create a copy of JoinLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$JoinLiveResponseCopyWith<_JoinLiveResponse> get copyWith => __$JoinLiveResponseCopyWithImpl<_JoinLiveResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$JoinLiveResponseToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _JoinLiveResponse&&(identical(other.credentials, credentials) || other.credentials == credentials)&&(identical(other.liveType, liveType) || other.liveType == liveType)&&(identical(other.hostName, hostName) || other.hostName == hostName));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,credentials,liveType,hostName);

@override
String toString() {
  return 'JoinLiveResponse(credentials: $credentials, liveType: $liveType, hostName: $hostName)';
}


}

/// @nodoc
abstract mixin class _$JoinLiveResponseCopyWith<$Res> implements $JoinLiveResponseCopyWith<$Res> {
  factory _$JoinLiveResponseCopyWith(_JoinLiveResponse value, $Res Function(_JoinLiveResponse) _then) = __$JoinLiveResponseCopyWithImpl;
@override @useResult
$Res call({
 LiveCredentials credentials, String liveType, String hostName
});


@override $LiveCredentialsCopyWith<$Res> get credentials;

}
/// @nodoc
class __$JoinLiveResponseCopyWithImpl<$Res>
    implements _$JoinLiveResponseCopyWith<$Res> {
  __$JoinLiveResponseCopyWithImpl(this._self, this._then);

  final _JoinLiveResponse _self;
  final $Res Function(_JoinLiveResponse) _then;

/// Create a copy of JoinLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? credentials = null,Object? liveType = null,Object? hostName = null,}) {
  return _then(_JoinLiveResponse(
credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials,liveType: null == liveType ? _self.liveType : liveType // ignore: cast_nullable_to_non_nullable
as String,hostName: null == hostName ? _self.hostName : hostName // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of JoinLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res> get credentials {
  
  return $LiveCredentialsCopyWith<$Res>(_self.credentials, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// @nodoc
mixin _$StartLiveResponse {

 BuddyLive get live; LiveCredentials get credentials;
/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StartLiveResponseCopyWith<StartLiveResponse> get copyWith => _$StartLiveResponseCopyWithImpl<StartLiveResponse>(this as StartLiveResponse, _$identity);

  /// Serializes this StartLiveResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StartLiveResponse&&(identical(other.live, live) || other.live == live)&&(identical(other.credentials, credentials) || other.credentials == credentials));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,live,credentials);

@override
String toString() {
  return 'StartLiveResponse(live: $live, credentials: $credentials)';
}


}

/// @nodoc
abstract mixin class $StartLiveResponseCopyWith<$Res>  {
  factory $StartLiveResponseCopyWith(StartLiveResponse value, $Res Function(StartLiveResponse) _then) = _$StartLiveResponseCopyWithImpl;
@useResult
$Res call({
 BuddyLive live, LiveCredentials credentials
});


$BuddyLiveCopyWith<$Res> get live;$LiveCredentialsCopyWith<$Res> get credentials;

}
/// @nodoc
class _$StartLiveResponseCopyWithImpl<$Res>
    implements $StartLiveResponseCopyWith<$Res> {
  _$StartLiveResponseCopyWithImpl(this._self, this._then);

  final StartLiveResponse _self;
  final $Res Function(StartLiveResponse) _then;

/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? live = null,Object? credentials = null,}) {
  return _then(_self.copyWith(
live: null == live ? _self.live : live // ignore: cast_nullable_to_non_nullable
as BuddyLive,credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials,
  ));
}
/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BuddyLiveCopyWith<$Res> get live {
  
  return $BuddyLiveCopyWith<$Res>(_self.live, (value) {
    return _then(_self.copyWith(live: value));
  });
}/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res> get credentials {
  
  return $LiveCredentialsCopyWith<$Res>(_self.credentials, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}


/// Adds pattern-matching-related methods to [StartLiveResponse].
extension StartLiveResponsePatterns on StartLiveResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StartLiveResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StartLiveResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StartLiveResponse value)  $default,){
final _that = this;
switch (_that) {
case _StartLiveResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StartLiveResponse value)?  $default,){
final _that = this;
switch (_that) {
case _StartLiveResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( BuddyLive live,  LiveCredentials credentials)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StartLiveResponse() when $default != null:
return $default(_that.live,_that.credentials);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( BuddyLive live,  LiveCredentials credentials)  $default,) {final _that = this;
switch (_that) {
case _StartLiveResponse():
return $default(_that.live,_that.credentials);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( BuddyLive live,  LiveCredentials credentials)?  $default,) {final _that = this;
switch (_that) {
case _StartLiveResponse() when $default != null:
return $default(_that.live,_that.credentials);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StartLiveResponse implements StartLiveResponse {
  const _StartLiveResponse({required this.live, required this.credentials});
  factory _StartLiveResponse.fromJson(Map<String, dynamic> json) => _$StartLiveResponseFromJson(json);

@override final  BuddyLive live;
@override final  LiveCredentials credentials;

/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StartLiveResponseCopyWith<_StartLiveResponse> get copyWith => __$StartLiveResponseCopyWithImpl<_StartLiveResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StartLiveResponseToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StartLiveResponse&&(identical(other.live, live) || other.live == live)&&(identical(other.credentials, credentials) || other.credentials == credentials));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,live,credentials);

@override
String toString() {
  return 'StartLiveResponse(live: $live, credentials: $credentials)';
}


}

/// @nodoc
abstract mixin class _$StartLiveResponseCopyWith<$Res> implements $StartLiveResponseCopyWith<$Res> {
  factory _$StartLiveResponseCopyWith(_StartLiveResponse value, $Res Function(_StartLiveResponse) _then) = __$StartLiveResponseCopyWithImpl;
@override @useResult
$Res call({
 BuddyLive live, LiveCredentials credentials
});


@override $BuddyLiveCopyWith<$Res> get live;@override $LiveCredentialsCopyWith<$Res> get credentials;

}
/// @nodoc
class __$StartLiveResponseCopyWithImpl<$Res>
    implements _$StartLiveResponseCopyWith<$Res> {
  __$StartLiveResponseCopyWithImpl(this._self, this._then);

  final _StartLiveResponse _self;
  final $Res Function(_StartLiveResponse) _then;

/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? live = null,Object? credentials = null,}) {
  return _then(_StartLiveResponse(
live: null == live ? _self.live : live // ignore: cast_nullable_to_non_nullable
as BuddyLive,credentials: null == credentials ? _self.credentials : credentials // ignore: cast_nullable_to_non_nullable
as LiveCredentials,
  ));
}

/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BuddyLiveCopyWith<$Res> get live {
  
  return $BuddyLiveCopyWith<$Res>(_self.live, (value) {
    return _then(_self.copyWith(live: value));
  });
}/// Create a copy of StartLiveResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LiveCredentialsCopyWith<$Res> get credentials {
  
  return $LiveCredentialsCopyWith<$Res>(_self.credentials, (value) {
    return _then(_self.copyWith(credentials: value));
  });
}
}

// dart format on
