// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'gym.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OwnerData {

@JsonKey(name: 'user_id', fromJson: _strId) String get userId;@JsonKey(fromJson: _str) String get username;@JsonKey(name: 'display_name', fromJson: _str) String get displayName;@JsonKey(name: 'avatar_url', fromJson: _str) String get avatarUrl;@JsonKey(fromJson: _str) String get role;
/// Create a copy of OwnerData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OwnerDataCopyWith<OwnerData> get copyWith => _$OwnerDataCopyWithImpl<OwnerData>(this as OwnerData, _$identity);

  /// Serializes this OwnerData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OwnerData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.role, role) || other.role == role));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,role);

@override
String toString() {
  return 'OwnerData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, role: $role)';
}


}

/// @nodoc
abstract mixin class $OwnerDataCopyWith<$Res>  {
  factory $OwnerDataCopyWith(OwnerData value, $Res Function(OwnerData) _then) = _$OwnerDataCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id', fromJson: _strId) String userId,@JsonKey(fromJson: _str) String username,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(name: 'avatar_url', fromJson: _str) String avatarUrl,@JsonKey(fromJson: _str) String role
});




}
/// @nodoc
class _$OwnerDataCopyWithImpl<$Res>
    implements $OwnerDataCopyWith<$Res> {
  _$OwnerDataCopyWithImpl(this._self, this._then);

  final OwnerData _self;
  final $Res Function(OwnerData) _then;

/// Create a copy of OwnerData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? role = null,}) {
  return _then(_self.copyWith(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [OwnerData].
extension OwnerDataPatterns on OwnerData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OwnerData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OwnerData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OwnerData value)  $default,){
final _that = this;
switch (_that) {
case _OwnerData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OwnerData value)?  $default,){
final _that = this;
switch (_that) {
case _OwnerData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl, @JsonKey(fromJson: _str)  String role)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OwnerData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.role);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl, @JsonKey(fromJson: _str)  String role)  $default,) {final _that = this;
switch (_that) {
case _OwnerData():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.role);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl, @JsonKey(fromJson: _str)  String role)?  $default,) {final _that = this;
switch (_that) {
case _OwnerData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.role);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OwnerData implements OwnerData {
  const _OwnerData({@JsonKey(name: 'user_id', fromJson: _strId) required this.userId, @JsonKey(fromJson: _str) required this.username, @JsonKey(name: 'display_name', fromJson: _str) required this.displayName, @JsonKey(name: 'avatar_url', fromJson: _str) required this.avatarUrl, @JsonKey(fromJson: _str) required this.role});
  factory _OwnerData.fromJson(Map<String, dynamic> json) => _$OwnerDataFromJson(json);

@override@JsonKey(name: 'user_id', fromJson: _strId) final  String userId;
@override@JsonKey(fromJson: _str) final  String username;
@override@JsonKey(name: 'display_name', fromJson: _str) final  String displayName;
@override@JsonKey(name: 'avatar_url', fromJson: _str) final  String avatarUrl;
@override@JsonKey(fromJson: _str) final  String role;

/// Create a copy of OwnerData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OwnerDataCopyWith<_OwnerData> get copyWith => __$OwnerDataCopyWithImpl<_OwnerData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OwnerDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OwnerData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.role, role) || other.role == role));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,role);

@override
String toString() {
  return 'OwnerData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, role: $role)';
}


}

/// @nodoc
abstract mixin class _$OwnerDataCopyWith<$Res> implements $OwnerDataCopyWith<$Res> {
  factory _$OwnerDataCopyWith(_OwnerData value, $Res Function(_OwnerData) _then) = __$OwnerDataCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id', fromJson: _strId) String userId,@JsonKey(fromJson: _str) String username,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(name: 'avatar_url', fromJson: _str) String avatarUrl,@JsonKey(fromJson: _str) String role
});




}
/// @nodoc
class __$OwnerDataCopyWithImpl<$Res>
    implements _$OwnerDataCopyWith<$Res> {
  __$OwnerDataCopyWithImpl(this._self, this._then);

  final _OwnerData _self;
  final $Res Function(_OwnerData) _then;

/// Create a copy of OwnerData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? role = null,}) {
  return _then(_OwnerData(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$MemberData {

@JsonKey(name: 'user_id', fromJson: _strId) String get userId;@JsonKey(fromJson: _str) String get username;@JsonKey(name: 'display_name', fromJson: _str) String get displayName;@JsonKey(name: 'avatar_url', fromJson: _str) String get avatarUrl;@JsonKey(name: 'verification_status', fromJson: _verificationStatus) String get verificationStatus;
/// Create a copy of MemberData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemberDataCopyWith<MemberData> get copyWith => _$MemberDataCopyWithImpl<MemberData>(this as MemberData, _$identity);

  /// Serializes this MemberData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MemberData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus);

@override
String toString() {
  return 'MemberData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus)';
}


}

/// @nodoc
abstract mixin class $MemberDataCopyWith<$Res>  {
  factory $MemberDataCopyWith(MemberData value, $Res Function(MemberData) _then) = _$MemberDataCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id', fromJson: _strId) String userId,@JsonKey(fromJson: _str) String username,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(name: 'avatar_url', fromJson: _str) String avatarUrl,@JsonKey(name: 'verification_status', fromJson: _verificationStatus) String verificationStatus
});




}
/// @nodoc
class _$MemberDataCopyWithImpl<$Res>
    implements $MemberDataCopyWith<$Res> {
  _$MemberDataCopyWithImpl(this._self, this._then);

  final MemberData _self;
  final $Res Function(MemberData) _then;

/// Create a copy of MemberData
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


/// Adds pattern-matching-related methods to [MemberData].
extension MemberDataPatterns on MemberData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MemberData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MemberData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MemberData value)  $default,){
final _that = this;
switch (_that) {
case _MemberData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MemberData value)?  $default,){
final _that = this;
switch (_that) {
case _MemberData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl, @JsonKey(name: 'verification_status', fromJson: _verificationStatus)  String verificationStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MemberData() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl, @JsonKey(name: 'verification_status', fromJson: _verificationStatus)  String verificationStatus)  $default,) {final _that = this;
switch (_that) {
case _MemberData():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl, @JsonKey(name: 'verification_status', fromJson: _verificationStatus)  String verificationStatus)?  $default,) {final _that = this;
switch (_that) {
case _MemberData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MemberData implements MemberData {
  const _MemberData({@JsonKey(name: 'user_id', fromJson: _strId) required this.userId, @JsonKey(fromJson: _str) required this.username, @JsonKey(name: 'display_name', fromJson: _str) required this.displayName, @JsonKey(name: 'avatar_url', fromJson: _str) required this.avatarUrl, @JsonKey(name: 'verification_status', fromJson: _verificationStatus) this.verificationStatus = 'none'});
  factory _MemberData.fromJson(Map<String, dynamic> json) => _$MemberDataFromJson(json);

@override@JsonKey(name: 'user_id', fromJson: _strId) final  String userId;
@override@JsonKey(fromJson: _str) final  String username;
@override@JsonKey(name: 'display_name', fromJson: _str) final  String displayName;
@override@JsonKey(name: 'avatar_url', fromJson: _str) final  String avatarUrl;
@override@JsonKey(name: 'verification_status', fromJson: _verificationStatus) final  String verificationStatus;

/// Create a copy of MemberData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MemberDataCopyWith<_MemberData> get copyWith => __$MemberDataCopyWithImpl<_MemberData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MemberDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _MemberData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus);

@override
String toString() {
  return 'MemberData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus)';
}


}

/// @nodoc
abstract mixin class _$MemberDataCopyWith<$Res> implements $MemberDataCopyWith<$Res> {
  factory _$MemberDataCopyWith(_MemberData value, $Res Function(_MemberData) _then) = __$MemberDataCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id', fromJson: _strId) String userId,@JsonKey(fromJson: _str) String username,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(name: 'avatar_url', fromJson: _str) String avatarUrl,@JsonKey(name: 'verification_status', fromJson: _verificationStatus) String verificationStatus
});




}
/// @nodoc
class __$MemberDataCopyWithImpl<$Res>
    implements _$MemberDataCopyWith<$Res> {
  __$MemberDataCopyWithImpl(this._self, this._then);

  final _MemberData _self;
  final $Res Function(_MemberData) _then;

/// Create a copy of MemberData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,}) {
  return _then(_MemberData(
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
mixin _$GymCategory {

@JsonKey(fromJson: _strId, toJson: _idToJson) String get id;@JsonKey(fromJson: _str) String get name;@JsonKey(name: 'display_name', fromJson: _str) String get displayName;@JsonKey(fromJson: _str) String get icon;@JsonKey(name: 'is_active', fromJson: _bool) bool get isActive;
/// Create a copy of GymCategory
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymCategoryCopyWith<GymCategory> get copyWith => _$GymCategoryCopyWithImpl<GymCategory>(this as GymCategory, _$identity);

  /// Serializes this GymCategory to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymCategory&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.isActive, isActive) || other.isActive == isActive));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,displayName,icon,isActive);

@override
String toString() {
  return 'GymCategory(id: $id, name: $name, displayName: $displayName, icon: $icon, isActive: $isActive)';
}


}

/// @nodoc
abstract mixin class $GymCategoryCopyWith<$Res>  {
  factory $GymCategoryCopyWith(GymCategory value, $Res Function(GymCategory) _then) = _$GymCategoryCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId, toJson: _idToJson) String id,@JsonKey(fromJson: _str) String name,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(fromJson: _str) String icon,@JsonKey(name: 'is_active', fromJson: _bool) bool isActive
});




}
/// @nodoc
class _$GymCategoryCopyWithImpl<$Res>
    implements $GymCategoryCopyWith<$Res> {
  _$GymCategoryCopyWithImpl(this._self, this._then);

  final GymCategory _self;
  final $Res Function(GymCategory) _then;

/// Create a copy of GymCategory
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? displayName = null,Object? icon = null,Object? isActive = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,icon: null == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [GymCategory].
extension GymCategoryPatterns on GymCategory {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymCategory value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymCategory() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymCategory value)  $default,){
final _that = this;
switch (_that) {
case _GymCategory():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymCategory value)?  $default,){
final _that = this;
switch (_that) {
case _GymCategory() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId, toJson: _idToJson)  String id, @JsonKey(fromJson: _str)  String name, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(fromJson: _str)  String icon, @JsonKey(name: 'is_active', fromJson: _bool)  bool isActive)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymCategory() when $default != null:
return $default(_that.id,_that.name,_that.displayName,_that.icon,_that.isActive);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId, toJson: _idToJson)  String id, @JsonKey(fromJson: _str)  String name, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(fromJson: _str)  String icon, @JsonKey(name: 'is_active', fromJson: _bool)  bool isActive)  $default,) {final _that = this;
switch (_that) {
case _GymCategory():
return $default(_that.id,_that.name,_that.displayName,_that.icon,_that.isActive);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId, toJson: _idToJson)  String id, @JsonKey(fromJson: _str)  String name, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(fromJson: _str)  String icon, @JsonKey(name: 'is_active', fromJson: _bool)  bool isActive)?  $default,) {final _that = this;
switch (_that) {
case _GymCategory() when $default != null:
return $default(_that.id,_that.name,_that.displayName,_that.icon,_that.isActive);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymCategory implements GymCategory {
  const _GymCategory({@JsonKey(fromJson: _strId, toJson: _idToJson) required this.id, @JsonKey(fromJson: _str) required this.name, @JsonKey(name: 'display_name', fromJson: _str) required this.displayName, @JsonKey(fromJson: _str) this.icon = '', @JsonKey(name: 'is_active', fromJson: _bool) this.isActive = true});
  factory _GymCategory.fromJson(Map<String, dynamic> json) => _$GymCategoryFromJson(json);

@override@JsonKey(fromJson: _strId, toJson: _idToJson) final  String id;
@override@JsonKey(fromJson: _str) final  String name;
@override@JsonKey(name: 'display_name', fromJson: _str) final  String displayName;
@override@JsonKey(fromJson: _str) final  String icon;
@override@JsonKey(name: 'is_active', fromJson: _bool) final  bool isActive;

/// Create a copy of GymCategory
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymCategoryCopyWith<_GymCategory> get copyWith => __$GymCategoryCopyWithImpl<_GymCategory>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymCategoryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymCategory&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.icon, icon) || other.icon == icon)&&(identical(other.isActive, isActive) || other.isActive == isActive));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,displayName,icon,isActive);

@override
String toString() {
  return 'GymCategory(id: $id, name: $name, displayName: $displayName, icon: $icon, isActive: $isActive)';
}


}

/// @nodoc
abstract mixin class _$GymCategoryCopyWith<$Res> implements $GymCategoryCopyWith<$Res> {
  factory _$GymCategoryCopyWith(_GymCategory value, $Res Function(_GymCategory) _then) = __$GymCategoryCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId, toJson: _idToJson) String id,@JsonKey(fromJson: _str) String name,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(fromJson: _str) String icon,@JsonKey(name: 'is_active', fromJson: _bool) bool isActive
});




}
/// @nodoc
class __$GymCategoryCopyWithImpl<$Res>
    implements _$GymCategoryCopyWith<$Res> {
  __$GymCategoryCopyWithImpl(this._self, this._then);

  final _GymCategory _self;
  final $Res Function(_GymCategory) _then;

/// Create a copy of GymCategory
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? displayName = null,Object? icon = null,Object? isActive = null,}) {
  return _then(_GymCategory(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,icon: null == icon ? _self.icon : icon // ignore: cast_nullable_to_non_nullable
as String,isActive: null == isActive ? _self.isActive : isActive // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$GymCategoryPricing {

@JsonKey(fromJson: _optStr) String? get id;@JsonKey(fromJson: _strId, toJson: _idToJson) String get category;@JsonKey(name: 'category_name', fromJson: _optStr) String? get categoryName;@JsonKey(name: 'fee_per_day', fromJson: _optDouble) double? get feePerDay;@JsonKey(name: 'fee_per_week', fromJson: _optDouble) double? get feePerWeek;@JsonKey(name: 'fee_per_month', fromJson: _optDouble) double? get feePerMonth;@JsonKey(name: 'fee_per_year', fromJson: _optDouble) double? get feePerYear;@JsonKey(name: 'is_free', fromJson: _bool) bool get isFree;
/// Create a copy of GymCategoryPricing
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymCategoryPricingCopyWith<GymCategoryPricing> get copyWith => _$GymCategoryPricingCopyWithImpl<GymCategoryPricing>(this as GymCategoryPricing, _$identity);

  /// Serializes this GymCategoryPricing to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymCategoryPricing&&(identical(other.id, id) || other.id == id)&&(identical(other.category, category) || other.category == category)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.feePerDay, feePerDay) || other.feePerDay == feePerDay)&&(identical(other.feePerWeek, feePerWeek) || other.feePerWeek == feePerWeek)&&(identical(other.feePerMonth, feePerMonth) || other.feePerMonth == feePerMonth)&&(identical(other.feePerYear, feePerYear) || other.feePerYear == feePerYear)&&(identical(other.isFree, isFree) || other.isFree == isFree));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,category,categoryName,feePerDay,feePerWeek,feePerMonth,feePerYear,isFree);

@override
String toString() {
  return 'GymCategoryPricing(id: $id, category: $category, categoryName: $categoryName, feePerDay: $feePerDay, feePerWeek: $feePerWeek, feePerMonth: $feePerMonth, feePerYear: $feePerYear, isFree: $isFree)';
}


}

/// @nodoc
abstract mixin class $GymCategoryPricingCopyWith<$Res>  {
  factory $GymCategoryPricingCopyWith(GymCategoryPricing value, $Res Function(GymCategoryPricing) _then) = _$GymCategoryPricingCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _optStr) String? id,@JsonKey(fromJson: _strId, toJson: _idToJson) String category,@JsonKey(name: 'category_name', fromJson: _optStr) String? categoryName,@JsonKey(name: 'fee_per_day', fromJson: _optDouble) double? feePerDay,@JsonKey(name: 'fee_per_week', fromJson: _optDouble) double? feePerWeek,@JsonKey(name: 'fee_per_month', fromJson: _optDouble) double? feePerMonth,@JsonKey(name: 'fee_per_year', fromJson: _optDouble) double? feePerYear,@JsonKey(name: 'is_free', fromJson: _bool) bool isFree
});




}
/// @nodoc
class _$GymCategoryPricingCopyWithImpl<$Res>
    implements $GymCategoryPricingCopyWith<$Res> {
  _$GymCategoryPricingCopyWithImpl(this._self, this._then);

  final GymCategoryPricing _self;
  final $Res Function(GymCategoryPricing) _then;

/// Create a copy of GymCategoryPricing
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? category = null,Object? categoryName = freezed,Object? feePerDay = freezed,Object? feePerWeek = freezed,Object? feePerMonth = freezed,Object? feePerYear = freezed,Object? isFree = null,}) {
  return _then(_self.copyWith(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,feePerDay: freezed == feePerDay ? _self.feePerDay : feePerDay // ignore: cast_nullable_to_non_nullable
as double?,feePerWeek: freezed == feePerWeek ? _self.feePerWeek : feePerWeek // ignore: cast_nullable_to_non_nullable
as double?,feePerMonth: freezed == feePerMonth ? _self.feePerMonth : feePerMonth // ignore: cast_nullable_to_non_nullable
as double?,feePerYear: freezed == feePerYear ? _self.feePerYear : feePerYear // ignore: cast_nullable_to_non_nullable
as double?,isFree: null == isFree ? _self.isFree : isFree // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [GymCategoryPricing].
extension GymCategoryPricingPatterns on GymCategoryPricing {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymCategoryPricing value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymCategoryPricing() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymCategoryPricing value)  $default,){
final _that = this;
switch (_that) {
case _GymCategoryPricing():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymCategoryPricing value)?  $default,){
final _that = this;
switch (_that) {
case _GymCategoryPricing() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _optStr)  String? id, @JsonKey(fromJson: _strId, toJson: _idToJson)  String category, @JsonKey(name: 'category_name', fromJson: _optStr)  String? categoryName, @JsonKey(name: 'fee_per_day', fromJson: _optDouble)  double? feePerDay, @JsonKey(name: 'fee_per_week', fromJson: _optDouble)  double? feePerWeek, @JsonKey(name: 'fee_per_month', fromJson: _optDouble)  double? feePerMonth, @JsonKey(name: 'fee_per_year', fromJson: _optDouble)  double? feePerYear, @JsonKey(name: 'is_free', fromJson: _bool)  bool isFree)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymCategoryPricing() when $default != null:
return $default(_that.id,_that.category,_that.categoryName,_that.feePerDay,_that.feePerWeek,_that.feePerMonth,_that.feePerYear,_that.isFree);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _optStr)  String? id, @JsonKey(fromJson: _strId, toJson: _idToJson)  String category, @JsonKey(name: 'category_name', fromJson: _optStr)  String? categoryName, @JsonKey(name: 'fee_per_day', fromJson: _optDouble)  double? feePerDay, @JsonKey(name: 'fee_per_week', fromJson: _optDouble)  double? feePerWeek, @JsonKey(name: 'fee_per_month', fromJson: _optDouble)  double? feePerMonth, @JsonKey(name: 'fee_per_year', fromJson: _optDouble)  double? feePerYear, @JsonKey(name: 'is_free', fromJson: _bool)  bool isFree)  $default,) {final _that = this;
switch (_that) {
case _GymCategoryPricing():
return $default(_that.id,_that.category,_that.categoryName,_that.feePerDay,_that.feePerWeek,_that.feePerMonth,_that.feePerYear,_that.isFree);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _optStr)  String? id, @JsonKey(fromJson: _strId, toJson: _idToJson)  String category, @JsonKey(name: 'category_name', fromJson: _optStr)  String? categoryName, @JsonKey(name: 'fee_per_day', fromJson: _optDouble)  double? feePerDay, @JsonKey(name: 'fee_per_week', fromJson: _optDouble)  double? feePerWeek, @JsonKey(name: 'fee_per_month', fromJson: _optDouble)  double? feePerMonth, @JsonKey(name: 'fee_per_year', fromJson: _optDouble)  double? feePerYear, @JsonKey(name: 'is_free', fromJson: _bool)  bool isFree)?  $default,) {final _that = this;
switch (_that) {
case _GymCategoryPricing() when $default != null:
return $default(_that.id,_that.category,_that.categoryName,_that.feePerDay,_that.feePerWeek,_that.feePerMonth,_that.feePerYear,_that.isFree);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymCategoryPricing implements GymCategoryPricing {
  const _GymCategoryPricing({@JsonKey(fromJson: _optStr) this.id, @JsonKey(fromJson: _strId, toJson: _idToJson) required this.category, @JsonKey(name: 'category_name', fromJson: _optStr) this.categoryName, @JsonKey(name: 'fee_per_day', fromJson: _optDouble) this.feePerDay, @JsonKey(name: 'fee_per_week', fromJson: _optDouble) this.feePerWeek, @JsonKey(name: 'fee_per_month', fromJson: _optDouble) this.feePerMonth, @JsonKey(name: 'fee_per_year', fromJson: _optDouble) this.feePerYear, @JsonKey(name: 'is_free', fromJson: _bool) this.isFree = false});
  factory _GymCategoryPricing.fromJson(Map<String, dynamic> json) => _$GymCategoryPricingFromJson(json);

@override@JsonKey(fromJson: _optStr) final  String? id;
@override@JsonKey(fromJson: _strId, toJson: _idToJson) final  String category;
@override@JsonKey(name: 'category_name', fromJson: _optStr) final  String? categoryName;
@override@JsonKey(name: 'fee_per_day', fromJson: _optDouble) final  double? feePerDay;
@override@JsonKey(name: 'fee_per_week', fromJson: _optDouble) final  double? feePerWeek;
@override@JsonKey(name: 'fee_per_month', fromJson: _optDouble) final  double? feePerMonth;
@override@JsonKey(name: 'fee_per_year', fromJson: _optDouble) final  double? feePerYear;
@override@JsonKey(name: 'is_free', fromJson: _bool) final  bool isFree;

/// Create a copy of GymCategoryPricing
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymCategoryPricingCopyWith<_GymCategoryPricing> get copyWith => __$GymCategoryPricingCopyWithImpl<_GymCategoryPricing>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymCategoryPricingToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymCategoryPricing&&(identical(other.id, id) || other.id == id)&&(identical(other.category, category) || other.category == category)&&(identical(other.categoryName, categoryName) || other.categoryName == categoryName)&&(identical(other.feePerDay, feePerDay) || other.feePerDay == feePerDay)&&(identical(other.feePerWeek, feePerWeek) || other.feePerWeek == feePerWeek)&&(identical(other.feePerMonth, feePerMonth) || other.feePerMonth == feePerMonth)&&(identical(other.feePerYear, feePerYear) || other.feePerYear == feePerYear)&&(identical(other.isFree, isFree) || other.isFree == isFree));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,category,categoryName,feePerDay,feePerWeek,feePerMonth,feePerYear,isFree);

@override
String toString() {
  return 'GymCategoryPricing(id: $id, category: $category, categoryName: $categoryName, feePerDay: $feePerDay, feePerWeek: $feePerWeek, feePerMonth: $feePerMonth, feePerYear: $feePerYear, isFree: $isFree)';
}


}

/// @nodoc
abstract mixin class _$GymCategoryPricingCopyWith<$Res> implements $GymCategoryPricingCopyWith<$Res> {
  factory _$GymCategoryPricingCopyWith(_GymCategoryPricing value, $Res Function(_GymCategoryPricing) _then) = __$GymCategoryPricingCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _optStr) String? id,@JsonKey(fromJson: _strId, toJson: _idToJson) String category,@JsonKey(name: 'category_name', fromJson: _optStr) String? categoryName,@JsonKey(name: 'fee_per_day', fromJson: _optDouble) double? feePerDay,@JsonKey(name: 'fee_per_week', fromJson: _optDouble) double? feePerWeek,@JsonKey(name: 'fee_per_month', fromJson: _optDouble) double? feePerMonth,@JsonKey(name: 'fee_per_year', fromJson: _optDouble) double? feePerYear,@JsonKey(name: 'is_free', fromJson: _bool) bool isFree
});




}
/// @nodoc
class __$GymCategoryPricingCopyWithImpl<$Res>
    implements _$GymCategoryPricingCopyWith<$Res> {
  __$GymCategoryPricingCopyWithImpl(this._self, this._then);

  final _GymCategoryPricing _self;
  final $Res Function(_GymCategoryPricing) _then;

/// Create a copy of GymCategoryPricing
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? category = null,Object? categoryName = freezed,Object? feePerDay = freezed,Object? feePerWeek = freezed,Object? feePerMonth = freezed,Object? feePerYear = freezed,Object? isFree = null,}) {
  return _then(_GymCategoryPricing(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,categoryName: freezed == categoryName ? _self.categoryName : categoryName // ignore: cast_nullable_to_non_nullable
as String?,feePerDay: freezed == feePerDay ? _self.feePerDay : feePerDay // ignore: cast_nullable_to_non_nullable
as double?,feePerWeek: freezed == feePerWeek ? _self.feePerWeek : feePerWeek // ignore: cast_nullable_to_non_nullable
as double?,feePerMonth: freezed == feePerMonth ? _self.feePerMonth : feePerMonth // ignore: cast_nullable_to_non_nullable
as double?,feePerYear: freezed == feePerYear ? _self.feePerYear : feePerYear // ignore: cast_nullable_to_non_nullable
as double?,isFree: null == isFree ? _self.isFree : isFree // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$FollowedMember {

@JsonKey(name: 'user_id', fromJson: _strId) String get userId;@JsonKey(fromJson: _str) String get username;@JsonKey(name: 'display_name', fromJson: _str) String get displayName;@JsonKey(name: 'avatar_url', fromJson: _str) String get avatarUrl;
/// Create a copy of FollowedMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FollowedMemberCopyWith<FollowedMember> get copyWith => _$FollowedMemberCopyWithImpl<FollowedMember>(this as FollowedMember, _$identity);

  /// Serializes this FollowedMember to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FollowedMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl);

@override
String toString() {
  return 'FollowedMember(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class $FollowedMemberCopyWith<$Res>  {
  factory $FollowedMemberCopyWith(FollowedMember value, $Res Function(FollowedMember) _then) = _$FollowedMemberCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id', fromJson: _strId) String userId,@JsonKey(fromJson: _str) String username,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(name: 'avatar_url', fromJson: _str) String avatarUrl
});




}
/// @nodoc
class _$FollowedMemberCopyWithImpl<$Res>
    implements $FollowedMemberCopyWith<$Res> {
  _$FollowedMemberCopyWithImpl(this._self, this._then);

  final FollowedMember _self;
  final $Res Function(FollowedMember) _then;

/// Create a copy of FollowedMember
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


/// Adds pattern-matching-related methods to [FollowedMember].
extension FollowedMemberPatterns on FollowedMember {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FollowedMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FollowedMember() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FollowedMember value)  $default,){
final _that = this;
switch (_that) {
case _FollowedMember():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FollowedMember value)?  $default,){
final _that = this;
switch (_that) {
case _FollowedMember() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FollowedMember() when $default != null:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl)  $default,) {final _that = this;
switch (_that) {
case _FollowedMember():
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id', fromJson: _strId)  String userId, @JsonKey(fromJson: _str)  String username, @JsonKey(name: 'display_name', fromJson: _str)  String displayName, @JsonKey(name: 'avatar_url', fromJson: _str)  String avatarUrl)?  $default,) {final _that = this;
switch (_that) {
case _FollowedMember() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FollowedMember implements FollowedMember {
  const _FollowedMember({@JsonKey(name: 'user_id', fromJson: _strId) required this.userId, @JsonKey(fromJson: _str) required this.username, @JsonKey(name: 'display_name', fromJson: _str) required this.displayName, @JsonKey(name: 'avatar_url', fromJson: _str) required this.avatarUrl});
  factory _FollowedMember.fromJson(Map<String, dynamic> json) => _$FollowedMemberFromJson(json);

@override@JsonKey(name: 'user_id', fromJson: _strId) final  String userId;
@override@JsonKey(fromJson: _str) final  String username;
@override@JsonKey(name: 'display_name', fromJson: _str) final  String displayName;
@override@JsonKey(name: 'avatar_url', fromJson: _str) final  String avatarUrl;

/// Create a copy of FollowedMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FollowedMemberCopyWith<_FollowedMember> get copyWith => __$FollowedMemberCopyWithImpl<_FollowedMember>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FollowedMemberToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FollowedMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl);

@override
String toString() {
  return 'FollowedMember(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl)';
}


}

/// @nodoc
abstract mixin class _$FollowedMemberCopyWith<$Res> implements $FollowedMemberCopyWith<$Res> {
  factory _$FollowedMemberCopyWith(_FollowedMember value, $Res Function(_FollowedMember) _then) = __$FollowedMemberCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id', fromJson: _strId) String userId,@JsonKey(fromJson: _str) String username,@JsonKey(name: 'display_name', fromJson: _str) String displayName,@JsonKey(name: 'avatar_url', fromJson: _str) String avatarUrl
});




}
/// @nodoc
class __$FollowedMemberCopyWithImpl<$Res>
    implements _$FollowedMemberCopyWith<$Res> {
  __$FollowedMemberCopyWithImpl(this._self, this._then);

  final _FollowedMember _self;
  final $Res Function(_FollowedMember) _then;

/// Create a copy of FollowedMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? username = null,Object? displayName = null,Object? avatarUrl = null,}) {
  return _then(_FollowedMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$LocationSummary {

@JsonKey(name: 'has_physical', fromJson: _bool) bool get hasPhysical;@JsonKey(name: 'venue_count', fromJson: _int) int get venueCount;@JsonKey(fromJson: _strList) List<String> get cities;@JsonKey(name: 'nearest_km', fromJson: _optDouble) double? get nearestKm;
/// Create a copy of LocationSummary
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocationSummaryCopyWith<LocationSummary> get copyWith => _$LocationSummaryCopyWithImpl<LocationSummary>(this as LocationSummary, _$identity);

  /// Serializes this LocationSummary to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocationSummary&&(identical(other.hasPhysical, hasPhysical) || other.hasPhysical == hasPhysical)&&(identical(other.venueCount, venueCount) || other.venueCount == venueCount)&&const DeepCollectionEquality().equals(other.cities, cities)&&(identical(other.nearestKm, nearestKm) || other.nearestKm == nearestKm));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,hasPhysical,venueCount,const DeepCollectionEquality().hash(cities),nearestKm);

@override
String toString() {
  return 'LocationSummary(hasPhysical: $hasPhysical, venueCount: $venueCount, cities: $cities, nearestKm: $nearestKm)';
}


}

/// @nodoc
abstract mixin class $LocationSummaryCopyWith<$Res>  {
  factory $LocationSummaryCopyWith(LocationSummary value, $Res Function(LocationSummary) _then) = _$LocationSummaryCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'has_physical', fromJson: _bool) bool hasPhysical,@JsonKey(name: 'venue_count', fromJson: _int) int venueCount,@JsonKey(fromJson: _strList) List<String> cities,@JsonKey(name: 'nearest_km', fromJson: _optDouble) double? nearestKm
});




}
/// @nodoc
class _$LocationSummaryCopyWithImpl<$Res>
    implements $LocationSummaryCopyWith<$Res> {
  _$LocationSummaryCopyWithImpl(this._self, this._then);

  final LocationSummary _self;
  final $Res Function(LocationSummary) _then;

/// Create a copy of LocationSummary
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? hasPhysical = null,Object? venueCount = null,Object? cities = null,Object? nearestKm = freezed,}) {
  return _then(_self.copyWith(
hasPhysical: null == hasPhysical ? _self.hasPhysical : hasPhysical // ignore: cast_nullable_to_non_nullable
as bool,venueCount: null == venueCount ? _self.venueCount : venueCount // ignore: cast_nullable_to_non_nullable
as int,cities: null == cities ? _self.cities : cities // ignore: cast_nullable_to_non_nullable
as List<String>,nearestKm: freezed == nearestKm ? _self.nearestKm : nearestKm // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [LocationSummary].
extension LocationSummaryPatterns on LocationSummary {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocationSummary value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocationSummary() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocationSummary value)  $default,){
final _that = this;
switch (_that) {
case _LocationSummary():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocationSummary value)?  $default,){
final _that = this;
switch (_that) {
case _LocationSummary() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'has_physical', fromJson: _bool)  bool hasPhysical, @JsonKey(name: 'venue_count', fromJson: _int)  int venueCount, @JsonKey(fromJson: _strList)  List<String> cities, @JsonKey(name: 'nearest_km', fromJson: _optDouble)  double? nearestKm)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocationSummary() when $default != null:
return $default(_that.hasPhysical,_that.venueCount,_that.cities,_that.nearestKm);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'has_physical', fromJson: _bool)  bool hasPhysical, @JsonKey(name: 'venue_count', fromJson: _int)  int venueCount, @JsonKey(fromJson: _strList)  List<String> cities, @JsonKey(name: 'nearest_km', fromJson: _optDouble)  double? nearestKm)  $default,) {final _that = this;
switch (_that) {
case _LocationSummary():
return $default(_that.hasPhysical,_that.venueCount,_that.cities,_that.nearestKm);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'has_physical', fromJson: _bool)  bool hasPhysical, @JsonKey(name: 'venue_count', fromJson: _int)  int venueCount, @JsonKey(fromJson: _strList)  List<String> cities, @JsonKey(name: 'nearest_km', fromJson: _optDouble)  double? nearestKm)?  $default,) {final _that = this;
switch (_that) {
case _LocationSummary() when $default != null:
return $default(_that.hasPhysical,_that.venueCount,_that.cities,_that.nearestKm);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocationSummary implements LocationSummary {
  const _LocationSummary({@JsonKey(name: 'has_physical', fromJson: _bool) this.hasPhysical = false, @JsonKey(name: 'venue_count', fromJson: _int) this.venueCount = 0, @JsonKey(fromJson: _strList) final  List<String> cities = const <String>[], @JsonKey(name: 'nearest_km', fromJson: _optDouble) this.nearestKm = null}): _cities = cities;
  factory _LocationSummary.fromJson(Map<String, dynamic> json) => _$LocationSummaryFromJson(json);

@override@JsonKey(name: 'has_physical', fromJson: _bool) final  bool hasPhysical;
@override@JsonKey(name: 'venue_count', fromJson: _int) final  int venueCount;
 final  List<String> _cities;
@override@JsonKey(fromJson: _strList) List<String> get cities {
  if (_cities is EqualUnmodifiableListView) return _cities;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_cities);
}

@override@JsonKey(name: 'nearest_km', fromJson: _optDouble) final  double? nearestKm;

/// Create a copy of LocationSummary
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocationSummaryCopyWith<_LocationSummary> get copyWith => __$LocationSummaryCopyWithImpl<_LocationSummary>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocationSummaryToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocationSummary&&(identical(other.hasPhysical, hasPhysical) || other.hasPhysical == hasPhysical)&&(identical(other.venueCount, venueCount) || other.venueCount == venueCount)&&const DeepCollectionEquality().equals(other._cities, _cities)&&(identical(other.nearestKm, nearestKm) || other.nearestKm == nearestKm));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,hasPhysical,venueCount,const DeepCollectionEquality().hash(_cities),nearestKm);

@override
String toString() {
  return 'LocationSummary(hasPhysical: $hasPhysical, venueCount: $venueCount, cities: $cities, nearestKm: $nearestKm)';
}


}

/// @nodoc
abstract mixin class _$LocationSummaryCopyWith<$Res> implements $LocationSummaryCopyWith<$Res> {
  factory _$LocationSummaryCopyWith(_LocationSummary value, $Res Function(_LocationSummary) _then) = __$LocationSummaryCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'has_physical', fromJson: _bool) bool hasPhysical,@JsonKey(name: 'venue_count', fromJson: _int) int venueCount,@JsonKey(fromJson: _strList) List<String> cities,@JsonKey(name: 'nearest_km', fromJson: _optDouble) double? nearestKm
});




}
/// @nodoc
class __$LocationSummaryCopyWithImpl<$Res>
    implements _$LocationSummaryCopyWith<$Res> {
  __$LocationSummaryCopyWithImpl(this._self, this._then);

  final _LocationSummary _self;
  final $Res Function(_LocationSummary) _then;

/// Create a copy of LocationSummary
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? hasPhysical = null,Object? venueCount = null,Object? cities = null,Object? nearestKm = freezed,}) {
  return _then(_LocationSummary(
hasPhysical: null == hasPhysical ? _self.hasPhysical : hasPhysical // ignore: cast_nullable_to_non_nullable
as bool,venueCount: null == venueCount ? _self.venueCount : venueCount // ignore: cast_nullable_to_non_nullable
as int,cities: null == cities ? _self._cities : cities // ignore: cast_nullable_to_non_nullable
as List<String>,nearestKm: freezed == nearestKm ? _self.nearestKm : nearestKm // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}


/// @nodoc
mixin _$GymVenue {

@JsonKey(fromJson: _optStrId, includeIfNull: false) String? get id;@JsonKey(fromJson: _str) String get name;@JsonKey(fromJson: _str) String get address;@JsonKey(fromJson: _str) String get city;@JsonKey(fromJson: _str) String get country;@JsonKey(fromJson: _optDouble, includeIfNull: false) double? get latitude;@JsonKey(fromJson: _optDouble, includeIfNull: false) double? get longitude;
/// Create a copy of GymVenue
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymVenueCopyWith<GymVenue> get copyWith => _$GymVenueCopyWithImpl<GymVenue>(this as GymVenue, _$identity);

  /// Serializes this GymVenue to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymVenue&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.address, address) || other.address == address)&&(identical(other.city, city) || other.city == city)&&(identical(other.country, country) || other.country == country)&&(identical(other.latitude, latitude) || other.latitude == latitude)&&(identical(other.longitude, longitude) || other.longitude == longitude));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,address,city,country,latitude,longitude);

@override
String toString() {
  return 'GymVenue(id: $id, name: $name, address: $address, city: $city, country: $country, latitude: $latitude, longitude: $longitude)';
}


}

/// @nodoc
abstract mixin class $GymVenueCopyWith<$Res>  {
  factory $GymVenueCopyWith(GymVenue value, $Res Function(GymVenue) _then) = _$GymVenueCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _optStrId, includeIfNull: false) String? id,@JsonKey(fromJson: _str) String name,@JsonKey(fromJson: _str) String address,@JsonKey(fromJson: _str) String city,@JsonKey(fromJson: _str) String country,@JsonKey(fromJson: _optDouble, includeIfNull: false) double? latitude,@JsonKey(fromJson: _optDouble, includeIfNull: false) double? longitude
});




}
/// @nodoc
class _$GymVenueCopyWithImpl<$Res>
    implements $GymVenueCopyWith<$Res> {
  _$GymVenueCopyWithImpl(this._self, this._then);

  final GymVenue _self;
  final $Res Function(GymVenue) _then;

/// Create a copy of GymVenue
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? name = null,Object? address = null,Object? city = null,Object? country = null,Object? latitude = freezed,Object? longitude = freezed,}) {
  return _then(_self.copyWith(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,latitude: freezed == latitude ? _self.latitude : latitude // ignore: cast_nullable_to_non_nullable
as double?,longitude: freezed == longitude ? _self.longitude : longitude // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [GymVenue].
extension GymVenuePatterns on GymVenue {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymVenue value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymVenue() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymVenue value)  $default,){
final _that = this;
switch (_that) {
case _GymVenue():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymVenue value)?  $default,){
final _that = this;
switch (_that) {
case _GymVenue() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _optStrId, includeIfNull: false)  String? id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String address, @JsonKey(fromJson: _str)  String city, @JsonKey(fromJson: _str)  String country, @JsonKey(fromJson: _optDouble, includeIfNull: false)  double? latitude, @JsonKey(fromJson: _optDouble, includeIfNull: false)  double? longitude)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymVenue() when $default != null:
return $default(_that.id,_that.name,_that.address,_that.city,_that.country,_that.latitude,_that.longitude);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _optStrId, includeIfNull: false)  String? id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String address, @JsonKey(fromJson: _str)  String city, @JsonKey(fromJson: _str)  String country, @JsonKey(fromJson: _optDouble, includeIfNull: false)  double? latitude, @JsonKey(fromJson: _optDouble, includeIfNull: false)  double? longitude)  $default,) {final _that = this;
switch (_that) {
case _GymVenue():
return $default(_that.id,_that.name,_that.address,_that.city,_that.country,_that.latitude,_that.longitude);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _optStrId, includeIfNull: false)  String? id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String address, @JsonKey(fromJson: _str)  String city, @JsonKey(fromJson: _str)  String country, @JsonKey(fromJson: _optDouble, includeIfNull: false)  double? latitude, @JsonKey(fromJson: _optDouble, includeIfNull: false)  double? longitude)?  $default,) {final _that = this;
switch (_that) {
case _GymVenue() when $default != null:
return $default(_that.id,_that.name,_that.address,_that.city,_that.country,_that.latitude,_that.longitude);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymVenue implements GymVenue {
  const _GymVenue({@JsonKey(fromJson: _optStrId, includeIfNull: false) this.id, @JsonKey(fromJson: _str) this.name = '', @JsonKey(fromJson: _str) this.address = '', @JsonKey(fromJson: _str) this.city = '', @JsonKey(fromJson: _str) this.country = '', @JsonKey(fromJson: _optDouble, includeIfNull: false) this.latitude, @JsonKey(fromJson: _optDouble, includeIfNull: false) this.longitude});
  factory _GymVenue.fromJson(Map<String, dynamic> json) => _$GymVenueFromJson(json);

@override@JsonKey(fromJson: _optStrId, includeIfNull: false) final  String? id;
@override@JsonKey(fromJson: _str) final  String name;
@override@JsonKey(fromJson: _str) final  String address;
@override@JsonKey(fromJson: _str) final  String city;
@override@JsonKey(fromJson: _str) final  String country;
@override@JsonKey(fromJson: _optDouble, includeIfNull: false) final  double? latitude;
@override@JsonKey(fromJson: _optDouble, includeIfNull: false) final  double? longitude;

/// Create a copy of GymVenue
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymVenueCopyWith<_GymVenue> get copyWith => __$GymVenueCopyWithImpl<_GymVenue>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymVenueToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymVenue&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.address, address) || other.address == address)&&(identical(other.city, city) || other.city == city)&&(identical(other.country, country) || other.country == country)&&(identical(other.latitude, latitude) || other.latitude == latitude)&&(identical(other.longitude, longitude) || other.longitude == longitude));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,address,city,country,latitude,longitude);

@override
String toString() {
  return 'GymVenue(id: $id, name: $name, address: $address, city: $city, country: $country, latitude: $latitude, longitude: $longitude)';
}


}

/// @nodoc
abstract mixin class _$GymVenueCopyWith<$Res> implements $GymVenueCopyWith<$Res> {
  factory _$GymVenueCopyWith(_GymVenue value, $Res Function(_GymVenue) _then) = __$GymVenueCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _optStrId, includeIfNull: false) String? id,@JsonKey(fromJson: _str) String name,@JsonKey(fromJson: _str) String address,@JsonKey(fromJson: _str) String city,@JsonKey(fromJson: _str) String country,@JsonKey(fromJson: _optDouble, includeIfNull: false) double? latitude,@JsonKey(fromJson: _optDouble, includeIfNull: false) double? longitude
});




}
/// @nodoc
class __$GymVenueCopyWithImpl<$Res>
    implements _$GymVenueCopyWith<$Res> {
  __$GymVenueCopyWithImpl(this._self, this._then);

  final _GymVenue _self;
  final $Res Function(_GymVenue) _then;

/// Create a copy of GymVenue
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? name = null,Object? address = null,Object? city = null,Object? country = null,Object? latitude = freezed,Object? longitude = freezed,}) {
  return _then(_GymVenue(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,latitude: freezed == latitude ? _self.latitude : latitude // ignore: cast_nullable_to_non_nullable
as double?,longitude: freezed == longitude ? _self.longitude : longitude // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}


/// @nodoc
mixin _$GymService {

@JsonKey(fromJson: _optStrId, includeIfNull: false) String? get id;@JsonKey(fromJson: _str) String get name;@JsonKey(fromJson: _str) String get description;@JsonKey(name: 'price_artifacts', fromJson: _intMap) Map<String, int> get priceArtifacts;@JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false) String? get priceCurrency;@JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false) int? get priceAmountMinor;@JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false) int? get durationMinutes;
/// Create a copy of GymService
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymServiceCopyWith<GymService> get copyWith => _$GymServiceCopyWithImpl<GymService>(this as GymService, _$identity);

  /// Serializes this GymService to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymService&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other.priceArtifacts, priceArtifacts)&&(identical(other.priceCurrency, priceCurrency) || other.priceCurrency == priceCurrency)&&(identical(other.priceAmountMinor, priceAmountMinor) || other.priceAmountMinor == priceAmountMinor)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,description,const DeepCollectionEquality().hash(priceArtifacts),priceCurrency,priceAmountMinor,durationMinutes);

@override
String toString() {
  return 'GymService(id: $id, name: $name, description: $description, priceArtifacts: $priceArtifacts, priceCurrency: $priceCurrency, priceAmountMinor: $priceAmountMinor, durationMinutes: $durationMinutes)';
}


}

/// @nodoc
abstract mixin class $GymServiceCopyWith<$Res>  {
  factory $GymServiceCopyWith(GymService value, $Res Function(GymService) _then) = _$GymServiceCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _optStrId, includeIfNull: false) String? id,@JsonKey(fromJson: _str) String name,@JsonKey(fromJson: _str) String description,@JsonKey(name: 'price_artifacts', fromJson: _intMap) Map<String, int> priceArtifacts,@JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false) String? priceCurrency,@JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false) int? priceAmountMinor,@JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false) int? durationMinutes
});




}
/// @nodoc
class _$GymServiceCopyWithImpl<$Res>
    implements $GymServiceCopyWith<$Res> {
  _$GymServiceCopyWithImpl(this._self, this._then);

  final GymService _self;
  final $Res Function(GymService) _then;

/// Create a copy of GymService
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? name = null,Object? description = null,Object? priceArtifacts = null,Object? priceCurrency = freezed,Object? priceAmountMinor = freezed,Object? durationMinutes = freezed,}) {
  return _then(_self.copyWith(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,priceArtifacts: null == priceArtifacts ? _self.priceArtifacts : priceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,priceCurrency: freezed == priceCurrency ? _self.priceCurrency : priceCurrency // ignore: cast_nullable_to_non_nullable
as String?,priceAmountMinor: freezed == priceAmountMinor ? _self.priceAmountMinor : priceAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,durationMinutes: freezed == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [GymService].
extension GymServicePatterns on GymService {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymService value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymService() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymService value)  $default,){
final _that = this;
switch (_that) {
case _GymService():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymService value)?  $default,){
final _that = this;
switch (_that) {
case _GymService() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _optStrId, includeIfNull: false)  String? id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'price_artifacts', fromJson: _intMap)  Map<String, int> priceArtifacts, @JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false)  String? priceCurrency, @JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false)  int? priceAmountMinor, @JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false)  int? durationMinutes)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymService() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.priceArtifacts,_that.priceCurrency,_that.priceAmountMinor,_that.durationMinutes);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _optStrId, includeIfNull: false)  String? id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'price_artifacts', fromJson: _intMap)  Map<String, int> priceArtifacts, @JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false)  String? priceCurrency, @JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false)  int? priceAmountMinor, @JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false)  int? durationMinutes)  $default,) {final _that = this;
switch (_that) {
case _GymService():
return $default(_that.id,_that.name,_that.description,_that.priceArtifacts,_that.priceCurrency,_that.priceAmountMinor,_that.durationMinutes);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _optStrId, includeIfNull: false)  String? id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'price_artifacts', fromJson: _intMap)  Map<String, int> priceArtifacts, @JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false)  String? priceCurrency, @JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false)  int? priceAmountMinor, @JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false)  int? durationMinutes)?  $default,) {final _that = this;
switch (_that) {
case _GymService() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.priceArtifacts,_that.priceCurrency,_that.priceAmountMinor,_that.durationMinutes);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymService implements GymService {
  const _GymService({@JsonKey(fromJson: _optStrId, includeIfNull: false) this.id, @JsonKey(fromJson: _str) this.name = '', @JsonKey(fromJson: _str) this.description = '', @JsonKey(name: 'price_artifacts', fromJson: _intMap) final  Map<String, int> priceArtifacts = const <String, int>{}, @JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false) this.priceCurrency, @JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false) this.priceAmountMinor, @JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false) this.durationMinutes}): _priceArtifacts = priceArtifacts;
  factory _GymService.fromJson(Map<String, dynamic> json) => _$GymServiceFromJson(json);

@override@JsonKey(fromJson: _optStrId, includeIfNull: false) final  String? id;
@override@JsonKey(fromJson: _str) final  String name;
@override@JsonKey(fromJson: _str) final  String description;
 final  Map<String, int> _priceArtifacts;
@override@JsonKey(name: 'price_artifacts', fromJson: _intMap) Map<String, int> get priceArtifacts {
  if (_priceArtifacts is EqualUnmodifiableMapView) return _priceArtifacts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_priceArtifacts);
}

@override@JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false) final  String? priceCurrency;
@override@JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false) final  int? priceAmountMinor;
@override@JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false) final  int? durationMinutes;

/// Create a copy of GymService
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymServiceCopyWith<_GymService> get copyWith => __$GymServiceCopyWithImpl<_GymService>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymServiceToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymService&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other._priceArtifacts, _priceArtifacts)&&(identical(other.priceCurrency, priceCurrency) || other.priceCurrency == priceCurrency)&&(identical(other.priceAmountMinor, priceAmountMinor) || other.priceAmountMinor == priceAmountMinor)&&(identical(other.durationMinutes, durationMinutes) || other.durationMinutes == durationMinutes));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,description,const DeepCollectionEquality().hash(_priceArtifacts),priceCurrency,priceAmountMinor,durationMinutes);

@override
String toString() {
  return 'GymService(id: $id, name: $name, description: $description, priceArtifacts: $priceArtifacts, priceCurrency: $priceCurrency, priceAmountMinor: $priceAmountMinor, durationMinutes: $durationMinutes)';
}


}

/// @nodoc
abstract mixin class _$GymServiceCopyWith<$Res> implements $GymServiceCopyWith<$Res> {
  factory _$GymServiceCopyWith(_GymService value, $Res Function(_GymService) _then) = __$GymServiceCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _optStrId, includeIfNull: false) String? id,@JsonKey(fromJson: _str) String name,@JsonKey(fromJson: _str) String description,@JsonKey(name: 'price_artifacts', fromJson: _intMap) Map<String, int> priceArtifacts,@JsonKey(name: 'price_currency', fromJson: _optStr, includeIfNull: false) String? priceCurrency,@JsonKey(name: 'price_amount_minor', fromJson: _optInt, includeIfNull: false) int? priceAmountMinor,@JsonKey(name: 'duration_minutes', fromJson: _optInt, includeIfNull: false) int? durationMinutes
});




}
/// @nodoc
class __$GymServiceCopyWithImpl<$Res>
    implements _$GymServiceCopyWith<$Res> {
  __$GymServiceCopyWithImpl(this._self, this._then);

  final _GymService _self;
  final $Res Function(_GymService) _then;

/// Create a copy of GymService
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? name = null,Object? description = null,Object? priceArtifacts = null,Object? priceCurrency = freezed,Object? priceAmountMinor = freezed,Object? durationMinutes = freezed,}) {
  return _then(_GymService(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,priceArtifacts: null == priceArtifacts ? _self._priceArtifacts : priceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,priceCurrency: freezed == priceCurrency ? _self.priceCurrency : priceCurrency // ignore: cast_nullable_to_non_nullable
as String?,priceAmountMinor: freezed == priceAmountMinor ? _self.priceAmountMinor : priceAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,durationMinutes: freezed == durationMinutes ? _self.durationMinutes : durationMinutes // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$GymPickupStationRequest {

@JsonKey(fromJson: _bool) bool get apply;@JsonKey(fromJson: _str) String get name;
/// Create a copy of GymPickupStationRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymPickupStationRequestCopyWith<GymPickupStationRequest> get copyWith => _$GymPickupStationRequestCopyWithImpl<GymPickupStationRequest>(this as GymPickupStationRequest, _$identity);

  /// Serializes this GymPickupStationRequest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymPickupStationRequest&&(identical(other.apply, apply) || other.apply == apply)&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,apply,name);

@override
String toString() {
  return 'GymPickupStationRequest(apply: $apply, name: $name)';
}


}

/// @nodoc
abstract mixin class $GymPickupStationRequestCopyWith<$Res>  {
  factory $GymPickupStationRequestCopyWith(GymPickupStationRequest value, $Res Function(GymPickupStationRequest) _then) = _$GymPickupStationRequestCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _bool) bool apply,@JsonKey(fromJson: _str) String name
});




}
/// @nodoc
class _$GymPickupStationRequestCopyWithImpl<$Res>
    implements $GymPickupStationRequestCopyWith<$Res> {
  _$GymPickupStationRequestCopyWithImpl(this._self, this._then);

  final GymPickupStationRequest _self;
  final $Res Function(GymPickupStationRequest) _then;

/// Create a copy of GymPickupStationRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? apply = null,Object? name = null,}) {
  return _then(_self.copyWith(
apply: null == apply ? _self.apply : apply // ignore: cast_nullable_to_non_nullable
as bool,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [GymPickupStationRequest].
extension GymPickupStationRequestPatterns on GymPickupStationRequest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymPickupStationRequest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymPickupStationRequest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymPickupStationRequest value)  $default,){
final _that = this;
switch (_that) {
case _GymPickupStationRequest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymPickupStationRequest value)?  $default,){
final _that = this;
switch (_that) {
case _GymPickupStationRequest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _bool)  bool apply, @JsonKey(fromJson: _str)  String name)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymPickupStationRequest() when $default != null:
return $default(_that.apply,_that.name);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _bool)  bool apply, @JsonKey(fromJson: _str)  String name)  $default,) {final _that = this;
switch (_that) {
case _GymPickupStationRequest():
return $default(_that.apply,_that.name);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _bool)  bool apply, @JsonKey(fromJson: _str)  String name)?  $default,) {final _that = this;
switch (_that) {
case _GymPickupStationRequest() when $default != null:
return $default(_that.apply,_that.name);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymPickupStationRequest implements GymPickupStationRequest {
  const _GymPickupStationRequest({@JsonKey(fromJson: _bool) this.apply = false, @JsonKey(fromJson: _str) this.name = ''});
  factory _GymPickupStationRequest.fromJson(Map<String, dynamic> json) => _$GymPickupStationRequestFromJson(json);

@override@JsonKey(fromJson: _bool) final  bool apply;
@override@JsonKey(fromJson: _str) final  String name;

/// Create a copy of GymPickupStationRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymPickupStationRequestCopyWith<_GymPickupStationRequest> get copyWith => __$GymPickupStationRequestCopyWithImpl<_GymPickupStationRequest>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymPickupStationRequestToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymPickupStationRequest&&(identical(other.apply, apply) || other.apply == apply)&&(identical(other.name, name) || other.name == name));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,apply,name);

@override
String toString() {
  return 'GymPickupStationRequest(apply: $apply, name: $name)';
}


}

/// @nodoc
abstract mixin class _$GymPickupStationRequestCopyWith<$Res> implements $GymPickupStationRequestCopyWith<$Res> {
  factory _$GymPickupStationRequestCopyWith(_GymPickupStationRequest value, $Res Function(_GymPickupStationRequest) _then) = __$GymPickupStationRequestCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _bool) bool apply,@JsonKey(fromJson: _str) String name
});




}
/// @nodoc
class __$GymPickupStationRequestCopyWithImpl<$Res>
    implements _$GymPickupStationRequestCopyWith<$Res> {
  __$GymPickupStationRequestCopyWithImpl(this._self, this._then);

  final _GymPickupStationRequest _self;
  final $Res Function(_GymPickupStationRequest) _then;

/// Create a copy of GymPickupStationRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? apply = null,Object? name = null,}) {
  return _then(_GymPickupStationRequest(
apply: null == apply ? _self.apply : apply // ignore: cast_nullable_to_non_nullable
as bool,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$Gym {

@JsonKey(fromJson: _strId) String get id;@JsonKey(fromJson: _str) String get name;@JsonKey(fromJson: _str) String get handle;@JsonKey(fromJson: _str) String get description;@JsonKey(name: 'logoUrl', fromJson: _str) String get logoUrl;@JsonKey(name: 'coverUrl', fromJson: _str) String get coverUrl;@JsonKey(fromJson: _str) String get category;@JsonKey(name: 'content_rating', fromJson: _rating) String get contentRating; List<GymCategory> get categories;@JsonKey(name: 'access_type', fromJson: _accessType) String get accessType;@JsonKey(name: 'subscription_type', fromJson: _subscriptionType) String get subscriptionType;@JsonKey(name: 'tier', fromJson: _tier) String get tier;@JsonKey(name: 'gym_type', fromJson: _gymType) String get gymType;@JsonKey(name: 'member_limit', fromJson: _optInt) int? get memberLimit;@JsonKey(name: 'allow_member_posts', fromJson: _bool) bool get allowMemberPosts;@JsonKey(name: 'can_post', fromJson: _optBool) bool? get canPost;@JsonKey(fromJson: _serviceList) List<GymService> get services;@JsonKey(fromJson: _venueList) List<GymVenue> get venues;@JsonKey(name: 'pickup_station_status', fromJson: _optStr) String? get pickupStationStatus;@JsonKey(name: 'online_capacity', fromJson: _int) int get onlineCapacity;@JsonKey(name: 'physical_capacity', fromJson: _int) int get physicalCapacity;@JsonKey(name: 'currently_serving', fromJson: _int) int get currentlyServing;@JsonKey(name: 'is_verified', fromJson: _bool) bool get isVerified;@JsonKey(name: 'is_reviews_enabled', fromJson: _bool) bool get isReviewsEnabled;@JsonKey(name: 'is_donations_enabled', fromJson: _bool) bool get isDonationsEnabled;@JsonKey(name: 'average_rating', fromJson: _optDouble) double? get averageRating;@JsonKey(name: 'review_count', fromJson: _int) int get reviewCount;@JsonKey(name: 'recent_reviewers') List<MemberData> get recentReviewers;@JsonKey(fromJson: _strList) List<String> get rules;@JsonKey(fromJson: _strList) List<String> get tags;@JsonKey(name: 'member_count', fromJson: _int) int get memberCount;@JsonKey(name: 'active_today', fromJson: _int) int get activeToday;@JsonKey(name: 'location_city', fromJson: _str) String get locationCity;@JsonKey(name: 'location_country', fromJson: _str) String get locationCountry;@JsonKey(name: 'delivery_modes', fromJson: _strList) List<String> get deliveryModes;@JsonKey(name: 'distance_km', fromJson: _optDouble) double? get distanceKm;@JsonKey(name: 'owner_data') List<OwnerData> get ownerData;@JsonKey(name: 'membership_role', fromJson: _optStr) String? get membershipRole;@JsonKey(name: 'is_member', fromJson: _bool) bool get isMember;@JsonKey(name: 'followed_members') List<FollowedMember> get followedMembers;@JsonKey(name: 'followed_members_count', fromJson: _int) int get followedMembersCount;@JsonKey(name: 'location_summary') LocationSummary? get locationSummary;@JsonKey(name: 'registration_status', fromJson: _registrationStatus) String get registrationStatus;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;@JsonKey(name: 'updated_at', fromJson: _optStr) String? get updatedAt;
/// Create a copy of Gym
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymCopyWith<Gym> get copyWith => _$GymCopyWithImpl<Gym>(this as Gym, _$identity);

  /// Serializes this Gym to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Gym&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.handle, handle) || other.handle == handle)&&(identical(other.description, description) || other.description == description)&&(identical(other.logoUrl, logoUrl) || other.logoUrl == logoUrl)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&const DeepCollectionEquality().equals(other.categories, categories)&&(identical(other.accessType, accessType) || other.accessType == accessType)&&(identical(other.subscriptionType, subscriptionType) || other.subscriptionType == subscriptionType)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.gymType, gymType) || other.gymType == gymType)&&(identical(other.memberLimit, memberLimit) || other.memberLimit == memberLimit)&&(identical(other.allowMemberPosts, allowMemberPosts) || other.allowMemberPosts == allowMemberPosts)&&(identical(other.canPost, canPost) || other.canPost == canPost)&&const DeepCollectionEquality().equals(other.services, services)&&const DeepCollectionEquality().equals(other.venues, venues)&&(identical(other.pickupStationStatus, pickupStationStatus) || other.pickupStationStatus == pickupStationStatus)&&(identical(other.onlineCapacity, onlineCapacity) || other.onlineCapacity == onlineCapacity)&&(identical(other.physicalCapacity, physicalCapacity) || other.physicalCapacity == physicalCapacity)&&(identical(other.currentlyServing, currentlyServing) || other.currentlyServing == currentlyServing)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.isReviewsEnabled, isReviewsEnabled) || other.isReviewsEnabled == isReviewsEnabled)&&(identical(other.isDonationsEnabled, isDonationsEnabled) || other.isDonationsEnabled == isDonationsEnabled)&&(identical(other.averageRating, averageRating) || other.averageRating == averageRating)&&(identical(other.reviewCount, reviewCount) || other.reviewCount == reviewCount)&&const DeepCollectionEquality().equals(other.recentReviewers, recentReviewers)&&const DeepCollectionEquality().equals(other.rules, rules)&&const DeepCollectionEquality().equals(other.tags, tags)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&(identical(other.activeToday, activeToday) || other.activeToday == activeToday)&&(identical(other.locationCity, locationCity) || other.locationCity == locationCity)&&(identical(other.locationCountry, locationCountry) || other.locationCountry == locationCountry)&&const DeepCollectionEquality().equals(other.deliveryModes, deliveryModes)&&(identical(other.distanceKm, distanceKm) || other.distanceKm == distanceKm)&&const DeepCollectionEquality().equals(other.ownerData, ownerData)&&(identical(other.membershipRole, membershipRole) || other.membershipRole == membershipRole)&&(identical(other.isMember, isMember) || other.isMember == isMember)&&const DeepCollectionEquality().equals(other.followedMembers, followedMembers)&&(identical(other.followedMembersCount, followedMembersCount) || other.followedMembersCount == followedMembersCount)&&(identical(other.locationSummary, locationSummary) || other.locationSummary == locationSummary)&&(identical(other.registrationStatus, registrationStatus) || other.registrationStatus == registrationStatus)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,name,handle,description,logoUrl,coverUrl,category,contentRating,const DeepCollectionEquality().hash(categories),accessType,subscriptionType,tier,gymType,memberLimit,allowMemberPosts,canPost,const DeepCollectionEquality().hash(services),const DeepCollectionEquality().hash(venues),pickupStationStatus,onlineCapacity,physicalCapacity,currentlyServing,isVerified,isReviewsEnabled,isDonationsEnabled,averageRating,reviewCount,const DeepCollectionEquality().hash(recentReviewers),const DeepCollectionEquality().hash(rules),const DeepCollectionEquality().hash(tags),memberCount,activeToday,locationCity,locationCountry,const DeepCollectionEquality().hash(deliveryModes),distanceKm,const DeepCollectionEquality().hash(ownerData),membershipRole,isMember,const DeepCollectionEquality().hash(followedMembers),followedMembersCount,locationSummary,registrationStatus,createdAt,updatedAt]);

@override
String toString() {
  return 'Gym(id: $id, name: $name, handle: $handle, description: $description, logoUrl: $logoUrl, coverUrl: $coverUrl, category: $category, contentRating: $contentRating, categories: $categories, accessType: $accessType, subscriptionType: $subscriptionType, tier: $tier, gymType: $gymType, memberLimit: $memberLimit, allowMemberPosts: $allowMemberPosts, canPost: $canPost, services: $services, venues: $venues, pickupStationStatus: $pickupStationStatus, onlineCapacity: $onlineCapacity, physicalCapacity: $physicalCapacity, currentlyServing: $currentlyServing, isVerified: $isVerified, isReviewsEnabled: $isReviewsEnabled, isDonationsEnabled: $isDonationsEnabled, averageRating: $averageRating, reviewCount: $reviewCount, recentReviewers: $recentReviewers, rules: $rules, tags: $tags, memberCount: $memberCount, activeToday: $activeToday, locationCity: $locationCity, locationCountry: $locationCountry, deliveryModes: $deliveryModes, distanceKm: $distanceKm, ownerData: $ownerData, membershipRole: $membershipRole, isMember: $isMember, followedMembers: $followedMembers, followedMembersCount: $followedMembersCount, locationSummary: $locationSummary, registrationStatus: $registrationStatus, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class $GymCopyWith<$Res>  {
  factory $GymCopyWith(Gym value, $Res Function(Gym) _then) = _$GymCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(fromJson: _str) String name,@JsonKey(fromJson: _str) String handle,@JsonKey(fromJson: _str) String description,@JsonKey(name: 'logoUrl', fromJson: _str) String logoUrl,@JsonKey(name: 'coverUrl', fromJson: _str) String coverUrl,@JsonKey(fromJson: _str) String category,@JsonKey(name: 'content_rating', fromJson: _rating) String contentRating, List<GymCategory> categories,@JsonKey(name: 'access_type', fromJson: _accessType) String accessType,@JsonKey(name: 'subscription_type', fromJson: _subscriptionType) String subscriptionType,@JsonKey(name: 'tier', fromJson: _tier) String tier,@JsonKey(name: 'gym_type', fromJson: _gymType) String gymType,@JsonKey(name: 'member_limit', fromJson: _optInt) int? memberLimit,@JsonKey(name: 'allow_member_posts', fromJson: _bool) bool allowMemberPosts,@JsonKey(name: 'can_post', fromJson: _optBool) bool? canPost,@JsonKey(fromJson: _serviceList) List<GymService> services,@JsonKey(fromJson: _venueList) List<GymVenue> venues,@JsonKey(name: 'pickup_station_status', fromJson: _optStr) String? pickupStationStatus,@JsonKey(name: 'online_capacity', fromJson: _int) int onlineCapacity,@JsonKey(name: 'physical_capacity', fromJson: _int) int physicalCapacity,@JsonKey(name: 'currently_serving', fromJson: _int) int currentlyServing,@JsonKey(name: 'is_verified', fromJson: _bool) bool isVerified,@JsonKey(name: 'is_reviews_enabled', fromJson: _bool) bool isReviewsEnabled,@JsonKey(name: 'is_donations_enabled', fromJson: _bool) bool isDonationsEnabled,@JsonKey(name: 'average_rating', fromJson: _optDouble) double? averageRating,@JsonKey(name: 'review_count', fromJson: _int) int reviewCount,@JsonKey(name: 'recent_reviewers') List<MemberData> recentReviewers,@JsonKey(fromJson: _strList) List<String> rules,@JsonKey(fromJson: _strList) List<String> tags,@JsonKey(name: 'member_count', fromJson: _int) int memberCount,@JsonKey(name: 'active_today', fromJson: _int) int activeToday,@JsonKey(name: 'location_city', fromJson: _str) String locationCity,@JsonKey(name: 'location_country', fromJson: _str) String locationCountry,@JsonKey(name: 'delivery_modes', fromJson: _strList) List<String> deliveryModes,@JsonKey(name: 'distance_km', fromJson: _optDouble) double? distanceKm,@JsonKey(name: 'owner_data') List<OwnerData> ownerData,@JsonKey(name: 'membership_role', fromJson: _optStr) String? membershipRole,@JsonKey(name: 'is_member', fromJson: _bool) bool isMember,@JsonKey(name: 'followed_members') List<FollowedMember> followedMembers,@JsonKey(name: 'followed_members_count', fromJson: _int) int followedMembersCount,@JsonKey(name: 'location_summary') LocationSummary? locationSummary,@JsonKey(name: 'registration_status', fromJson: _registrationStatus) String registrationStatus,@JsonKey(name: 'created_at', fromJson: _str) String createdAt,@JsonKey(name: 'updated_at', fromJson: _optStr) String? updatedAt
});


$LocationSummaryCopyWith<$Res>? get locationSummary;

}
/// @nodoc
class _$GymCopyWithImpl<$Res>
    implements $GymCopyWith<$Res> {
  _$GymCopyWithImpl(this._self, this._then);

  final Gym _self;
  final $Res Function(Gym) _then;

/// Create a copy of Gym
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? handle = null,Object? description = null,Object? logoUrl = null,Object? coverUrl = null,Object? category = null,Object? contentRating = null,Object? categories = null,Object? accessType = null,Object? subscriptionType = null,Object? tier = null,Object? gymType = null,Object? memberLimit = freezed,Object? allowMemberPosts = null,Object? canPost = freezed,Object? services = null,Object? venues = null,Object? pickupStationStatus = freezed,Object? onlineCapacity = null,Object? physicalCapacity = null,Object? currentlyServing = null,Object? isVerified = null,Object? isReviewsEnabled = null,Object? isDonationsEnabled = null,Object? averageRating = freezed,Object? reviewCount = null,Object? recentReviewers = null,Object? rules = null,Object? tags = null,Object? memberCount = null,Object? activeToday = null,Object? locationCity = null,Object? locationCountry = null,Object? deliveryModes = null,Object? distanceKm = freezed,Object? ownerData = null,Object? membershipRole = freezed,Object? isMember = null,Object? followedMembers = null,Object? followedMembersCount = null,Object? locationSummary = freezed,Object? registrationStatus = null,Object? createdAt = null,Object? updatedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,handle: null == handle ? _self.handle : handle // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,logoUrl: null == logoUrl ? _self.logoUrl : logoUrl // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,categories: null == categories ? _self.categories : categories // ignore: cast_nullable_to_non_nullable
as List<GymCategory>,accessType: null == accessType ? _self.accessType : accessType // ignore: cast_nullable_to_non_nullable
as String,subscriptionType: null == subscriptionType ? _self.subscriptionType : subscriptionType // ignore: cast_nullable_to_non_nullable
as String,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,gymType: null == gymType ? _self.gymType : gymType // ignore: cast_nullable_to_non_nullable
as String,memberLimit: freezed == memberLimit ? _self.memberLimit : memberLimit // ignore: cast_nullable_to_non_nullable
as int?,allowMemberPosts: null == allowMemberPosts ? _self.allowMemberPosts : allowMemberPosts // ignore: cast_nullable_to_non_nullable
as bool,canPost: freezed == canPost ? _self.canPost : canPost // ignore: cast_nullable_to_non_nullable
as bool?,services: null == services ? _self.services : services // ignore: cast_nullable_to_non_nullable
as List<GymService>,venues: null == venues ? _self.venues : venues // ignore: cast_nullable_to_non_nullable
as List<GymVenue>,pickupStationStatus: freezed == pickupStationStatus ? _self.pickupStationStatus : pickupStationStatus // ignore: cast_nullable_to_non_nullable
as String?,onlineCapacity: null == onlineCapacity ? _self.onlineCapacity : onlineCapacity // ignore: cast_nullable_to_non_nullable
as int,physicalCapacity: null == physicalCapacity ? _self.physicalCapacity : physicalCapacity // ignore: cast_nullable_to_non_nullable
as int,currentlyServing: null == currentlyServing ? _self.currentlyServing : currentlyServing // ignore: cast_nullable_to_non_nullable
as int,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,isReviewsEnabled: null == isReviewsEnabled ? _self.isReviewsEnabled : isReviewsEnabled // ignore: cast_nullable_to_non_nullable
as bool,isDonationsEnabled: null == isDonationsEnabled ? _self.isDonationsEnabled : isDonationsEnabled // ignore: cast_nullable_to_non_nullable
as bool,averageRating: freezed == averageRating ? _self.averageRating : averageRating // ignore: cast_nullable_to_non_nullable
as double?,reviewCount: null == reviewCount ? _self.reviewCount : reviewCount // ignore: cast_nullable_to_non_nullable
as int,recentReviewers: null == recentReviewers ? _self.recentReviewers : recentReviewers // ignore: cast_nullable_to_non_nullable
as List<MemberData>,rules: null == rules ? _self.rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,activeToday: null == activeToday ? _self.activeToday : activeToday // ignore: cast_nullable_to_non_nullable
as int,locationCity: null == locationCity ? _self.locationCity : locationCity // ignore: cast_nullable_to_non_nullable
as String,locationCountry: null == locationCountry ? _self.locationCountry : locationCountry // ignore: cast_nullable_to_non_nullable
as String,deliveryModes: null == deliveryModes ? _self.deliveryModes : deliveryModes // ignore: cast_nullable_to_non_nullable
as List<String>,distanceKm: freezed == distanceKm ? _self.distanceKm : distanceKm // ignore: cast_nullable_to_non_nullable
as double?,ownerData: null == ownerData ? _self.ownerData : ownerData // ignore: cast_nullable_to_non_nullable
as List<OwnerData>,membershipRole: freezed == membershipRole ? _self.membershipRole : membershipRole // ignore: cast_nullable_to_non_nullable
as String?,isMember: null == isMember ? _self.isMember : isMember // ignore: cast_nullable_to_non_nullable
as bool,followedMembers: null == followedMembers ? _self.followedMembers : followedMembers // ignore: cast_nullable_to_non_nullable
as List<FollowedMember>,followedMembersCount: null == followedMembersCount ? _self.followedMembersCount : followedMembersCount // ignore: cast_nullable_to_non_nullable
as int,locationSummary: freezed == locationSummary ? _self.locationSummary : locationSummary // ignore: cast_nullable_to_non_nullable
as LocationSummary?,registrationStatus: null == registrationStatus ? _self.registrationStatus : registrationStatus // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of Gym
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocationSummaryCopyWith<$Res>? get locationSummary {
    if (_self.locationSummary == null) {
    return null;
  }

  return $LocationSummaryCopyWith<$Res>(_self.locationSummary!, (value) {
    return _then(_self.copyWith(locationSummary: value));
  });
}
}


/// Adds pattern-matching-related methods to [Gym].
extension GymPatterns on Gym {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Gym value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Gym() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Gym value)  $default,){
final _that = this;
switch (_that) {
case _Gym():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Gym value)?  $default,){
final _that = this;
switch (_that) {
case _Gym() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String handle, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'logoUrl', fromJson: _str)  String logoUrl, @JsonKey(name: 'coverUrl', fromJson: _str)  String coverUrl, @JsonKey(fromJson: _str)  String category, @JsonKey(name: 'content_rating', fromJson: _rating)  String contentRating,  List<GymCategory> categories, @JsonKey(name: 'access_type', fromJson: _accessType)  String accessType, @JsonKey(name: 'subscription_type', fromJson: _subscriptionType)  String subscriptionType, @JsonKey(name: 'tier', fromJson: _tier)  String tier, @JsonKey(name: 'gym_type', fromJson: _gymType)  String gymType, @JsonKey(name: 'member_limit', fromJson: _optInt)  int? memberLimit, @JsonKey(name: 'allow_member_posts', fromJson: _bool)  bool allowMemberPosts, @JsonKey(name: 'can_post', fromJson: _optBool)  bool? canPost, @JsonKey(fromJson: _serviceList)  List<GymService> services, @JsonKey(fromJson: _venueList)  List<GymVenue> venues, @JsonKey(name: 'pickup_station_status', fromJson: _optStr)  String? pickupStationStatus, @JsonKey(name: 'online_capacity', fromJson: _int)  int onlineCapacity, @JsonKey(name: 'physical_capacity', fromJson: _int)  int physicalCapacity, @JsonKey(name: 'currently_serving', fromJson: _int)  int currentlyServing, @JsonKey(name: 'is_verified', fromJson: _bool)  bool isVerified, @JsonKey(name: 'is_reviews_enabled', fromJson: _bool)  bool isReviewsEnabled, @JsonKey(name: 'is_donations_enabled', fromJson: _bool)  bool isDonationsEnabled, @JsonKey(name: 'average_rating', fromJson: _optDouble)  double? averageRating, @JsonKey(name: 'review_count', fromJson: _int)  int reviewCount, @JsonKey(name: 'recent_reviewers')  List<MemberData> recentReviewers, @JsonKey(fromJson: _strList)  List<String> rules, @JsonKey(fromJson: _strList)  List<String> tags, @JsonKey(name: 'member_count', fromJson: _int)  int memberCount, @JsonKey(name: 'active_today', fromJson: _int)  int activeToday, @JsonKey(name: 'location_city', fromJson: _str)  String locationCity, @JsonKey(name: 'location_country', fromJson: _str)  String locationCountry, @JsonKey(name: 'delivery_modes', fromJson: _strList)  List<String> deliveryModes, @JsonKey(name: 'distance_km', fromJson: _optDouble)  double? distanceKm, @JsonKey(name: 'owner_data')  List<OwnerData> ownerData, @JsonKey(name: 'membership_role', fromJson: _optStr)  String? membershipRole, @JsonKey(name: 'is_member', fromJson: _bool)  bool isMember, @JsonKey(name: 'followed_members')  List<FollowedMember> followedMembers, @JsonKey(name: 'followed_members_count', fromJson: _int)  int followedMembersCount, @JsonKey(name: 'location_summary')  LocationSummary? locationSummary, @JsonKey(name: 'registration_status', fromJson: _registrationStatus)  String registrationStatus, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt, @JsonKey(name: 'updated_at', fromJson: _optStr)  String? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Gym() when $default != null:
return $default(_that.id,_that.name,_that.handle,_that.description,_that.logoUrl,_that.coverUrl,_that.category,_that.contentRating,_that.categories,_that.accessType,_that.subscriptionType,_that.tier,_that.gymType,_that.memberLimit,_that.allowMemberPosts,_that.canPost,_that.services,_that.venues,_that.pickupStationStatus,_that.onlineCapacity,_that.physicalCapacity,_that.currentlyServing,_that.isVerified,_that.isReviewsEnabled,_that.isDonationsEnabled,_that.averageRating,_that.reviewCount,_that.recentReviewers,_that.rules,_that.tags,_that.memberCount,_that.activeToday,_that.locationCity,_that.locationCountry,_that.deliveryModes,_that.distanceKm,_that.ownerData,_that.membershipRole,_that.isMember,_that.followedMembers,_that.followedMembersCount,_that.locationSummary,_that.registrationStatus,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String handle, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'logoUrl', fromJson: _str)  String logoUrl, @JsonKey(name: 'coverUrl', fromJson: _str)  String coverUrl, @JsonKey(fromJson: _str)  String category, @JsonKey(name: 'content_rating', fromJson: _rating)  String contentRating,  List<GymCategory> categories, @JsonKey(name: 'access_type', fromJson: _accessType)  String accessType, @JsonKey(name: 'subscription_type', fromJson: _subscriptionType)  String subscriptionType, @JsonKey(name: 'tier', fromJson: _tier)  String tier, @JsonKey(name: 'gym_type', fromJson: _gymType)  String gymType, @JsonKey(name: 'member_limit', fromJson: _optInt)  int? memberLimit, @JsonKey(name: 'allow_member_posts', fromJson: _bool)  bool allowMemberPosts, @JsonKey(name: 'can_post', fromJson: _optBool)  bool? canPost, @JsonKey(fromJson: _serviceList)  List<GymService> services, @JsonKey(fromJson: _venueList)  List<GymVenue> venues, @JsonKey(name: 'pickup_station_status', fromJson: _optStr)  String? pickupStationStatus, @JsonKey(name: 'online_capacity', fromJson: _int)  int onlineCapacity, @JsonKey(name: 'physical_capacity', fromJson: _int)  int physicalCapacity, @JsonKey(name: 'currently_serving', fromJson: _int)  int currentlyServing, @JsonKey(name: 'is_verified', fromJson: _bool)  bool isVerified, @JsonKey(name: 'is_reviews_enabled', fromJson: _bool)  bool isReviewsEnabled, @JsonKey(name: 'is_donations_enabled', fromJson: _bool)  bool isDonationsEnabled, @JsonKey(name: 'average_rating', fromJson: _optDouble)  double? averageRating, @JsonKey(name: 'review_count', fromJson: _int)  int reviewCount, @JsonKey(name: 'recent_reviewers')  List<MemberData> recentReviewers, @JsonKey(fromJson: _strList)  List<String> rules, @JsonKey(fromJson: _strList)  List<String> tags, @JsonKey(name: 'member_count', fromJson: _int)  int memberCount, @JsonKey(name: 'active_today', fromJson: _int)  int activeToday, @JsonKey(name: 'location_city', fromJson: _str)  String locationCity, @JsonKey(name: 'location_country', fromJson: _str)  String locationCountry, @JsonKey(name: 'delivery_modes', fromJson: _strList)  List<String> deliveryModes, @JsonKey(name: 'distance_km', fromJson: _optDouble)  double? distanceKm, @JsonKey(name: 'owner_data')  List<OwnerData> ownerData, @JsonKey(name: 'membership_role', fromJson: _optStr)  String? membershipRole, @JsonKey(name: 'is_member', fromJson: _bool)  bool isMember, @JsonKey(name: 'followed_members')  List<FollowedMember> followedMembers, @JsonKey(name: 'followed_members_count', fromJson: _int)  int followedMembersCount, @JsonKey(name: 'location_summary')  LocationSummary? locationSummary, @JsonKey(name: 'registration_status', fromJson: _registrationStatus)  String registrationStatus, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt, @JsonKey(name: 'updated_at', fromJson: _optStr)  String? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _Gym():
return $default(_that.id,_that.name,_that.handle,_that.description,_that.logoUrl,_that.coverUrl,_that.category,_that.contentRating,_that.categories,_that.accessType,_that.subscriptionType,_that.tier,_that.gymType,_that.memberLimit,_that.allowMemberPosts,_that.canPost,_that.services,_that.venues,_that.pickupStationStatus,_that.onlineCapacity,_that.physicalCapacity,_that.currentlyServing,_that.isVerified,_that.isReviewsEnabled,_that.isDonationsEnabled,_that.averageRating,_that.reviewCount,_that.recentReviewers,_that.rules,_that.tags,_that.memberCount,_that.activeToday,_that.locationCity,_that.locationCountry,_that.deliveryModes,_that.distanceKm,_that.ownerData,_that.membershipRole,_that.isMember,_that.followedMembers,_that.followedMembersCount,_that.locationSummary,_that.registrationStatus,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(fromJson: _str)  String name, @JsonKey(fromJson: _str)  String handle, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'logoUrl', fromJson: _str)  String logoUrl, @JsonKey(name: 'coverUrl', fromJson: _str)  String coverUrl, @JsonKey(fromJson: _str)  String category, @JsonKey(name: 'content_rating', fromJson: _rating)  String contentRating,  List<GymCategory> categories, @JsonKey(name: 'access_type', fromJson: _accessType)  String accessType, @JsonKey(name: 'subscription_type', fromJson: _subscriptionType)  String subscriptionType, @JsonKey(name: 'tier', fromJson: _tier)  String tier, @JsonKey(name: 'gym_type', fromJson: _gymType)  String gymType, @JsonKey(name: 'member_limit', fromJson: _optInt)  int? memberLimit, @JsonKey(name: 'allow_member_posts', fromJson: _bool)  bool allowMemberPosts, @JsonKey(name: 'can_post', fromJson: _optBool)  bool? canPost, @JsonKey(fromJson: _serviceList)  List<GymService> services, @JsonKey(fromJson: _venueList)  List<GymVenue> venues, @JsonKey(name: 'pickup_station_status', fromJson: _optStr)  String? pickupStationStatus, @JsonKey(name: 'online_capacity', fromJson: _int)  int onlineCapacity, @JsonKey(name: 'physical_capacity', fromJson: _int)  int physicalCapacity, @JsonKey(name: 'currently_serving', fromJson: _int)  int currentlyServing, @JsonKey(name: 'is_verified', fromJson: _bool)  bool isVerified, @JsonKey(name: 'is_reviews_enabled', fromJson: _bool)  bool isReviewsEnabled, @JsonKey(name: 'is_donations_enabled', fromJson: _bool)  bool isDonationsEnabled, @JsonKey(name: 'average_rating', fromJson: _optDouble)  double? averageRating, @JsonKey(name: 'review_count', fromJson: _int)  int reviewCount, @JsonKey(name: 'recent_reviewers')  List<MemberData> recentReviewers, @JsonKey(fromJson: _strList)  List<String> rules, @JsonKey(fromJson: _strList)  List<String> tags, @JsonKey(name: 'member_count', fromJson: _int)  int memberCount, @JsonKey(name: 'active_today', fromJson: _int)  int activeToday, @JsonKey(name: 'location_city', fromJson: _str)  String locationCity, @JsonKey(name: 'location_country', fromJson: _str)  String locationCountry, @JsonKey(name: 'delivery_modes', fromJson: _strList)  List<String> deliveryModes, @JsonKey(name: 'distance_km', fromJson: _optDouble)  double? distanceKm, @JsonKey(name: 'owner_data')  List<OwnerData> ownerData, @JsonKey(name: 'membership_role', fromJson: _optStr)  String? membershipRole, @JsonKey(name: 'is_member', fromJson: _bool)  bool isMember, @JsonKey(name: 'followed_members')  List<FollowedMember> followedMembers, @JsonKey(name: 'followed_members_count', fromJson: _int)  int followedMembersCount, @JsonKey(name: 'location_summary')  LocationSummary? locationSummary, @JsonKey(name: 'registration_status', fromJson: _registrationStatus)  String registrationStatus, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt, @JsonKey(name: 'updated_at', fromJson: _optStr)  String? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _Gym() when $default != null:
return $default(_that.id,_that.name,_that.handle,_that.description,_that.logoUrl,_that.coverUrl,_that.category,_that.contentRating,_that.categories,_that.accessType,_that.subscriptionType,_that.tier,_that.gymType,_that.memberLimit,_that.allowMemberPosts,_that.canPost,_that.services,_that.venues,_that.pickupStationStatus,_that.onlineCapacity,_that.physicalCapacity,_that.currentlyServing,_that.isVerified,_that.isReviewsEnabled,_that.isDonationsEnabled,_that.averageRating,_that.reviewCount,_that.recentReviewers,_that.rules,_that.tags,_that.memberCount,_that.activeToday,_that.locationCity,_that.locationCountry,_that.deliveryModes,_that.distanceKm,_that.ownerData,_that.membershipRole,_that.isMember,_that.followedMembers,_that.followedMembersCount,_that.locationSummary,_that.registrationStatus,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Gym implements Gym {
  const _Gym({@JsonKey(fromJson: _strId) required this.id, @JsonKey(fromJson: _str) required this.name, @JsonKey(fromJson: _str) required this.handle, @JsonKey(fromJson: _str) this.description = '', @JsonKey(name: 'logoUrl', fromJson: _str) this.logoUrl = '', @JsonKey(name: 'coverUrl', fromJson: _str) this.coverUrl = '', @JsonKey(fromJson: _str) this.category = '', @JsonKey(name: 'content_rating', fromJson: _rating) this.contentRating = 'general', final  List<GymCategory> categories = const <GymCategory>[], @JsonKey(name: 'access_type', fromJson: _accessType) this.accessType = 'public', @JsonKey(name: 'subscription_type', fromJson: _subscriptionType) this.subscriptionType = 'free', @JsonKey(name: 'tier', fromJson: _tier) this.tier = 'regular', @JsonKey(name: 'gym_type', fromJson: _gymType) this.gymType = 'standard', @JsonKey(name: 'member_limit', fromJson: _optInt) this.memberLimit, @JsonKey(name: 'allow_member_posts', fromJson: _bool) this.allowMemberPosts = false, @JsonKey(name: 'can_post', fromJson: _optBool) this.canPost, @JsonKey(fromJson: _serviceList) final  List<GymService> services = const <GymService>[], @JsonKey(fromJson: _venueList) final  List<GymVenue> venues = const <GymVenue>[], @JsonKey(name: 'pickup_station_status', fromJson: _optStr) this.pickupStationStatus, @JsonKey(name: 'online_capacity', fromJson: _int) this.onlineCapacity = 0, @JsonKey(name: 'physical_capacity', fromJson: _int) this.physicalCapacity = 0, @JsonKey(name: 'currently_serving', fromJson: _int) this.currentlyServing = 0, @JsonKey(name: 'is_verified', fromJson: _bool) this.isVerified = false, @JsonKey(name: 'is_reviews_enabled', fromJson: _bool) this.isReviewsEnabled = true, @JsonKey(name: 'is_donations_enabled', fromJson: _bool) this.isDonationsEnabled = false, @JsonKey(name: 'average_rating', fromJson: _optDouble) this.averageRating, @JsonKey(name: 'review_count', fromJson: _int) this.reviewCount = 0, @JsonKey(name: 'recent_reviewers') final  List<MemberData> recentReviewers = const <MemberData>[], @JsonKey(fromJson: _strList) final  List<String> rules = const <String>[], @JsonKey(fromJson: _strList) final  List<String> tags = const <String>[], @JsonKey(name: 'member_count', fromJson: _int) this.memberCount = 0, @JsonKey(name: 'active_today', fromJson: _int) this.activeToday = 0, @JsonKey(name: 'location_city', fromJson: _str) this.locationCity = '', @JsonKey(name: 'location_country', fromJson: _str) this.locationCountry = '', @JsonKey(name: 'delivery_modes', fromJson: _strList) final  List<String> deliveryModes = const <String>[], @JsonKey(name: 'distance_km', fromJson: _optDouble) this.distanceKm, @JsonKey(name: 'owner_data') final  List<OwnerData> ownerData = const <OwnerData>[], @JsonKey(name: 'membership_role', fromJson: _optStr) this.membershipRole, @JsonKey(name: 'is_member', fromJson: _bool) this.isMember = false, @JsonKey(name: 'followed_members') final  List<FollowedMember> followedMembers = const <FollowedMember>[], @JsonKey(name: 'followed_members_count', fromJson: _int) this.followedMembersCount = 0, @JsonKey(name: 'location_summary') this.locationSummary, @JsonKey(name: 'registration_status', fromJson: _registrationStatus) this.registrationStatus = 'unverified', @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt, @JsonKey(name: 'updated_at', fromJson: _optStr) this.updatedAt}): _categories = categories,_services = services,_venues = venues,_recentReviewers = recentReviewers,_rules = rules,_tags = tags,_deliveryModes = deliveryModes,_ownerData = ownerData,_followedMembers = followedMembers;
  factory _Gym.fromJson(Map<String, dynamic> json) => _$GymFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(fromJson: _str) final  String name;
@override@JsonKey(fromJson: _str) final  String handle;
@override@JsonKey(fromJson: _str) final  String description;
@override@JsonKey(name: 'logoUrl', fromJson: _str) final  String logoUrl;
@override@JsonKey(name: 'coverUrl', fromJson: _str) final  String coverUrl;
@override@JsonKey(fromJson: _str) final  String category;
@override@JsonKey(name: 'content_rating', fromJson: _rating) final  String contentRating;
 final  List<GymCategory> _categories;
@override@JsonKey() List<GymCategory> get categories {
  if (_categories is EqualUnmodifiableListView) return _categories;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_categories);
}

@override@JsonKey(name: 'access_type', fromJson: _accessType) final  String accessType;
@override@JsonKey(name: 'subscription_type', fromJson: _subscriptionType) final  String subscriptionType;
@override@JsonKey(name: 'tier', fromJson: _tier) final  String tier;
@override@JsonKey(name: 'gym_type', fromJson: _gymType) final  String gymType;
@override@JsonKey(name: 'member_limit', fromJson: _optInt) final  int? memberLimit;
@override@JsonKey(name: 'allow_member_posts', fromJson: _bool) final  bool allowMemberPosts;
@override@JsonKey(name: 'can_post', fromJson: _optBool) final  bool? canPost;
 final  List<GymService> _services;
@override@JsonKey(fromJson: _serviceList) List<GymService> get services {
  if (_services is EqualUnmodifiableListView) return _services;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_services);
}

 final  List<GymVenue> _venues;
@override@JsonKey(fromJson: _venueList) List<GymVenue> get venues {
  if (_venues is EqualUnmodifiableListView) return _venues;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_venues);
}

@override@JsonKey(name: 'pickup_station_status', fromJson: _optStr) final  String? pickupStationStatus;
@override@JsonKey(name: 'online_capacity', fromJson: _int) final  int onlineCapacity;
@override@JsonKey(name: 'physical_capacity', fromJson: _int) final  int physicalCapacity;
@override@JsonKey(name: 'currently_serving', fromJson: _int) final  int currentlyServing;
@override@JsonKey(name: 'is_verified', fromJson: _bool) final  bool isVerified;
@override@JsonKey(name: 'is_reviews_enabled', fromJson: _bool) final  bool isReviewsEnabled;
@override@JsonKey(name: 'is_donations_enabled', fromJson: _bool) final  bool isDonationsEnabled;
@override@JsonKey(name: 'average_rating', fromJson: _optDouble) final  double? averageRating;
@override@JsonKey(name: 'review_count', fromJson: _int) final  int reviewCount;
 final  List<MemberData> _recentReviewers;
@override@JsonKey(name: 'recent_reviewers') List<MemberData> get recentReviewers {
  if (_recentReviewers is EqualUnmodifiableListView) return _recentReviewers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recentReviewers);
}

 final  List<String> _rules;
@override@JsonKey(fromJson: _strList) List<String> get rules {
  if (_rules is EqualUnmodifiableListView) return _rules;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rules);
}

 final  List<String> _tags;
@override@JsonKey(fromJson: _strList) List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey(name: 'member_count', fromJson: _int) final  int memberCount;
@override@JsonKey(name: 'active_today', fromJson: _int) final  int activeToday;
@override@JsonKey(name: 'location_city', fromJson: _str) final  String locationCity;
@override@JsonKey(name: 'location_country', fromJson: _str) final  String locationCountry;
 final  List<String> _deliveryModes;
@override@JsonKey(name: 'delivery_modes', fromJson: _strList) List<String> get deliveryModes {
  if (_deliveryModes is EqualUnmodifiableListView) return _deliveryModes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_deliveryModes);
}

@override@JsonKey(name: 'distance_km', fromJson: _optDouble) final  double? distanceKm;
 final  List<OwnerData> _ownerData;
@override@JsonKey(name: 'owner_data') List<OwnerData> get ownerData {
  if (_ownerData is EqualUnmodifiableListView) return _ownerData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ownerData);
}

@override@JsonKey(name: 'membership_role', fromJson: _optStr) final  String? membershipRole;
@override@JsonKey(name: 'is_member', fromJson: _bool) final  bool isMember;
 final  List<FollowedMember> _followedMembers;
@override@JsonKey(name: 'followed_members') List<FollowedMember> get followedMembers {
  if (_followedMembers is EqualUnmodifiableListView) return _followedMembers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_followedMembers);
}

@override@JsonKey(name: 'followed_members_count', fromJson: _int) final  int followedMembersCount;
@override@JsonKey(name: 'location_summary') final  LocationSummary? locationSummary;
@override@JsonKey(name: 'registration_status', fromJson: _registrationStatus) final  String registrationStatus;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;
@override@JsonKey(name: 'updated_at', fromJson: _optStr) final  String? updatedAt;

/// Create a copy of Gym
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymCopyWith<_Gym> get copyWith => __$GymCopyWithImpl<_Gym>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Gym&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.handle, handle) || other.handle == handle)&&(identical(other.description, description) || other.description == description)&&(identical(other.logoUrl, logoUrl) || other.logoUrl == logoUrl)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&const DeepCollectionEquality().equals(other._categories, _categories)&&(identical(other.accessType, accessType) || other.accessType == accessType)&&(identical(other.subscriptionType, subscriptionType) || other.subscriptionType == subscriptionType)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.gymType, gymType) || other.gymType == gymType)&&(identical(other.memberLimit, memberLimit) || other.memberLimit == memberLimit)&&(identical(other.allowMemberPosts, allowMemberPosts) || other.allowMemberPosts == allowMemberPosts)&&(identical(other.canPost, canPost) || other.canPost == canPost)&&const DeepCollectionEquality().equals(other._services, _services)&&const DeepCollectionEquality().equals(other._venues, _venues)&&(identical(other.pickupStationStatus, pickupStationStatus) || other.pickupStationStatus == pickupStationStatus)&&(identical(other.onlineCapacity, onlineCapacity) || other.onlineCapacity == onlineCapacity)&&(identical(other.physicalCapacity, physicalCapacity) || other.physicalCapacity == physicalCapacity)&&(identical(other.currentlyServing, currentlyServing) || other.currentlyServing == currentlyServing)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.isReviewsEnabled, isReviewsEnabled) || other.isReviewsEnabled == isReviewsEnabled)&&(identical(other.isDonationsEnabled, isDonationsEnabled) || other.isDonationsEnabled == isDonationsEnabled)&&(identical(other.averageRating, averageRating) || other.averageRating == averageRating)&&(identical(other.reviewCount, reviewCount) || other.reviewCount == reviewCount)&&const DeepCollectionEquality().equals(other._recentReviewers, _recentReviewers)&&const DeepCollectionEquality().equals(other._rules, _rules)&&const DeepCollectionEquality().equals(other._tags, _tags)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&(identical(other.activeToday, activeToday) || other.activeToday == activeToday)&&(identical(other.locationCity, locationCity) || other.locationCity == locationCity)&&(identical(other.locationCountry, locationCountry) || other.locationCountry == locationCountry)&&const DeepCollectionEquality().equals(other._deliveryModes, _deliveryModes)&&(identical(other.distanceKm, distanceKm) || other.distanceKm == distanceKm)&&const DeepCollectionEquality().equals(other._ownerData, _ownerData)&&(identical(other.membershipRole, membershipRole) || other.membershipRole == membershipRole)&&(identical(other.isMember, isMember) || other.isMember == isMember)&&const DeepCollectionEquality().equals(other._followedMembers, _followedMembers)&&(identical(other.followedMembersCount, followedMembersCount) || other.followedMembersCount == followedMembersCount)&&(identical(other.locationSummary, locationSummary) || other.locationSummary == locationSummary)&&(identical(other.registrationStatus, registrationStatus) || other.registrationStatus == registrationStatus)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,name,handle,description,logoUrl,coverUrl,category,contentRating,const DeepCollectionEquality().hash(_categories),accessType,subscriptionType,tier,gymType,memberLimit,allowMemberPosts,canPost,const DeepCollectionEquality().hash(_services),const DeepCollectionEquality().hash(_venues),pickupStationStatus,onlineCapacity,physicalCapacity,currentlyServing,isVerified,isReviewsEnabled,isDonationsEnabled,averageRating,reviewCount,const DeepCollectionEquality().hash(_recentReviewers),const DeepCollectionEquality().hash(_rules),const DeepCollectionEquality().hash(_tags),memberCount,activeToday,locationCity,locationCountry,const DeepCollectionEquality().hash(_deliveryModes),distanceKm,const DeepCollectionEquality().hash(_ownerData),membershipRole,isMember,const DeepCollectionEquality().hash(_followedMembers),followedMembersCount,locationSummary,registrationStatus,createdAt,updatedAt]);

@override
String toString() {
  return 'Gym(id: $id, name: $name, handle: $handle, description: $description, logoUrl: $logoUrl, coverUrl: $coverUrl, category: $category, contentRating: $contentRating, categories: $categories, accessType: $accessType, subscriptionType: $subscriptionType, tier: $tier, gymType: $gymType, memberLimit: $memberLimit, allowMemberPosts: $allowMemberPosts, canPost: $canPost, services: $services, venues: $venues, pickupStationStatus: $pickupStationStatus, onlineCapacity: $onlineCapacity, physicalCapacity: $physicalCapacity, currentlyServing: $currentlyServing, isVerified: $isVerified, isReviewsEnabled: $isReviewsEnabled, isDonationsEnabled: $isDonationsEnabled, averageRating: $averageRating, reviewCount: $reviewCount, recentReviewers: $recentReviewers, rules: $rules, tags: $tags, memberCount: $memberCount, activeToday: $activeToday, locationCity: $locationCity, locationCountry: $locationCountry, deliveryModes: $deliveryModes, distanceKm: $distanceKm, ownerData: $ownerData, membershipRole: $membershipRole, isMember: $isMember, followedMembers: $followedMembers, followedMembersCount: $followedMembersCount, locationSummary: $locationSummary, registrationStatus: $registrationStatus, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$GymCopyWith<$Res> implements $GymCopyWith<$Res> {
  factory _$GymCopyWith(_Gym value, $Res Function(_Gym) _then) = __$GymCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(fromJson: _str) String name,@JsonKey(fromJson: _str) String handle,@JsonKey(fromJson: _str) String description,@JsonKey(name: 'logoUrl', fromJson: _str) String logoUrl,@JsonKey(name: 'coverUrl', fromJson: _str) String coverUrl,@JsonKey(fromJson: _str) String category,@JsonKey(name: 'content_rating', fromJson: _rating) String contentRating, List<GymCategory> categories,@JsonKey(name: 'access_type', fromJson: _accessType) String accessType,@JsonKey(name: 'subscription_type', fromJson: _subscriptionType) String subscriptionType,@JsonKey(name: 'tier', fromJson: _tier) String tier,@JsonKey(name: 'gym_type', fromJson: _gymType) String gymType,@JsonKey(name: 'member_limit', fromJson: _optInt) int? memberLimit,@JsonKey(name: 'allow_member_posts', fromJson: _bool) bool allowMemberPosts,@JsonKey(name: 'can_post', fromJson: _optBool) bool? canPost,@JsonKey(fromJson: _serviceList) List<GymService> services,@JsonKey(fromJson: _venueList) List<GymVenue> venues,@JsonKey(name: 'pickup_station_status', fromJson: _optStr) String? pickupStationStatus,@JsonKey(name: 'online_capacity', fromJson: _int) int onlineCapacity,@JsonKey(name: 'physical_capacity', fromJson: _int) int physicalCapacity,@JsonKey(name: 'currently_serving', fromJson: _int) int currentlyServing,@JsonKey(name: 'is_verified', fromJson: _bool) bool isVerified,@JsonKey(name: 'is_reviews_enabled', fromJson: _bool) bool isReviewsEnabled,@JsonKey(name: 'is_donations_enabled', fromJson: _bool) bool isDonationsEnabled,@JsonKey(name: 'average_rating', fromJson: _optDouble) double? averageRating,@JsonKey(name: 'review_count', fromJson: _int) int reviewCount,@JsonKey(name: 'recent_reviewers') List<MemberData> recentReviewers,@JsonKey(fromJson: _strList) List<String> rules,@JsonKey(fromJson: _strList) List<String> tags,@JsonKey(name: 'member_count', fromJson: _int) int memberCount,@JsonKey(name: 'active_today', fromJson: _int) int activeToday,@JsonKey(name: 'location_city', fromJson: _str) String locationCity,@JsonKey(name: 'location_country', fromJson: _str) String locationCountry,@JsonKey(name: 'delivery_modes', fromJson: _strList) List<String> deliveryModes,@JsonKey(name: 'distance_km', fromJson: _optDouble) double? distanceKm,@JsonKey(name: 'owner_data') List<OwnerData> ownerData,@JsonKey(name: 'membership_role', fromJson: _optStr) String? membershipRole,@JsonKey(name: 'is_member', fromJson: _bool) bool isMember,@JsonKey(name: 'followed_members') List<FollowedMember> followedMembers,@JsonKey(name: 'followed_members_count', fromJson: _int) int followedMembersCount,@JsonKey(name: 'location_summary') LocationSummary? locationSummary,@JsonKey(name: 'registration_status', fromJson: _registrationStatus) String registrationStatus,@JsonKey(name: 'created_at', fromJson: _str) String createdAt,@JsonKey(name: 'updated_at', fromJson: _optStr) String? updatedAt
});


@override $LocationSummaryCopyWith<$Res>? get locationSummary;

}
/// @nodoc
class __$GymCopyWithImpl<$Res>
    implements _$GymCopyWith<$Res> {
  __$GymCopyWithImpl(this._self, this._then);

  final _Gym _self;
  final $Res Function(_Gym) _then;

/// Create a copy of Gym
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? handle = null,Object? description = null,Object? logoUrl = null,Object? coverUrl = null,Object? category = null,Object? contentRating = null,Object? categories = null,Object? accessType = null,Object? subscriptionType = null,Object? tier = null,Object? gymType = null,Object? memberLimit = freezed,Object? allowMemberPosts = null,Object? canPost = freezed,Object? services = null,Object? venues = null,Object? pickupStationStatus = freezed,Object? onlineCapacity = null,Object? physicalCapacity = null,Object? currentlyServing = null,Object? isVerified = null,Object? isReviewsEnabled = null,Object? isDonationsEnabled = null,Object? averageRating = freezed,Object? reviewCount = null,Object? recentReviewers = null,Object? rules = null,Object? tags = null,Object? memberCount = null,Object? activeToday = null,Object? locationCity = null,Object? locationCountry = null,Object? deliveryModes = null,Object? distanceKm = freezed,Object? ownerData = null,Object? membershipRole = freezed,Object? isMember = null,Object? followedMembers = null,Object? followedMembersCount = null,Object? locationSummary = freezed,Object? registrationStatus = null,Object? createdAt = null,Object? updatedAt = freezed,}) {
  return _then(_Gym(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,handle: null == handle ? _self.handle : handle // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,logoUrl: null == logoUrl ? _self.logoUrl : logoUrl // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,categories: null == categories ? _self._categories : categories // ignore: cast_nullable_to_non_nullable
as List<GymCategory>,accessType: null == accessType ? _self.accessType : accessType // ignore: cast_nullable_to_non_nullable
as String,subscriptionType: null == subscriptionType ? _self.subscriptionType : subscriptionType // ignore: cast_nullable_to_non_nullable
as String,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,gymType: null == gymType ? _self.gymType : gymType // ignore: cast_nullable_to_non_nullable
as String,memberLimit: freezed == memberLimit ? _self.memberLimit : memberLimit // ignore: cast_nullable_to_non_nullable
as int?,allowMemberPosts: null == allowMemberPosts ? _self.allowMemberPosts : allowMemberPosts // ignore: cast_nullable_to_non_nullable
as bool,canPost: freezed == canPost ? _self.canPost : canPost // ignore: cast_nullable_to_non_nullable
as bool?,services: null == services ? _self._services : services // ignore: cast_nullable_to_non_nullable
as List<GymService>,venues: null == venues ? _self._venues : venues // ignore: cast_nullable_to_non_nullable
as List<GymVenue>,pickupStationStatus: freezed == pickupStationStatus ? _self.pickupStationStatus : pickupStationStatus // ignore: cast_nullable_to_non_nullable
as String?,onlineCapacity: null == onlineCapacity ? _self.onlineCapacity : onlineCapacity // ignore: cast_nullable_to_non_nullable
as int,physicalCapacity: null == physicalCapacity ? _self.physicalCapacity : physicalCapacity // ignore: cast_nullable_to_non_nullable
as int,currentlyServing: null == currentlyServing ? _self.currentlyServing : currentlyServing // ignore: cast_nullable_to_non_nullable
as int,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,isReviewsEnabled: null == isReviewsEnabled ? _self.isReviewsEnabled : isReviewsEnabled // ignore: cast_nullable_to_non_nullable
as bool,isDonationsEnabled: null == isDonationsEnabled ? _self.isDonationsEnabled : isDonationsEnabled // ignore: cast_nullable_to_non_nullable
as bool,averageRating: freezed == averageRating ? _self.averageRating : averageRating // ignore: cast_nullable_to_non_nullable
as double?,reviewCount: null == reviewCount ? _self.reviewCount : reviewCount // ignore: cast_nullable_to_non_nullable
as int,recentReviewers: null == recentReviewers ? _self._recentReviewers : recentReviewers // ignore: cast_nullable_to_non_nullable
as List<MemberData>,rules: null == rules ? _self._rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,activeToday: null == activeToday ? _self.activeToday : activeToday // ignore: cast_nullable_to_non_nullable
as int,locationCity: null == locationCity ? _self.locationCity : locationCity // ignore: cast_nullable_to_non_nullable
as String,locationCountry: null == locationCountry ? _self.locationCountry : locationCountry // ignore: cast_nullable_to_non_nullable
as String,deliveryModes: null == deliveryModes ? _self._deliveryModes : deliveryModes // ignore: cast_nullable_to_non_nullable
as List<String>,distanceKm: freezed == distanceKm ? _self.distanceKm : distanceKm // ignore: cast_nullable_to_non_nullable
as double?,ownerData: null == ownerData ? _self._ownerData : ownerData // ignore: cast_nullable_to_non_nullable
as List<OwnerData>,membershipRole: freezed == membershipRole ? _self.membershipRole : membershipRole // ignore: cast_nullable_to_non_nullable
as String?,isMember: null == isMember ? _self.isMember : isMember // ignore: cast_nullable_to_non_nullable
as bool,followedMembers: null == followedMembers ? _self._followedMembers : followedMembers // ignore: cast_nullable_to_non_nullable
as List<FollowedMember>,followedMembersCount: null == followedMembersCount ? _self.followedMembersCount : followedMembersCount // ignore: cast_nullable_to_non_nullable
as int,locationSummary: freezed == locationSummary ? _self.locationSummary : locationSummary // ignore: cast_nullable_to_non_nullable
as LocationSummary?,registrationStatus: null == registrationStatus ? _self.registrationStatus : registrationStatus // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of Gym
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$LocationSummaryCopyWith<$Res>? get locationSummary {
    if (_self.locationSummary == null) {
    return null;
  }

  return $LocationSummaryCopyWith<$Res>(_self.locationSummary!, (value) {
    return _then(_self.copyWith(locationSummary: value));
  });
}
}


/// @nodoc
mixin _$GymMembership {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _strId) String get gymId;@JsonKey(name: 'member_id', fromJson: _strId) String get memberId;@JsonKey(fromJson: _memberRole) String get role;@JsonKey(name: 'subscription_active', fromJson: _bool) bool get subscriptionActive;@JsonKey(name: 'subscription_expires_at', fromJson: _optStr) String? get subscriptionExpiresAt;@JsonKey(name: 'member_data', fromJson: _memberData) MemberData get memberData;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;
/// Create a copy of GymMembership
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymMembershipCopyWith<GymMembership> get copyWith => _$GymMembershipCopyWithImpl<GymMembership>(this as GymMembership, _$identity);

  /// Serializes this GymMembership to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymMembership&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.memberId, memberId) || other.memberId == memberId)&&(identical(other.role, role) || other.role == role)&&(identical(other.subscriptionActive, subscriptionActive) || other.subscriptionActive == subscriptionActive)&&(identical(other.subscriptionExpiresAt, subscriptionExpiresAt) || other.subscriptionExpiresAt == subscriptionExpiresAt)&&(identical(other.memberData, memberData) || other.memberData == memberData)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,memberId,role,subscriptionActive,subscriptionExpiresAt,memberData,createdAt);

@override
String toString() {
  return 'GymMembership(id: $id, gymId: $gymId, memberId: $memberId, role: $role, subscriptionActive: $subscriptionActive, subscriptionExpiresAt: $subscriptionExpiresAt, memberData: $memberData, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $GymMembershipCopyWith<$Res>  {
  factory $GymMembershipCopyWith(GymMembership value, $Res Function(GymMembership) _then) = _$GymMembershipCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(name: 'member_id', fromJson: _strId) String memberId,@JsonKey(fromJson: _memberRole) String role,@JsonKey(name: 'subscription_active', fromJson: _bool) bool subscriptionActive,@JsonKey(name: 'subscription_expires_at', fromJson: _optStr) String? subscriptionExpiresAt,@JsonKey(name: 'member_data', fromJson: _memberData) MemberData memberData,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


$MemberDataCopyWith<$Res> get memberData;

}
/// @nodoc
class _$GymMembershipCopyWithImpl<$Res>
    implements $GymMembershipCopyWith<$Res> {
  _$GymMembershipCopyWithImpl(this._self, this._then);

  final GymMembership _self;
  final $Res Function(GymMembership) _then;

/// Create a copy of GymMembership
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = null,Object? memberId = null,Object? role = null,Object? subscriptionActive = null,Object? subscriptionExpiresAt = freezed,Object? memberData = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,memberId: null == memberId ? _self.memberId : memberId // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,subscriptionActive: null == subscriptionActive ? _self.subscriptionActive : subscriptionActive // ignore: cast_nullable_to_non_nullable
as bool,subscriptionExpiresAt: freezed == subscriptionExpiresAt ? _self.subscriptionExpiresAt : subscriptionExpiresAt // ignore: cast_nullable_to_non_nullable
as String?,memberData: null == memberData ? _self.memberData : memberData // ignore: cast_nullable_to_non_nullable
as MemberData,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of GymMembership
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get memberData {
  
  return $MemberDataCopyWith<$Res>(_self.memberData, (value) {
    return _then(_self.copyWith(memberData: value));
  });
}
}


/// Adds pattern-matching-related methods to [GymMembership].
extension GymMembershipPatterns on GymMembership {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymMembership value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymMembership() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymMembership value)  $default,){
final _that = this;
switch (_that) {
case _GymMembership():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymMembership value)?  $default,){
final _that = this;
switch (_that) {
case _GymMembership() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(name: 'member_id', fromJson: _strId)  String memberId, @JsonKey(fromJson: _memberRole)  String role, @JsonKey(name: 'subscription_active', fromJson: _bool)  bool subscriptionActive, @JsonKey(name: 'subscription_expires_at', fromJson: _optStr)  String? subscriptionExpiresAt, @JsonKey(name: 'member_data', fromJson: _memberData)  MemberData memberData, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymMembership() when $default != null:
return $default(_that.id,_that.gymId,_that.memberId,_that.role,_that.subscriptionActive,_that.subscriptionExpiresAt,_that.memberData,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(name: 'member_id', fromJson: _strId)  String memberId, @JsonKey(fromJson: _memberRole)  String role, @JsonKey(name: 'subscription_active', fromJson: _bool)  bool subscriptionActive, @JsonKey(name: 'subscription_expires_at', fromJson: _optStr)  String? subscriptionExpiresAt, @JsonKey(name: 'member_data', fromJson: _memberData)  MemberData memberData, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _GymMembership():
return $default(_that.id,_that.gymId,_that.memberId,_that.role,_that.subscriptionActive,_that.subscriptionExpiresAt,_that.memberData,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(name: 'member_id', fromJson: _strId)  String memberId, @JsonKey(fromJson: _memberRole)  String role, @JsonKey(name: 'subscription_active', fromJson: _bool)  bool subscriptionActive, @JsonKey(name: 'subscription_expires_at', fromJson: _optStr)  String? subscriptionExpiresAt, @JsonKey(name: 'member_data', fromJson: _memberData)  MemberData memberData, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GymMembership() when $default != null:
return $default(_that.id,_that.gymId,_that.memberId,_that.role,_that.subscriptionActive,_that.subscriptionExpiresAt,_that.memberData,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymMembership implements GymMembership {
  const _GymMembership({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _strId) required this.gymId, @JsonKey(name: 'member_id', fromJson: _strId) required this.memberId, @JsonKey(fromJson: _memberRole) this.role = 'member', @JsonKey(name: 'subscription_active', fromJson: _bool) this.subscriptionActive = false, @JsonKey(name: 'subscription_expires_at', fromJson: _optStr) this.subscriptionExpiresAt, @JsonKey(name: 'member_data', fromJson: _memberData) required this.memberData, @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt});
  factory _GymMembership.fromJson(Map<String, dynamic> json) => _$GymMembershipFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _strId) final  String gymId;
@override@JsonKey(name: 'member_id', fromJson: _strId) final  String memberId;
@override@JsonKey(fromJson: _memberRole) final  String role;
@override@JsonKey(name: 'subscription_active', fromJson: _bool) final  bool subscriptionActive;
@override@JsonKey(name: 'subscription_expires_at', fromJson: _optStr) final  String? subscriptionExpiresAt;
@override@JsonKey(name: 'member_data', fromJson: _memberData) final  MemberData memberData;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;

/// Create a copy of GymMembership
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymMembershipCopyWith<_GymMembership> get copyWith => __$GymMembershipCopyWithImpl<_GymMembership>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymMembershipToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymMembership&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.memberId, memberId) || other.memberId == memberId)&&(identical(other.role, role) || other.role == role)&&(identical(other.subscriptionActive, subscriptionActive) || other.subscriptionActive == subscriptionActive)&&(identical(other.subscriptionExpiresAt, subscriptionExpiresAt) || other.subscriptionExpiresAt == subscriptionExpiresAt)&&(identical(other.memberData, memberData) || other.memberData == memberData)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,memberId,role,subscriptionActive,subscriptionExpiresAt,memberData,createdAt);

@override
String toString() {
  return 'GymMembership(id: $id, gymId: $gymId, memberId: $memberId, role: $role, subscriptionActive: $subscriptionActive, subscriptionExpiresAt: $subscriptionExpiresAt, memberData: $memberData, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GymMembershipCopyWith<$Res> implements $GymMembershipCopyWith<$Res> {
  factory _$GymMembershipCopyWith(_GymMembership value, $Res Function(_GymMembership) _then) = __$GymMembershipCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(name: 'member_id', fromJson: _strId) String memberId,@JsonKey(fromJson: _memberRole) String role,@JsonKey(name: 'subscription_active', fromJson: _bool) bool subscriptionActive,@JsonKey(name: 'subscription_expires_at', fromJson: _optStr) String? subscriptionExpiresAt,@JsonKey(name: 'member_data', fromJson: _memberData) MemberData memberData,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


@override $MemberDataCopyWith<$Res> get memberData;

}
/// @nodoc
class __$GymMembershipCopyWithImpl<$Res>
    implements _$GymMembershipCopyWith<$Res> {
  __$GymMembershipCopyWithImpl(this._self, this._then);

  final _GymMembership _self;
  final $Res Function(_GymMembership) _then;

/// Create a copy of GymMembership
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = null,Object? memberId = null,Object? role = null,Object? subscriptionActive = null,Object? subscriptionExpiresAt = freezed,Object? memberData = null,Object? createdAt = null,}) {
  return _then(_GymMembership(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,memberId: null == memberId ? _self.memberId : memberId // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,subscriptionActive: null == subscriptionActive ? _self.subscriptionActive : subscriptionActive // ignore: cast_nullable_to_non_nullable
as bool,subscriptionExpiresAt: freezed == subscriptionExpiresAt ? _self.subscriptionExpiresAt : subscriptionExpiresAt // ignore: cast_nullable_to_non_nullable
as String?,memberData: null == memberData ? _self.memberData : memberData // ignore: cast_nullable_to_non_nullable
as MemberData,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of GymMembership
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get memberData {
  
  return $MemberDataCopyWith<$Res>(_self.memberData, (value) {
    return _then(_self.copyWith(memberData: value));
  });
}
}


/// @nodoc
mixin _$JoinRequest {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _strId) String get gymId;@JsonKey(fromJson: _strId) String get requester;@JsonKey(name: 'requester_data', fromJson: _memberData) MemberData get requesterData;@JsonKey(fromJson: _str) String get message;@JsonKey(fromJson: _pendingStatus) String get status;@JsonKey(name: 'reviewed_by', fromJson: _optStrId) String? get reviewedBy;@JsonKey(name: 'reviewed_at', fromJson: _optStr) String? get reviewedAt;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;
/// Create a copy of JoinRequest
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$JoinRequestCopyWith<JoinRequest> get copyWith => _$JoinRequestCopyWithImpl<JoinRequest>(this as JoinRequest, _$identity);

  /// Serializes this JoinRequest to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is JoinRequest&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.requester, requester) || other.requester == requester)&&(identical(other.requesterData, requesterData) || other.requesterData == requesterData)&&(identical(other.message, message) || other.message == message)&&(identical(other.status, status) || other.status == status)&&(identical(other.reviewedBy, reviewedBy) || other.reviewedBy == reviewedBy)&&(identical(other.reviewedAt, reviewedAt) || other.reviewedAt == reviewedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,requester,requesterData,message,status,reviewedBy,reviewedAt,createdAt);

@override
String toString() {
  return 'JoinRequest(id: $id, gymId: $gymId, requester: $requester, requesterData: $requesterData, message: $message, status: $status, reviewedBy: $reviewedBy, reviewedAt: $reviewedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $JoinRequestCopyWith<$Res>  {
  factory $JoinRequestCopyWith(JoinRequest value, $Res Function(JoinRequest) _then) = _$JoinRequestCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String requester,@JsonKey(name: 'requester_data', fromJson: _memberData) MemberData requesterData,@JsonKey(fromJson: _str) String message,@JsonKey(fromJson: _pendingStatus) String status,@JsonKey(name: 'reviewed_by', fromJson: _optStrId) String? reviewedBy,@JsonKey(name: 'reviewed_at', fromJson: _optStr) String? reviewedAt,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


$MemberDataCopyWith<$Res> get requesterData;

}
/// @nodoc
class _$JoinRequestCopyWithImpl<$Res>
    implements $JoinRequestCopyWith<$Res> {
  _$JoinRequestCopyWithImpl(this._self, this._then);

  final JoinRequest _self;
  final $Res Function(JoinRequest) _then;

/// Create a copy of JoinRequest
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = null,Object? requester = null,Object? requesterData = null,Object? message = null,Object? status = null,Object? reviewedBy = freezed,Object? reviewedAt = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,requester: null == requester ? _self.requester : requester // ignore: cast_nullable_to_non_nullable
as String,requesterData: null == requesterData ? _self.requesterData : requesterData // ignore: cast_nullable_to_non_nullable
as MemberData,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reviewedBy: freezed == reviewedBy ? _self.reviewedBy : reviewedBy // ignore: cast_nullable_to_non_nullable
as String?,reviewedAt: freezed == reviewedAt ? _self.reviewedAt : reviewedAt // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of JoinRequest
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get requesterData {
  
  return $MemberDataCopyWith<$Res>(_self.requesterData, (value) {
    return _then(_self.copyWith(requesterData: value));
  });
}
}


/// Adds pattern-matching-related methods to [JoinRequest].
extension JoinRequestPatterns on JoinRequest {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _JoinRequest value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _JoinRequest() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _JoinRequest value)  $default,){
final _that = this;
switch (_that) {
case _JoinRequest():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _JoinRequest value)?  $default,){
final _that = this;
switch (_that) {
case _JoinRequest() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String requester, @JsonKey(name: 'requester_data', fromJson: _memberData)  MemberData requesterData, @JsonKey(fromJson: _str)  String message, @JsonKey(fromJson: _pendingStatus)  String status, @JsonKey(name: 'reviewed_by', fromJson: _optStrId)  String? reviewedBy, @JsonKey(name: 'reviewed_at', fromJson: _optStr)  String? reviewedAt, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _JoinRequest() when $default != null:
return $default(_that.id,_that.gymId,_that.requester,_that.requesterData,_that.message,_that.status,_that.reviewedBy,_that.reviewedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String requester, @JsonKey(name: 'requester_data', fromJson: _memberData)  MemberData requesterData, @JsonKey(fromJson: _str)  String message, @JsonKey(fromJson: _pendingStatus)  String status, @JsonKey(name: 'reviewed_by', fromJson: _optStrId)  String? reviewedBy, @JsonKey(name: 'reviewed_at', fromJson: _optStr)  String? reviewedAt, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _JoinRequest():
return $default(_that.id,_that.gymId,_that.requester,_that.requesterData,_that.message,_that.status,_that.reviewedBy,_that.reviewedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String requester, @JsonKey(name: 'requester_data', fromJson: _memberData)  MemberData requesterData, @JsonKey(fromJson: _str)  String message, @JsonKey(fromJson: _pendingStatus)  String status, @JsonKey(name: 'reviewed_by', fromJson: _optStrId)  String? reviewedBy, @JsonKey(name: 'reviewed_at', fromJson: _optStr)  String? reviewedAt, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _JoinRequest() when $default != null:
return $default(_that.id,_that.gymId,_that.requester,_that.requesterData,_that.message,_that.status,_that.reviewedBy,_that.reviewedAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _JoinRequest implements JoinRequest {
  const _JoinRequest({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _strId) required this.gymId, @JsonKey(fromJson: _strId) required this.requester, @JsonKey(name: 'requester_data', fromJson: _memberData) required this.requesterData, @JsonKey(fromJson: _str) this.message = '', @JsonKey(fromJson: _pendingStatus) this.status = 'pending', @JsonKey(name: 'reviewed_by', fromJson: _optStrId) this.reviewedBy, @JsonKey(name: 'reviewed_at', fromJson: _optStr) this.reviewedAt, @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt});
  factory _JoinRequest.fromJson(Map<String, dynamic> json) => _$JoinRequestFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _strId) final  String gymId;
@override@JsonKey(fromJson: _strId) final  String requester;
@override@JsonKey(name: 'requester_data', fromJson: _memberData) final  MemberData requesterData;
@override@JsonKey(fromJson: _str) final  String message;
@override@JsonKey(fromJson: _pendingStatus) final  String status;
@override@JsonKey(name: 'reviewed_by', fromJson: _optStrId) final  String? reviewedBy;
@override@JsonKey(name: 'reviewed_at', fromJson: _optStr) final  String? reviewedAt;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;

/// Create a copy of JoinRequest
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$JoinRequestCopyWith<_JoinRequest> get copyWith => __$JoinRequestCopyWithImpl<_JoinRequest>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$JoinRequestToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _JoinRequest&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.requester, requester) || other.requester == requester)&&(identical(other.requesterData, requesterData) || other.requesterData == requesterData)&&(identical(other.message, message) || other.message == message)&&(identical(other.status, status) || other.status == status)&&(identical(other.reviewedBy, reviewedBy) || other.reviewedBy == reviewedBy)&&(identical(other.reviewedAt, reviewedAt) || other.reviewedAt == reviewedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,requester,requesterData,message,status,reviewedBy,reviewedAt,createdAt);

@override
String toString() {
  return 'JoinRequest(id: $id, gymId: $gymId, requester: $requester, requesterData: $requesterData, message: $message, status: $status, reviewedBy: $reviewedBy, reviewedAt: $reviewedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$JoinRequestCopyWith<$Res> implements $JoinRequestCopyWith<$Res> {
  factory _$JoinRequestCopyWith(_JoinRequest value, $Res Function(_JoinRequest) _then) = __$JoinRequestCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String requester,@JsonKey(name: 'requester_data', fromJson: _memberData) MemberData requesterData,@JsonKey(fromJson: _str) String message,@JsonKey(fromJson: _pendingStatus) String status,@JsonKey(name: 'reviewed_by', fromJson: _optStrId) String? reviewedBy,@JsonKey(name: 'reviewed_at', fromJson: _optStr) String? reviewedAt,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


@override $MemberDataCopyWith<$Res> get requesterData;

}
/// @nodoc
class __$JoinRequestCopyWithImpl<$Res>
    implements _$JoinRequestCopyWith<$Res> {
  __$JoinRequestCopyWithImpl(this._self, this._then);

  final _JoinRequest _self;
  final $Res Function(_JoinRequest) _then;

/// Create a copy of JoinRequest
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = null,Object? requester = null,Object? requesterData = null,Object? message = null,Object? status = null,Object? reviewedBy = freezed,Object? reviewedAt = freezed,Object? createdAt = null,}) {
  return _then(_JoinRequest(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,requester: null == requester ? _self.requester : requester // ignore: cast_nullable_to_non_nullable
as String,requesterData: null == requesterData ? _self.requesterData : requesterData // ignore: cast_nullable_to_non_nullable
as MemberData,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reviewedBy: freezed == reviewedBy ? _self.reviewedBy : reviewedBy // ignore: cast_nullable_to_non_nullable
as String?,reviewedAt: freezed == reviewedAt ? _self.reviewedAt : reviewedAt // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of JoinRequest
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get requesterData {
  
  return $MemberDataCopyWith<$Res>(_self.requesterData, (value) {
    return _then(_self.copyWith(requesterData: value));
  });
}
}


/// @nodoc
mixin _$GymInvite {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _strId) String get gymId;@JsonKey(name: 'invited_user', fromJson: _strId) String get invitedUser;@JsonKey(name: 'invited_user_data', fromJson: _memberData) MemberData get invitedUserData;@JsonKey(name: 'invited_by', fromJson: _strId) String get invitedBy;@JsonKey(name: 'invited_by_data', fromJson: _dynMap) Map<String, dynamic> get invitedByData;@JsonKey(fromJson: _pendingStatus) String get status;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;
/// Create a copy of GymInvite
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymInviteCopyWith<GymInvite> get copyWith => _$GymInviteCopyWithImpl<GymInvite>(this as GymInvite, _$identity);

  /// Serializes this GymInvite to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymInvite&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.invitedUser, invitedUser) || other.invitedUser == invitedUser)&&(identical(other.invitedUserData, invitedUserData) || other.invitedUserData == invitedUserData)&&(identical(other.invitedBy, invitedBy) || other.invitedBy == invitedBy)&&const DeepCollectionEquality().equals(other.invitedByData, invitedByData)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,invitedUser,invitedUserData,invitedBy,const DeepCollectionEquality().hash(invitedByData),status,createdAt);

@override
String toString() {
  return 'GymInvite(id: $id, gymId: $gymId, invitedUser: $invitedUser, invitedUserData: $invitedUserData, invitedBy: $invitedBy, invitedByData: $invitedByData, status: $status, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $GymInviteCopyWith<$Res>  {
  factory $GymInviteCopyWith(GymInvite value, $Res Function(GymInvite) _then) = _$GymInviteCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(name: 'invited_user', fromJson: _strId) String invitedUser,@JsonKey(name: 'invited_user_data', fromJson: _memberData) MemberData invitedUserData,@JsonKey(name: 'invited_by', fromJson: _strId) String invitedBy,@JsonKey(name: 'invited_by_data', fromJson: _dynMap) Map<String, dynamic> invitedByData,@JsonKey(fromJson: _pendingStatus) String status,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


$MemberDataCopyWith<$Res> get invitedUserData;

}
/// @nodoc
class _$GymInviteCopyWithImpl<$Res>
    implements $GymInviteCopyWith<$Res> {
  _$GymInviteCopyWithImpl(this._self, this._then);

  final GymInvite _self;
  final $Res Function(GymInvite) _then;

/// Create a copy of GymInvite
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = null,Object? invitedUser = null,Object? invitedUserData = null,Object? invitedBy = null,Object? invitedByData = null,Object? status = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,invitedUser: null == invitedUser ? _self.invitedUser : invitedUser // ignore: cast_nullable_to_non_nullable
as String,invitedUserData: null == invitedUserData ? _self.invitedUserData : invitedUserData // ignore: cast_nullable_to_non_nullable
as MemberData,invitedBy: null == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String,invitedByData: null == invitedByData ? _self.invitedByData : invitedByData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of GymInvite
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get invitedUserData {
  
  return $MemberDataCopyWith<$Res>(_self.invitedUserData, (value) {
    return _then(_self.copyWith(invitedUserData: value));
  });
}
}


/// Adds pattern-matching-related methods to [GymInvite].
extension GymInvitePatterns on GymInvite {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymInvite value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymInvite() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymInvite value)  $default,){
final _that = this;
switch (_that) {
case _GymInvite():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymInvite value)?  $default,){
final _that = this;
switch (_that) {
case _GymInvite() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(name: 'invited_user', fromJson: _strId)  String invitedUser, @JsonKey(name: 'invited_user_data', fromJson: _memberData)  MemberData invitedUserData, @JsonKey(name: 'invited_by', fromJson: _strId)  String invitedBy, @JsonKey(name: 'invited_by_data', fromJson: _dynMap)  Map<String, dynamic> invitedByData, @JsonKey(fromJson: _pendingStatus)  String status, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymInvite() when $default != null:
return $default(_that.id,_that.gymId,_that.invitedUser,_that.invitedUserData,_that.invitedBy,_that.invitedByData,_that.status,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(name: 'invited_user', fromJson: _strId)  String invitedUser, @JsonKey(name: 'invited_user_data', fromJson: _memberData)  MemberData invitedUserData, @JsonKey(name: 'invited_by', fromJson: _strId)  String invitedBy, @JsonKey(name: 'invited_by_data', fromJson: _dynMap)  Map<String, dynamic> invitedByData, @JsonKey(fromJson: _pendingStatus)  String status, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _GymInvite():
return $default(_that.id,_that.gymId,_that.invitedUser,_that.invitedUserData,_that.invitedBy,_that.invitedByData,_that.status,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(name: 'invited_user', fromJson: _strId)  String invitedUser, @JsonKey(name: 'invited_user_data', fromJson: _memberData)  MemberData invitedUserData, @JsonKey(name: 'invited_by', fromJson: _strId)  String invitedBy, @JsonKey(name: 'invited_by_data', fromJson: _dynMap)  Map<String, dynamic> invitedByData, @JsonKey(fromJson: _pendingStatus)  String status, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GymInvite() when $default != null:
return $default(_that.id,_that.gymId,_that.invitedUser,_that.invitedUserData,_that.invitedBy,_that.invitedByData,_that.status,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymInvite implements GymInvite {
  const _GymInvite({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _strId) required this.gymId, @JsonKey(name: 'invited_user', fromJson: _strId) required this.invitedUser, @JsonKey(name: 'invited_user_data', fromJson: _memberData) required this.invitedUserData, @JsonKey(name: 'invited_by', fromJson: _strId) required this.invitedBy, @JsonKey(name: 'invited_by_data', fromJson: _dynMap) required final  Map<String, dynamic> invitedByData, @JsonKey(fromJson: _pendingStatus) this.status = 'pending', @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt}): _invitedByData = invitedByData;
  factory _GymInvite.fromJson(Map<String, dynamic> json) => _$GymInviteFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _strId) final  String gymId;
@override@JsonKey(name: 'invited_user', fromJson: _strId) final  String invitedUser;
@override@JsonKey(name: 'invited_user_data', fromJson: _memberData) final  MemberData invitedUserData;
@override@JsonKey(name: 'invited_by', fromJson: _strId) final  String invitedBy;
 final  Map<String, dynamic> _invitedByData;
@override@JsonKey(name: 'invited_by_data', fromJson: _dynMap) Map<String, dynamic> get invitedByData {
  if (_invitedByData is EqualUnmodifiableMapView) return _invitedByData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_invitedByData);
}

@override@JsonKey(fromJson: _pendingStatus) final  String status;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;

/// Create a copy of GymInvite
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymInviteCopyWith<_GymInvite> get copyWith => __$GymInviteCopyWithImpl<_GymInvite>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymInviteToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymInvite&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.invitedUser, invitedUser) || other.invitedUser == invitedUser)&&(identical(other.invitedUserData, invitedUserData) || other.invitedUserData == invitedUserData)&&(identical(other.invitedBy, invitedBy) || other.invitedBy == invitedBy)&&const DeepCollectionEquality().equals(other._invitedByData, _invitedByData)&&(identical(other.status, status) || other.status == status)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,invitedUser,invitedUserData,invitedBy,const DeepCollectionEquality().hash(_invitedByData),status,createdAt);

@override
String toString() {
  return 'GymInvite(id: $id, gymId: $gymId, invitedUser: $invitedUser, invitedUserData: $invitedUserData, invitedBy: $invitedBy, invitedByData: $invitedByData, status: $status, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GymInviteCopyWith<$Res> implements $GymInviteCopyWith<$Res> {
  factory _$GymInviteCopyWith(_GymInvite value, $Res Function(_GymInvite) _then) = __$GymInviteCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(name: 'invited_user', fromJson: _strId) String invitedUser,@JsonKey(name: 'invited_user_data', fromJson: _memberData) MemberData invitedUserData,@JsonKey(name: 'invited_by', fromJson: _strId) String invitedBy,@JsonKey(name: 'invited_by_data', fromJson: _dynMap) Map<String, dynamic> invitedByData,@JsonKey(fromJson: _pendingStatus) String status,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


@override $MemberDataCopyWith<$Res> get invitedUserData;

}
/// @nodoc
class __$GymInviteCopyWithImpl<$Res>
    implements _$GymInviteCopyWith<$Res> {
  __$GymInviteCopyWithImpl(this._self, this._then);

  final _GymInvite _self;
  final $Res Function(_GymInvite) _then;

/// Create a copy of GymInvite
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = null,Object? invitedUser = null,Object? invitedUserData = null,Object? invitedBy = null,Object? invitedByData = null,Object? status = null,Object? createdAt = null,}) {
  return _then(_GymInvite(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,invitedUser: null == invitedUser ? _self.invitedUser : invitedUser // ignore: cast_nullable_to_non_nullable
as String,invitedUserData: null == invitedUserData ? _self.invitedUserData : invitedUserData // ignore: cast_nullable_to_non_nullable
as MemberData,invitedBy: null == invitedBy ? _self.invitedBy : invitedBy // ignore: cast_nullable_to_non_nullable
as String,invitedByData: null == invitedByData ? _self._invitedByData : invitedByData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of GymInvite
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get invitedUserData {
  
  return $MemberDataCopyWith<$Res>(_self.invitedUserData, (value) {
    return _then(_self.copyWith(invitedUserData: value));
  });
}
}


/// @nodoc
mixin _$CityResult {

@JsonKey(name: 'place_id', fromJson: _strId) String get placeId;@JsonKey(fromJson: _str) String get city;@JsonKey(fromJson: _str) String get country;@JsonKey(fromJson: _str) String get description;
/// Create a copy of CityResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CityResultCopyWith<CityResult> get copyWith => _$CityResultCopyWithImpl<CityResult>(this as CityResult, _$identity);

  /// Serializes this CityResult to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CityResult&&(identical(other.placeId, placeId) || other.placeId == placeId)&&(identical(other.city, city) || other.city == city)&&(identical(other.country, country) || other.country == country)&&(identical(other.description, description) || other.description == description));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,placeId,city,country,description);

@override
String toString() {
  return 'CityResult(placeId: $placeId, city: $city, country: $country, description: $description)';
}


}

/// @nodoc
abstract mixin class $CityResultCopyWith<$Res>  {
  factory $CityResultCopyWith(CityResult value, $Res Function(CityResult) _then) = _$CityResultCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'place_id', fromJson: _strId) String placeId,@JsonKey(fromJson: _str) String city,@JsonKey(fromJson: _str) String country,@JsonKey(fromJson: _str) String description
});




}
/// @nodoc
class _$CityResultCopyWithImpl<$Res>
    implements $CityResultCopyWith<$Res> {
  _$CityResultCopyWithImpl(this._self, this._then);

  final CityResult _self;
  final $Res Function(CityResult) _then;

/// Create a copy of CityResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? placeId = null,Object? city = null,Object? country = null,Object? description = null,}) {
  return _then(_self.copyWith(
placeId: null == placeId ? _self.placeId : placeId // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CityResult].
extension CityResultPatterns on CityResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CityResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CityResult() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CityResult value)  $default,){
final _that = this;
switch (_that) {
case _CityResult():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CityResult value)?  $default,){
final _that = this;
switch (_that) {
case _CityResult() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'place_id', fromJson: _strId)  String placeId, @JsonKey(fromJson: _str)  String city, @JsonKey(fromJson: _str)  String country, @JsonKey(fromJson: _str)  String description)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CityResult() when $default != null:
return $default(_that.placeId,_that.city,_that.country,_that.description);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'place_id', fromJson: _strId)  String placeId, @JsonKey(fromJson: _str)  String city, @JsonKey(fromJson: _str)  String country, @JsonKey(fromJson: _str)  String description)  $default,) {final _that = this;
switch (_that) {
case _CityResult():
return $default(_that.placeId,_that.city,_that.country,_that.description);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'place_id', fromJson: _strId)  String placeId, @JsonKey(fromJson: _str)  String city, @JsonKey(fromJson: _str)  String country, @JsonKey(fromJson: _str)  String description)?  $default,) {final _that = this;
switch (_that) {
case _CityResult() when $default != null:
return $default(_that.placeId,_that.city,_that.country,_that.description);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CityResult implements CityResult {
  const _CityResult({@JsonKey(name: 'place_id', fromJson: _strId) required this.placeId, @JsonKey(fromJson: _str) required this.city, @JsonKey(fromJson: _str) this.country = '', @JsonKey(fromJson: _str) required this.description});
  factory _CityResult.fromJson(Map<String, dynamic> json) => _$CityResultFromJson(json);

@override@JsonKey(name: 'place_id', fromJson: _strId) final  String placeId;
@override@JsonKey(fromJson: _str) final  String city;
@override@JsonKey(fromJson: _str) final  String country;
@override@JsonKey(fromJson: _str) final  String description;

/// Create a copy of CityResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CityResultCopyWith<_CityResult> get copyWith => __$CityResultCopyWithImpl<_CityResult>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CityResultToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CityResult&&(identical(other.placeId, placeId) || other.placeId == placeId)&&(identical(other.city, city) || other.city == city)&&(identical(other.country, country) || other.country == country)&&(identical(other.description, description) || other.description == description));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,placeId,city,country,description);

@override
String toString() {
  return 'CityResult(placeId: $placeId, city: $city, country: $country, description: $description)';
}


}

/// @nodoc
abstract mixin class _$CityResultCopyWith<$Res> implements $CityResultCopyWith<$Res> {
  factory _$CityResultCopyWith(_CityResult value, $Res Function(_CityResult) _then) = __$CityResultCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'place_id', fromJson: _strId) String placeId,@JsonKey(fromJson: _str) String city,@JsonKey(fromJson: _str) String country,@JsonKey(fromJson: _str) String description
});




}
/// @nodoc
class __$CityResultCopyWithImpl<$Res>
    implements _$CityResultCopyWith<$Res> {
  __$CityResultCopyWithImpl(this._self, this._then);

  final _CityResult _self;
  final $Res Function(_CityResult) _then;

/// Create a copy of CityResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? placeId = null,Object? city = null,Object? country = null,Object? description = null,}) {
  return _then(_CityResult(
placeId: null == placeId ? _self.placeId : placeId // ignore: cast_nullable_to_non_nullable
as String,city: null == city ? _self.city : city // ignore: cast_nullable_to_non_nullable
as String,country: null == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$GymSchedulePost {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _strId) String get gymId;@JsonKey(fromJson: _strId) String get author;@JsonKey(name: 'author_data', fromJson: _memberData) MemberData get authorData;@JsonKey(fromJson: _str) String get title;@JsonKey(fromJson: _str) String get content;@JsonKey(name: 'activity_type', fromJson: _str) String get activityType;@JsonKey(name: 'custom_activity_type', fromJson: _str) String get customActivityType;@JsonKey(name: 'location_mode', fromJson: _str) String get locationMode;@JsonKey(name: 'start_time', fromJson: _optStr) String? get startTime;@JsonKey(name: 'end_time', fromJson: _optStr) String? get endTime;@JsonKey(fromJson: _optStr) String? get recurrence;@JsonKey(name: 'recurrence_end_date', fromJson: _optStr) String? get recurrenceEndDate;@JsonKey(name: 'recurrence_days', fromJson: _intList) List<int>? get recurrenceDays;@JsonKey(name: 'max_slots', fromJson: _int) int get maxSlots;@JsonKey(name: 'enrollment_count', fromJson: _int) int get enrollmentCount;@JsonKey(name: 'is_enrolled', fromJson: _bool) bool get isEnrolled;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;
/// Create a copy of GymSchedulePost
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymSchedulePostCopyWith<GymSchedulePost> get copyWith => _$GymSchedulePostCopyWithImpl<GymSchedulePost>(this as GymSchedulePost, _$identity);

  /// Serializes this GymSchedulePost to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymSchedulePost&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.author, author) || other.author == author)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.title, title) || other.title == title)&&(identical(other.content, content) || other.content == content)&&(identical(other.activityType, activityType) || other.activityType == activityType)&&(identical(other.customActivityType, customActivityType) || other.customActivityType == customActivityType)&&(identical(other.locationMode, locationMode) || other.locationMode == locationMode)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.endTime, endTime) || other.endTime == endTime)&&(identical(other.recurrence, recurrence) || other.recurrence == recurrence)&&(identical(other.recurrenceEndDate, recurrenceEndDate) || other.recurrenceEndDate == recurrenceEndDate)&&const DeepCollectionEquality().equals(other.recurrenceDays, recurrenceDays)&&(identical(other.maxSlots, maxSlots) || other.maxSlots == maxSlots)&&(identical(other.enrollmentCount, enrollmentCount) || other.enrollmentCount == enrollmentCount)&&(identical(other.isEnrolled, isEnrolled) || other.isEnrolled == isEnrolled)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,author,authorData,title,content,activityType,customActivityType,locationMode,startTime,endTime,recurrence,recurrenceEndDate,const DeepCollectionEquality().hash(recurrenceDays),maxSlots,enrollmentCount,isEnrolled,createdAt);

@override
String toString() {
  return 'GymSchedulePost(id: $id, gymId: $gymId, author: $author, authorData: $authorData, title: $title, content: $content, activityType: $activityType, customActivityType: $customActivityType, locationMode: $locationMode, startTime: $startTime, endTime: $endTime, recurrence: $recurrence, recurrenceEndDate: $recurrenceEndDate, recurrenceDays: $recurrenceDays, maxSlots: $maxSlots, enrollmentCount: $enrollmentCount, isEnrolled: $isEnrolled, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $GymSchedulePostCopyWith<$Res>  {
  factory $GymSchedulePostCopyWith(GymSchedulePost value, $Res Function(GymSchedulePost) _then) = _$GymSchedulePostCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String author,@JsonKey(name: 'author_data', fromJson: _memberData) MemberData authorData,@JsonKey(fromJson: _str) String title,@JsonKey(fromJson: _str) String content,@JsonKey(name: 'activity_type', fromJson: _str) String activityType,@JsonKey(name: 'custom_activity_type', fromJson: _str) String customActivityType,@JsonKey(name: 'location_mode', fromJson: _str) String locationMode,@JsonKey(name: 'start_time', fromJson: _optStr) String? startTime,@JsonKey(name: 'end_time', fromJson: _optStr) String? endTime,@JsonKey(fromJson: _optStr) String? recurrence,@JsonKey(name: 'recurrence_end_date', fromJson: _optStr) String? recurrenceEndDate,@JsonKey(name: 'recurrence_days', fromJson: _intList) List<int>? recurrenceDays,@JsonKey(name: 'max_slots', fromJson: _int) int maxSlots,@JsonKey(name: 'enrollment_count', fromJson: _int) int enrollmentCount,@JsonKey(name: 'is_enrolled', fromJson: _bool) bool isEnrolled,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


$MemberDataCopyWith<$Res> get authorData;

}
/// @nodoc
class _$GymSchedulePostCopyWithImpl<$Res>
    implements $GymSchedulePostCopyWith<$Res> {
  _$GymSchedulePostCopyWithImpl(this._self, this._then);

  final GymSchedulePost _self;
  final $Res Function(GymSchedulePost) _then;

/// Create a copy of GymSchedulePost
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = null,Object? author = null,Object? authorData = null,Object? title = null,Object? content = null,Object? activityType = null,Object? customActivityType = null,Object? locationMode = null,Object? startTime = freezed,Object? endTime = freezed,Object? recurrence = freezed,Object? recurrenceEndDate = freezed,Object? recurrenceDays = freezed,Object? maxSlots = null,Object? enrollmentCount = null,Object? isEnrolled = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,author: null == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as MemberData,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,activityType: null == activityType ? _self.activityType : activityType // ignore: cast_nullable_to_non_nullable
as String,customActivityType: null == customActivityType ? _self.customActivityType : customActivityType // ignore: cast_nullable_to_non_nullable
as String,locationMode: null == locationMode ? _self.locationMode : locationMode // ignore: cast_nullable_to_non_nullable
as String,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,endTime: freezed == endTime ? _self.endTime : endTime // ignore: cast_nullable_to_non_nullable
as String?,recurrence: freezed == recurrence ? _self.recurrence : recurrence // ignore: cast_nullable_to_non_nullable
as String?,recurrenceEndDate: freezed == recurrenceEndDate ? _self.recurrenceEndDate : recurrenceEndDate // ignore: cast_nullable_to_non_nullable
as String?,recurrenceDays: freezed == recurrenceDays ? _self.recurrenceDays : recurrenceDays // ignore: cast_nullable_to_non_nullable
as List<int>?,maxSlots: null == maxSlots ? _self.maxSlots : maxSlots // ignore: cast_nullable_to_non_nullable
as int,enrollmentCount: null == enrollmentCount ? _self.enrollmentCount : enrollmentCount // ignore: cast_nullable_to_non_nullable
as int,isEnrolled: null == isEnrolled ? _self.isEnrolled : isEnrolled // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of GymSchedulePost
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get authorData {
  
  return $MemberDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}
}


/// Adds pattern-matching-related methods to [GymSchedulePost].
extension GymSchedulePostPatterns on GymSchedulePost {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymSchedulePost value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymSchedulePost() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymSchedulePost value)  $default,){
final _that = this;
switch (_that) {
case _GymSchedulePost():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymSchedulePost value)?  $default,){
final _that = this;
switch (_that) {
case _GymSchedulePost() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String author, @JsonKey(name: 'author_data', fromJson: _memberData)  MemberData authorData, @JsonKey(fromJson: _str)  String title, @JsonKey(fromJson: _str)  String content, @JsonKey(name: 'activity_type', fromJson: _str)  String activityType, @JsonKey(name: 'custom_activity_type', fromJson: _str)  String customActivityType, @JsonKey(name: 'location_mode', fromJson: _str)  String locationMode, @JsonKey(name: 'start_time', fromJson: _optStr)  String? startTime, @JsonKey(name: 'end_time', fromJson: _optStr)  String? endTime, @JsonKey(fromJson: _optStr)  String? recurrence, @JsonKey(name: 'recurrence_end_date', fromJson: _optStr)  String? recurrenceEndDate, @JsonKey(name: 'recurrence_days', fromJson: _intList)  List<int>? recurrenceDays, @JsonKey(name: 'max_slots', fromJson: _int)  int maxSlots, @JsonKey(name: 'enrollment_count', fromJson: _int)  int enrollmentCount, @JsonKey(name: 'is_enrolled', fromJson: _bool)  bool isEnrolled, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymSchedulePost() when $default != null:
return $default(_that.id,_that.gymId,_that.author,_that.authorData,_that.title,_that.content,_that.activityType,_that.customActivityType,_that.locationMode,_that.startTime,_that.endTime,_that.recurrence,_that.recurrenceEndDate,_that.recurrenceDays,_that.maxSlots,_that.enrollmentCount,_that.isEnrolled,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String author, @JsonKey(name: 'author_data', fromJson: _memberData)  MemberData authorData, @JsonKey(fromJson: _str)  String title, @JsonKey(fromJson: _str)  String content, @JsonKey(name: 'activity_type', fromJson: _str)  String activityType, @JsonKey(name: 'custom_activity_type', fromJson: _str)  String customActivityType, @JsonKey(name: 'location_mode', fromJson: _str)  String locationMode, @JsonKey(name: 'start_time', fromJson: _optStr)  String? startTime, @JsonKey(name: 'end_time', fromJson: _optStr)  String? endTime, @JsonKey(fromJson: _optStr)  String? recurrence, @JsonKey(name: 'recurrence_end_date', fromJson: _optStr)  String? recurrenceEndDate, @JsonKey(name: 'recurrence_days', fromJson: _intList)  List<int>? recurrenceDays, @JsonKey(name: 'max_slots', fromJson: _int)  int maxSlots, @JsonKey(name: 'enrollment_count', fromJson: _int)  int enrollmentCount, @JsonKey(name: 'is_enrolled', fromJson: _bool)  bool isEnrolled, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _GymSchedulePost():
return $default(_that.id,_that.gymId,_that.author,_that.authorData,_that.title,_that.content,_that.activityType,_that.customActivityType,_that.locationMode,_that.startTime,_that.endTime,_that.recurrence,_that.recurrenceEndDate,_that.recurrenceDays,_that.maxSlots,_that.enrollmentCount,_that.isEnrolled,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String author, @JsonKey(name: 'author_data', fromJson: _memberData)  MemberData authorData, @JsonKey(fromJson: _str)  String title, @JsonKey(fromJson: _str)  String content, @JsonKey(name: 'activity_type', fromJson: _str)  String activityType, @JsonKey(name: 'custom_activity_type', fromJson: _str)  String customActivityType, @JsonKey(name: 'location_mode', fromJson: _str)  String locationMode, @JsonKey(name: 'start_time', fromJson: _optStr)  String? startTime, @JsonKey(name: 'end_time', fromJson: _optStr)  String? endTime, @JsonKey(fromJson: _optStr)  String? recurrence, @JsonKey(name: 'recurrence_end_date', fromJson: _optStr)  String? recurrenceEndDate, @JsonKey(name: 'recurrence_days', fromJson: _intList)  List<int>? recurrenceDays, @JsonKey(name: 'max_slots', fromJson: _int)  int maxSlots, @JsonKey(name: 'enrollment_count', fromJson: _int)  int enrollmentCount, @JsonKey(name: 'is_enrolled', fromJson: _bool)  bool isEnrolled, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GymSchedulePost() when $default != null:
return $default(_that.id,_that.gymId,_that.author,_that.authorData,_that.title,_that.content,_that.activityType,_that.customActivityType,_that.locationMode,_that.startTime,_that.endTime,_that.recurrence,_that.recurrenceEndDate,_that.recurrenceDays,_that.maxSlots,_that.enrollmentCount,_that.isEnrolled,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymSchedulePost implements GymSchedulePost {
  const _GymSchedulePost({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _strId) required this.gymId, @JsonKey(fromJson: _strId) required this.author, @JsonKey(name: 'author_data', fromJson: _memberData) required this.authorData, @JsonKey(fromJson: _str) this.title = '', @JsonKey(fromJson: _str) this.content = '', @JsonKey(name: 'activity_type', fromJson: _str) this.activityType = '', @JsonKey(name: 'custom_activity_type', fromJson: _str) this.customActivityType = '', @JsonKey(name: 'location_mode', fromJson: _str) this.locationMode = '', @JsonKey(name: 'start_time', fromJson: _optStr) this.startTime, @JsonKey(name: 'end_time', fromJson: _optStr) this.endTime, @JsonKey(fromJson: _optStr) this.recurrence, @JsonKey(name: 'recurrence_end_date', fromJson: _optStr) this.recurrenceEndDate, @JsonKey(name: 'recurrence_days', fromJson: _intList) final  List<int>? recurrenceDays, @JsonKey(name: 'max_slots', fromJson: _int) this.maxSlots = 0, @JsonKey(name: 'enrollment_count', fromJson: _int) this.enrollmentCount = 0, @JsonKey(name: 'is_enrolled', fromJson: _bool) this.isEnrolled = false, @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt}): _recurrenceDays = recurrenceDays;
  factory _GymSchedulePost.fromJson(Map<String, dynamic> json) => _$GymSchedulePostFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _strId) final  String gymId;
@override@JsonKey(fromJson: _strId) final  String author;
@override@JsonKey(name: 'author_data', fromJson: _memberData) final  MemberData authorData;
@override@JsonKey(fromJson: _str) final  String title;
@override@JsonKey(fromJson: _str) final  String content;
@override@JsonKey(name: 'activity_type', fromJson: _str) final  String activityType;
@override@JsonKey(name: 'custom_activity_type', fromJson: _str) final  String customActivityType;
@override@JsonKey(name: 'location_mode', fromJson: _str) final  String locationMode;
@override@JsonKey(name: 'start_time', fromJson: _optStr) final  String? startTime;
@override@JsonKey(name: 'end_time', fromJson: _optStr) final  String? endTime;
@override@JsonKey(fromJson: _optStr) final  String? recurrence;
@override@JsonKey(name: 'recurrence_end_date', fromJson: _optStr) final  String? recurrenceEndDate;
 final  List<int>? _recurrenceDays;
@override@JsonKey(name: 'recurrence_days', fromJson: _intList) List<int>? get recurrenceDays {
  final value = _recurrenceDays;
  if (value == null) return null;
  if (_recurrenceDays is EqualUnmodifiableListView) return _recurrenceDays;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override@JsonKey(name: 'max_slots', fromJson: _int) final  int maxSlots;
@override@JsonKey(name: 'enrollment_count', fromJson: _int) final  int enrollmentCount;
@override@JsonKey(name: 'is_enrolled', fromJson: _bool) final  bool isEnrolled;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;

/// Create a copy of GymSchedulePost
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymSchedulePostCopyWith<_GymSchedulePost> get copyWith => __$GymSchedulePostCopyWithImpl<_GymSchedulePost>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymSchedulePostToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymSchedulePost&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.author, author) || other.author == author)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.title, title) || other.title == title)&&(identical(other.content, content) || other.content == content)&&(identical(other.activityType, activityType) || other.activityType == activityType)&&(identical(other.customActivityType, customActivityType) || other.customActivityType == customActivityType)&&(identical(other.locationMode, locationMode) || other.locationMode == locationMode)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.endTime, endTime) || other.endTime == endTime)&&(identical(other.recurrence, recurrence) || other.recurrence == recurrence)&&(identical(other.recurrenceEndDate, recurrenceEndDate) || other.recurrenceEndDate == recurrenceEndDate)&&const DeepCollectionEquality().equals(other._recurrenceDays, _recurrenceDays)&&(identical(other.maxSlots, maxSlots) || other.maxSlots == maxSlots)&&(identical(other.enrollmentCount, enrollmentCount) || other.enrollmentCount == enrollmentCount)&&(identical(other.isEnrolled, isEnrolled) || other.isEnrolled == isEnrolled)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,author,authorData,title,content,activityType,customActivityType,locationMode,startTime,endTime,recurrence,recurrenceEndDate,const DeepCollectionEquality().hash(_recurrenceDays),maxSlots,enrollmentCount,isEnrolled,createdAt);

@override
String toString() {
  return 'GymSchedulePost(id: $id, gymId: $gymId, author: $author, authorData: $authorData, title: $title, content: $content, activityType: $activityType, customActivityType: $customActivityType, locationMode: $locationMode, startTime: $startTime, endTime: $endTime, recurrence: $recurrence, recurrenceEndDate: $recurrenceEndDate, recurrenceDays: $recurrenceDays, maxSlots: $maxSlots, enrollmentCount: $enrollmentCount, isEnrolled: $isEnrolled, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GymSchedulePostCopyWith<$Res> implements $GymSchedulePostCopyWith<$Res> {
  factory _$GymSchedulePostCopyWith(_GymSchedulePost value, $Res Function(_GymSchedulePost) _then) = __$GymSchedulePostCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String author,@JsonKey(name: 'author_data', fromJson: _memberData) MemberData authorData,@JsonKey(fromJson: _str) String title,@JsonKey(fromJson: _str) String content,@JsonKey(name: 'activity_type', fromJson: _str) String activityType,@JsonKey(name: 'custom_activity_type', fromJson: _str) String customActivityType,@JsonKey(name: 'location_mode', fromJson: _str) String locationMode,@JsonKey(name: 'start_time', fromJson: _optStr) String? startTime,@JsonKey(name: 'end_time', fromJson: _optStr) String? endTime,@JsonKey(fromJson: _optStr) String? recurrence,@JsonKey(name: 'recurrence_end_date', fromJson: _optStr) String? recurrenceEndDate,@JsonKey(name: 'recurrence_days', fromJson: _intList) List<int>? recurrenceDays,@JsonKey(name: 'max_slots', fromJson: _int) int maxSlots,@JsonKey(name: 'enrollment_count', fromJson: _int) int enrollmentCount,@JsonKey(name: 'is_enrolled', fromJson: _bool) bool isEnrolled,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


@override $MemberDataCopyWith<$Res> get authorData;

}
/// @nodoc
class __$GymSchedulePostCopyWithImpl<$Res>
    implements _$GymSchedulePostCopyWith<$Res> {
  __$GymSchedulePostCopyWithImpl(this._self, this._then);

  final _GymSchedulePost _self;
  final $Res Function(_GymSchedulePost) _then;

/// Create a copy of GymSchedulePost
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = null,Object? author = null,Object? authorData = null,Object? title = null,Object? content = null,Object? activityType = null,Object? customActivityType = null,Object? locationMode = null,Object? startTime = freezed,Object? endTime = freezed,Object? recurrence = freezed,Object? recurrenceEndDate = freezed,Object? recurrenceDays = freezed,Object? maxSlots = null,Object? enrollmentCount = null,Object? isEnrolled = null,Object? createdAt = null,}) {
  return _then(_GymSchedulePost(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,author: null == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as MemberData,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,content: null == content ? _self.content : content // ignore: cast_nullable_to_non_nullable
as String,activityType: null == activityType ? _self.activityType : activityType // ignore: cast_nullable_to_non_nullable
as String,customActivityType: null == customActivityType ? _self.customActivityType : customActivityType // ignore: cast_nullable_to_non_nullable
as String,locationMode: null == locationMode ? _self.locationMode : locationMode // ignore: cast_nullable_to_non_nullable
as String,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,endTime: freezed == endTime ? _self.endTime : endTime // ignore: cast_nullable_to_non_nullable
as String?,recurrence: freezed == recurrence ? _self.recurrence : recurrence // ignore: cast_nullable_to_non_nullable
as String?,recurrenceEndDate: freezed == recurrenceEndDate ? _self.recurrenceEndDate : recurrenceEndDate // ignore: cast_nullable_to_non_nullable
as String?,recurrenceDays: freezed == recurrenceDays ? _self._recurrenceDays : recurrenceDays // ignore: cast_nullable_to_non_nullable
as List<int>?,maxSlots: null == maxSlots ? _self.maxSlots : maxSlots // ignore: cast_nullable_to_non_nullable
as int,enrollmentCount: null == enrollmentCount ? _self.enrollmentCount : enrollmentCount // ignore: cast_nullable_to_non_nullable
as int,isEnrolled: null == isEnrolled ? _self.isEnrolled : isEnrolled // ignore: cast_nullable_to_non_nullable
as bool,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of GymSchedulePost
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get authorData {
  
  return $MemberDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}
}


/// @nodoc
mixin _$GymReview {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _strId) String get gymId;@JsonKey(fromJson: _strId) String get reviewer;@JsonKey(name: 'reviewer_data', fromJson: _memberData) MemberData get reviewerData;@JsonKey(fromJson: _int) int get rating;@JsonKey(fromJson: _str) String get comment;@JsonKey(name: 'reply_text', fromJson: _str) String get replyText;@JsonKey(name: 'replied_by', fromJson: _optStrId) String? get repliedBy;@JsonKey(name: 'replied_by_data', fromJson: _optMemberData) MemberData? get repliedByData;@JsonKey(name: 'replied_at', fromJson: _optStr) String? get repliedAt;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;
/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymReviewCopyWith<GymReview> get copyWith => _$GymReviewCopyWithImpl<GymReview>(this as GymReview, _$identity);

  /// Serializes this GymReview to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymReview&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.reviewer, reviewer) || other.reviewer == reviewer)&&(identical(other.reviewerData, reviewerData) || other.reviewerData == reviewerData)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.replyText, replyText) || other.replyText == replyText)&&(identical(other.repliedBy, repliedBy) || other.repliedBy == repliedBy)&&(identical(other.repliedByData, repliedByData) || other.repliedByData == repliedByData)&&(identical(other.repliedAt, repliedAt) || other.repliedAt == repliedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,reviewer,reviewerData,rating,comment,replyText,repliedBy,repliedByData,repliedAt,createdAt);

@override
String toString() {
  return 'GymReview(id: $id, gymId: $gymId, reviewer: $reviewer, reviewerData: $reviewerData, rating: $rating, comment: $comment, replyText: $replyText, repliedBy: $repliedBy, repliedByData: $repliedByData, repliedAt: $repliedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $GymReviewCopyWith<$Res>  {
  factory $GymReviewCopyWith(GymReview value, $Res Function(GymReview) _then) = _$GymReviewCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String reviewer,@JsonKey(name: 'reviewer_data', fromJson: _memberData) MemberData reviewerData,@JsonKey(fromJson: _int) int rating,@JsonKey(fromJson: _str) String comment,@JsonKey(name: 'reply_text', fromJson: _str) String replyText,@JsonKey(name: 'replied_by', fromJson: _optStrId) String? repliedBy,@JsonKey(name: 'replied_by_data', fromJson: _optMemberData) MemberData? repliedByData,@JsonKey(name: 'replied_at', fromJson: _optStr) String? repliedAt,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


$MemberDataCopyWith<$Res> get reviewerData;$MemberDataCopyWith<$Res>? get repliedByData;

}
/// @nodoc
class _$GymReviewCopyWithImpl<$Res>
    implements $GymReviewCopyWith<$Res> {
  _$GymReviewCopyWithImpl(this._self, this._then);

  final GymReview _self;
  final $Res Function(GymReview) _then;

/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = null,Object? reviewer = null,Object? reviewerData = null,Object? rating = null,Object? comment = null,Object? replyText = null,Object? repliedBy = freezed,Object? repliedByData = freezed,Object? repliedAt = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,reviewer: null == reviewer ? _self.reviewer : reviewer // ignore: cast_nullable_to_non_nullable
as String,reviewerData: null == reviewerData ? _self.reviewerData : reviewerData // ignore: cast_nullable_to_non_nullable
as MemberData,rating: null == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as int,comment: null == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String,replyText: null == replyText ? _self.replyText : replyText // ignore: cast_nullable_to_non_nullable
as String,repliedBy: freezed == repliedBy ? _self.repliedBy : repliedBy // ignore: cast_nullable_to_non_nullable
as String?,repliedByData: freezed == repliedByData ? _self.repliedByData : repliedByData // ignore: cast_nullable_to_non_nullable
as MemberData?,repliedAt: freezed == repliedAt ? _self.repliedAt : repliedAt // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get reviewerData {
  
  return $MemberDataCopyWith<$Res>(_self.reviewerData, (value) {
    return _then(_self.copyWith(reviewerData: value));
  });
}/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res>? get repliedByData {
    if (_self.repliedByData == null) {
    return null;
  }

  return $MemberDataCopyWith<$Res>(_self.repliedByData!, (value) {
    return _then(_self.copyWith(repliedByData: value));
  });
}
}


/// Adds pattern-matching-related methods to [GymReview].
extension GymReviewPatterns on GymReview {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymReview value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymReview() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymReview value)  $default,){
final _that = this;
switch (_that) {
case _GymReview():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymReview value)?  $default,){
final _that = this;
switch (_that) {
case _GymReview() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String reviewer, @JsonKey(name: 'reviewer_data', fromJson: _memberData)  MemberData reviewerData, @JsonKey(fromJson: _int)  int rating, @JsonKey(fromJson: _str)  String comment, @JsonKey(name: 'reply_text', fromJson: _str)  String replyText, @JsonKey(name: 'replied_by', fromJson: _optStrId)  String? repliedBy, @JsonKey(name: 'replied_by_data', fromJson: _optMemberData)  MemberData? repliedByData, @JsonKey(name: 'replied_at', fromJson: _optStr)  String? repliedAt, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymReview() when $default != null:
return $default(_that.id,_that.gymId,_that.reviewer,_that.reviewerData,_that.rating,_that.comment,_that.replyText,_that.repliedBy,_that.repliedByData,_that.repliedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String reviewer, @JsonKey(name: 'reviewer_data', fromJson: _memberData)  MemberData reviewerData, @JsonKey(fromJson: _int)  int rating, @JsonKey(fromJson: _str)  String comment, @JsonKey(name: 'reply_text', fromJson: _str)  String replyText, @JsonKey(name: 'replied_by', fromJson: _optStrId)  String? repliedBy, @JsonKey(name: 'replied_by_data', fromJson: _optMemberData)  MemberData? repliedByData, @JsonKey(name: 'replied_at', fromJson: _optStr)  String? repliedAt, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _GymReview():
return $default(_that.id,_that.gymId,_that.reviewer,_that.reviewerData,_that.rating,_that.comment,_that.replyText,_that.repliedBy,_that.repliedByData,_that.repliedAt,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String reviewer, @JsonKey(name: 'reviewer_data', fromJson: _memberData)  MemberData reviewerData, @JsonKey(fromJson: _int)  int rating, @JsonKey(fromJson: _str)  String comment, @JsonKey(name: 'reply_text', fromJson: _str)  String replyText, @JsonKey(name: 'replied_by', fromJson: _optStrId)  String? repliedBy, @JsonKey(name: 'replied_by_data', fromJson: _optMemberData)  MemberData? repliedByData, @JsonKey(name: 'replied_at', fromJson: _optStr)  String? repliedAt, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GymReview() when $default != null:
return $default(_that.id,_that.gymId,_that.reviewer,_that.reviewerData,_that.rating,_that.comment,_that.replyText,_that.repliedBy,_that.repliedByData,_that.repliedAt,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymReview implements GymReview {
  const _GymReview({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _strId) required this.gymId, @JsonKey(fromJson: _strId) required this.reviewer, @JsonKey(name: 'reviewer_data', fromJson: _memberData) required this.reviewerData, @JsonKey(fromJson: _int) required this.rating, @JsonKey(fromJson: _str) this.comment = '', @JsonKey(name: 'reply_text', fromJson: _str) this.replyText = '', @JsonKey(name: 'replied_by', fromJson: _optStrId) this.repliedBy, @JsonKey(name: 'replied_by_data', fromJson: _optMemberData) this.repliedByData, @JsonKey(name: 'replied_at', fromJson: _optStr) this.repliedAt, @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt});
  factory _GymReview.fromJson(Map<String, dynamic> json) => _$GymReviewFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _strId) final  String gymId;
@override@JsonKey(fromJson: _strId) final  String reviewer;
@override@JsonKey(name: 'reviewer_data', fromJson: _memberData) final  MemberData reviewerData;
@override@JsonKey(fromJson: _int) final  int rating;
@override@JsonKey(fromJson: _str) final  String comment;
@override@JsonKey(name: 'reply_text', fromJson: _str) final  String replyText;
@override@JsonKey(name: 'replied_by', fromJson: _optStrId) final  String? repliedBy;
@override@JsonKey(name: 'replied_by_data', fromJson: _optMemberData) final  MemberData? repliedByData;
@override@JsonKey(name: 'replied_at', fromJson: _optStr) final  String? repliedAt;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;

/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymReviewCopyWith<_GymReview> get copyWith => __$GymReviewCopyWithImpl<_GymReview>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymReviewToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymReview&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.reviewer, reviewer) || other.reviewer == reviewer)&&(identical(other.reviewerData, reviewerData) || other.reviewerData == reviewerData)&&(identical(other.rating, rating) || other.rating == rating)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.replyText, replyText) || other.replyText == replyText)&&(identical(other.repliedBy, repliedBy) || other.repliedBy == repliedBy)&&(identical(other.repliedByData, repliedByData) || other.repliedByData == repliedByData)&&(identical(other.repliedAt, repliedAt) || other.repliedAt == repliedAt)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,reviewer,reviewerData,rating,comment,replyText,repliedBy,repliedByData,repliedAt,createdAt);

@override
String toString() {
  return 'GymReview(id: $id, gymId: $gymId, reviewer: $reviewer, reviewerData: $reviewerData, rating: $rating, comment: $comment, replyText: $replyText, repliedBy: $repliedBy, repliedByData: $repliedByData, repliedAt: $repliedAt, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GymReviewCopyWith<$Res> implements $GymReviewCopyWith<$Res> {
  factory _$GymReviewCopyWith(_GymReview value, $Res Function(_GymReview) _then) = __$GymReviewCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String reviewer,@JsonKey(name: 'reviewer_data', fromJson: _memberData) MemberData reviewerData,@JsonKey(fromJson: _int) int rating,@JsonKey(fromJson: _str) String comment,@JsonKey(name: 'reply_text', fromJson: _str) String replyText,@JsonKey(name: 'replied_by', fromJson: _optStrId) String? repliedBy,@JsonKey(name: 'replied_by_data', fromJson: _optMemberData) MemberData? repliedByData,@JsonKey(name: 'replied_at', fromJson: _optStr) String? repliedAt,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


@override $MemberDataCopyWith<$Res> get reviewerData;@override $MemberDataCopyWith<$Res>? get repliedByData;

}
/// @nodoc
class __$GymReviewCopyWithImpl<$Res>
    implements _$GymReviewCopyWith<$Res> {
  __$GymReviewCopyWithImpl(this._self, this._then);

  final _GymReview _self;
  final $Res Function(_GymReview) _then;

/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = null,Object? reviewer = null,Object? reviewerData = null,Object? rating = null,Object? comment = null,Object? replyText = null,Object? repliedBy = freezed,Object? repliedByData = freezed,Object? repliedAt = freezed,Object? createdAt = null,}) {
  return _then(_GymReview(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,reviewer: null == reviewer ? _self.reviewer : reviewer // ignore: cast_nullable_to_non_nullable
as String,reviewerData: null == reviewerData ? _self.reviewerData : reviewerData // ignore: cast_nullable_to_non_nullable
as MemberData,rating: null == rating ? _self.rating : rating // ignore: cast_nullable_to_non_nullable
as int,comment: null == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String,replyText: null == replyText ? _self.replyText : replyText // ignore: cast_nullable_to_non_nullable
as String,repliedBy: freezed == repliedBy ? _self.repliedBy : repliedBy // ignore: cast_nullable_to_non_nullable
as String?,repliedByData: freezed == repliedByData ? _self.repliedByData : repliedByData // ignore: cast_nullable_to_non_nullable
as MemberData?,repliedAt: freezed == repliedAt ? _self.repliedAt : repliedAt // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get reviewerData {
  
  return $MemberDataCopyWith<$Res>(_self.reviewerData, (value) {
    return _then(_self.copyWith(reviewerData: value));
  });
}/// Create a copy of GymReview
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res>? get repliedByData {
    if (_self.repliedByData == null) {
    return null;
  }

  return $MemberDataCopyWith<$Res>(_self.repliedByData!, (value) {
    return _then(_self.copyWith(repliedByData: value));
  });
}
}


/// @nodoc
mixin _$GymDonation {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _strId) String get gymId;@JsonKey(fromJson: _strId) String get donor;@JsonKey(name: 'donor_data', fromJson: _memberData) MemberData get donorData;@JsonKey(fromJson: _str) String get amount;@JsonKey(fromJson: _str) String get message;@JsonKey(name: 'created_at', fromJson: _str) String get createdAt;
/// Create a copy of GymDonation
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymDonationCopyWith<GymDonation> get copyWith => _$GymDonationCopyWithImpl<GymDonation>(this as GymDonation, _$identity);

  /// Serializes this GymDonation to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymDonation&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.donor, donor) || other.donor == donor)&&(identical(other.donorData, donorData) || other.donorData == donorData)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.message, message) || other.message == message)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,donor,donorData,amount,message,createdAt);

@override
String toString() {
  return 'GymDonation(id: $id, gymId: $gymId, donor: $donor, donorData: $donorData, amount: $amount, message: $message, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $GymDonationCopyWith<$Res>  {
  factory $GymDonationCopyWith(GymDonation value, $Res Function(GymDonation) _then) = _$GymDonationCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String donor,@JsonKey(name: 'donor_data', fromJson: _memberData) MemberData donorData,@JsonKey(fromJson: _str) String amount,@JsonKey(fromJson: _str) String message,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


$MemberDataCopyWith<$Res> get donorData;

}
/// @nodoc
class _$GymDonationCopyWithImpl<$Res>
    implements $GymDonationCopyWith<$Res> {
  _$GymDonationCopyWithImpl(this._self, this._then);

  final GymDonation _self;
  final $Res Function(GymDonation) _then;

/// Create a copy of GymDonation
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = null,Object? donor = null,Object? donorData = null,Object? amount = null,Object? message = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,donor: null == donor ? _self.donor : donor // ignore: cast_nullable_to_non_nullable
as String,donorData: null == donorData ? _self.donorData : donorData // ignore: cast_nullable_to_non_nullable
as MemberData,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of GymDonation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get donorData {
  
  return $MemberDataCopyWith<$Res>(_self.donorData, (value) {
    return _then(_self.copyWith(donorData: value));
  });
}
}


/// Adds pattern-matching-related methods to [GymDonation].
extension GymDonationPatterns on GymDonation {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymDonation value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymDonation() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymDonation value)  $default,){
final _that = this;
switch (_that) {
case _GymDonation():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymDonation value)?  $default,){
final _that = this;
switch (_that) {
case _GymDonation() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String donor, @JsonKey(name: 'donor_data', fromJson: _memberData)  MemberData donorData, @JsonKey(fromJson: _str)  String amount, @JsonKey(fromJson: _str)  String message, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymDonation() when $default != null:
return $default(_that.id,_that.gymId,_that.donor,_that.donorData,_that.amount,_that.message,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String donor, @JsonKey(name: 'donor_data', fromJson: _memberData)  MemberData donorData, @JsonKey(fromJson: _str)  String amount, @JsonKey(fromJson: _str)  String message, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _GymDonation():
return $default(_that.id,_that.gymId,_that.donor,_that.donorData,_that.amount,_that.message,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _strId)  String gymId, @JsonKey(fromJson: _strId)  String donor, @JsonKey(name: 'donor_data', fromJson: _memberData)  MemberData donorData, @JsonKey(fromJson: _str)  String amount, @JsonKey(fromJson: _str)  String message, @JsonKey(name: 'created_at', fromJson: _str)  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GymDonation() when $default != null:
return $default(_that.id,_that.gymId,_that.donor,_that.donorData,_that.amount,_that.message,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymDonation implements GymDonation {
  const _GymDonation({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _strId) required this.gymId, @JsonKey(fromJson: _strId) required this.donor, @JsonKey(name: 'donor_data', fromJson: _memberData) required this.donorData, @JsonKey(fromJson: _str) required this.amount, @JsonKey(fromJson: _str) this.message = '', @JsonKey(name: 'created_at', fromJson: _str) required this.createdAt});
  factory _GymDonation.fromJson(Map<String, dynamic> json) => _$GymDonationFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _strId) final  String gymId;
@override@JsonKey(fromJson: _strId) final  String donor;
@override@JsonKey(name: 'donor_data', fromJson: _memberData) final  MemberData donorData;
@override@JsonKey(fromJson: _str) final  String amount;
@override@JsonKey(fromJson: _str) final  String message;
@override@JsonKey(name: 'created_at', fromJson: _str) final  String createdAt;

/// Create a copy of GymDonation
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymDonationCopyWith<_GymDonation> get copyWith => __$GymDonationCopyWithImpl<_GymDonation>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymDonationToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymDonation&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.donor, donor) || other.donor == donor)&&(identical(other.donorData, donorData) || other.donorData == donorData)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.message, message) || other.message == message)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,gymId,donor,donorData,amount,message,createdAt);

@override
String toString() {
  return 'GymDonation(id: $id, gymId: $gymId, donor: $donor, donorData: $donorData, amount: $amount, message: $message, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GymDonationCopyWith<$Res> implements $GymDonationCopyWith<$Res> {
  factory _$GymDonationCopyWith(_GymDonation value, $Res Function(_GymDonation) _then) = __$GymDonationCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _strId) String gymId,@JsonKey(fromJson: _strId) String donor,@JsonKey(name: 'donor_data', fromJson: _memberData) MemberData donorData,@JsonKey(fromJson: _str) String amount,@JsonKey(fromJson: _str) String message,@JsonKey(name: 'created_at', fromJson: _str) String createdAt
});


@override $MemberDataCopyWith<$Res> get donorData;

}
/// @nodoc
class __$GymDonationCopyWithImpl<$Res>
    implements _$GymDonationCopyWith<$Res> {
  __$GymDonationCopyWithImpl(this._self, this._then);

  final _GymDonation _self;
  final $Res Function(_GymDonation) _then;

/// Create a copy of GymDonation
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = null,Object? donor = null,Object? donorData = null,Object? amount = null,Object? message = null,Object? createdAt = null,}) {
  return _then(_GymDonation(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: null == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String,donor: null == donor ? _self.donor : donor // ignore: cast_nullable_to_non_nullable
as String,donorData: null == donorData ? _self.donorData : donorData // ignore: cast_nullable_to_non_nullable
as MemberData,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of GymDonation
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MemberDataCopyWith<$Res> get donorData {
  
  return $MemberDataCopyWith<$Res>(_self.donorData, (value) {
    return _then(_self.copyWith(donorData: value));
  });
}
}


/// @nodoc
mixin _$GymEvent {

@JsonKey(fromJson: _strId) String get id;@JsonKey(name: 'gym_id', fromJson: _optStrId) String? get gymId;@JsonKey(fromJson: _str) String get title;@JsonKey(fromJson: _str) String get description;@JsonKey(name: 'start_datetime', fromJson: _optStr) String? get startTime;@JsonKey(name: 'end_datetime', fromJson: _optStr) String? get endTime;@JsonKey(fromJson: _str) String get location;@JsonKey(name: 'cover_image_url', fromJson: _str) String get coverImageUrl;@JsonKey(name: 'location_lat', fromJson: _optDouble) double? get locationLat;@JsonKey(name: 'location_lng', fromJson: _optDouble) double? get locationLng;@JsonKey(name: 'event_type', fromJson: _eventType) String get eventType;@JsonKey(fromJson: _str) String get category;@JsonKey(fromJson: _int) int get capacity;@JsonKey(name: 'attendee_count', fromJson: _int) int get attendeeCount;@JsonKey(name: 'is_free', fromJson: _bool) bool get isFree;@JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap) Map<String, int> get ticketPriceArtifacts;@JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? get memberPriceArtifacts;@JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? get nonMemberPriceArtifacts;@JsonKey(name: 'gym_photo_roll', fromJson: _strList) List<String> get gymPhotoRoll;@JsonKey(fromJson: _visibility) String get visibility;@JsonKey(name: 'is_registered', fromJson: _bool) bool get isRegistered;@JsonKey(name: 'reminder_minutes') int? get reminderMinutes;@JsonKey(name: 'spots_remaining', fromJson: _optInt) int? get spotsRemaining;@JsonKey(name: 'created_at', fromJson: _optStr) String? get createdAt;
/// Create a copy of GymEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymEventCopyWith<GymEvent> get copyWith => _$GymEventCopyWithImpl<GymEvent>(this as GymEvent, _$identity);

  /// Serializes this GymEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.endTime, endTime) || other.endTime == endTime)&&(identical(other.location, location) || other.location == location)&&(identical(other.coverImageUrl, coverImageUrl) || other.coverImageUrl == coverImageUrl)&&(identical(other.locationLat, locationLat) || other.locationLat == locationLat)&&(identical(other.locationLng, locationLng) || other.locationLng == locationLng)&&(identical(other.eventType, eventType) || other.eventType == eventType)&&(identical(other.category, category) || other.category == category)&&(identical(other.capacity, capacity) || other.capacity == capacity)&&(identical(other.attendeeCount, attendeeCount) || other.attendeeCount == attendeeCount)&&(identical(other.isFree, isFree) || other.isFree == isFree)&&const DeepCollectionEquality().equals(other.ticketPriceArtifacts, ticketPriceArtifacts)&&const DeepCollectionEquality().equals(other.memberPriceArtifacts, memberPriceArtifacts)&&const DeepCollectionEquality().equals(other.nonMemberPriceArtifacts, nonMemberPriceArtifacts)&&const DeepCollectionEquality().equals(other.gymPhotoRoll, gymPhotoRoll)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.isRegistered, isRegistered) || other.isRegistered == isRegistered)&&(identical(other.reminderMinutes, reminderMinutes) || other.reminderMinutes == reminderMinutes)&&(identical(other.spotsRemaining, spotsRemaining) || other.spotsRemaining == spotsRemaining)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,gymId,title,description,startTime,endTime,location,coverImageUrl,locationLat,locationLng,eventType,category,capacity,attendeeCount,isFree,const DeepCollectionEquality().hash(ticketPriceArtifacts),const DeepCollectionEquality().hash(memberPriceArtifacts),const DeepCollectionEquality().hash(nonMemberPriceArtifacts),const DeepCollectionEquality().hash(gymPhotoRoll),visibility,isRegistered,reminderMinutes,spotsRemaining,createdAt]);

@override
String toString() {
  return 'GymEvent(id: $id, gymId: $gymId, title: $title, description: $description, startTime: $startTime, endTime: $endTime, location: $location, coverImageUrl: $coverImageUrl, locationLat: $locationLat, locationLng: $locationLng, eventType: $eventType, category: $category, capacity: $capacity, attendeeCount: $attendeeCount, isFree: $isFree, ticketPriceArtifacts: $ticketPriceArtifacts, memberPriceArtifacts: $memberPriceArtifacts, nonMemberPriceArtifacts: $nonMemberPriceArtifacts, gymPhotoRoll: $gymPhotoRoll, visibility: $visibility, isRegistered: $isRegistered, reminderMinutes: $reminderMinutes, spotsRemaining: $spotsRemaining, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $GymEventCopyWith<$Res>  {
  factory $GymEventCopyWith(GymEvent value, $Res Function(GymEvent) _then) = _$GymEventCopyWithImpl;
@useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _optStrId) String? gymId,@JsonKey(fromJson: _str) String title,@JsonKey(fromJson: _str) String description,@JsonKey(name: 'start_datetime', fromJson: _optStr) String? startTime,@JsonKey(name: 'end_datetime', fromJson: _optStr) String? endTime,@JsonKey(fromJson: _str) String location,@JsonKey(name: 'cover_image_url', fromJson: _str) String coverImageUrl,@JsonKey(name: 'location_lat', fromJson: _optDouble) double? locationLat,@JsonKey(name: 'location_lng', fromJson: _optDouble) double? locationLng,@JsonKey(name: 'event_type', fromJson: _eventType) String eventType,@JsonKey(fromJson: _str) String category,@JsonKey(fromJson: _int) int capacity,@JsonKey(name: 'attendee_count', fromJson: _int) int attendeeCount,@JsonKey(name: 'is_free', fromJson: _bool) bool isFree,@JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap) Map<String, int> ticketPriceArtifacts,@JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? memberPriceArtifacts,@JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? nonMemberPriceArtifacts,@JsonKey(name: 'gym_photo_roll', fromJson: _strList) List<String> gymPhotoRoll,@JsonKey(fromJson: _visibility) String visibility,@JsonKey(name: 'is_registered', fromJson: _bool) bool isRegistered,@JsonKey(name: 'reminder_minutes') int? reminderMinutes,@JsonKey(name: 'spots_remaining', fromJson: _optInt) int? spotsRemaining,@JsonKey(name: 'created_at', fromJson: _optStr) String? createdAt
});




}
/// @nodoc
class _$GymEventCopyWithImpl<$Res>
    implements $GymEventCopyWith<$Res> {
  _$GymEventCopyWithImpl(this._self, this._then);

  final GymEvent _self;
  final $Res Function(GymEvent) _then;

/// Create a copy of GymEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? gymId = freezed,Object? title = null,Object? description = null,Object? startTime = freezed,Object? endTime = freezed,Object? location = null,Object? coverImageUrl = null,Object? locationLat = freezed,Object? locationLng = freezed,Object? eventType = null,Object? category = null,Object? capacity = null,Object? attendeeCount = null,Object? isFree = null,Object? ticketPriceArtifacts = null,Object? memberPriceArtifacts = freezed,Object? nonMemberPriceArtifacts = freezed,Object? gymPhotoRoll = null,Object? visibility = null,Object? isRegistered = null,Object? reminderMinutes = freezed,Object? spotsRemaining = freezed,Object? createdAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,endTime: freezed == endTime ? _self.endTime : endTime // ignore: cast_nullable_to_non_nullable
as String?,location: null == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String,coverImageUrl: null == coverImageUrl ? _self.coverImageUrl : coverImageUrl // ignore: cast_nullable_to_non_nullable
as String,locationLat: freezed == locationLat ? _self.locationLat : locationLat // ignore: cast_nullable_to_non_nullable
as double?,locationLng: freezed == locationLng ? _self.locationLng : locationLng // ignore: cast_nullable_to_non_nullable
as double?,eventType: null == eventType ? _self.eventType : eventType // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,capacity: null == capacity ? _self.capacity : capacity // ignore: cast_nullable_to_non_nullable
as int,attendeeCount: null == attendeeCount ? _self.attendeeCount : attendeeCount // ignore: cast_nullable_to_non_nullable
as int,isFree: null == isFree ? _self.isFree : isFree // ignore: cast_nullable_to_non_nullable
as bool,ticketPriceArtifacts: null == ticketPriceArtifacts ? _self.ticketPriceArtifacts : ticketPriceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,memberPriceArtifacts: freezed == memberPriceArtifacts ? _self.memberPriceArtifacts : memberPriceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>?,nonMemberPriceArtifacts: freezed == nonMemberPriceArtifacts ? _self.nonMemberPriceArtifacts : nonMemberPriceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>?,gymPhotoRoll: null == gymPhotoRoll ? _self.gymPhotoRoll : gymPhotoRoll // ignore: cast_nullable_to_non_nullable
as List<String>,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,isRegistered: null == isRegistered ? _self.isRegistered : isRegistered // ignore: cast_nullable_to_non_nullable
as bool,reminderMinutes: freezed == reminderMinutes ? _self.reminderMinutes : reminderMinutes // ignore: cast_nullable_to_non_nullable
as int?,spotsRemaining: freezed == spotsRemaining ? _self.spotsRemaining : spotsRemaining // ignore: cast_nullable_to_non_nullable
as int?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [GymEvent].
extension GymEventPatterns on GymEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymEvent value)  $default,){
final _that = this;
switch (_that) {
case _GymEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymEvent value)?  $default,){
final _that = this;
switch (_that) {
case _GymEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _optStrId)  String? gymId, @JsonKey(fromJson: _str)  String title, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'start_datetime', fromJson: _optStr)  String? startTime, @JsonKey(name: 'end_datetime', fromJson: _optStr)  String? endTime, @JsonKey(fromJson: _str)  String location, @JsonKey(name: 'cover_image_url', fromJson: _str)  String coverImageUrl, @JsonKey(name: 'location_lat', fromJson: _optDouble)  double? locationLat, @JsonKey(name: 'location_lng', fromJson: _optDouble)  double? locationLng, @JsonKey(name: 'event_type', fromJson: _eventType)  String eventType, @JsonKey(fromJson: _str)  String category, @JsonKey(fromJson: _int)  int capacity, @JsonKey(name: 'attendee_count', fromJson: _int)  int attendeeCount, @JsonKey(name: 'is_free', fromJson: _bool)  bool isFree, @JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap)  Map<String, int> ticketPriceArtifacts, @JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull)  Map<String, int>? memberPriceArtifacts, @JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull)  Map<String, int>? nonMemberPriceArtifacts, @JsonKey(name: 'gym_photo_roll', fromJson: _strList)  List<String> gymPhotoRoll, @JsonKey(fromJson: _visibility)  String visibility, @JsonKey(name: 'is_registered', fromJson: _bool)  bool isRegistered, @JsonKey(name: 'reminder_minutes')  int? reminderMinutes, @JsonKey(name: 'spots_remaining', fromJson: _optInt)  int? spotsRemaining, @JsonKey(name: 'created_at', fromJson: _optStr)  String? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymEvent() when $default != null:
return $default(_that.id,_that.gymId,_that.title,_that.description,_that.startTime,_that.endTime,_that.location,_that.coverImageUrl,_that.locationLat,_that.locationLng,_that.eventType,_that.category,_that.capacity,_that.attendeeCount,_that.isFree,_that.ticketPriceArtifacts,_that.memberPriceArtifacts,_that.nonMemberPriceArtifacts,_that.gymPhotoRoll,_that.visibility,_that.isRegistered,_that.reminderMinutes,_that.spotsRemaining,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _optStrId)  String? gymId, @JsonKey(fromJson: _str)  String title, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'start_datetime', fromJson: _optStr)  String? startTime, @JsonKey(name: 'end_datetime', fromJson: _optStr)  String? endTime, @JsonKey(fromJson: _str)  String location, @JsonKey(name: 'cover_image_url', fromJson: _str)  String coverImageUrl, @JsonKey(name: 'location_lat', fromJson: _optDouble)  double? locationLat, @JsonKey(name: 'location_lng', fromJson: _optDouble)  double? locationLng, @JsonKey(name: 'event_type', fromJson: _eventType)  String eventType, @JsonKey(fromJson: _str)  String category, @JsonKey(fromJson: _int)  int capacity, @JsonKey(name: 'attendee_count', fromJson: _int)  int attendeeCount, @JsonKey(name: 'is_free', fromJson: _bool)  bool isFree, @JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap)  Map<String, int> ticketPriceArtifacts, @JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull)  Map<String, int>? memberPriceArtifacts, @JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull)  Map<String, int>? nonMemberPriceArtifacts, @JsonKey(name: 'gym_photo_roll', fromJson: _strList)  List<String> gymPhotoRoll, @JsonKey(fromJson: _visibility)  String visibility, @JsonKey(name: 'is_registered', fromJson: _bool)  bool isRegistered, @JsonKey(name: 'reminder_minutes')  int? reminderMinutes, @JsonKey(name: 'spots_remaining', fromJson: _optInt)  int? spotsRemaining, @JsonKey(name: 'created_at', fromJson: _optStr)  String? createdAt)  $default,) {final _that = this;
switch (_that) {
case _GymEvent():
return $default(_that.id,_that.gymId,_that.title,_that.description,_that.startTime,_that.endTime,_that.location,_that.coverImageUrl,_that.locationLat,_that.locationLng,_that.eventType,_that.category,_that.capacity,_that.attendeeCount,_that.isFree,_that.ticketPriceArtifacts,_that.memberPriceArtifacts,_that.nonMemberPriceArtifacts,_that.gymPhotoRoll,_that.visibility,_that.isRegistered,_that.reminderMinutes,_that.spotsRemaining,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(fromJson: _strId)  String id, @JsonKey(name: 'gym_id', fromJson: _optStrId)  String? gymId, @JsonKey(fromJson: _str)  String title, @JsonKey(fromJson: _str)  String description, @JsonKey(name: 'start_datetime', fromJson: _optStr)  String? startTime, @JsonKey(name: 'end_datetime', fromJson: _optStr)  String? endTime, @JsonKey(fromJson: _str)  String location, @JsonKey(name: 'cover_image_url', fromJson: _str)  String coverImageUrl, @JsonKey(name: 'location_lat', fromJson: _optDouble)  double? locationLat, @JsonKey(name: 'location_lng', fromJson: _optDouble)  double? locationLng, @JsonKey(name: 'event_type', fromJson: _eventType)  String eventType, @JsonKey(fromJson: _str)  String category, @JsonKey(fromJson: _int)  int capacity, @JsonKey(name: 'attendee_count', fromJson: _int)  int attendeeCount, @JsonKey(name: 'is_free', fromJson: _bool)  bool isFree, @JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap)  Map<String, int> ticketPriceArtifacts, @JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull)  Map<String, int>? memberPriceArtifacts, @JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull)  Map<String, int>? nonMemberPriceArtifacts, @JsonKey(name: 'gym_photo_roll', fromJson: _strList)  List<String> gymPhotoRoll, @JsonKey(fromJson: _visibility)  String visibility, @JsonKey(name: 'is_registered', fromJson: _bool)  bool isRegistered, @JsonKey(name: 'reminder_minutes')  int? reminderMinutes, @JsonKey(name: 'spots_remaining', fromJson: _optInt)  int? spotsRemaining, @JsonKey(name: 'created_at', fromJson: _optStr)  String? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _GymEvent() when $default != null:
return $default(_that.id,_that.gymId,_that.title,_that.description,_that.startTime,_that.endTime,_that.location,_that.coverImageUrl,_that.locationLat,_that.locationLng,_that.eventType,_that.category,_that.capacity,_that.attendeeCount,_that.isFree,_that.ticketPriceArtifacts,_that.memberPriceArtifacts,_that.nonMemberPriceArtifacts,_that.gymPhotoRoll,_that.visibility,_that.isRegistered,_that.reminderMinutes,_that.spotsRemaining,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymEvent implements GymEvent {
  const _GymEvent({@JsonKey(fromJson: _strId) required this.id, @JsonKey(name: 'gym_id', fromJson: _optStrId) this.gymId, @JsonKey(fromJson: _str) required this.title, @JsonKey(fromJson: _str) this.description = '', @JsonKey(name: 'start_datetime', fromJson: _optStr) this.startTime, @JsonKey(name: 'end_datetime', fromJson: _optStr) this.endTime, @JsonKey(fromJson: _str) this.location = '', @JsonKey(name: 'cover_image_url', fromJson: _str) this.coverImageUrl = '', @JsonKey(name: 'location_lat', fromJson: _optDouble) this.locationLat, @JsonKey(name: 'location_lng', fromJson: _optDouble) this.locationLng, @JsonKey(name: 'event_type', fromJson: _eventType) this.eventType = 'in_person', @JsonKey(fromJson: _str) this.category = '', @JsonKey(fromJson: _int) this.capacity = 0, @JsonKey(name: 'attendee_count', fromJson: _int) this.attendeeCount = 0, @JsonKey(name: 'is_free', fromJson: _bool) this.isFree = true, @JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap) final  Map<String, int> ticketPriceArtifacts = const <String, int>{}, @JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull) final  Map<String, int>? memberPriceArtifacts, @JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull) final  Map<String, int>? nonMemberPriceArtifacts, @JsonKey(name: 'gym_photo_roll', fromJson: _strList) final  List<String> gymPhotoRoll = const <String>[], @JsonKey(fromJson: _visibility) this.visibility = 'public', @JsonKey(name: 'is_registered', fromJson: _bool) this.isRegistered = false, @JsonKey(name: 'reminder_minutes') this.reminderMinutes, @JsonKey(name: 'spots_remaining', fromJson: _optInt) this.spotsRemaining, @JsonKey(name: 'created_at', fromJson: _optStr) this.createdAt}): _ticketPriceArtifacts = ticketPriceArtifacts,_memberPriceArtifacts = memberPriceArtifacts,_nonMemberPriceArtifacts = nonMemberPriceArtifacts,_gymPhotoRoll = gymPhotoRoll;
  factory _GymEvent.fromJson(Map<String, dynamic> json) => _$GymEventFromJson(json);

@override@JsonKey(fromJson: _strId) final  String id;
@override@JsonKey(name: 'gym_id', fromJson: _optStrId) final  String? gymId;
@override@JsonKey(fromJson: _str) final  String title;
@override@JsonKey(fromJson: _str) final  String description;
@override@JsonKey(name: 'start_datetime', fromJson: _optStr) final  String? startTime;
@override@JsonKey(name: 'end_datetime', fromJson: _optStr) final  String? endTime;
@override@JsonKey(fromJson: _str) final  String location;
@override@JsonKey(name: 'cover_image_url', fromJson: _str) final  String coverImageUrl;
@override@JsonKey(name: 'location_lat', fromJson: _optDouble) final  double? locationLat;
@override@JsonKey(name: 'location_lng', fromJson: _optDouble) final  double? locationLng;
@override@JsonKey(name: 'event_type', fromJson: _eventType) final  String eventType;
@override@JsonKey(fromJson: _str) final  String category;
@override@JsonKey(fromJson: _int) final  int capacity;
@override@JsonKey(name: 'attendee_count', fromJson: _int) final  int attendeeCount;
@override@JsonKey(name: 'is_free', fromJson: _bool) final  bool isFree;
 final  Map<String, int> _ticketPriceArtifacts;
@override@JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap) Map<String, int> get ticketPriceArtifacts {
  if (_ticketPriceArtifacts is EqualUnmodifiableMapView) return _ticketPriceArtifacts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_ticketPriceArtifacts);
}

 final  Map<String, int>? _memberPriceArtifacts;
@override@JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? get memberPriceArtifacts {
  final value = _memberPriceArtifacts;
  if (value == null) return null;
  if (_memberPriceArtifacts is EqualUnmodifiableMapView) return _memberPriceArtifacts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  Map<String, int>? _nonMemberPriceArtifacts;
@override@JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? get nonMemberPriceArtifacts {
  final value = _nonMemberPriceArtifacts;
  if (value == null) return null;
  if (_nonMemberPriceArtifacts is EqualUnmodifiableMapView) return _nonMemberPriceArtifacts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  List<String> _gymPhotoRoll;
@override@JsonKey(name: 'gym_photo_roll', fromJson: _strList) List<String> get gymPhotoRoll {
  if (_gymPhotoRoll is EqualUnmodifiableListView) return _gymPhotoRoll;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_gymPhotoRoll);
}

@override@JsonKey(fromJson: _visibility) final  String visibility;
@override@JsonKey(name: 'is_registered', fromJson: _bool) final  bool isRegistered;
@override@JsonKey(name: 'reminder_minutes') final  int? reminderMinutes;
@override@JsonKey(name: 'spots_remaining', fromJson: _optInt) final  int? spotsRemaining;
@override@JsonKey(name: 'created_at', fromJson: _optStr) final  String? createdAt;

/// Create a copy of GymEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymEventCopyWith<_GymEvent> get copyWith => __$GymEventCopyWithImpl<_GymEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymEventToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymEvent&&(identical(other.id, id) || other.id == id)&&(identical(other.gymId, gymId) || other.gymId == gymId)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.endTime, endTime) || other.endTime == endTime)&&(identical(other.location, location) || other.location == location)&&(identical(other.coverImageUrl, coverImageUrl) || other.coverImageUrl == coverImageUrl)&&(identical(other.locationLat, locationLat) || other.locationLat == locationLat)&&(identical(other.locationLng, locationLng) || other.locationLng == locationLng)&&(identical(other.eventType, eventType) || other.eventType == eventType)&&(identical(other.category, category) || other.category == category)&&(identical(other.capacity, capacity) || other.capacity == capacity)&&(identical(other.attendeeCount, attendeeCount) || other.attendeeCount == attendeeCount)&&(identical(other.isFree, isFree) || other.isFree == isFree)&&const DeepCollectionEquality().equals(other._ticketPriceArtifacts, _ticketPriceArtifacts)&&const DeepCollectionEquality().equals(other._memberPriceArtifacts, _memberPriceArtifacts)&&const DeepCollectionEquality().equals(other._nonMemberPriceArtifacts, _nonMemberPriceArtifacts)&&const DeepCollectionEquality().equals(other._gymPhotoRoll, _gymPhotoRoll)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.isRegistered, isRegistered) || other.isRegistered == isRegistered)&&(identical(other.reminderMinutes, reminderMinutes) || other.reminderMinutes == reminderMinutes)&&(identical(other.spotsRemaining, spotsRemaining) || other.spotsRemaining == spotsRemaining)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,gymId,title,description,startTime,endTime,location,coverImageUrl,locationLat,locationLng,eventType,category,capacity,attendeeCount,isFree,const DeepCollectionEquality().hash(_ticketPriceArtifacts),const DeepCollectionEquality().hash(_memberPriceArtifacts),const DeepCollectionEquality().hash(_nonMemberPriceArtifacts),const DeepCollectionEquality().hash(_gymPhotoRoll),visibility,isRegistered,reminderMinutes,spotsRemaining,createdAt]);

@override
String toString() {
  return 'GymEvent(id: $id, gymId: $gymId, title: $title, description: $description, startTime: $startTime, endTime: $endTime, location: $location, coverImageUrl: $coverImageUrl, locationLat: $locationLat, locationLng: $locationLng, eventType: $eventType, category: $category, capacity: $capacity, attendeeCount: $attendeeCount, isFree: $isFree, ticketPriceArtifacts: $ticketPriceArtifacts, memberPriceArtifacts: $memberPriceArtifacts, nonMemberPriceArtifacts: $nonMemberPriceArtifacts, gymPhotoRoll: $gymPhotoRoll, visibility: $visibility, isRegistered: $isRegistered, reminderMinutes: $reminderMinutes, spotsRemaining: $spotsRemaining, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$GymEventCopyWith<$Res> implements $GymEventCopyWith<$Res> {
  factory _$GymEventCopyWith(_GymEvent value, $Res Function(_GymEvent) _then) = __$GymEventCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(fromJson: _strId) String id,@JsonKey(name: 'gym_id', fromJson: _optStrId) String? gymId,@JsonKey(fromJson: _str) String title,@JsonKey(fromJson: _str) String description,@JsonKey(name: 'start_datetime', fromJson: _optStr) String? startTime,@JsonKey(name: 'end_datetime', fromJson: _optStr) String? endTime,@JsonKey(fromJson: _str) String location,@JsonKey(name: 'cover_image_url', fromJson: _str) String coverImageUrl,@JsonKey(name: 'location_lat', fromJson: _optDouble) double? locationLat,@JsonKey(name: 'location_lng', fromJson: _optDouble) double? locationLng,@JsonKey(name: 'event_type', fromJson: _eventType) String eventType,@JsonKey(fromJson: _str) String category,@JsonKey(fromJson: _int) int capacity,@JsonKey(name: 'attendee_count', fromJson: _int) int attendeeCount,@JsonKey(name: 'is_free', fromJson: _bool) bool isFree,@JsonKey(name: 'ticket_price_artifacts', fromJson: _intMap) Map<String, int> ticketPriceArtifacts,@JsonKey(name: 'member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? memberPriceArtifacts,@JsonKey(name: 'non_member_price_artifacts', fromJson: _intMapOrNull) Map<String, int>? nonMemberPriceArtifacts,@JsonKey(name: 'gym_photo_roll', fromJson: _strList) List<String> gymPhotoRoll,@JsonKey(fromJson: _visibility) String visibility,@JsonKey(name: 'is_registered', fromJson: _bool) bool isRegistered,@JsonKey(name: 'reminder_minutes') int? reminderMinutes,@JsonKey(name: 'spots_remaining', fromJson: _optInt) int? spotsRemaining,@JsonKey(name: 'created_at', fromJson: _optStr) String? createdAt
});




}
/// @nodoc
class __$GymEventCopyWithImpl<$Res>
    implements _$GymEventCopyWith<$Res> {
  __$GymEventCopyWithImpl(this._self, this._then);

  final _GymEvent _self;
  final $Res Function(_GymEvent) _then;

/// Create a copy of GymEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? gymId = freezed,Object? title = null,Object? description = null,Object? startTime = freezed,Object? endTime = freezed,Object? location = null,Object? coverImageUrl = null,Object? locationLat = freezed,Object? locationLng = freezed,Object? eventType = null,Object? category = null,Object? capacity = null,Object? attendeeCount = null,Object? isFree = null,Object? ticketPriceArtifacts = null,Object? memberPriceArtifacts = freezed,Object? nonMemberPriceArtifacts = freezed,Object? gymPhotoRoll = null,Object? visibility = null,Object? isRegistered = null,Object? reminderMinutes = freezed,Object? spotsRemaining = freezed,Object? createdAt = freezed,}) {
  return _then(_GymEvent(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,gymId: freezed == gymId ? _self.gymId : gymId // ignore: cast_nullable_to_non_nullable
as String?,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,endTime: freezed == endTime ? _self.endTime : endTime // ignore: cast_nullable_to_non_nullable
as String?,location: null == location ? _self.location : location // ignore: cast_nullable_to_non_nullable
as String,coverImageUrl: null == coverImageUrl ? _self.coverImageUrl : coverImageUrl // ignore: cast_nullable_to_non_nullable
as String,locationLat: freezed == locationLat ? _self.locationLat : locationLat // ignore: cast_nullable_to_non_nullable
as double?,locationLng: freezed == locationLng ? _self.locationLng : locationLng // ignore: cast_nullable_to_non_nullable
as double?,eventType: null == eventType ? _self.eventType : eventType // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,capacity: null == capacity ? _self.capacity : capacity // ignore: cast_nullable_to_non_nullable
as int,attendeeCount: null == attendeeCount ? _self.attendeeCount : attendeeCount // ignore: cast_nullable_to_non_nullable
as int,isFree: null == isFree ? _self.isFree : isFree // ignore: cast_nullable_to_non_nullable
as bool,ticketPriceArtifacts: null == ticketPriceArtifacts ? _self._ticketPriceArtifacts : ticketPriceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,memberPriceArtifacts: freezed == memberPriceArtifacts ? _self._memberPriceArtifacts : memberPriceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>?,nonMemberPriceArtifacts: freezed == nonMemberPriceArtifacts ? _self._nonMemberPriceArtifacts : nonMemberPriceArtifacts // ignore: cast_nullable_to_non_nullable
as Map<String, int>?,gymPhotoRoll: null == gymPhotoRoll ? _self._gymPhotoRoll : gymPhotoRoll // ignore: cast_nullable_to_non_nullable
as List<String>,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,isRegistered: null == isRegistered ? _self.isRegistered : isRegistered // ignore: cast_nullable_to_non_nullable
as bool,reminderMinutes: freezed == reminderMinutes ? _self.reminderMinutes : reminderMinutes // ignore: cast_nullable_to_non_nullable
as int?,spotsRemaining: freezed == spotsRemaining ? _self.spotsRemaining : spotsRemaining // ignore: cast_nullable_to_non_nullable
as int?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$CreateGymPayload {

 String get name; String get handle; String? get description; String get category;@JsonKey(name: 'content_rating') String get contentRating;@JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson) List<String> get categoryIds;@JsonKey(name: 'access_type') String get accessType;@JsonKey(name: 'subscription_type') String get subscriptionType;@JsonKey(name: 'tier') String get tier;@JsonKey(name: 'gym_type') String get gymType;@JsonKey(name: 'member_limit', includeIfNull: false) int? get memberLimit;@JsonKey(name: 'allow_member_posts') bool get allowMemberPosts;@JsonKey(name: 'online_capacity') int get onlineCapacity;@JsonKey(name: 'physical_capacity') int get physicalCapacity;@JsonKey(name: 'currently_serving') int get currentlyServing;@JsonKey(name: 'location_city') String? get locationCity;@JsonKey(name: 'location_country') String? get locationCountry; List<String> get rules; List<String> get tags;@JsonKey(name: 'category_pricing') List<GymCategoryPricing> get categoryPricing;@JsonKey(includeIfNull: false) List<GymVenue> get venues;@JsonKey(includeIfNull: false) List<GymService> get services;@JsonKey(name: 'pickup_station', includeIfNull: false) GymPickupStationRequest? get pickupStation;@JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson) List<String> get communityIds;@JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson) List<String> get coachUserIds;
/// Create a copy of CreateGymPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CreateGymPayloadCopyWith<CreateGymPayload> get copyWith => _$CreateGymPayloadCopyWithImpl<CreateGymPayload>(this as CreateGymPayload, _$identity);

  /// Serializes this CreateGymPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreateGymPayload&&(identical(other.name, name) || other.name == name)&&(identical(other.handle, handle) || other.handle == handle)&&(identical(other.description, description) || other.description == description)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&const DeepCollectionEquality().equals(other.categoryIds, categoryIds)&&(identical(other.accessType, accessType) || other.accessType == accessType)&&(identical(other.subscriptionType, subscriptionType) || other.subscriptionType == subscriptionType)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.gymType, gymType) || other.gymType == gymType)&&(identical(other.memberLimit, memberLimit) || other.memberLimit == memberLimit)&&(identical(other.allowMemberPosts, allowMemberPosts) || other.allowMemberPosts == allowMemberPosts)&&(identical(other.onlineCapacity, onlineCapacity) || other.onlineCapacity == onlineCapacity)&&(identical(other.physicalCapacity, physicalCapacity) || other.physicalCapacity == physicalCapacity)&&(identical(other.currentlyServing, currentlyServing) || other.currentlyServing == currentlyServing)&&(identical(other.locationCity, locationCity) || other.locationCity == locationCity)&&(identical(other.locationCountry, locationCountry) || other.locationCountry == locationCountry)&&const DeepCollectionEquality().equals(other.rules, rules)&&const DeepCollectionEquality().equals(other.tags, tags)&&const DeepCollectionEquality().equals(other.categoryPricing, categoryPricing)&&const DeepCollectionEquality().equals(other.venues, venues)&&const DeepCollectionEquality().equals(other.services, services)&&(identical(other.pickupStation, pickupStation) || other.pickupStation == pickupStation)&&const DeepCollectionEquality().equals(other.communityIds, communityIds)&&const DeepCollectionEquality().equals(other.coachUserIds, coachUserIds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,name,handle,description,category,contentRating,const DeepCollectionEquality().hash(categoryIds),accessType,subscriptionType,tier,gymType,memberLimit,allowMemberPosts,onlineCapacity,physicalCapacity,currentlyServing,locationCity,locationCountry,const DeepCollectionEquality().hash(rules),const DeepCollectionEquality().hash(tags),const DeepCollectionEquality().hash(categoryPricing),const DeepCollectionEquality().hash(venues),const DeepCollectionEquality().hash(services),pickupStation,const DeepCollectionEquality().hash(communityIds),const DeepCollectionEquality().hash(coachUserIds)]);

@override
String toString() {
  return 'CreateGymPayload(name: $name, handle: $handle, description: $description, category: $category, contentRating: $contentRating, categoryIds: $categoryIds, accessType: $accessType, subscriptionType: $subscriptionType, tier: $tier, gymType: $gymType, memberLimit: $memberLimit, allowMemberPosts: $allowMemberPosts, onlineCapacity: $onlineCapacity, physicalCapacity: $physicalCapacity, currentlyServing: $currentlyServing, locationCity: $locationCity, locationCountry: $locationCountry, rules: $rules, tags: $tags, categoryPricing: $categoryPricing, venues: $venues, services: $services, pickupStation: $pickupStation, communityIds: $communityIds, coachUserIds: $coachUserIds)';
}


}

/// @nodoc
abstract mixin class $CreateGymPayloadCopyWith<$Res>  {
  factory $CreateGymPayloadCopyWith(CreateGymPayload value, $Res Function(CreateGymPayload) _then) = _$CreateGymPayloadCopyWithImpl;
@useResult
$Res call({
 String name, String handle, String? description, String category,@JsonKey(name: 'content_rating') String contentRating,@JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson) List<String> categoryIds,@JsonKey(name: 'access_type') String accessType,@JsonKey(name: 'subscription_type') String subscriptionType,@JsonKey(name: 'tier') String tier,@JsonKey(name: 'gym_type') String gymType,@JsonKey(name: 'member_limit', includeIfNull: false) int? memberLimit,@JsonKey(name: 'allow_member_posts') bool allowMemberPosts,@JsonKey(name: 'online_capacity') int onlineCapacity,@JsonKey(name: 'physical_capacity') int physicalCapacity,@JsonKey(name: 'currently_serving') int currentlyServing,@JsonKey(name: 'location_city') String? locationCity,@JsonKey(name: 'location_country') String? locationCountry, List<String> rules, List<String> tags,@JsonKey(name: 'category_pricing') List<GymCategoryPricing> categoryPricing,@JsonKey(includeIfNull: false) List<GymVenue> venues,@JsonKey(includeIfNull: false) List<GymService> services,@JsonKey(name: 'pickup_station', includeIfNull: false) GymPickupStationRequest? pickupStation,@JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson) List<String> communityIds,@JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson) List<String> coachUserIds
});


$GymPickupStationRequestCopyWith<$Res>? get pickupStation;

}
/// @nodoc
class _$CreateGymPayloadCopyWithImpl<$Res>
    implements $CreateGymPayloadCopyWith<$Res> {
  _$CreateGymPayloadCopyWithImpl(this._self, this._then);

  final CreateGymPayload _self;
  final $Res Function(CreateGymPayload) _then;

/// Create a copy of CreateGymPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? handle = null,Object? description = freezed,Object? category = null,Object? contentRating = null,Object? categoryIds = null,Object? accessType = null,Object? subscriptionType = null,Object? tier = null,Object? gymType = null,Object? memberLimit = freezed,Object? allowMemberPosts = null,Object? onlineCapacity = null,Object? physicalCapacity = null,Object? currentlyServing = null,Object? locationCity = freezed,Object? locationCountry = freezed,Object? rules = null,Object? tags = null,Object? categoryPricing = null,Object? venues = null,Object? services = null,Object? pickupStation = freezed,Object? communityIds = null,Object? coachUserIds = null,}) {
  return _then(_self.copyWith(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,handle: null == handle ? _self.handle : handle // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,categoryIds: null == categoryIds ? _self.categoryIds : categoryIds // ignore: cast_nullable_to_non_nullable
as List<String>,accessType: null == accessType ? _self.accessType : accessType // ignore: cast_nullable_to_non_nullable
as String,subscriptionType: null == subscriptionType ? _self.subscriptionType : subscriptionType // ignore: cast_nullable_to_non_nullable
as String,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,gymType: null == gymType ? _self.gymType : gymType // ignore: cast_nullable_to_non_nullable
as String,memberLimit: freezed == memberLimit ? _self.memberLimit : memberLimit // ignore: cast_nullable_to_non_nullable
as int?,allowMemberPosts: null == allowMemberPosts ? _self.allowMemberPosts : allowMemberPosts // ignore: cast_nullable_to_non_nullable
as bool,onlineCapacity: null == onlineCapacity ? _self.onlineCapacity : onlineCapacity // ignore: cast_nullable_to_non_nullable
as int,physicalCapacity: null == physicalCapacity ? _self.physicalCapacity : physicalCapacity // ignore: cast_nullable_to_non_nullable
as int,currentlyServing: null == currentlyServing ? _self.currentlyServing : currentlyServing // ignore: cast_nullable_to_non_nullable
as int,locationCity: freezed == locationCity ? _self.locationCity : locationCity // ignore: cast_nullable_to_non_nullable
as String?,locationCountry: freezed == locationCountry ? _self.locationCountry : locationCountry // ignore: cast_nullable_to_non_nullable
as String?,rules: null == rules ? _self.rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,categoryPricing: null == categoryPricing ? _self.categoryPricing : categoryPricing // ignore: cast_nullable_to_non_nullable
as List<GymCategoryPricing>,venues: null == venues ? _self.venues : venues // ignore: cast_nullable_to_non_nullable
as List<GymVenue>,services: null == services ? _self.services : services // ignore: cast_nullable_to_non_nullable
as List<GymService>,pickupStation: freezed == pickupStation ? _self.pickupStation : pickupStation // ignore: cast_nullable_to_non_nullable
as GymPickupStationRequest?,communityIds: null == communityIds ? _self.communityIds : communityIds // ignore: cast_nullable_to_non_nullable
as List<String>,coachUserIds: null == coachUserIds ? _self.coachUserIds : coachUserIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}
/// Create a copy of CreateGymPayload
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GymPickupStationRequestCopyWith<$Res>? get pickupStation {
    if (_self.pickupStation == null) {
    return null;
  }

  return $GymPickupStationRequestCopyWith<$Res>(_self.pickupStation!, (value) {
    return _then(_self.copyWith(pickupStation: value));
  });
}
}


/// Adds pattern-matching-related methods to [CreateGymPayload].
extension CreateGymPayloadPatterns on CreateGymPayload {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CreateGymPayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CreateGymPayload() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CreateGymPayload value)  $default,){
final _that = this;
switch (_that) {
case _CreateGymPayload():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CreateGymPayload value)?  $default,){
final _that = this;
switch (_that) {
case _CreateGymPayload() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String handle,  String? description,  String category, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson)  List<String> categoryIds, @JsonKey(name: 'access_type')  String accessType, @JsonKey(name: 'subscription_type')  String subscriptionType, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'gym_type')  String gymType, @JsonKey(name: 'member_limit', includeIfNull: false)  int? memberLimit, @JsonKey(name: 'allow_member_posts')  bool allowMemberPosts, @JsonKey(name: 'online_capacity')  int onlineCapacity, @JsonKey(name: 'physical_capacity')  int physicalCapacity, @JsonKey(name: 'currently_serving')  int currentlyServing, @JsonKey(name: 'location_city')  String? locationCity, @JsonKey(name: 'location_country')  String? locationCountry,  List<String> rules,  List<String> tags, @JsonKey(name: 'category_pricing')  List<GymCategoryPricing> categoryPricing, @JsonKey(includeIfNull: false)  List<GymVenue> venues, @JsonKey(includeIfNull: false)  List<GymService> services, @JsonKey(name: 'pickup_station', includeIfNull: false)  GymPickupStationRequest? pickupStation, @JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson)  List<String> communityIds, @JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson)  List<String> coachUserIds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CreateGymPayload() when $default != null:
return $default(_that.name,_that.handle,_that.description,_that.category,_that.contentRating,_that.categoryIds,_that.accessType,_that.subscriptionType,_that.tier,_that.gymType,_that.memberLimit,_that.allowMemberPosts,_that.onlineCapacity,_that.physicalCapacity,_that.currentlyServing,_that.locationCity,_that.locationCountry,_that.rules,_that.tags,_that.categoryPricing,_that.venues,_that.services,_that.pickupStation,_that.communityIds,_that.coachUserIds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String handle,  String? description,  String category, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson)  List<String> categoryIds, @JsonKey(name: 'access_type')  String accessType, @JsonKey(name: 'subscription_type')  String subscriptionType, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'gym_type')  String gymType, @JsonKey(name: 'member_limit', includeIfNull: false)  int? memberLimit, @JsonKey(name: 'allow_member_posts')  bool allowMemberPosts, @JsonKey(name: 'online_capacity')  int onlineCapacity, @JsonKey(name: 'physical_capacity')  int physicalCapacity, @JsonKey(name: 'currently_serving')  int currentlyServing, @JsonKey(name: 'location_city')  String? locationCity, @JsonKey(name: 'location_country')  String? locationCountry,  List<String> rules,  List<String> tags, @JsonKey(name: 'category_pricing')  List<GymCategoryPricing> categoryPricing, @JsonKey(includeIfNull: false)  List<GymVenue> venues, @JsonKey(includeIfNull: false)  List<GymService> services, @JsonKey(name: 'pickup_station', includeIfNull: false)  GymPickupStationRequest? pickupStation, @JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson)  List<String> communityIds, @JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson)  List<String> coachUserIds)  $default,) {final _that = this;
switch (_that) {
case _CreateGymPayload():
return $default(_that.name,_that.handle,_that.description,_that.category,_that.contentRating,_that.categoryIds,_that.accessType,_that.subscriptionType,_that.tier,_that.gymType,_that.memberLimit,_that.allowMemberPosts,_that.onlineCapacity,_that.physicalCapacity,_that.currentlyServing,_that.locationCity,_that.locationCountry,_that.rules,_that.tags,_that.categoryPricing,_that.venues,_that.services,_that.pickupStation,_that.communityIds,_that.coachUserIds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String handle,  String? description,  String category, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson)  List<String> categoryIds, @JsonKey(name: 'access_type')  String accessType, @JsonKey(name: 'subscription_type')  String subscriptionType, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'gym_type')  String gymType, @JsonKey(name: 'member_limit', includeIfNull: false)  int? memberLimit, @JsonKey(name: 'allow_member_posts')  bool allowMemberPosts, @JsonKey(name: 'online_capacity')  int onlineCapacity, @JsonKey(name: 'physical_capacity')  int physicalCapacity, @JsonKey(name: 'currently_serving')  int currentlyServing, @JsonKey(name: 'location_city')  String? locationCity, @JsonKey(name: 'location_country')  String? locationCountry,  List<String> rules,  List<String> tags, @JsonKey(name: 'category_pricing')  List<GymCategoryPricing> categoryPricing, @JsonKey(includeIfNull: false)  List<GymVenue> venues, @JsonKey(includeIfNull: false)  List<GymService> services, @JsonKey(name: 'pickup_station', includeIfNull: false)  GymPickupStationRequest? pickupStation, @JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson)  List<String> communityIds, @JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson)  List<String> coachUserIds)?  $default,) {final _that = this;
switch (_that) {
case _CreateGymPayload() when $default != null:
return $default(_that.name,_that.handle,_that.description,_that.category,_that.contentRating,_that.categoryIds,_that.accessType,_that.subscriptionType,_that.tier,_that.gymType,_that.memberLimit,_that.allowMemberPosts,_that.onlineCapacity,_that.physicalCapacity,_that.currentlyServing,_that.locationCity,_that.locationCountry,_that.rules,_that.tags,_that.categoryPricing,_that.venues,_that.services,_that.pickupStation,_that.communityIds,_that.coachUserIds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CreateGymPayload implements CreateGymPayload {
  const _CreateGymPayload({required this.name, required this.handle, this.description, required this.category, @JsonKey(name: 'content_rating') this.contentRating = 'general', @JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson) final  List<String> categoryIds = const <String>[], @JsonKey(name: 'access_type') this.accessType = 'public', @JsonKey(name: 'subscription_type') this.subscriptionType = 'free', @JsonKey(name: 'tier') this.tier = 'regular', @JsonKey(name: 'gym_type') this.gymType = 'standard', @JsonKey(name: 'member_limit', includeIfNull: false) this.memberLimit, @JsonKey(name: 'allow_member_posts') this.allowMemberPosts = true, @JsonKey(name: 'online_capacity') this.onlineCapacity = 0, @JsonKey(name: 'physical_capacity') this.physicalCapacity = 0, @JsonKey(name: 'currently_serving') this.currentlyServing = 0, @JsonKey(name: 'location_city') this.locationCity, @JsonKey(name: 'location_country') this.locationCountry, final  List<String> rules = const <String>[], final  List<String> tags = const <String>[], @JsonKey(name: 'category_pricing') final  List<GymCategoryPricing> categoryPricing = const <GymCategoryPricing>[], @JsonKey(includeIfNull: false) final  List<GymVenue> venues = const <GymVenue>[], @JsonKey(includeIfNull: false) final  List<GymService> services = const <GymService>[], @JsonKey(name: 'pickup_station', includeIfNull: false) this.pickupStation, @JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson) final  List<String> communityIds = const <String>[], @JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson) final  List<String> coachUserIds = const <String>[]}): _categoryIds = categoryIds,_rules = rules,_tags = tags,_categoryPricing = categoryPricing,_venues = venues,_services = services,_communityIds = communityIds,_coachUserIds = coachUserIds;
  factory _CreateGymPayload.fromJson(Map<String, dynamic> json) => _$CreateGymPayloadFromJson(json);

@override final  String name;
@override final  String handle;
@override final  String? description;
@override final  String category;
@override@JsonKey(name: 'content_rating') final  String contentRating;
 final  List<String> _categoryIds;
@override@JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson) List<String> get categoryIds {
  if (_categoryIds is EqualUnmodifiableListView) return _categoryIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_categoryIds);
}

@override@JsonKey(name: 'access_type') final  String accessType;
@override@JsonKey(name: 'subscription_type') final  String subscriptionType;
@override@JsonKey(name: 'tier') final  String tier;
@override@JsonKey(name: 'gym_type') final  String gymType;
@override@JsonKey(name: 'member_limit', includeIfNull: false) final  int? memberLimit;
@override@JsonKey(name: 'allow_member_posts') final  bool allowMemberPosts;
@override@JsonKey(name: 'online_capacity') final  int onlineCapacity;
@override@JsonKey(name: 'physical_capacity') final  int physicalCapacity;
@override@JsonKey(name: 'currently_serving') final  int currentlyServing;
@override@JsonKey(name: 'location_city') final  String? locationCity;
@override@JsonKey(name: 'location_country') final  String? locationCountry;
 final  List<String> _rules;
@override@JsonKey() List<String> get rules {
  if (_rules is EqualUnmodifiableListView) return _rules;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_rules);
}

 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

 final  List<GymCategoryPricing> _categoryPricing;
@override@JsonKey(name: 'category_pricing') List<GymCategoryPricing> get categoryPricing {
  if (_categoryPricing is EqualUnmodifiableListView) return _categoryPricing;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_categoryPricing);
}

 final  List<GymVenue> _venues;
@override@JsonKey(includeIfNull: false) List<GymVenue> get venues {
  if (_venues is EqualUnmodifiableListView) return _venues;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_venues);
}

 final  List<GymService> _services;
@override@JsonKey(includeIfNull: false) List<GymService> get services {
  if (_services is EqualUnmodifiableListView) return _services;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_services);
}

@override@JsonKey(name: 'pickup_station', includeIfNull: false) final  GymPickupStationRequest? pickupStation;
 final  List<String> _communityIds;
@override@JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson) List<String> get communityIds {
  if (_communityIds is EqualUnmodifiableListView) return _communityIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_communityIds);
}

 final  List<String> _coachUserIds;
@override@JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson) List<String> get coachUserIds {
  if (_coachUserIds is EqualUnmodifiableListView) return _coachUserIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_coachUserIds);
}


/// Create a copy of CreateGymPayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CreateGymPayloadCopyWith<_CreateGymPayload> get copyWith => __$CreateGymPayloadCopyWithImpl<_CreateGymPayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CreateGymPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreateGymPayload&&(identical(other.name, name) || other.name == name)&&(identical(other.handle, handle) || other.handle == handle)&&(identical(other.description, description) || other.description == description)&&(identical(other.category, category) || other.category == category)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&const DeepCollectionEquality().equals(other._categoryIds, _categoryIds)&&(identical(other.accessType, accessType) || other.accessType == accessType)&&(identical(other.subscriptionType, subscriptionType) || other.subscriptionType == subscriptionType)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.gymType, gymType) || other.gymType == gymType)&&(identical(other.memberLimit, memberLimit) || other.memberLimit == memberLimit)&&(identical(other.allowMemberPosts, allowMemberPosts) || other.allowMemberPosts == allowMemberPosts)&&(identical(other.onlineCapacity, onlineCapacity) || other.onlineCapacity == onlineCapacity)&&(identical(other.physicalCapacity, physicalCapacity) || other.physicalCapacity == physicalCapacity)&&(identical(other.currentlyServing, currentlyServing) || other.currentlyServing == currentlyServing)&&(identical(other.locationCity, locationCity) || other.locationCity == locationCity)&&(identical(other.locationCountry, locationCountry) || other.locationCountry == locationCountry)&&const DeepCollectionEquality().equals(other._rules, _rules)&&const DeepCollectionEquality().equals(other._tags, _tags)&&const DeepCollectionEquality().equals(other._categoryPricing, _categoryPricing)&&const DeepCollectionEquality().equals(other._venues, _venues)&&const DeepCollectionEquality().equals(other._services, _services)&&(identical(other.pickupStation, pickupStation) || other.pickupStation == pickupStation)&&const DeepCollectionEquality().equals(other._communityIds, _communityIds)&&const DeepCollectionEquality().equals(other._coachUserIds, _coachUserIds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,name,handle,description,category,contentRating,const DeepCollectionEquality().hash(_categoryIds),accessType,subscriptionType,tier,gymType,memberLimit,allowMemberPosts,onlineCapacity,physicalCapacity,currentlyServing,locationCity,locationCountry,const DeepCollectionEquality().hash(_rules),const DeepCollectionEquality().hash(_tags),const DeepCollectionEquality().hash(_categoryPricing),const DeepCollectionEquality().hash(_venues),const DeepCollectionEquality().hash(_services),pickupStation,const DeepCollectionEquality().hash(_communityIds),const DeepCollectionEquality().hash(_coachUserIds)]);

@override
String toString() {
  return 'CreateGymPayload(name: $name, handle: $handle, description: $description, category: $category, contentRating: $contentRating, categoryIds: $categoryIds, accessType: $accessType, subscriptionType: $subscriptionType, tier: $tier, gymType: $gymType, memberLimit: $memberLimit, allowMemberPosts: $allowMemberPosts, onlineCapacity: $onlineCapacity, physicalCapacity: $physicalCapacity, currentlyServing: $currentlyServing, locationCity: $locationCity, locationCountry: $locationCountry, rules: $rules, tags: $tags, categoryPricing: $categoryPricing, venues: $venues, services: $services, pickupStation: $pickupStation, communityIds: $communityIds, coachUserIds: $coachUserIds)';
}


}

/// @nodoc
abstract mixin class _$CreateGymPayloadCopyWith<$Res> implements $CreateGymPayloadCopyWith<$Res> {
  factory _$CreateGymPayloadCopyWith(_CreateGymPayload value, $Res Function(_CreateGymPayload) _then) = __$CreateGymPayloadCopyWithImpl;
@override @useResult
$Res call({
 String name, String handle, String? description, String category,@JsonKey(name: 'content_rating') String contentRating,@JsonKey(name: 'category_ids', fromJson: _strList, toJson: _idsToJson) List<String> categoryIds,@JsonKey(name: 'access_type') String accessType,@JsonKey(name: 'subscription_type') String subscriptionType,@JsonKey(name: 'tier') String tier,@JsonKey(name: 'gym_type') String gymType,@JsonKey(name: 'member_limit', includeIfNull: false) int? memberLimit,@JsonKey(name: 'allow_member_posts') bool allowMemberPosts,@JsonKey(name: 'online_capacity') int onlineCapacity,@JsonKey(name: 'physical_capacity') int physicalCapacity,@JsonKey(name: 'currently_serving') int currentlyServing,@JsonKey(name: 'location_city') String? locationCity,@JsonKey(name: 'location_country') String? locationCountry, List<String> rules, List<String> tags,@JsonKey(name: 'category_pricing') List<GymCategoryPricing> categoryPricing,@JsonKey(includeIfNull: false) List<GymVenue> venues,@JsonKey(includeIfNull: false) List<GymService> services,@JsonKey(name: 'pickup_station', includeIfNull: false) GymPickupStationRequest? pickupStation,@JsonKey(name: 'community_ids', fromJson: _strList, toJson: _idsToJson) List<String> communityIds,@JsonKey(name: 'coach_user_ids', fromJson: _strList, toJson: _idsToJson) List<String> coachUserIds
});


@override $GymPickupStationRequestCopyWith<$Res>? get pickupStation;

}
/// @nodoc
class __$CreateGymPayloadCopyWithImpl<$Res>
    implements _$CreateGymPayloadCopyWith<$Res> {
  __$CreateGymPayloadCopyWithImpl(this._self, this._then);

  final _CreateGymPayload _self;
  final $Res Function(_CreateGymPayload) _then;

/// Create a copy of CreateGymPayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? handle = null,Object? description = freezed,Object? category = null,Object? contentRating = null,Object? categoryIds = null,Object? accessType = null,Object? subscriptionType = null,Object? tier = null,Object? gymType = null,Object? memberLimit = freezed,Object? allowMemberPosts = null,Object? onlineCapacity = null,Object? physicalCapacity = null,Object? currentlyServing = null,Object? locationCity = freezed,Object? locationCountry = freezed,Object? rules = null,Object? tags = null,Object? categoryPricing = null,Object? venues = null,Object? services = null,Object? pickupStation = freezed,Object? communityIds = null,Object? coachUserIds = null,}) {
  return _then(_CreateGymPayload(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,handle: null == handle ? _self.handle : handle // ignore: cast_nullable_to_non_nullable
as String,description: freezed == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String?,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,categoryIds: null == categoryIds ? _self._categoryIds : categoryIds // ignore: cast_nullable_to_non_nullable
as List<String>,accessType: null == accessType ? _self.accessType : accessType // ignore: cast_nullable_to_non_nullable
as String,subscriptionType: null == subscriptionType ? _self.subscriptionType : subscriptionType // ignore: cast_nullable_to_non_nullable
as String,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,gymType: null == gymType ? _self.gymType : gymType // ignore: cast_nullable_to_non_nullable
as String,memberLimit: freezed == memberLimit ? _self.memberLimit : memberLimit // ignore: cast_nullable_to_non_nullable
as int?,allowMemberPosts: null == allowMemberPosts ? _self.allowMemberPosts : allowMemberPosts // ignore: cast_nullable_to_non_nullable
as bool,onlineCapacity: null == onlineCapacity ? _self.onlineCapacity : onlineCapacity // ignore: cast_nullable_to_non_nullable
as int,physicalCapacity: null == physicalCapacity ? _self.physicalCapacity : physicalCapacity // ignore: cast_nullable_to_non_nullable
as int,currentlyServing: null == currentlyServing ? _self.currentlyServing : currentlyServing // ignore: cast_nullable_to_non_nullable
as int,locationCity: freezed == locationCity ? _self.locationCity : locationCity // ignore: cast_nullable_to_non_nullable
as String?,locationCountry: freezed == locationCountry ? _self.locationCountry : locationCountry // ignore: cast_nullable_to_non_nullable
as String?,rules: null == rules ? _self._rules : rules // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,categoryPricing: null == categoryPricing ? _self._categoryPricing : categoryPricing // ignore: cast_nullable_to_non_nullable
as List<GymCategoryPricing>,venues: null == venues ? _self._venues : venues // ignore: cast_nullable_to_non_nullable
as List<GymVenue>,services: null == services ? _self._services : services // ignore: cast_nullable_to_non_nullable
as List<GymService>,pickupStation: freezed == pickupStation ? _self.pickupStation : pickupStation // ignore: cast_nullable_to_non_nullable
as GymPickupStationRequest?,communityIds: null == communityIds ? _self._communityIds : communityIds // ignore: cast_nullable_to_non_nullable
as List<String>,coachUserIds: null == coachUserIds ? _self._coachUserIds : coachUserIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

/// Create a copy of CreateGymPayload
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GymPickupStationRequestCopyWith<$Res>? get pickupStation {
    if (_self.pickupStation == null) {
    return null;
  }

  return $GymPickupStationRequestCopyWith<$Res>(_self.pickupStation!, (value) {
    return _then(_self.copyWith(pickupStation: value));
  });
}
}

// dart format on
