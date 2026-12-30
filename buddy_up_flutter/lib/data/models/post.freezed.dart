// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'post.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CaptionSegment {

 int get startMs; int get endMs; String get text;
/// Create a copy of CaptionSegment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CaptionSegmentCopyWith<CaptionSegment> get copyWith => _$CaptionSegmentCopyWithImpl<CaptionSegment>(this as CaptionSegment, _$identity);

  /// Serializes this CaptionSegment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CaptionSegment&&(identical(other.startMs, startMs) || other.startMs == startMs)&&(identical(other.endMs, endMs) || other.endMs == endMs)&&(identical(other.text, text) || other.text == text));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,startMs,endMs,text);

@override
String toString() {
  return 'CaptionSegment(startMs: $startMs, endMs: $endMs, text: $text)';
}


}

/// @nodoc
abstract mixin class $CaptionSegmentCopyWith<$Res>  {
  factory $CaptionSegmentCopyWith(CaptionSegment value, $Res Function(CaptionSegment) _then) = _$CaptionSegmentCopyWithImpl;
@useResult
$Res call({
 int startMs, int endMs, String text
});




}
/// @nodoc
class _$CaptionSegmentCopyWithImpl<$Res>
    implements $CaptionSegmentCopyWith<$Res> {
  _$CaptionSegmentCopyWithImpl(this._self, this._then);

  final CaptionSegment _self;
  final $Res Function(CaptionSegment) _then;

/// Create a copy of CaptionSegment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? startMs = null,Object? endMs = null,Object? text = null,}) {
  return _then(_self.copyWith(
startMs: null == startMs ? _self.startMs : startMs // ignore: cast_nullable_to_non_nullable
as int,endMs: null == endMs ? _self.endMs : endMs // ignore: cast_nullable_to_non_nullable
as int,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [CaptionSegment].
extension CaptionSegmentPatterns on CaptionSegment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CaptionSegment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CaptionSegment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CaptionSegment value)  $default,){
final _that = this;
switch (_that) {
case _CaptionSegment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CaptionSegment value)?  $default,){
final _that = this;
switch (_that) {
case _CaptionSegment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int startMs,  int endMs,  String text)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CaptionSegment() when $default != null:
return $default(_that.startMs,_that.endMs,_that.text);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int startMs,  int endMs,  String text)  $default,) {final _that = this;
switch (_that) {
case _CaptionSegment():
return $default(_that.startMs,_that.endMs,_that.text);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int startMs,  int endMs,  String text)?  $default,) {final _that = this;
switch (_that) {
case _CaptionSegment() when $default != null:
return $default(_that.startMs,_that.endMs,_that.text);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CaptionSegment implements CaptionSegment {
  const _CaptionSegment({this.startMs = 0, this.endMs = 0, this.text = ''});
  factory _CaptionSegment.fromJson(Map<String, dynamic> json) => _$CaptionSegmentFromJson(json);

@override@JsonKey() final  int startMs;
@override@JsonKey() final  int endMs;
@override@JsonKey() final  String text;

/// Create a copy of CaptionSegment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CaptionSegmentCopyWith<_CaptionSegment> get copyWith => __$CaptionSegmentCopyWithImpl<_CaptionSegment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CaptionSegmentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CaptionSegment&&(identical(other.startMs, startMs) || other.startMs == startMs)&&(identical(other.endMs, endMs) || other.endMs == endMs)&&(identical(other.text, text) || other.text == text));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,startMs,endMs,text);

@override
String toString() {
  return 'CaptionSegment(startMs: $startMs, endMs: $endMs, text: $text)';
}


}

/// @nodoc
abstract mixin class _$CaptionSegmentCopyWith<$Res> implements $CaptionSegmentCopyWith<$Res> {
  factory _$CaptionSegmentCopyWith(_CaptionSegment value, $Res Function(_CaptionSegment) _then) = __$CaptionSegmentCopyWithImpl;
@override @useResult
$Res call({
 int startMs, int endMs, String text
});




}
/// @nodoc
class __$CaptionSegmentCopyWithImpl<$Res>
    implements _$CaptionSegmentCopyWith<$Res> {
  __$CaptionSegmentCopyWithImpl(this._self, this._then);

  final _CaptionSegment _self;
  final $Res Function(_CaptionSegment) _then;

/// Create a copy of CaptionSegment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? startMs = null,Object? endMs = null,Object? text = null,}) {
  return _then(_CaptionSegment(
startMs: null == startMs ? _self.startMs : startMs // ignore: cast_nullable_to_non_nullable
as int,endMs: null == endMs ? _self.endMs : endMs // ignore: cast_nullable_to_non_nullable
as int,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$PostMedia {

 String get url; String get mediaType; int? get width; int? get height; int? get durationMs; String? get posterUrl; int? get trimStartMs; int? get trimEndMs; String? get soundId; double? get soundVolume; String? get soundAudioUrl; Map<String, dynamic>? get editMeta; String? get altText; List<CaptionSegment> get captions; String? get textContent; Map<String, dynamic>? get textStyle;
/// Create a copy of PostMedia
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostMediaCopyWith<PostMedia> get copyWith => _$PostMediaCopyWithImpl<PostMedia>(this as PostMedia, _$identity);

  /// Serializes this PostMedia to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PostMedia&&(identical(other.url, url) || other.url == url)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.width, width) || other.width == width)&&(identical(other.height, height) || other.height == height)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.posterUrl, posterUrl) || other.posterUrl == posterUrl)&&(identical(other.trimStartMs, trimStartMs) || other.trimStartMs == trimStartMs)&&(identical(other.trimEndMs, trimEndMs) || other.trimEndMs == trimEndMs)&&(identical(other.soundId, soundId) || other.soundId == soundId)&&(identical(other.soundVolume, soundVolume) || other.soundVolume == soundVolume)&&(identical(other.soundAudioUrl, soundAudioUrl) || other.soundAudioUrl == soundAudioUrl)&&const DeepCollectionEquality().equals(other.editMeta, editMeta)&&(identical(other.altText, altText) || other.altText == altText)&&const DeepCollectionEquality().equals(other.captions, captions)&&(identical(other.textContent, textContent) || other.textContent == textContent)&&const DeepCollectionEquality().equals(other.textStyle, textStyle));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,mediaType,width,height,durationMs,posterUrl,trimStartMs,trimEndMs,soundId,soundVolume,soundAudioUrl,const DeepCollectionEquality().hash(editMeta),altText,const DeepCollectionEquality().hash(captions),textContent,const DeepCollectionEquality().hash(textStyle));

@override
String toString() {
  return 'PostMedia(url: $url, mediaType: $mediaType, width: $width, height: $height, durationMs: $durationMs, posterUrl: $posterUrl, trimStartMs: $trimStartMs, trimEndMs: $trimEndMs, soundId: $soundId, soundVolume: $soundVolume, soundAudioUrl: $soundAudioUrl, editMeta: $editMeta, altText: $altText, captions: $captions, textContent: $textContent, textStyle: $textStyle)';
}


}

/// @nodoc
abstract mixin class $PostMediaCopyWith<$Res>  {
  factory $PostMediaCopyWith(PostMedia value, $Res Function(PostMedia) _then) = _$PostMediaCopyWithImpl;
@useResult
$Res call({
 String url, String mediaType, int? width, int? height, int? durationMs, String? posterUrl, int? trimStartMs, int? trimEndMs, String? soundId, double? soundVolume, String? soundAudioUrl, Map<String, dynamic>? editMeta, String? altText, List<CaptionSegment> captions, String? textContent, Map<String, dynamic>? textStyle
});




}
/// @nodoc
class _$PostMediaCopyWithImpl<$Res>
    implements $PostMediaCopyWith<$Res> {
  _$PostMediaCopyWithImpl(this._self, this._then);

  final PostMedia _self;
  final $Res Function(PostMedia) _then;

/// Create a copy of PostMedia
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? url = null,Object? mediaType = null,Object? width = freezed,Object? height = freezed,Object? durationMs = freezed,Object? posterUrl = freezed,Object? trimStartMs = freezed,Object? trimEndMs = freezed,Object? soundId = freezed,Object? soundVolume = freezed,Object? soundAudioUrl = freezed,Object? editMeta = freezed,Object? altText = freezed,Object? captions = null,Object? textContent = freezed,Object? textStyle = freezed,}) {
  return _then(_self.copyWith(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,width: freezed == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int?,height: freezed == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int?,durationMs: freezed == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int?,posterUrl: freezed == posterUrl ? _self.posterUrl : posterUrl // ignore: cast_nullable_to_non_nullable
as String?,trimStartMs: freezed == trimStartMs ? _self.trimStartMs : trimStartMs // ignore: cast_nullable_to_non_nullable
as int?,trimEndMs: freezed == trimEndMs ? _self.trimEndMs : trimEndMs // ignore: cast_nullable_to_non_nullable
as int?,soundId: freezed == soundId ? _self.soundId : soundId // ignore: cast_nullable_to_non_nullable
as String?,soundVolume: freezed == soundVolume ? _self.soundVolume : soundVolume // ignore: cast_nullable_to_non_nullable
as double?,soundAudioUrl: freezed == soundAudioUrl ? _self.soundAudioUrl : soundAudioUrl // ignore: cast_nullable_to_non_nullable
as String?,editMeta: freezed == editMeta ? _self.editMeta : editMeta // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,altText: freezed == altText ? _self.altText : altText // ignore: cast_nullable_to_non_nullable
as String?,captions: null == captions ? _self.captions : captions // ignore: cast_nullable_to_non_nullable
as List<CaptionSegment>,textContent: freezed == textContent ? _self.textContent : textContent // ignore: cast_nullable_to_non_nullable
as String?,textStyle: freezed == textStyle ? _self.textStyle : textStyle // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}

}


/// Adds pattern-matching-related methods to [PostMedia].
extension PostMediaPatterns on PostMedia {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PostMedia value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PostMedia() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PostMedia value)  $default,){
final _that = this;
switch (_that) {
case _PostMedia():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PostMedia value)?  $default,){
final _that = this;
switch (_that) {
case _PostMedia() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String url,  String mediaType,  int? width,  int? height,  int? durationMs,  String? posterUrl,  int? trimStartMs,  int? trimEndMs,  String? soundId,  double? soundVolume,  String? soundAudioUrl,  Map<String, dynamic>? editMeta,  String? altText,  List<CaptionSegment> captions,  String? textContent,  Map<String, dynamic>? textStyle)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PostMedia() when $default != null:
return $default(_that.url,_that.mediaType,_that.width,_that.height,_that.durationMs,_that.posterUrl,_that.trimStartMs,_that.trimEndMs,_that.soundId,_that.soundVolume,_that.soundAudioUrl,_that.editMeta,_that.altText,_that.captions,_that.textContent,_that.textStyle);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String url,  String mediaType,  int? width,  int? height,  int? durationMs,  String? posterUrl,  int? trimStartMs,  int? trimEndMs,  String? soundId,  double? soundVolume,  String? soundAudioUrl,  Map<String, dynamic>? editMeta,  String? altText,  List<CaptionSegment> captions,  String? textContent,  Map<String, dynamic>? textStyle)  $default,) {final _that = this;
switch (_that) {
case _PostMedia():
return $default(_that.url,_that.mediaType,_that.width,_that.height,_that.durationMs,_that.posterUrl,_that.trimStartMs,_that.trimEndMs,_that.soundId,_that.soundVolume,_that.soundAudioUrl,_that.editMeta,_that.altText,_that.captions,_that.textContent,_that.textStyle);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String url,  String mediaType,  int? width,  int? height,  int? durationMs,  String? posterUrl,  int? trimStartMs,  int? trimEndMs,  String? soundId,  double? soundVolume,  String? soundAudioUrl,  Map<String, dynamic>? editMeta,  String? altText,  List<CaptionSegment> captions,  String? textContent,  Map<String, dynamic>? textStyle)?  $default,) {final _that = this;
switch (_that) {
case _PostMedia() when $default != null:
return $default(_that.url,_that.mediaType,_that.width,_that.height,_that.durationMs,_that.posterUrl,_that.trimStartMs,_that.trimEndMs,_that.soundId,_that.soundVolume,_that.soundAudioUrl,_that.editMeta,_that.altText,_that.captions,_that.textContent,_that.textStyle);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PostMedia implements PostMedia {
  const _PostMedia({required this.url, this.mediaType = 'image', this.width, this.height, this.durationMs, this.posterUrl, this.trimStartMs, this.trimEndMs, this.soundId, this.soundVolume, this.soundAudioUrl, final  Map<String, dynamic>? editMeta, this.altText, final  List<CaptionSegment> captions = const <CaptionSegment>[], this.textContent, final  Map<String, dynamic>? textStyle}): _editMeta = editMeta,_captions = captions,_textStyle = textStyle;
  factory _PostMedia.fromJson(Map<String, dynamic> json) => _$PostMediaFromJson(json);

@override final  String url;
@override@JsonKey() final  String mediaType;
@override final  int? width;
@override final  int? height;
@override final  int? durationMs;
@override final  String? posterUrl;
@override final  int? trimStartMs;
@override final  int? trimEndMs;
@override final  String? soundId;
@override final  double? soundVolume;
@override final  String? soundAudioUrl;
 final  Map<String, dynamic>? _editMeta;
@override Map<String, dynamic>? get editMeta {
  final value = _editMeta;
  if (value == null) return null;
  if (_editMeta is EqualUnmodifiableMapView) return _editMeta;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  String? altText;
 final  List<CaptionSegment> _captions;
@override@JsonKey() List<CaptionSegment> get captions {
  if (_captions is EqualUnmodifiableListView) return _captions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_captions);
}

@override final  String? textContent;
 final  Map<String, dynamic>? _textStyle;
@override Map<String, dynamic>? get textStyle {
  final value = _textStyle;
  if (value == null) return null;
  if (_textStyle is EqualUnmodifiableMapView) return _textStyle;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of PostMedia
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostMediaCopyWith<_PostMedia> get copyWith => __$PostMediaCopyWithImpl<_PostMedia>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostMediaToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PostMedia&&(identical(other.url, url) || other.url == url)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.width, width) || other.width == width)&&(identical(other.height, height) || other.height == height)&&(identical(other.durationMs, durationMs) || other.durationMs == durationMs)&&(identical(other.posterUrl, posterUrl) || other.posterUrl == posterUrl)&&(identical(other.trimStartMs, trimStartMs) || other.trimStartMs == trimStartMs)&&(identical(other.trimEndMs, trimEndMs) || other.trimEndMs == trimEndMs)&&(identical(other.soundId, soundId) || other.soundId == soundId)&&(identical(other.soundVolume, soundVolume) || other.soundVolume == soundVolume)&&(identical(other.soundAudioUrl, soundAudioUrl) || other.soundAudioUrl == soundAudioUrl)&&const DeepCollectionEquality().equals(other._editMeta, _editMeta)&&(identical(other.altText, altText) || other.altText == altText)&&const DeepCollectionEquality().equals(other._captions, _captions)&&(identical(other.textContent, textContent) || other.textContent == textContent)&&const DeepCollectionEquality().equals(other._textStyle, _textStyle));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,url,mediaType,width,height,durationMs,posterUrl,trimStartMs,trimEndMs,soundId,soundVolume,soundAudioUrl,const DeepCollectionEquality().hash(_editMeta),altText,const DeepCollectionEquality().hash(_captions),textContent,const DeepCollectionEquality().hash(_textStyle));

@override
String toString() {
  return 'PostMedia(url: $url, mediaType: $mediaType, width: $width, height: $height, durationMs: $durationMs, posterUrl: $posterUrl, trimStartMs: $trimStartMs, trimEndMs: $trimEndMs, soundId: $soundId, soundVolume: $soundVolume, soundAudioUrl: $soundAudioUrl, editMeta: $editMeta, altText: $altText, captions: $captions, textContent: $textContent, textStyle: $textStyle)';
}


}

/// @nodoc
abstract mixin class _$PostMediaCopyWith<$Res> implements $PostMediaCopyWith<$Res> {
  factory _$PostMediaCopyWith(_PostMedia value, $Res Function(_PostMedia) _then) = __$PostMediaCopyWithImpl;
@override @useResult
$Res call({
 String url, String mediaType, int? width, int? height, int? durationMs, String? posterUrl, int? trimStartMs, int? trimEndMs, String? soundId, double? soundVolume, String? soundAudioUrl, Map<String, dynamic>? editMeta, String? altText, List<CaptionSegment> captions, String? textContent, Map<String, dynamic>? textStyle
});




}
/// @nodoc
class __$PostMediaCopyWithImpl<$Res>
    implements _$PostMediaCopyWith<$Res> {
  __$PostMediaCopyWithImpl(this._self, this._then);

  final _PostMedia _self;
  final $Res Function(_PostMedia) _then;

/// Create a copy of PostMedia
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? url = null,Object? mediaType = null,Object? width = freezed,Object? height = freezed,Object? durationMs = freezed,Object? posterUrl = freezed,Object? trimStartMs = freezed,Object? trimEndMs = freezed,Object? soundId = freezed,Object? soundVolume = freezed,Object? soundAudioUrl = freezed,Object? editMeta = freezed,Object? altText = freezed,Object? captions = null,Object? textContent = freezed,Object? textStyle = freezed,}) {
  return _then(_PostMedia(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,width: freezed == width ? _self.width : width // ignore: cast_nullable_to_non_nullable
as int?,height: freezed == height ? _self.height : height // ignore: cast_nullable_to_non_nullable
as int?,durationMs: freezed == durationMs ? _self.durationMs : durationMs // ignore: cast_nullable_to_non_nullable
as int?,posterUrl: freezed == posterUrl ? _self.posterUrl : posterUrl // ignore: cast_nullable_to_non_nullable
as String?,trimStartMs: freezed == trimStartMs ? _self.trimStartMs : trimStartMs // ignore: cast_nullable_to_non_nullable
as int?,trimEndMs: freezed == trimEndMs ? _self.trimEndMs : trimEndMs // ignore: cast_nullable_to_non_nullable
as int?,soundId: freezed == soundId ? _self.soundId : soundId // ignore: cast_nullable_to_non_nullable
as String?,soundVolume: freezed == soundVolume ? _self.soundVolume : soundVolume // ignore: cast_nullable_to_non_nullable
as double?,soundAudioUrl: freezed == soundAudioUrl ? _self.soundAudioUrl : soundAudioUrl // ignore: cast_nullable_to_non_nullable
as String?,editMeta: freezed == editMeta ? _self._editMeta : editMeta // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,altText: freezed == altText ? _self.altText : altText // ignore: cast_nullable_to_non_nullable
as String?,captions: null == captions ? _self._captions : captions // ignore: cast_nullable_to_non_nullable
as List<CaptionSegment>,textContent: freezed == textContent ? _self.textContent : textContent // ignore: cast_nullable_to_non_nullable
as String?,textStyle: freezed == textStyle ? _self._textStyle : textStyle // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}


}


/// @nodoc
mixin _$GymContextData {

 String get id; String get name; String get handle;@JsonKey(name: 'is_verified') bool get isVerified; String get tier;
/// Create a copy of GymContextData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GymContextDataCopyWith<GymContextData> get copyWith => _$GymContextDataCopyWithImpl<GymContextData>(this as GymContextData, _$identity);

  /// Serializes this GymContextData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GymContextData&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.handle, handle) || other.handle == handle)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.tier, tier) || other.tier == tier));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,handle,isVerified,tier);

@override
String toString() {
  return 'GymContextData(id: $id, name: $name, handle: $handle, isVerified: $isVerified, tier: $tier)';
}


}

/// @nodoc
abstract mixin class $GymContextDataCopyWith<$Res>  {
  factory $GymContextDataCopyWith(GymContextData value, $Res Function(GymContextData) _then) = _$GymContextDataCopyWithImpl;
@useResult
$Res call({
 String id, String name, String handle,@JsonKey(name: 'is_verified') bool isVerified, String tier
});




}
/// @nodoc
class _$GymContextDataCopyWithImpl<$Res>
    implements $GymContextDataCopyWith<$Res> {
  _$GymContextDataCopyWithImpl(this._self, this._then);

  final GymContextData _self;
  final $Res Function(GymContextData) _then;

/// Create a copy of GymContextData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? handle = null,Object? isVerified = null,Object? tier = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,handle: null == handle ? _self.handle : handle // ignore: cast_nullable_to_non_nullable
as String,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [GymContextData].
extension GymContextDataPatterns on GymContextData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GymContextData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GymContextData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GymContextData value)  $default,){
final _that = this;
switch (_that) {
case _GymContextData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GymContextData value)?  $default,){
final _that = this;
switch (_that) {
case _GymContextData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String handle, @JsonKey(name: 'is_verified')  bool isVerified,  String tier)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GymContextData() when $default != null:
return $default(_that.id,_that.name,_that.handle,_that.isVerified,_that.tier);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String handle, @JsonKey(name: 'is_verified')  bool isVerified,  String tier)  $default,) {final _that = this;
switch (_that) {
case _GymContextData():
return $default(_that.id,_that.name,_that.handle,_that.isVerified,_that.tier);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String handle, @JsonKey(name: 'is_verified')  bool isVerified,  String tier)?  $default,) {final _that = this;
switch (_that) {
case _GymContextData() when $default != null:
return $default(_that.id,_that.name,_that.handle,_that.isVerified,_that.tier);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _GymContextData implements GymContextData {
  const _GymContextData({required this.id, this.name = '', this.handle = '', @JsonKey(name: 'is_verified') this.isVerified = false, this.tier = 'regular'});
  factory _GymContextData.fromJson(Map<String, dynamic> json) => _$GymContextDataFromJson(json);

@override final  String id;
@override@JsonKey() final  String name;
@override@JsonKey() final  String handle;
@override@JsonKey(name: 'is_verified') final  bool isVerified;
@override@JsonKey() final  String tier;

/// Create a copy of GymContextData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GymContextDataCopyWith<_GymContextData> get copyWith => __$GymContextDataCopyWithImpl<_GymContextData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$GymContextDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GymContextData&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.handle, handle) || other.handle == handle)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.tier, tier) || other.tier == tier));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,handle,isVerified,tier);

@override
String toString() {
  return 'GymContextData(id: $id, name: $name, handle: $handle, isVerified: $isVerified, tier: $tier)';
}


}

/// @nodoc
abstract mixin class _$GymContextDataCopyWith<$Res> implements $GymContextDataCopyWith<$Res> {
  factory _$GymContextDataCopyWith(_GymContextData value, $Res Function(_GymContextData) _then) = __$GymContextDataCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String handle,@JsonKey(name: 'is_verified') bool isVerified, String tier
});




}
/// @nodoc
class __$GymContextDataCopyWithImpl<$Res>
    implements _$GymContextDataCopyWith<$Res> {
  __$GymContextDataCopyWithImpl(this._self, this._then);

  final _GymContextData _self;
  final $Res Function(_GymContextData) _then;

/// Create a copy of GymContextData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? handle = null,Object? isVerified = null,Object? tier = null,}) {
  return _then(_GymContextData(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,handle: null == handle ? _self.handle : handle // ignore: cast_nullable_to_non_nullable
as String,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$AuthorData {

@JsonKey(name: 'user_id') String? get userId; String get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;@JsonKey(name: 'verification_status') String get verificationStatus;@JsonKey(name: 'is_verified') bool get isVerified;@JsonKey(name: 'tier') String get tier;@JsonKey(name: 'followed_by_viewer') bool get followedByViewer;@JsonKey(name: 'is_gym') bool get isGym;@JsonKey(name: 'gym_context') GymContextData? get gymContext;
/// Create a copy of AuthorData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<AuthorData> get copyWith => _$AuthorDataCopyWithImpl<AuthorData>(this as AuthorData, _$identity);

  /// Serializes this AuthorData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AuthorData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.followedByViewer, followedByViewer) || other.followedByViewer == followedByViewer)&&(identical(other.isGym, isGym) || other.isGym == isGym)&&(identical(other.gymContext, gymContext) || other.gymContext == gymContext));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus,isVerified,tier,followedByViewer,isGym,gymContext);

@override
String toString() {
  return 'AuthorData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus, isVerified: $isVerified, tier: $tier, followedByViewer: $followedByViewer, isGym: $isGym, gymContext: $gymContext)';
}


}

/// @nodoc
abstract mixin class $AuthorDataCopyWith<$Res>  {
  factory $AuthorDataCopyWith(AuthorData value, $Res Function(AuthorData) _then) = _$AuthorDataCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String? userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus,@JsonKey(name: 'is_verified') bool isVerified,@JsonKey(name: 'tier') String tier,@JsonKey(name: 'followed_by_viewer') bool followedByViewer,@JsonKey(name: 'is_gym') bool isGym,@JsonKey(name: 'gym_context') GymContextData? gymContext
});


$GymContextDataCopyWith<$Res>? get gymContext;

}
/// @nodoc
class _$AuthorDataCopyWithImpl<$Res>
    implements $AuthorDataCopyWith<$Res> {
  _$AuthorDataCopyWithImpl(this._self, this._then);

  final AuthorData _self;
  final $Res Function(AuthorData) _then;

/// Create a copy of AuthorData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = freezed,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,Object? isVerified = null,Object? tier = null,Object? followedByViewer = null,Object? isGym = null,Object? gymContext = freezed,}) {
  return _then(_self.copyWith(
userId: freezed == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String?,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,followedByViewer: null == followedByViewer ? _self.followedByViewer : followedByViewer // ignore: cast_nullable_to_non_nullable
as bool,isGym: null == isGym ? _self.isGym : isGym // ignore: cast_nullable_to_non_nullable
as bool,gymContext: freezed == gymContext ? _self.gymContext : gymContext // ignore: cast_nullable_to_non_nullable
as GymContextData?,
  ));
}
/// Create a copy of AuthorData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GymContextDataCopyWith<$Res>? get gymContext {
    if (_self.gymContext == null) {
    return null;
  }

  return $GymContextDataCopyWith<$Res>(_self.gymContext!, (value) {
    return _then(_self.copyWith(gymContext: value));
  });
}
}


/// Adds pattern-matching-related methods to [AuthorData].
extension AuthorDataPatterns on AuthorData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AuthorData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AuthorData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AuthorData value)  $default,){
final _that = this;
switch (_that) {
case _AuthorData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AuthorData value)?  $default,){
final _that = this;
switch (_that) {
case _AuthorData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String? userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus, @JsonKey(name: 'is_verified')  bool isVerified, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'followed_by_viewer')  bool followedByViewer, @JsonKey(name: 'is_gym')  bool isGym, @JsonKey(name: 'gym_context')  GymContextData? gymContext)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AuthorData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.isVerified,_that.tier,_that.followedByViewer,_that.isGym,_that.gymContext);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String? userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus, @JsonKey(name: 'is_verified')  bool isVerified, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'followed_by_viewer')  bool followedByViewer, @JsonKey(name: 'is_gym')  bool isGym, @JsonKey(name: 'gym_context')  GymContextData? gymContext)  $default,) {final _that = this;
switch (_that) {
case _AuthorData():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.isVerified,_that.tier,_that.followedByViewer,_that.isGym,_that.gymContext);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String? userId,  String username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'verification_status')  String verificationStatus, @JsonKey(name: 'is_verified')  bool isVerified, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'followed_by_viewer')  bool followedByViewer, @JsonKey(name: 'is_gym')  bool isGym, @JsonKey(name: 'gym_context')  GymContextData? gymContext)?  $default,) {final _that = this;
switch (_that) {
case _AuthorData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.verificationStatus,_that.isVerified,_that.tier,_that.followedByViewer,_that.isGym,_that.gymContext);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AuthorData implements AuthorData {
  const _AuthorData({@JsonKey(name: 'user_id') this.userId, this.username = '', @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = '', @JsonKey(name: 'verification_status') this.verificationStatus = 'none', @JsonKey(name: 'is_verified') this.isVerified = false, @JsonKey(name: 'tier') this.tier = 'regular', @JsonKey(name: 'followed_by_viewer') this.followedByViewer = false, @JsonKey(name: 'is_gym') this.isGym = false, @JsonKey(name: 'gym_context') this.gymContext});
  factory _AuthorData.fromJson(Map<String, dynamic> json) => _$AuthorDataFromJson(json);

@override@JsonKey(name: 'user_id') final  String? userId;
@override@JsonKey() final  String username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey(name: 'verification_status') final  String verificationStatus;
@override@JsonKey(name: 'is_verified') final  bool isVerified;
@override@JsonKey(name: 'tier') final  String tier;
@override@JsonKey(name: 'followed_by_viewer') final  bool followedByViewer;
@override@JsonKey(name: 'is_gym') final  bool isGym;
@override@JsonKey(name: 'gym_context') final  GymContextData? gymContext;

/// Create a copy of AuthorData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AuthorDataCopyWith<_AuthorData> get copyWith => __$AuthorDataCopyWithImpl<_AuthorData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AuthorDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _AuthorData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.followedByViewer, followedByViewer) || other.followedByViewer == followedByViewer)&&(identical(other.isGym, isGym) || other.isGym == isGym)&&(identical(other.gymContext, gymContext) || other.gymContext == gymContext));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,verificationStatus,isVerified,tier,followedByViewer,isGym,gymContext);

@override
String toString() {
  return 'AuthorData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, verificationStatus: $verificationStatus, isVerified: $isVerified, tier: $tier, followedByViewer: $followedByViewer, isGym: $isGym, gymContext: $gymContext)';
}


}

/// @nodoc
abstract mixin class _$AuthorDataCopyWith<$Res> implements $AuthorDataCopyWith<$Res> {
  factory _$AuthorDataCopyWith(_AuthorData value, $Res Function(_AuthorData) _then) = __$AuthorDataCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String? userId, String username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'verification_status') String verificationStatus,@JsonKey(name: 'is_verified') bool isVerified,@JsonKey(name: 'tier') String tier,@JsonKey(name: 'followed_by_viewer') bool followedByViewer,@JsonKey(name: 'is_gym') bool isGym,@JsonKey(name: 'gym_context') GymContextData? gymContext
});


@override $GymContextDataCopyWith<$Res>? get gymContext;

}
/// @nodoc
class __$AuthorDataCopyWithImpl<$Res>
    implements _$AuthorDataCopyWith<$Res> {
  __$AuthorDataCopyWithImpl(this._self, this._then);

  final _AuthorData _self;
  final $Res Function(_AuthorData) _then;

/// Create a copy of AuthorData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = freezed,Object? username = null,Object? displayName = null,Object? avatarUrl = null,Object? verificationStatus = null,Object? isVerified = null,Object? tier = null,Object? followedByViewer = null,Object? isGym = null,Object? gymContext = freezed,}) {
  return _then(_AuthorData(
userId: freezed == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String?,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,verificationStatus: null == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,followedByViewer: null == followedByViewer ? _self.followedByViewer : followedByViewer // ignore: cast_nullable_to_non_nullable
as bool,isGym: null == isGym ? _self.isGym : isGym // ignore: cast_nullable_to_non_nullable
as bool,gymContext: freezed == gymContext ? _self.gymContext : gymContext // ignore: cast_nullable_to_non_nullable
as GymContextData?,
  ));
}

/// Create a copy of AuthorData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GymContextDataCopyWith<$Res>? get gymContext {
    if (_self.gymContext == null) {
    return null;
  }

  return $GymContextDataCopyWith<$Res>(_self.gymContext!, (value) {
    return _then(_self.copyWith(gymContext: value));
  });
}
}


/// @nodoc
mixin _$PollOption {

 String get id; String get text; int get order;@JsonKey(name: 'vote_count') int get voteCount;@JsonKey(name: 'user_voted') bool get userVoted;
/// Create a copy of PollOption
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PollOptionCopyWith<PollOption> get copyWith => _$PollOptionCopyWithImpl<PollOption>(this as PollOption, _$identity);

  /// Serializes this PollOption to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PollOption&&(identical(other.id, id) || other.id == id)&&(identical(other.text, text) || other.text == text)&&(identical(other.order, order) || other.order == order)&&(identical(other.voteCount, voteCount) || other.voteCount == voteCount)&&(identical(other.userVoted, userVoted) || other.userVoted == userVoted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,text,order,voteCount,userVoted);

@override
String toString() {
  return 'PollOption(id: $id, text: $text, order: $order, voteCount: $voteCount, userVoted: $userVoted)';
}


}

/// @nodoc
abstract mixin class $PollOptionCopyWith<$Res>  {
  factory $PollOptionCopyWith(PollOption value, $Res Function(PollOption) _then) = _$PollOptionCopyWithImpl;
@useResult
$Res call({
 String id, String text, int order,@JsonKey(name: 'vote_count') int voteCount,@JsonKey(name: 'user_voted') bool userVoted
});




}
/// @nodoc
class _$PollOptionCopyWithImpl<$Res>
    implements $PollOptionCopyWith<$Res> {
  _$PollOptionCopyWithImpl(this._self, this._then);

  final PollOption _self;
  final $Res Function(PollOption) _then;

/// Create a copy of PollOption
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? text = null,Object? order = null,Object? voteCount = null,Object? userVoted = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,order: null == order ? _self.order : order // ignore: cast_nullable_to_non_nullable
as int,voteCount: null == voteCount ? _self.voteCount : voteCount // ignore: cast_nullable_to_non_nullable
as int,userVoted: null == userVoted ? _self.userVoted : userVoted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [PollOption].
extension PollOptionPatterns on PollOption {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PollOption value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PollOption() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PollOption value)  $default,){
final _that = this;
switch (_that) {
case _PollOption():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PollOption value)?  $default,){
final _that = this;
switch (_that) {
case _PollOption() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String text,  int order, @JsonKey(name: 'vote_count')  int voteCount, @JsonKey(name: 'user_voted')  bool userVoted)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PollOption() when $default != null:
return $default(_that.id,_that.text,_that.order,_that.voteCount,_that.userVoted);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String text,  int order, @JsonKey(name: 'vote_count')  int voteCount, @JsonKey(name: 'user_voted')  bool userVoted)  $default,) {final _that = this;
switch (_that) {
case _PollOption():
return $default(_that.id,_that.text,_that.order,_that.voteCount,_that.userVoted);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String text,  int order, @JsonKey(name: 'vote_count')  int voteCount, @JsonKey(name: 'user_voted')  bool userVoted)?  $default,) {final _that = this;
switch (_that) {
case _PollOption() when $default != null:
return $default(_that.id,_that.text,_that.order,_that.voteCount,_that.userVoted);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PollOption implements PollOption {
  const _PollOption({required this.id, required this.text, this.order = 0, @JsonKey(name: 'vote_count') this.voteCount = 0, @JsonKey(name: 'user_voted') this.userVoted = false});
  factory _PollOption.fromJson(Map<String, dynamic> json) => _$PollOptionFromJson(json);

@override final  String id;
@override final  String text;
@override@JsonKey() final  int order;
@override@JsonKey(name: 'vote_count') final  int voteCount;
@override@JsonKey(name: 'user_voted') final  bool userVoted;

/// Create a copy of PollOption
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PollOptionCopyWith<_PollOption> get copyWith => __$PollOptionCopyWithImpl<_PollOption>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PollOptionToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PollOption&&(identical(other.id, id) || other.id == id)&&(identical(other.text, text) || other.text == text)&&(identical(other.order, order) || other.order == order)&&(identical(other.voteCount, voteCount) || other.voteCount == voteCount)&&(identical(other.userVoted, userVoted) || other.userVoted == userVoted));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,text,order,voteCount,userVoted);

@override
String toString() {
  return 'PollOption(id: $id, text: $text, order: $order, voteCount: $voteCount, userVoted: $userVoted)';
}


}

/// @nodoc
abstract mixin class _$PollOptionCopyWith<$Res> implements $PollOptionCopyWith<$Res> {
  factory _$PollOptionCopyWith(_PollOption value, $Res Function(_PollOption) _then) = __$PollOptionCopyWithImpl;
@override @useResult
$Res call({
 String id, String text, int order,@JsonKey(name: 'vote_count') int voteCount,@JsonKey(name: 'user_voted') bool userVoted
});




}
/// @nodoc
class __$PollOptionCopyWithImpl<$Res>
    implements _$PollOptionCopyWith<$Res> {
  __$PollOptionCopyWithImpl(this._self, this._then);

  final _PollOption _self;
  final $Res Function(_PollOption) _then;

/// Create a copy of PollOption
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? text = null,Object? order = null,Object? voteCount = null,Object? userVoted = null,}) {
  return _then(_PollOption(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,text: null == text ? _self.text : text // ignore: cast_nullable_to_non_nullable
as String,order: null == order ? _self.order : order // ignore: cast_nullable_to_non_nullable
as int,voteCount: null == voteCount ? _self.voteCount : voteCount // ignore: cast_nullable_to_non_nullable
as int,userVoted: null == userVoted ? _self.userVoted : userVoted // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$Poll {

 String get id; String get question;@JsonKey(name: 'closes_at') String? get closesAt;@JsonKey(name: 'allow_multiple') bool get allowMultiple;@JsonKey(name: 'min_selections') int get minSelections;@JsonKey(name: 'max_selections') int get maxSelections;@JsonKey(name: 'total_votes') int get totalVotes;@JsonKey(name: 'is_closed') bool get isClosed; List<PollOption> get options;@JsonKey(name: 'user_voted_option_ids') List<String> get userVotedOptionIds;
/// Create a copy of Poll
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PollCopyWith<Poll> get copyWith => _$PollCopyWithImpl<Poll>(this as Poll, _$identity);

  /// Serializes this Poll to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Poll&&(identical(other.id, id) || other.id == id)&&(identical(other.question, question) || other.question == question)&&(identical(other.closesAt, closesAt) || other.closesAt == closesAt)&&(identical(other.allowMultiple, allowMultiple) || other.allowMultiple == allowMultiple)&&(identical(other.minSelections, minSelections) || other.minSelections == minSelections)&&(identical(other.maxSelections, maxSelections) || other.maxSelections == maxSelections)&&(identical(other.totalVotes, totalVotes) || other.totalVotes == totalVotes)&&(identical(other.isClosed, isClosed) || other.isClosed == isClosed)&&const DeepCollectionEquality().equals(other.options, options)&&const DeepCollectionEquality().equals(other.userVotedOptionIds, userVotedOptionIds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,question,closesAt,allowMultiple,minSelections,maxSelections,totalVotes,isClosed,const DeepCollectionEquality().hash(options),const DeepCollectionEquality().hash(userVotedOptionIds));

@override
String toString() {
  return 'Poll(id: $id, question: $question, closesAt: $closesAt, allowMultiple: $allowMultiple, minSelections: $minSelections, maxSelections: $maxSelections, totalVotes: $totalVotes, isClosed: $isClosed, options: $options, userVotedOptionIds: $userVotedOptionIds)';
}


}

/// @nodoc
abstract mixin class $PollCopyWith<$Res>  {
  factory $PollCopyWith(Poll value, $Res Function(Poll) _then) = _$PollCopyWithImpl;
@useResult
$Res call({
 String id, String question,@JsonKey(name: 'closes_at') String? closesAt,@JsonKey(name: 'allow_multiple') bool allowMultiple,@JsonKey(name: 'min_selections') int minSelections,@JsonKey(name: 'max_selections') int maxSelections,@JsonKey(name: 'total_votes') int totalVotes,@JsonKey(name: 'is_closed') bool isClosed, List<PollOption> options,@JsonKey(name: 'user_voted_option_ids') List<String> userVotedOptionIds
});




}
/// @nodoc
class _$PollCopyWithImpl<$Res>
    implements $PollCopyWith<$Res> {
  _$PollCopyWithImpl(this._self, this._then);

  final Poll _self;
  final $Res Function(Poll) _then;

/// Create a copy of Poll
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? question = null,Object? closesAt = freezed,Object? allowMultiple = null,Object? minSelections = null,Object? maxSelections = null,Object? totalVotes = null,Object? isClosed = null,Object? options = null,Object? userVotedOptionIds = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,question: null == question ? _self.question : question // ignore: cast_nullable_to_non_nullable
as String,closesAt: freezed == closesAt ? _self.closesAt : closesAt // ignore: cast_nullable_to_non_nullable
as String?,allowMultiple: null == allowMultiple ? _self.allowMultiple : allowMultiple // ignore: cast_nullable_to_non_nullable
as bool,minSelections: null == minSelections ? _self.minSelections : minSelections // ignore: cast_nullable_to_non_nullable
as int,maxSelections: null == maxSelections ? _self.maxSelections : maxSelections // ignore: cast_nullable_to_non_nullable
as int,totalVotes: null == totalVotes ? _self.totalVotes : totalVotes // ignore: cast_nullable_to_non_nullable
as int,isClosed: null == isClosed ? _self.isClosed : isClosed // ignore: cast_nullable_to_non_nullable
as bool,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as List<PollOption>,userVotedOptionIds: null == userVotedOptionIds ? _self.userVotedOptionIds : userVotedOptionIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [Poll].
extension PollPatterns on Poll {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Poll value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Poll() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Poll value)  $default,){
final _that = this;
switch (_that) {
case _Poll():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Poll value)?  $default,){
final _that = this;
switch (_that) {
case _Poll() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String question, @JsonKey(name: 'closes_at')  String? closesAt, @JsonKey(name: 'allow_multiple')  bool allowMultiple, @JsonKey(name: 'min_selections')  int minSelections, @JsonKey(name: 'max_selections')  int maxSelections, @JsonKey(name: 'total_votes')  int totalVotes, @JsonKey(name: 'is_closed')  bool isClosed,  List<PollOption> options, @JsonKey(name: 'user_voted_option_ids')  List<String> userVotedOptionIds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Poll() when $default != null:
return $default(_that.id,_that.question,_that.closesAt,_that.allowMultiple,_that.minSelections,_that.maxSelections,_that.totalVotes,_that.isClosed,_that.options,_that.userVotedOptionIds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String question, @JsonKey(name: 'closes_at')  String? closesAt, @JsonKey(name: 'allow_multiple')  bool allowMultiple, @JsonKey(name: 'min_selections')  int minSelections, @JsonKey(name: 'max_selections')  int maxSelections, @JsonKey(name: 'total_votes')  int totalVotes, @JsonKey(name: 'is_closed')  bool isClosed,  List<PollOption> options, @JsonKey(name: 'user_voted_option_ids')  List<String> userVotedOptionIds)  $default,) {final _that = this;
switch (_that) {
case _Poll():
return $default(_that.id,_that.question,_that.closesAt,_that.allowMultiple,_that.minSelections,_that.maxSelections,_that.totalVotes,_that.isClosed,_that.options,_that.userVotedOptionIds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String question, @JsonKey(name: 'closes_at')  String? closesAt, @JsonKey(name: 'allow_multiple')  bool allowMultiple, @JsonKey(name: 'min_selections')  int minSelections, @JsonKey(name: 'max_selections')  int maxSelections, @JsonKey(name: 'total_votes')  int totalVotes, @JsonKey(name: 'is_closed')  bool isClosed,  List<PollOption> options, @JsonKey(name: 'user_voted_option_ids')  List<String> userVotedOptionIds)?  $default,) {final _that = this;
switch (_that) {
case _Poll() when $default != null:
return $default(_that.id,_that.question,_that.closesAt,_that.allowMultiple,_that.minSelections,_that.maxSelections,_that.totalVotes,_that.isClosed,_that.options,_that.userVotedOptionIds);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Poll implements Poll {
  const _Poll({required this.id, required this.question, @JsonKey(name: 'closes_at') this.closesAt, @JsonKey(name: 'allow_multiple') this.allowMultiple = false, @JsonKey(name: 'min_selections') this.minSelections = 1, @JsonKey(name: 'max_selections') this.maxSelections = 1, @JsonKey(name: 'total_votes') this.totalVotes = 0, @JsonKey(name: 'is_closed') this.isClosed = false, required final  List<PollOption> options, @JsonKey(name: 'user_voted_option_ids') final  List<String> userVotedOptionIds = const <String>[]}): _options = options,_userVotedOptionIds = userVotedOptionIds;
  factory _Poll.fromJson(Map<String, dynamic> json) => _$PollFromJson(json);

@override final  String id;
@override final  String question;
@override@JsonKey(name: 'closes_at') final  String? closesAt;
@override@JsonKey(name: 'allow_multiple') final  bool allowMultiple;
@override@JsonKey(name: 'min_selections') final  int minSelections;
@override@JsonKey(name: 'max_selections') final  int maxSelections;
@override@JsonKey(name: 'total_votes') final  int totalVotes;
@override@JsonKey(name: 'is_closed') final  bool isClosed;
 final  List<PollOption> _options;
@override List<PollOption> get options {
  if (_options is EqualUnmodifiableListView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_options);
}

 final  List<String> _userVotedOptionIds;
@override@JsonKey(name: 'user_voted_option_ids') List<String> get userVotedOptionIds {
  if (_userVotedOptionIds is EqualUnmodifiableListView) return _userVotedOptionIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_userVotedOptionIds);
}


/// Create a copy of Poll
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PollCopyWith<_Poll> get copyWith => __$PollCopyWithImpl<_Poll>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PollToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Poll&&(identical(other.id, id) || other.id == id)&&(identical(other.question, question) || other.question == question)&&(identical(other.closesAt, closesAt) || other.closesAt == closesAt)&&(identical(other.allowMultiple, allowMultiple) || other.allowMultiple == allowMultiple)&&(identical(other.minSelections, minSelections) || other.minSelections == minSelections)&&(identical(other.maxSelections, maxSelections) || other.maxSelections == maxSelections)&&(identical(other.totalVotes, totalVotes) || other.totalVotes == totalVotes)&&(identical(other.isClosed, isClosed) || other.isClosed == isClosed)&&const DeepCollectionEquality().equals(other._options, _options)&&const DeepCollectionEquality().equals(other._userVotedOptionIds, _userVotedOptionIds));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,question,closesAt,allowMultiple,minSelections,maxSelections,totalVotes,isClosed,const DeepCollectionEquality().hash(_options),const DeepCollectionEquality().hash(_userVotedOptionIds));

@override
String toString() {
  return 'Poll(id: $id, question: $question, closesAt: $closesAt, allowMultiple: $allowMultiple, minSelections: $minSelections, maxSelections: $maxSelections, totalVotes: $totalVotes, isClosed: $isClosed, options: $options, userVotedOptionIds: $userVotedOptionIds)';
}


}

/// @nodoc
abstract mixin class _$PollCopyWith<$Res> implements $PollCopyWith<$Res> {
  factory _$PollCopyWith(_Poll value, $Res Function(_Poll) _then) = __$PollCopyWithImpl;
@override @useResult
$Res call({
 String id, String question,@JsonKey(name: 'closes_at') String? closesAt,@JsonKey(name: 'allow_multiple') bool allowMultiple,@JsonKey(name: 'min_selections') int minSelections,@JsonKey(name: 'max_selections') int maxSelections,@JsonKey(name: 'total_votes') int totalVotes,@JsonKey(name: 'is_closed') bool isClosed, List<PollOption> options,@JsonKey(name: 'user_voted_option_ids') List<String> userVotedOptionIds
});




}
/// @nodoc
class __$PollCopyWithImpl<$Res>
    implements _$PollCopyWith<$Res> {
  __$PollCopyWithImpl(this._self, this._then);

  final _Poll _self;
  final $Res Function(_Poll) _then;

/// Create a copy of Poll
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? question = null,Object? closesAt = freezed,Object? allowMultiple = null,Object? minSelections = null,Object? maxSelections = null,Object? totalVotes = null,Object? isClosed = null,Object? options = null,Object? userVotedOptionIds = null,}) {
  return _then(_Poll(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,question: null == question ? _self.question : question // ignore: cast_nullable_to_non_nullable
as String,closesAt: freezed == closesAt ? _self.closesAt : closesAt // ignore: cast_nullable_to_non_nullable
as String?,allowMultiple: null == allowMultiple ? _self.allowMultiple : allowMultiple // ignore: cast_nullable_to_non_nullable
as bool,minSelections: null == minSelections ? _self.minSelections : minSelections // ignore: cast_nullable_to_non_nullable
as int,maxSelections: null == maxSelections ? _self.maxSelections : maxSelections // ignore: cast_nullable_to_non_nullable
as int,totalVotes: null == totalVotes ? _self.totalVotes : totalVotes // ignore: cast_nullable_to_non_nullable
as int,isClosed: null == isClosed ? _self.isClosed : isClosed // ignore: cast_nullable_to_non_nullable
as bool,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as List<PollOption>,userVotedOptionIds: null == userVotedOptionIds ? _self._userVotedOptionIds : userVotedOptionIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$ReposterData {

@JsonKey(name: 'user_id') String? get userId;@JsonKey(name: 'username') String? get username;@JsonKey(name: 'display_name') String get displayName;@JsonKey(name: 'avatar_url') String get avatarUrl;@JsonKey(name: 'followed_by_viewer') bool get followedByViewer;@JsonKey(name: 'is_gym') bool get isGym;@JsonKey(name: 'verification_status') String? get verificationStatus;@JsonKey(name: 'is_verified') bool get isVerified;@JsonKey(name: 'tier') String get tier;/// Gym this repost was acted through; the member above stays the
/// reposter ("Sam · via Karura Gym").
@JsonKey(name: 'gym_context') GymContextData? get gymContext;
/// Create a copy of ReposterData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReposterDataCopyWith<ReposterData> get copyWith => _$ReposterDataCopyWithImpl<ReposterData>(this as ReposterData, _$identity);

  /// Serializes this ReposterData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReposterData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.followedByViewer, followedByViewer) || other.followedByViewer == followedByViewer)&&(identical(other.isGym, isGym) || other.isGym == isGym)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.gymContext, gymContext) || other.gymContext == gymContext));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,followedByViewer,isGym,verificationStatus,isVerified,tier,gymContext);

@override
String toString() {
  return 'ReposterData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, followedByViewer: $followedByViewer, isGym: $isGym, verificationStatus: $verificationStatus, isVerified: $isVerified, tier: $tier, gymContext: $gymContext)';
}


}

/// @nodoc
abstract mixin class $ReposterDataCopyWith<$Res>  {
  factory $ReposterDataCopyWith(ReposterData value, $Res Function(ReposterData) _then) = _$ReposterDataCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'user_id') String? userId,@JsonKey(name: 'username') String? username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'followed_by_viewer') bool followedByViewer,@JsonKey(name: 'is_gym') bool isGym,@JsonKey(name: 'verification_status') String? verificationStatus,@JsonKey(name: 'is_verified') bool isVerified,@JsonKey(name: 'tier') String tier,@JsonKey(name: 'gym_context') GymContextData? gymContext
});


$GymContextDataCopyWith<$Res>? get gymContext;

}
/// @nodoc
class _$ReposterDataCopyWithImpl<$Res>
    implements $ReposterDataCopyWith<$Res> {
  _$ReposterDataCopyWithImpl(this._self, this._then);

  final ReposterData _self;
  final $Res Function(ReposterData) _then;

/// Create a copy of ReposterData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = freezed,Object? username = freezed,Object? displayName = null,Object? avatarUrl = null,Object? followedByViewer = null,Object? isGym = null,Object? verificationStatus = freezed,Object? isVerified = null,Object? tier = null,Object? gymContext = freezed,}) {
  return _then(_self.copyWith(
userId: freezed == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String?,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,followedByViewer: null == followedByViewer ? _self.followedByViewer : followedByViewer // ignore: cast_nullable_to_non_nullable
as bool,isGym: null == isGym ? _self.isGym : isGym // ignore: cast_nullable_to_non_nullable
as bool,verificationStatus: freezed == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String?,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,gymContext: freezed == gymContext ? _self.gymContext : gymContext // ignore: cast_nullable_to_non_nullable
as GymContextData?,
  ));
}
/// Create a copy of ReposterData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GymContextDataCopyWith<$Res>? get gymContext {
    if (_self.gymContext == null) {
    return null;
  }

  return $GymContextDataCopyWith<$Res>(_self.gymContext!, (value) {
    return _then(_self.copyWith(gymContext: value));
  });
}
}


/// Adds pattern-matching-related methods to [ReposterData].
extension ReposterDataPatterns on ReposterData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReposterData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReposterData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReposterData value)  $default,){
final _that = this;
switch (_that) {
case _ReposterData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReposterData value)?  $default,){
final _that = this;
switch (_that) {
case _ReposterData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String? userId, @JsonKey(name: 'username')  String? username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'followed_by_viewer')  bool followedByViewer, @JsonKey(name: 'is_gym')  bool isGym, @JsonKey(name: 'verification_status')  String? verificationStatus, @JsonKey(name: 'is_verified')  bool isVerified, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'gym_context')  GymContextData? gymContext)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReposterData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.followedByViewer,_that.isGym,_that.verificationStatus,_that.isVerified,_that.tier,_that.gymContext);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'user_id')  String? userId, @JsonKey(name: 'username')  String? username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'followed_by_viewer')  bool followedByViewer, @JsonKey(name: 'is_gym')  bool isGym, @JsonKey(name: 'verification_status')  String? verificationStatus, @JsonKey(name: 'is_verified')  bool isVerified, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'gym_context')  GymContextData? gymContext)  $default,) {final _that = this;
switch (_that) {
case _ReposterData():
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.followedByViewer,_that.isGym,_that.verificationStatus,_that.isVerified,_that.tier,_that.gymContext);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'user_id')  String? userId, @JsonKey(name: 'username')  String? username, @JsonKey(name: 'display_name')  String displayName, @JsonKey(name: 'avatar_url')  String avatarUrl, @JsonKey(name: 'followed_by_viewer')  bool followedByViewer, @JsonKey(name: 'is_gym')  bool isGym, @JsonKey(name: 'verification_status')  String? verificationStatus, @JsonKey(name: 'is_verified')  bool isVerified, @JsonKey(name: 'tier')  String tier, @JsonKey(name: 'gym_context')  GymContextData? gymContext)?  $default,) {final _that = this;
switch (_that) {
case _ReposterData() when $default != null:
return $default(_that.userId,_that.username,_that.displayName,_that.avatarUrl,_that.followedByViewer,_that.isGym,_that.verificationStatus,_that.isVerified,_that.tier,_that.gymContext);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReposterData implements ReposterData {
  const _ReposterData({@JsonKey(name: 'user_id') this.userId, @JsonKey(name: 'username') this.username, @JsonKey(name: 'display_name') this.displayName = '', @JsonKey(name: 'avatar_url') this.avatarUrl = '', @JsonKey(name: 'followed_by_viewer') this.followedByViewer = false, @JsonKey(name: 'is_gym') this.isGym = false, @JsonKey(name: 'verification_status') this.verificationStatus, @JsonKey(name: 'is_verified') this.isVerified = false, @JsonKey(name: 'tier') this.tier = 'regular', @JsonKey(name: 'gym_context') this.gymContext});
  factory _ReposterData.fromJson(Map<String, dynamic> json) => _$ReposterDataFromJson(json);

@override@JsonKey(name: 'user_id') final  String? userId;
@override@JsonKey(name: 'username') final  String? username;
@override@JsonKey(name: 'display_name') final  String displayName;
@override@JsonKey(name: 'avatar_url') final  String avatarUrl;
@override@JsonKey(name: 'followed_by_viewer') final  bool followedByViewer;
@override@JsonKey(name: 'is_gym') final  bool isGym;
@override@JsonKey(name: 'verification_status') final  String? verificationStatus;
@override@JsonKey(name: 'is_verified') final  bool isVerified;
@override@JsonKey(name: 'tier') final  String tier;
/// Gym this repost was acted through; the member above stays the
/// reposter ("Sam · via Karura Gym").
@override@JsonKey(name: 'gym_context') final  GymContextData? gymContext;

/// Create a copy of ReposterData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReposterDataCopyWith<_ReposterData> get copyWith => __$ReposterDataCopyWithImpl<_ReposterData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReposterDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReposterData&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.username, username) || other.username == username)&&(identical(other.displayName, displayName) || other.displayName == displayName)&&(identical(other.avatarUrl, avatarUrl) || other.avatarUrl == avatarUrl)&&(identical(other.followedByViewer, followedByViewer) || other.followedByViewer == followedByViewer)&&(identical(other.isGym, isGym) || other.isGym == isGym)&&(identical(other.verificationStatus, verificationStatus) || other.verificationStatus == verificationStatus)&&(identical(other.isVerified, isVerified) || other.isVerified == isVerified)&&(identical(other.tier, tier) || other.tier == tier)&&(identical(other.gymContext, gymContext) || other.gymContext == gymContext));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,userId,username,displayName,avatarUrl,followedByViewer,isGym,verificationStatus,isVerified,tier,gymContext);

@override
String toString() {
  return 'ReposterData(userId: $userId, username: $username, displayName: $displayName, avatarUrl: $avatarUrl, followedByViewer: $followedByViewer, isGym: $isGym, verificationStatus: $verificationStatus, isVerified: $isVerified, tier: $tier, gymContext: $gymContext)';
}


}

/// @nodoc
abstract mixin class _$ReposterDataCopyWith<$Res> implements $ReposterDataCopyWith<$Res> {
  factory _$ReposterDataCopyWith(_ReposterData value, $Res Function(_ReposterData) _then) = __$ReposterDataCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'user_id') String? userId,@JsonKey(name: 'username') String? username,@JsonKey(name: 'display_name') String displayName,@JsonKey(name: 'avatar_url') String avatarUrl,@JsonKey(name: 'followed_by_viewer') bool followedByViewer,@JsonKey(name: 'is_gym') bool isGym,@JsonKey(name: 'verification_status') String? verificationStatus,@JsonKey(name: 'is_verified') bool isVerified,@JsonKey(name: 'tier') String tier,@JsonKey(name: 'gym_context') GymContextData? gymContext
});


@override $GymContextDataCopyWith<$Res>? get gymContext;

}
/// @nodoc
class __$ReposterDataCopyWithImpl<$Res>
    implements _$ReposterDataCopyWith<$Res> {
  __$ReposterDataCopyWithImpl(this._self, this._then);

  final _ReposterData _self;
  final $Res Function(_ReposterData) _then;

/// Create a copy of ReposterData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = freezed,Object? username = freezed,Object? displayName = null,Object? avatarUrl = null,Object? followedByViewer = null,Object? isGym = null,Object? verificationStatus = freezed,Object? isVerified = null,Object? tier = null,Object? gymContext = freezed,}) {
  return _then(_ReposterData(
userId: freezed == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String?,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,displayName: null == displayName ? _self.displayName : displayName // ignore: cast_nullable_to_non_nullable
as String,avatarUrl: null == avatarUrl ? _self.avatarUrl : avatarUrl // ignore: cast_nullable_to_non_nullable
as String,followedByViewer: null == followedByViewer ? _self.followedByViewer : followedByViewer // ignore: cast_nullable_to_non_nullable
as bool,isGym: null == isGym ? _self.isGym : isGym // ignore: cast_nullable_to_non_nullable
as bool,verificationStatus: freezed == verificationStatus ? _self.verificationStatus : verificationStatus // ignore: cast_nullable_to_non_nullable
as String?,isVerified: null == isVerified ? _self.isVerified : isVerified // ignore: cast_nullable_to_non_nullable
as bool,tier: null == tier ? _self.tier : tier // ignore: cast_nullable_to_non_nullable
as String,gymContext: freezed == gymContext ? _self.gymContext : gymContext // ignore: cast_nullable_to_non_nullable
as GymContextData?,
  ));
}

/// Create a copy of ReposterData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$GymContextDataCopyWith<$Res>? get gymContext {
    if (_self.gymContext == null) {
    return null;
  }

  return $GymContextDataCopyWith<$Res>(_self.gymContext!, (value) {
    return _then(_self.copyWith(gymContext: value));
  });
}
}


/// @nodoc
mixin _$OriginalPostData {

 String get id;@JsonKey(name: 'author_data') AuthorData get authorData; String get body;@JsonKey(name: 'media_urls') List<String> get mediaUrls; List<PostMedia> get media;@JsonKey(name: 'post_type') String get postType;@JsonKey(name: 'location_label') String? get locationLabel;@JsonKey(name: 'workout_log_data') Map<String, dynamic>? get workoutLogData; Poll? get poll;@JsonKey(name: 'comment_count') int get commentCount;@JsonKey(name: 'repost_count') int get repostCount;@JsonKey(name: 'view_count') int get viewCount;@JsonKey(name: 'share_count') int get shareCount;@JsonKey(name: 'save_count') int get saveCount;@JsonKey(name: 'reaction_counts') Map<String, int> get reactionCounts;@JsonKey(name: 'user_reaction') String? get userReaction;@JsonKey(name: 'gym_tag_name') String? get gymTagName;@JsonKey(name: 'created_at') String get createdAt;
/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OriginalPostDataCopyWith<OriginalPostData> get copyWith => _$OriginalPostDataCopyWithImpl<OriginalPostData>(this as OriginalPostData, _$identity);

  /// Serializes this OriginalPostData to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OriginalPostData&&(identical(other.id, id) || other.id == id)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other.mediaUrls, mediaUrls)&&const DeepCollectionEquality().equals(other.media, media)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&const DeepCollectionEquality().equals(other.workoutLogData, workoutLogData)&&(identical(other.poll, poll) || other.poll == poll)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.repostCount, repostCount) || other.repostCount == repostCount)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.saveCount, saveCount) || other.saveCount == saveCount)&&const DeepCollectionEquality().equals(other.reactionCounts, reactionCounts)&&(identical(other.userReaction, userReaction) || other.userReaction == userReaction)&&(identical(other.gymTagName, gymTagName) || other.gymTagName == gymTagName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,authorData,body,const DeepCollectionEquality().hash(mediaUrls),const DeepCollectionEquality().hash(media),postType,locationLabel,const DeepCollectionEquality().hash(workoutLogData),poll,commentCount,repostCount,viewCount,shareCount,saveCount,const DeepCollectionEquality().hash(reactionCounts),userReaction,gymTagName,createdAt);

@override
String toString() {
  return 'OriginalPostData(id: $id, authorData: $authorData, body: $body, mediaUrls: $mediaUrls, media: $media, postType: $postType, locationLabel: $locationLabel, workoutLogData: $workoutLogData, poll: $poll, commentCount: $commentCount, repostCount: $repostCount, viewCount: $viewCount, shareCount: $shareCount, saveCount: $saveCount, reactionCounts: $reactionCounts, userReaction: $userReaction, gymTagName: $gymTagName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $OriginalPostDataCopyWith<$Res>  {
  factory $OriginalPostDataCopyWith(OriginalPostData value, $Res Function(OriginalPostData) _then) = _$OriginalPostDataCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'author_data') AuthorData authorData, String body,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<PostMedia> media,@JsonKey(name: 'post_type') String postType,@JsonKey(name: 'location_label') String? locationLabel,@JsonKey(name: 'workout_log_data') Map<String, dynamic>? workoutLogData, Poll? poll,@JsonKey(name: 'comment_count') int commentCount,@JsonKey(name: 'repost_count') int repostCount,@JsonKey(name: 'view_count') int viewCount,@JsonKey(name: 'share_count') int shareCount,@JsonKey(name: 'save_count') int saveCount,@JsonKey(name: 'reaction_counts') Map<String, int> reactionCounts,@JsonKey(name: 'user_reaction') String? userReaction,@JsonKey(name: 'gym_tag_name') String? gymTagName,@JsonKey(name: 'created_at') String createdAt
});


$AuthorDataCopyWith<$Res> get authorData;$PollCopyWith<$Res>? get poll;

}
/// @nodoc
class _$OriginalPostDataCopyWithImpl<$Res>
    implements $OriginalPostDataCopyWith<$Res> {
  _$OriginalPostDataCopyWithImpl(this._self, this._then);

  final OriginalPostData _self;
  final $Res Function(OriginalPostData) _then;

/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorData = null,Object? body = null,Object? mediaUrls = null,Object? media = null,Object? postType = null,Object? locationLabel = freezed,Object? workoutLogData = freezed,Object? poll = freezed,Object? commentCount = null,Object? repostCount = null,Object? viewCount = null,Object? shareCount = null,Object? saveCount = null,Object? reactionCounts = null,Object? userReaction = freezed,Object? gymTagName = freezed,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as AuthorData,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrls: null == mediaUrls ? _self.mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as List<PostMedia>,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,locationLabel: freezed == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String?,workoutLogData: freezed == workoutLogData ? _self.workoutLogData : workoutLogData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,poll: freezed == poll ? _self.poll : poll // ignore: cast_nullable_to_non_nullable
as Poll?,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,repostCount: null == repostCount ? _self.repostCount : repostCount // ignore: cast_nullable_to_non_nullable
as int,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,saveCount: null == saveCount ? _self.saveCount : saveCount // ignore: cast_nullable_to_non_nullable
as int,reactionCounts: null == reactionCounts ? _self.reactionCounts : reactionCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,userReaction: freezed == userReaction ? _self.userReaction : userReaction // ignore: cast_nullable_to_non_nullable
as String?,gymTagName: freezed == gymTagName ? _self.gymTagName : gymTagName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}
/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<$Res> get authorData {
  
  return $AuthorDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PollCopyWith<$Res>? get poll {
    if (_self.poll == null) {
    return null;
  }

  return $PollCopyWith<$Res>(_self.poll!, (value) {
    return _then(_self.copyWith(poll: value));
  });
}
}


/// Adds pattern-matching-related methods to [OriginalPostData].
extension OriginalPostDataPatterns on OriginalPostData {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OriginalPostData value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OriginalPostData() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OriginalPostData value)  $default,){
final _that = this;
switch (_that) {
case _OriginalPostData():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OriginalPostData value)?  $default,){
final _that = this;
switch (_that) {
case _OriginalPostData() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'author_data')  AuthorData authorData,  String body, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<PostMedia> media, @JsonKey(name: 'post_type')  String postType, @JsonKey(name: 'location_label')  String? locationLabel, @JsonKey(name: 'workout_log_data')  Map<String, dynamic>? workoutLogData,  Poll? poll, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'repost_count')  int repostCount, @JsonKey(name: 'view_count')  int viewCount, @JsonKey(name: 'share_count')  int shareCount, @JsonKey(name: 'save_count')  int saveCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'gym_tag_name')  String? gymTagName, @JsonKey(name: 'created_at')  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OriginalPostData() when $default != null:
return $default(_that.id,_that.authorData,_that.body,_that.mediaUrls,_that.media,_that.postType,_that.locationLabel,_that.workoutLogData,_that.poll,_that.commentCount,_that.repostCount,_that.viewCount,_that.shareCount,_that.saveCount,_that.reactionCounts,_that.userReaction,_that.gymTagName,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'author_data')  AuthorData authorData,  String body, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<PostMedia> media, @JsonKey(name: 'post_type')  String postType, @JsonKey(name: 'location_label')  String? locationLabel, @JsonKey(name: 'workout_log_data')  Map<String, dynamic>? workoutLogData,  Poll? poll, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'repost_count')  int repostCount, @JsonKey(name: 'view_count')  int viewCount, @JsonKey(name: 'share_count')  int shareCount, @JsonKey(name: 'save_count')  int saveCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'gym_tag_name')  String? gymTagName, @JsonKey(name: 'created_at')  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _OriginalPostData():
return $default(_that.id,_that.authorData,_that.body,_that.mediaUrls,_that.media,_that.postType,_that.locationLabel,_that.workoutLogData,_that.poll,_that.commentCount,_that.repostCount,_that.viewCount,_that.shareCount,_that.saveCount,_that.reactionCounts,_that.userReaction,_that.gymTagName,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'author_data')  AuthorData authorData,  String body, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<PostMedia> media, @JsonKey(name: 'post_type')  String postType, @JsonKey(name: 'location_label')  String? locationLabel, @JsonKey(name: 'workout_log_data')  Map<String, dynamic>? workoutLogData,  Poll? poll, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'repost_count')  int repostCount, @JsonKey(name: 'view_count')  int viewCount, @JsonKey(name: 'share_count')  int shareCount, @JsonKey(name: 'save_count')  int saveCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'gym_tag_name')  String? gymTagName, @JsonKey(name: 'created_at')  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _OriginalPostData() when $default != null:
return $default(_that.id,_that.authorData,_that.body,_that.mediaUrls,_that.media,_that.postType,_that.locationLabel,_that.workoutLogData,_that.poll,_that.commentCount,_that.repostCount,_that.viewCount,_that.shareCount,_that.saveCount,_that.reactionCounts,_that.userReaction,_that.gymTagName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OriginalPostData implements OriginalPostData {
  const _OriginalPostData({required this.id, @JsonKey(name: 'author_data') required this.authorData, required this.body, @JsonKey(name: 'media_urls') final  List<String> mediaUrls = const <String>[], final  List<PostMedia> media = const <PostMedia>[], @JsonKey(name: 'post_type') this.postType = 'text', @JsonKey(name: 'location_label') this.locationLabel, @JsonKey(name: 'workout_log_data') final  Map<String, dynamic>? workoutLogData, this.poll, @JsonKey(name: 'comment_count') this.commentCount = 0, @JsonKey(name: 'repost_count') this.repostCount = 0, @JsonKey(name: 'view_count') this.viewCount = 0, @JsonKey(name: 'share_count') this.shareCount = 0, @JsonKey(name: 'save_count') this.saveCount = 0, @JsonKey(name: 'reaction_counts') final  Map<String, int> reactionCounts = const <String, int>{}, @JsonKey(name: 'user_reaction') this.userReaction, @JsonKey(name: 'gym_tag_name') this.gymTagName, @JsonKey(name: 'created_at') required this.createdAt}): _mediaUrls = mediaUrls,_media = media,_workoutLogData = workoutLogData,_reactionCounts = reactionCounts;
  factory _OriginalPostData.fromJson(Map<String, dynamic> json) => _$OriginalPostDataFromJson(json);

@override final  String id;
@override@JsonKey(name: 'author_data') final  AuthorData authorData;
@override final  String body;
 final  List<String> _mediaUrls;
@override@JsonKey(name: 'media_urls') List<String> get mediaUrls {
  if (_mediaUrls is EqualUnmodifiableListView) return _mediaUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mediaUrls);
}

 final  List<PostMedia> _media;
@override@JsonKey() List<PostMedia> get media {
  if (_media is EqualUnmodifiableListView) return _media;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_media);
}

@override@JsonKey(name: 'post_type') final  String postType;
@override@JsonKey(name: 'location_label') final  String? locationLabel;
 final  Map<String, dynamic>? _workoutLogData;
@override@JsonKey(name: 'workout_log_data') Map<String, dynamic>? get workoutLogData {
  final value = _workoutLogData;
  if (value == null) return null;
  if (_workoutLogData is EqualUnmodifiableMapView) return _workoutLogData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  Poll? poll;
@override@JsonKey(name: 'comment_count') final  int commentCount;
@override@JsonKey(name: 'repost_count') final  int repostCount;
@override@JsonKey(name: 'view_count') final  int viewCount;
@override@JsonKey(name: 'share_count') final  int shareCount;
@override@JsonKey(name: 'save_count') final  int saveCount;
 final  Map<String, int> _reactionCounts;
@override@JsonKey(name: 'reaction_counts') Map<String, int> get reactionCounts {
  if (_reactionCounts is EqualUnmodifiableMapView) return _reactionCounts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactionCounts);
}

@override@JsonKey(name: 'user_reaction') final  String? userReaction;
@override@JsonKey(name: 'gym_tag_name') final  String? gymTagName;
@override@JsonKey(name: 'created_at') final  String createdAt;

/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OriginalPostDataCopyWith<_OriginalPostData> get copyWith => __$OriginalPostDataCopyWithImpl<_OriginalPostData>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OriginalPostDataToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OriginalPostData&&(identical(other.id, id) || other.id == id)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.body, body) || other.body == body)&&const DeepCollectionEquality().equals(other._mediaUrls, _mediaUrls)&&const DeepCollectionEquality().equals(other._media, _media)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&const DeepCollectionEquality().equals(other._workoutLogData, _workoutLogData)&&(identical(other.poll, poll) || other.poll == poll)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.repostCount, repostCount) || other.repostCount == repostCount)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.saveCount, saveCount) || other.saveCount == saveCount)&&const DeepCollectionEquality().equals(other._reactionCounts, _reactionCounts)&&(identical(other.userReaction, userReaction) || other.userReaction == userReaction)&&(identical(other.gymTagName, gymTagName) || other.gymTagName == gymTagName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,authorData,body,const DeepCollectionEquality().hash(_mediaUrls),const DeepCollectionEquality().hash(_media),postType,locationLabel,const DeepCollectionEquality().hash(_workoutLogData),poll,commentCount,repostCount,viewCount,shareCount,saveCount,const DeepCollectionEquality().hash(_reactionCounts),userReaction,gymTagName,createdAt);

@override
String toString() {
  return 'OriginalPostData(id: $id, authorData: $authorData, body: $body, mediaUrls: $mediaUrls, media: $media, postType: $postType, locationLabel: $locationLabel, workoutLogData: $workoutLogData, poll: $poll, commentCount: $commentCount, repostCount: $repostCount, viewCount: $viewCount, shareCount: $shareCount, saveCount: $saveCount, reactionCounts: $reactionCounts, userReaction: $userReaction, gymTagName: $gymTagName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$OriginalPostDataCopyWith<$Res> implements $OriginalPostDataCopyWith<$Res> {
  factory _$OriginalPostDataCopyWith(_OriginalPostData value, $Res Function(_OriginalPostData) _then) = __$OriginalPostDataCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'author_data') AuthorData authorData, String body,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<PostMedia> media,@JsonKey(name: 'post_type') String postType,@JsonKey(name: 'location_label') String? locationLabel,@JsonKey(name: 'workout_log_data') Map<String, dynamic>? workoutLogData, Poll? poll,@JsonKey(name: 'comment_count') int commentCount,@JsonKey(name: 'repost_count') int repostCount,@JsonKey(name: 'view_count') int viewCount,@JsonKey(name: 'share_count') int shareCount,@JsonKey(name: 'save_count') int saveCount,@JsonKey(name: 'reaction_counts') Map<String, int> reactionCounts,@JsonKey(name: 'user_reaction') String? userReaction,@JsonKey(name: 'gym_tag_name') String? gymTagName,@JsonKey(name: 'created_at') String createdAt
});


@override $AuthorDataCopyWith<$Res> get authorData;@override $PollCopyWith<$Res>? get poll;

}
/// @nodoc
class __$OriginalPostDataCopyWithImpl<$Res>
    implements _$OriginalPostDataCopyWith<$Res> {
  __$OriginalPostDataCopyWithImpl(this._self, this._then);

  final _OriginalPostData _self;
  final $Res Function(_OriginalPostData) _then;

/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorData = null,Object? body = null,Object? mediaUrls = null,Object? media = null,Object? postType = null,Object? locationLabel = freezed,Object? workoutLogData = freezed,Object? poll = freezed,Object? commentCount = null,Object? repostCount = null,Object? viewCount = null,Object? shareCount = null,Object? saveCount = null,Object? reactionCounts = null,Object? userReaction = freezed,Object? gymTagName = freezed,Object? createdAt = null,}) {
  return _then(_OriginalPostData(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as AuthorData,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaUrls: null == mediaUrls ? _self._mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,media: null == media ? _self._media : media // ignore: cast_nullable_to_non_nullable
as List<PostMedia>,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,locationLabel: freezed == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String?,workoutLogData: freezed == workoutLogData ? _self._workoutLogData : workoutLogData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,poll: freezed == poll ? _self.poll : poll // ignore: cast_nullable_to_non_nullable
as Poll?,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,repostCount: null == repostCount ? _self.repostCount : repostCount // ignore: cast_nullable_to_non_nullable
as int,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,saveCount: null == saveCount ? _self.saveCount : saveCount // ignore: cast_nullable_to_non_nullable
as int,reactionCounts: null == reactionCounts ? _self._reactionCounts : reactionCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,userReaction: freezed == userReaction ? _self.userReaction : userReaction // ignore: cast_nullable_to_non_nullable
as String?,gymTagName: freezed == gymTagName ? _self.gymTagName : gymTagName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<$Res> get authorData {
  
  return $AuthorDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}/// Create a copy of OriginalPostData
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PollCopyWith<$Res>? get poll {
    if (_self.poll == null) {
    return null;
  }

  return $PollCopyWith<$Res>(_self.poll!, (value) {
    return _then(_self.copyWith(poll: value));
  });
}
}


/// @nodoc
mixin _$Post {

 String get id;@JsonKey(name: 'author_data') AuthorData get authorData;@JsonKey(name: 'post_type') String get postType; String get body;@JsonKey(name: 'is_anonymous') bool get isAnonymous;@JsonKey(name: 'media_urls') List<String> get mediaUrls; List<PostMedia> get media;@JsonKey(readValue: _readCommentsDisabled) bool get commentsDisabled; List<String> get tags;@JsonKey(name: 'workout_log_data') Map<String, dynamic>? get workoutLogData;@JsonKey(name: 'location_label') String get locationLabel;@JsonKey(name: 'view_count') int get viewCount;@JsonKey(name: 'reaction_counts') Map<String, int> get reactionCounts;@JsonKey(name: 'user_reaction') String? get userReaction;@JsonKey(name: 'comment_count') int get commentCount;@JsonKey(name: 'repost_count') int get repostCount;@JsonKey(name: 'save_count') int get saveCount;@JsonKey(name: 'share_count') int get shareCount;@JsonKey(name: 'is_repost') bool get isRepost;@JsonKey(name: 'is_reposted_by_me') bool get isRepostedByMe;@JsonKey(name: 'original_post_id') String? get originalPostId;@JsonKey(name: 'quote_body') String get quoteBody; List<ReposterData> get reposters;@JsonKey(name: 'is_saved') bool get isSaved;@JsonKey(name: 'is_live') bool get isLive;@JsonKey(name: 'is_pinned') bool get isPinned; String get visibility;@JsonKey(name: 'content_rating') String get contentRating;@JsonKey(name: 'moderation_status') String get moderationStatus;/// Present when this post is taken down. Carries no content -- only that it
/// happened, why, and how long an appeal is still open. Sent to the author
/// and to staff; other viewers get a 410 carrying the same shape.
@JsonKey(name: 'tombstone') PostTombstone? get tombstone;@JsonKey(readValue: _readAiAnalysis) Map<String, dynamic>? get aiAnalysis;@JsonKey(name: 'gym_tag_id') String? get gymTagId;@JsonKey(name: 'gym_tag_name') String? get gymTagName; Poll? get poll;@JsonKey(name: 'original_post_data') OriginalPostData? get originalPostData;@JsonKey(readValue: _readRepostedByUsername) String? get repostedByUsername;@JsonKey(name: 'reposted_at') String? get repostedAt;@JsonKey(name: 'gym') Map<String, dynamic>? get repostGym;@JsonKey(name: 'created_at') String get createdAt;@JsonKey(name: 'updated_at') String? get updatedAt;
/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostCopyWith<Post> get copyWith => _$PostCopyWithImpl<Post>(this as Post, _$identity);

  /// Serializes this Post to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Post&&(identical(other.id, id) || other.id == id)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.body, body) || other.body == body)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&const DeepCollectionEquality().equals(other.mediaUrls, mediaUrls)&&const DeepCollectionEquality().equals(other.media, media)&&(identical(other.commentsDisabled, commentsDisabled) || other.commentsDisabled == commentsDisabled)&&const DeepCollectionEquality().equals(other.tags, tags)&&const DeepCollectionEquality().equals(other.workoutLogData, workoutLogData)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&const DeepCollectionEquality().equals(other.reactionCounts, reactionCounts)&&(identical(other.userReaction, userReaction) || other.userReaction == userReaction)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.repostCount, repostCount) || other.repostCount == repostCount)&&(identical(other.saveCount, saveCount) || other.saveCount == saveCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.isRepost, isRepost) || other.isRepost == isRepost)&&(identical(other.isRepostedByMe, isRepostedByMe) || other.isRepostedByMe == isRepostedByMe)&&(identical(other.originalPostId, originalPostId) || other.originalPostId == originalPostId)&&(identical(other.quoteBody, quoteBody) || other.quoteBody == quoteBody)&&const DeepCollectionEquality().equals(other.reposters, reposters)&&(identical(other.isSaved, isSaved) || other.isSaved == isSaved)&&(identical(other.isLive, isLive) || other.isLive == isLive)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.moderationStatus, moderationStatus) || other.moderationStatus == moderationStatus)&&(identical(other.tombstone, tombstone) || other.tombstone == tombstone)&&const DeepCollectionEquality().equals(other.aiAnalysis, aiAnalysis)&&(identical(other.gymTagId, gymTagId) || other.gymTagId == gymTagId)&&(identical(other.gymTagName, gymTagName) || other.gymTagName == gymTagName)&&(identical(other.poll, poll) || other.poll == poll)&&(identical(other.originalPostData, originalPostData) || other.originalPostData == originalPostData)&&(identical(other.repostedByUsername, repostedByUsername) || other.repostedByUsername == repostedByUsername)&&(identical(other.repostedAt, repostedAt) || other.repostedAt == repostedAt)&&const DeepCollectionEquality().equals(other.repostGym, repostGym)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,authorData,postType,body,isAnonymous,const DeepCollectionEquality().hash(mediaUrls),const DeepCollectionEquality().hash(media),commentsDisabled,const DeepCollectionEquality().hash(tags),const DeepCollectionEquality().hash(workoutLogData),locationLabel,viewCount,const DeepCollectionEquality().hash(reactionCounts),userReaction,commentCount,repostCount,saveCount,shareCount,isRepost,isRepostedByMe,originalPostId,quoteBody,const DeepCollectionEquality().hash(reposters),isSaved,isLive,isPinned,visibility,contentRating,moderationStatus,tombstone,const DeepCollectionEquality().hash(aiAnalysis),gymTagId,gymTagName,poll,originalPostData,repostedByUsername,repostedAt,const DeepCollectionEquality().hash(repostGym),createdAt,updatedAt]);

@override
String toString() {
  return 'Post(id: $id, authorData: $authorData, postType: $postType, body: $body, isAnonymous: $isAnonymous, mediaUrls: $mediaUrls, media: $media, commentsDisabled: $commentsDisabled, tags: $tags, workoutLogData: $workoutLogData, locationLabel: $locationLabel, viewCount: $viewCount, reactionCounts: $reactionCounts, userReaction: $userReaction, commentCount: $commentCount, repostCount: $repostCount, saveCount: $saveCount, shareCount: $shareCount, isRepost: $isRepost, isRepostedByMe: $isRepostedByMe, originalPostId: $originalPostId, quoteBody: $quoteBody, reposters: $reposters, isSaved: $isSaved, isLive: $isLive, isPinned: $isPinned, visibility: $visibility, contentRating: $contentRating, moderationStatus: $moderationStatus, tombstone: $tombstone, aiAnalysis: $aiAnalysis, gymTagId: $gymTagId, gymTagName: $gymTagName, poll: $poll, originalPostData: $originalPostData, repostedByUsername: $repostedByUsername, repostedAt: $repostedAt, repostGym: $repostGym, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class $PostCopyWith<$Res>  {
  factory $PostCopyWith(Post value, $Res Function(Post) _then) = _$PostCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'author_data') AuthorData authorData,@JsonKey(name: 'post_type') String postType, String body,@JsonKey(name: 'is_anonymous') bool isAnonymous,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<PostMedia> media,@JsonKey(readValue: _readCommentsDisabled) bool commentsDisabled, List<String> tags,@JsonKey(name: 'workout_log_data') Map<String, dynamic>? workoutLogData,@JsonKey(name: 'location_label') String locationLabel,@JsonKey(name: 'view_count') int viewCount,@JsonKey(name: 'reaction_counts') Map<String, int> reactionCounts,@JsonKey(name: 'user_reaction') String? userReaction,@JsonKey(name: 'comment_count') int commentCount,@JsonKey(name: 'repost_count') int repostCount,@JsonKey(name: 'save_count') int saveCount,@JsonKey(name: 'share_count') int shareCount,@JsonKey(name: 'is_repost') bool isRepost,@JsonKey(name: 'is_reposted_by_me') bool isRepostedByMe,@JsonKey(name: 'original_post_id') String? originalPostId,@JsonKey(name: 'quote_body') String quoteBody, List<ReposterData> reposters,@JsonKey(name: 'is_saved') bool isSaved,@JsonKey(name: 'is_live') bool isLive,@JsonKey(name: 'is_pinned') bool isPinned, String visibility,@JsonKey(name: 'content_rating') String contentRating,@JsonKey(name: 'moderation_status') String moderationStatus,@JsonKey(name: 'tombstone') PostTombstone? tombstone,@JsonKey(readValue: _readAiAnalysis) Map<String, dynamic>? aiAnalysis,@JsonKey(name: 'gym_tag_id') String? gymTagId,@JsonKey(name: 'gym_tag_name') String? gymTagName, Poll? poll,@JsonKey(name: 'original_post_data') OriginalPostData? originalPostData,@JsonKey(readValue: _readRepostedByUsername) String? repostedByUsername,@JsonKey(name: 'reposted_at') String? repostedAt,@JsonKey(name: 'gym') Map<String, dynamic>? repostGym,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'updated_at') String? updatedAt
});


$AuthorDataCopyWith<$Res> get authorData;$PostTombstoneCopyWith<$Res>? get tombstone;$PollCopyWith<$Res>? get poll;$OriginalPostDataCopyWith<$Res>? get originalPostData;

}
/// @nodoc
class _$PostCopyWithImpl<$Res>
    implements $PostCopyWith<$Res> {
  _$PostCopyWithImpl(this._self, this._then);

  final Post _self;
  final $Res Function(Post) _then;

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? authorData = null,Object? postType = null,Object? body = null,Object? isAnonymous = null,Object? mediaUrls = null,Object? media = null,Object? commentsDisabled = null,Object? tags = null,Object? workoutLogData = freezed,Object? locationLabel = null,Object? viewCount = null,Object? reactionCounts = null,Object? userReaction = freezed,Object? commentCount = null,Object? repostCount = null,Object? saveCount = null,Object? shareCount = null,Object? isRepost = null,Object? isRepostedByMe = null,Object? originalPostId = freezed,Object? quoteBody = null,Object? reposters = null,Object? isSaved = null,Object? isLive = null,Object? isPinned = null,Object? visibility = null,Object? contentRating = null,Object? moderationStatus = null,Object? tombstone = freezed,Object? aiAnalysis = freezed,Object? gymTagId = freezed,Object? gymTagName = freezed,Object? poll = freezed,Object? originalPostData = freezed,Object? repostedByUsername = freezed,Object? repostedAt = freezed,Object? repostGym = freezed,Object? createdAt = null,Object? updatedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as AuthorData,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,mediaUrls: null == mediaUrls ? _self.mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as List<PostMedia>,commentsDisabled: null == commentsDisabled ? _self.commentsDisabled : commentsDisabled // ignore: cast_nullable_to_non_nullable
as bool,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,workoutLogData: freezed == workoutLogData ? _self.workoutLogData : workoutLogData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,locationLabel: null == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,reactionCounts: null == reactionCounts ? _self.reactionCounts : reactionCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,userReaction: freezed == userReaction ? _self.userReaction : userReaction // ignore: cast_nullable_to_non_nullable
as String?,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,repostCount: null == repostCount ? _self.repostCount : repostCount // ignore: cast_nullable_to_non_nullable
as int,saveCount: null == saveCount ? _self.saveCount : saveCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,isRepost: null == isRepost ? _self.isRepost : isRepost // ignore: cast_nullable_to_non_nullable
as bool,isRepostedByMe: null == isRepostedByMe ? _self.isRepostedByMe : isRepostedByMe // ignore: cast_nullable_to_non_nullable
as bool,originalPostId: freezed == originalPostId ? _self.originalPostId : originalPostId // ignore: cast_nullable_to_non_nullable
as String?,quoteBody: null == quoteBody ? _self.quoteBody : quoteBody // ignore: cast_nullable_to_non_nullable
as String,reposters: null == reposters ? _self.reposters : reposters // ignore: cast_nullable_to_non_nullable
as List<ReposterData>,isSaved: null == isSaved ? _self.isSaved : isSaved // ignore: cast_nullable_to_non_nullable
as bool,isLive: null == isLive ? _self.isLive : isLive // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,moderationStatus: null == moderationStatus ? _self.moderationStatus : moderationStatus // ignore: cast_nullable_to_non_nullable
as String,tombstone: freezed == tombstone ? _self.tombstone : tombstone // ignore: cast_nullable_to_non_nullable
as PostTombstone?,aiAnalysis: freezed == aiAnalysis ? _self.aiAnalysis : aiAnalysis // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,gymTagId: freezed == gymTagId ? _self.gymTagId : gymTagId // ignore: cast_nullable_to_non_nullable
as String?,gymTagName: freezed == gymTagName ? _self.gymTagName : gymTagName // ignore: cast_nullable_to_non_nullable
as String?,poll: freezed == poll ? _self.poll : poll // ignore: cast_nullable_to_non_nullable
as Poll?,originalPostData: freezed == originalPostData ? _self.originalPostData : originalPostData // ignore: cast_nullable_to_non_nullable
as OriginalPostData?,repostedByUsername: freezed == repostedByUsername ? _self.repostedByUsername : repostedByUsername // ignore: cast_nullable_to_non_nullable
as String?,repostedAt: freezed == repostedAt ? _self.repostedAt : repostedAt // ignore: cast_nullable_to_non_nullable
as String?,repostGym: freezed == repostGym ? _self.repostGym : repostGym // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<$Res> get authorData {
  
  return $AuthorDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostTombstoneCopyWith<$Res>? get tombstone {
    if (_self.tombstone == null) {
    return null;
  }

  return $PostTombstoneCopyWith<$Res>(_self.tombstone!, (value) {
    return _then(_self.copyWith(tombstone: value));
  });
}/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PollCopyWith<$Res>? get poll {
    if (_self.poll == null) {
    return null;
  }

  return $PollCopyWith<$Res>(_self.poll!, (value) {
    return _then(_self.copyWith(poll: value));
  });
}/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OriginalPostDataCopyWith<$Res>? get originalPostData {
    if (_self.originalPostData == null) {
    return null;
  }

  return $OriginalPostDataCopyWith<$Res>(_self.originalPostData!, (value) {
    return _then(_self.copyWith(originalPostData: value));
  });
}
}


/// Adds pattern-matching-related methods to [Post].
extension PostPatterns on Post {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Post value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Post() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Post value)  $default,){
final _that = this;
switch (_that) {
case _Post():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Post value)?  $default,){
final _that = this;
switch (_that) {
case _Post() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'author_data')  AuthorData authorData, @JsonKey(name: 'post_type')  String postType,  String body, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<PostMedia> media, @JsonKey(readValue: _readCommentsDisabled)  bool commentsDisabled,  List<String> tags, @JsonKey(name: 'workout_log_data')  Map<String, dynamic>? workoutLogData, @JsonKey(name: 'location_label')  String locationLabel, @JsonKey(name: 'view_count')  int viewCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'repost_count')  int repostCount, @JsonKey(name: 'save_count')  int saveCount, @JsonKey(name: 'share_count')  int shareCount, @JsonKey(name: 'is_repost')  bool isRepost, @JsonKey(name: 'is_reposted_by_me')  bool isRepostedByMe, @JsonKey(name: 'original_post_id')  String? originalPostId, @JsonKey(name: 'quote_body')  String quoteBody,  List<ReposterData> reposters, @JsonKey(name: 'is_saved')  bool isSaved, @JsonKey(name: 'is_live')  bool isLive, @JsonKey(name: 'is_pinned')  bool isPinned,  String visibility, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'moderation_status')  String moderationStatus, @JsonKey(name: 'tombstone')  PostTombstone? tombstone, @JsonKey(readValue: _readAiAnalysis)  Map<String, dynamic>? aiAnalysis, @JsonKey(name: 'gym_tag_id')  String? gymTagId, @JsonKey(name: 'gym_tag_name')  String? gymTagName,  Poll? poll, @JsonKey(name: 'original_post_data')  OriginalPostData? originalPostData, @JsonKey(readValue: _readRepostedByUsername)  String? repostedByUsername, @JsonKey(name: 'reposted_at')  String? repostedAt, @JsonKey(name: 'gym')  Map<String, dynamic>? repostGym, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'updated_at')  String? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Post() when $default != null:
return $default(_that.id,_that.authorData,_that.postType,_that.body,_that.isAnonymous,_that.mediaUrls,_that.media,_that.commentsDisabled,_that.tags,_that.workoutLogData,_that.locationLabel,_that.viewCount,_that.reactionCounts,_that.userReaction,_that.commentCount,_that.repostCount,_that.saveCount,_that.shareCount,_that.isRepost,_that.isRepostedByMe,_that.originalPostId,_that.quoteBody,_that.reposters,_that.isSaved,_that.isLive,_that.isPinned,_that.visibility,_that.contentRating,_that.moderationStatus,_that.tombstone,_that.aiAnalysis,_that.gymTagId,_that.gymTagName,_that.poll,_that.originalPostData,_that.repostedByUsername,_that.repostedAt,_that.repostGym,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'author_data')  AuthorData authorData, @JsonKey(name: 'post_type')  String postType,  String body, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<PostMedia> media, @JsonKey(readValue: _readCommentsDisabled)  bool commentsDisabled,  List<String> tags, @JsonKey(name: 'workout_log_data')  Map<String, dynamic>? workoutLogData, @JsonKey(name: 'location_label')  String locationLabel, @JsonKey(name: 'view_count')  int viewCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'repost_count')  int repostCount, @JsonKey(name: 'save_count')  int saveCount, @JsonKey(name: 'share_count')  int shareCount, @JsonKey(name: 'is_repost')  bool isRepost, @JsonKey(name: 'is_reposted_by_me')  bool isRepostedByMe, @JsonKey(name: 'original_post_id')  String? originalPostId, @JsonKey(name: 'quote_body')  String quoteBody,  List<ReposterData> reposters, @JsonKey(name: 'is_saved')  bool isSaved, @JsonKey(name: 'is_live')  bool isLive, @JsonKey(name: 'is_pinned')  bool isPinned,  String visibility, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'moderation_status')  String moderationStatus, @JsonKey(name: 'tombstone')  PostTombstone? tombstone, @JsonKey(readValue: _readAiAnalysis)  Map<String, dynamic>? aiAnalysis, @JsonKey(name: 'gym_tag_id')  String? gymTagId, @JsonKey(name: 'gym_tag_name')  String? gymTagName,  Poll? poll, @JsonKey(name: 'original_post_data')  OriginalPostData? originalPostData, @JsonKey(readValue: _readRepostedByUsername)  String? repostedByUsername, @JsonKey(name: 'reposted_at')  String? repostedAt, @JsonKey(name: 'gym')  Map<String, dynamic>? repostGym, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'updated_at')  String? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _Post():
return $default(_that.id,_that.authorData,_that.postType,_that.body,_that.isAnonymous,_that.mediaUrls,_that.media,_that.commentsDisabled,_that.tags,_that.workoutLogData,_that.locationLabel,_that.viewCount,_that.reactionCounts,_that.userReaction,_that.commentCount,_that.repostCount,_that.saveCount,_that.shareCount,_that.isRepost,_that.isRepostedByMe,_that.originalPostId,_that.quoteBody,_that.reposters,_that.isSaved,_that.isLive,_that.isPinned,_that.visibility,_that.contentRating,_that.moderationStatus,_that.tombstone,_that.aiAnalysis,_that.gymTagId,_that.gymTagName,_that.poll,_that.originalPostData,_that.repostedByUsername,_that.repostedAt,_that.repostGym,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'author_data')  AuthorData authorData, @JsonKey(name: 'post_type')  String postType,  String body, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<PostMedia> media, @JsonKey(readValue: _readCommentsDisabled)  bool commentsDisabled,  List<String> tags, @JsonKey(name: 'workout_log_data')  Map<String, dynamic>? workoutLogData, @JsonKey(name: 'location_label')  String locationLabel, @JsonKey(name: 'view_count')  int viewCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'comment_count')  int commentCount, @JsonKey(name: 'repost_count')  int repostCount, @JsonKey(name: 'save_count')  int saveCount, @JsonKey(name: 'share_count')  int shareCount, @JsonKey(name: 'is_repost')  bool isRepost, @JsonKey(name: 'is_reposted_by_me')  bool isRepostedByMe, @JsonKey(name: 'original_post_id')  String? originalPostId, @JsonKey(name: 'quote_body')  String quoteBody,  List<ReposterData> reposters, @JsonKey(name: 'is_saved')  bool isSaved, @JsonKey(name: 'is_live')  bool isLive, @JsonKey(name: 'is_pinned')  bool isPinned,  String visibility, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'moderation_status')  String moderationStatus, @JsonKey(name: 'tombstone')  PostTombstone? tombstone, @JsonKey(readValue: _readAiAnalysis)  Map<String, dynamic>? aiAnalysis, @JsonKey(name: 'gym_tag_id')  String? gymTagId, @JsonKey(name: 'gym_tag_name')  String? gymTagName,  Poll? poll, @JsonKey(name: 'original_post_data')  OriginalPostData? originalPostData, @JsonKey(readValue: _readRepostedByUsername)  String? repostedByUsername, @JsonKey(name: 'reposted_at')  String? repostedAt, @JsonKey(name: 'gym')  Map<String, dynamic>? repostGym, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'updated_at')  String? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _Post() when $default != null:
return $default(_that.id,_that.authorData,_that.postType,_that.body,_that.isAnonymous,_that.mediaUrls,_that.media,_that.commentsDisabled,_that.tags,_that.workoutLogData,_that.locationLabel,_that.viewCount,_that.reactionCounts,_that.userReaction,_that.commentCount,_that.repostCount,_that.saveCount,_that.shareCount,_that.isRepost,_that.isRepostedByMe,_that.originalPostId,_that.quoteBody,_that.reposters,_that.isSaved,_that.isLive,_that.isPinned,_that.visibility,_that.contentRating,_that.moderationStatus,_that.tombstone,_that.aiAnalysis,_that.gymTagId,_that.gymTagName,_that.poll,_that.originalPostData,_that.repostedByUsername,_that.repostedAt,_that.repostGym,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Post implements Post {
  const _Post({required this.id, @JsonKey(name: 'author_data') required this.authorData, @JsonKey(name: 'post_type') this.postType = 'text', this.body = '', @JsonKey(name: 'is_anonymous') this.isAnonymous = false, @JsonKey(name: 'media_urls') final  List<String> mediaUrls = const <String>[], final  List<PostMedia> media = const <PostMedia>[], @JsonKey(readValue: _readCommentsDisabled) this.commentsDisabled = false, final  List<String> tags = const <String>[], @JsonKey(name: 'workout_log_data') final  Map<String, dynamic>? workoutLogData, @JsonKey(name: 'location_label') this.locationLabel = '', @JsonKey(name: 'view_count') this.viewCount = 0, @JsonKey(name: 'reaction_counts') final  Map<String, int> reactionCounts = const <String, int>{}, @JsonKey(name: 'user_reaction') this.userReaction, @JsonKey(name: 'comment_count') this.commentCount = 0, @JsonKey(name: 'repost_count') this.repostCount = 0, @JsonKey(name: 'save_count') this.saveCount = 0, @JsonKey(name: 'share_count') this.shareCount = 0, @JsonKey(name: 'is_repost') this.isRepost = false, @JsonKey(name: 'is_reposted_by_me') this.isRepostedByMe = false, @JsonKey(name: 'original_post_id') this.originalPostId, @JsonKey(name: 'quote_body') this.quoteBody = '', final  List<ReposterData> reposters = const <ReposterData>[], @JsonKey(name: 'is_saved') this.isSaved = false, @JsonKey(name: 'is_live') this.isLive = false, @JsonKey(name: 'is_pinned') this.isPinned = false, this.visibility = 'public', @JsonKey(name: 'content_rating') this.contentRating = 'general', @JsonKey(name: 'moderation_status') this.moderationStatus = 'clean', @JsonKey(name: 'tombstone') this.tombstone, @JsonKey(readValue: _readAiAnalysis) final  Map<String, dynamic>? aiAnalysis, @JsonKey(name: 'gym_tag_id') this.gymTagId, @JsonKey(name: 'gym_tag_name') this.gymTagName, this.poll, @JsonKey(name: 'original_post_data') this.originalPostData, @JsonKey(readValue: _readRepostedByUsername) this.repostedByUsername, @JsonKey(name: 'reposted_at') this.repostedAt, @JsonKey(name: 'gym') final  Map<String, dynamic>? repostGym, @JsonKey(name: 'created_at') required this.createdAt, @JsonKey(name: 'updated_at') this.updatedAt}): _mediaUrls = mediaUrls,_media = media,_tags = tags,_workoutLogData = workoutLogData,_reactionCounts = reactionCounts,_reposters = reposters,_aiAnalysis = aiAnalysis,_repostGym = repostGym;
  factory _Post.fromJson(Map<String, dynamic> json) => _$PostFromJson(json);

@override final  String id;
@override@JsonKey(name: 'author_data') final  AuthorData authorData;
@override@JsonKey(name: 'post_type') final  String postType;
@override@JsonKey() final  String body;
@override@JsonKey(name: 'is_anonymous') final  bool isAnonymous;
 final  List<String> _mediaUrls;
@override@JsonKey(name: 'media_urls') List<String> get mediaUrls {
  if (_mediaUrls is EqualUnmodifiableListView) return _mediaUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mediaUrls);
}

 final  List<PostMedia> _media;
@override@JsonKey() List<PostMedia> get media {
  if (_media is EqualUnmodifiableListView) return _media;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_media);
}

@override@JsonKey(readValue: _readCommentsDisabled) final  bool commentsDisabled;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

 final  Map<String, dynamic>? _workoutLogData;
@override@JsonKey(name: 'workout_log_data') Map<String, dynamic>? get workoutLogData {
  final value = _workoutLogData;
  if (value == null) return null;
  if (_workoutLogData is EqualUnmodifiableMapView) return _workoutLogData;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey(name: 'location_label') final  String locationLabel;
@override@JsonKey(name: 'view_count') final  int viewCount;
 final  Map<String, int> _reactionCounts;
@override@JsonKey(name: 'reaction_counts') Map<String, int> get reactionCounts {
  if (_reactionCounts is EqualUnmodifiableMapView) return _reactionCounts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactionCounts);
}

@override@JsonKey(name: 'user_reaction') final  String? userReaction;
@override@JsonKey(name: 'comment_count') final  int commentCount;
@override@JsonKey(name: 'repost_count') final  int repostCount;
@override@JsonKey(name: 'save_count') final  int saveCount;
@override@JsonKey(name: 'share_count') final  int shareCount;
@override@JsonKey(name: 'is_repost') final  bool isRepost;
@override@JsonKey(name: 'is_reposted_by_me') final  bool isRepostedByMe;
@override@JsonKey(name: 'original_post_id') final  String? originalPostId;
@override@JsonKey(name: 'quote_body') final  String quoteBody;
 final  List<ReposterData> _reposters;
@override@JsonKey() List<ReposterData> get reposters {
  if (_reposters is EqualUnmodifiableListView) return _reposters;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_reposters);
}

@override@JsonKey(name: 'is_saved') final  bool isSaved;
@override@JsonKey(name: 'is_live') final  bool isLive;
@override@JsonKey(name: 'is_pinned') final  bool isPinned;
@override@JsonKey() final  String visibility;
@override@JsonKey(name: 'content_rating') final  String contentRating;
@override@JsonKey(name: 'moderation_status') final  String moderationStatus;
/// Present when this post is taken down. Carries no content -- only that it
/// happened, why, and how long an appeal is still open. Sent to the author
/// and to staff; other viewers get a 410 carrying the same shape.
@override@JsonKey(name: 'tombstone') final  PostTombstone? tombstone;
 final  Map<String, dynamic>? _aiAnalysis;
@override@JsonKey(readValue: _readAiAnalysis) Map<String, dynamic>? get aiAnalysis {
  final value = _aiAnalysis;
  if (value == null) return null;
  if (_aiAnalysis is EqualUnmodifiableMapView) return _aiAnalysis;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey(name: 'gym_tag_id') final  String? gymTagId;
@override@JsonKey(name: 'gym_tag_name') final  String? gymTagName;
@override final  Poll? poll;
@override@JsonKey(name: 'original_post_data') final  OriginalPostData? originalPostData;
@override@JsonKey(readValue: _readRepostedByUsername) final  String? repostedByUsername;
@override@JsonKey(name: 'reposted_at') final  String? repostedAt;
 final  Map<String, dynamic>? _repostGym;
@override@JsonKey(name: 'gym') Map<String, dynamic>? get repostGym {
  final value = _repostGym;
  if (value == null) return null;
  if (_repostGym is EqualUnmodifiableMapView) return _repostGym;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey(name: 'created_at') final  String createdAt;
@override@JsonKey(name: 'updated_at') final  String? updatedAt;

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostCopyWith<_Post> get copyWith => __$PostCopyWithImpl<_Post>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Post&&(identical(other.id, id) || other.id == id)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.body, body) || other.body == body)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&const DeepCollectionEquality().equals(other._mediaUrls, _mediaUrls)&&const DeepCollectionEquality().equals(other._media, _media)&&(identical(other.commentsDisabled, commentsDisabled) || other.commentsDisabled == commentsDisabled)&&const DeepCollectionEquality().equals(other._tags, _tags)&&const DeepCollectionEquality().equals(other._workoutLogData, _workoutLogData)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&(identical(other.viewCount, viewCount) || other.viewCount == viewCount)&&const DeepCollectionEquality().equals(other._reactionCounts, _reactionCounts)&&(identical(other.userReaction, userReaction) || other.userReaction == userReaction)&&(identical(other.commentCount, commentCount) || other.commentCount == commentCount)&&(identical(other.repostCount, repostCount) || other.repostCount == repostCount)&&(identical(other.saveCount, saveCount) || other.saveCount == saveCount)&&(identical(other.shareCount, shareCount) || other.shareCount == shareCount)&&(identical(other.isRepost, isRepost) || other.isRepost == isRepost)&&(identical(other.isRepostedByMe, isRepostedByMe) || other.isRepostedByMe == isRepostedByMe)&&(identical(other.originalPostId, originalPostId) || other.originalPostId == originalPostId)&&(identical(other.quoteBody, quoteBody) || other.quoteBody == quoteBody)&&const DeepCollectionEquality().equals(other._reposters, _reposters)&&(identical(other.isSaved, isSaved) || other.isSaved == isSaved)&&(identical(other.isLive, isLive) || other.isLive == isLive)&&(identical(other.isPinned, isPinned) || other.isPinned == isPinned)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.moderationStatus, moderationStatus) || other.moderationStatus == moderationStatus)&&(identical(other.tombstone, tombstone) || other.tombstone == tombstone)&&const DeepCollectionEquality().equals(other._aiAnalysis, _aiAnalysis)&&(identical(other.gymTagId, gymTagId) || other.gymTagId == gymTagId)&&(identical(other.gymTagName, gymTagName) || other.gymTagName == gymTagName)&&(identical(other.poll, poll) || other.poll == poll)&&(identical(other.originalPostData, originalPostData) || other.originalPostData == originalPostData)&&(identical(other.repostedByUsername, repostedByUsername) || other.repostedByUsername == repostedByUsername)&&(identical(other.repostedAt, repostedAt) || other.repostedAt == repostedAt)&&const DeepCollectionEquality().equals(other._repostGym, _repostGym)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hashAll([runtimeType,id,authorData,postType,body,isAnonymous,const DeepCollectionEquality().hash(_mediaUrls),const DeepCollectionEquality().hash(_media),commentsDisabled,const DeepCollectionEquality().hash(_tags),const DeepCollectionEquality().hash(_workoutLogData),locationLabel,viewCount,const DeepCollectionEquality().hash(_reactionCounts),userReaction,commentCount,repostCount,saveCount,shareCount,isRepost,isRepostedByMe,originalPostId,quoteBody,const DeepCollectionEquality().hash(_reposters),isSaved,isLive,isPinned,visibility,contentRating,moderationStatus,tombstone,const DeepCollectionEquality().hash(_aiAnalysis),gymTagId,gymTagName,poll,originalPostData,repostedByUsername,repostedAt,const DeepCollectionEquality().hash(_repostGym),createdAt,updatedAt]);

@override
String toString() {
  return 'Post(id: $id, authorData: $authorData, postType: $postType, body: $body, isAnonymous: $isAnonymous, mediaUrls: $mediaUrls, media: $media, commentsDisabled: $commentsDisabled, tags: $tags, workoutLogData: $workoutLogData, locationLabel: $locationLabel, viewCount: $viewCount, reactionCounts: $reactionCounts, userReaction: $userReaction, commentCount: $commentCount, repostCount: $repostCount, saveCount: $saveCount, shareCount: $shareCount, isRepost: $isRepost, isRepostedByMe: $isRepostedByMe, originalPostId: $originalPostId, quoteBody: $quoteBody, reposters: $reposters, isSaved: $isSaved, isLive: $isLive, isPinned: $isPinned, visibility: $visibility, contentRating: $contentRating, moderationStatus: $moderationStatus, tombstone: $tombstone, aiAnalysis: $aiAnalysis, gymTagId: $gymTagId, gymTagName: $gymTagName, poll: $poll, originalPostData: $originalPostData, repostedByUsername: $repostedByUsername, repostedAt: $repostedAt, repostGym: $repostGym, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$PostCopyWith<$Res> implements $PostCopyWith<$Res> {
  factory _$PostCopyWith(_Post value, $Res Function(_Post) _then) = __$PostCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'author_data') AuthorData authorData,@JsonKey(name: 'post_type') String postType, String body,@JsonKey(name: 'is_anonymous') bool isAnonymous,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<PostMedia> media,@JsonKey(readValue: _readCommentsDisabled) bool commentsDisabled, List<String> tags,@JsonKey(name: 'workout_log_data') Map<String, dynamic>? workoutLogData,@JsonKey(name: 'location_label') String locationLabel,@JsonKey(name: 'view_count') int viewCount,@JsonKey(name: 'reaction_counts') Map<String, int> reactionCounts,@JsonKey(name: 'user_reaction') String? userReaction,@JsonKey(name: 'comment_count') int commentCount,@JsonKey(name: 'repost_count') int repostCount,@JsonKey(name: 'save_count') int saveCount,@JsonKey(name: 'share_count') int shareCount,@JsonKey(name: 'is_repost') bool isRepost,@JsonKey(name: 'is_reposted_by_me') bool isRepostedByMe,@JsonKey(name: 'original_post_id') String? originalPostId,@JsonKey(name: 'quote_body') String quoteBody, List<ReposterData> reposters,@JsonKey(name: 'is_saved') bool isSaved,@JsonKey(name: 'is_live') bool isLive,@JsonKey(name: 'is_pinned') bool isPinned, String visibility,@JsonKey(name: 'content_rating') String contentRating,@JsonKey(name: 'moderation_status') String moderationStatus,@JsonKey(name: 'tombstone') PostTombstone? tombstone,@JsonKey(readValue: _readAiAnalysis) Map<String, dynamic>? aiAnalysis,@JsonKey(name: 'gym_tag_id') String? gymTagId,@JsonKey(name: 'gym_tag_name') String? gymTagName, Poll? poll,@JsonKey(name: 'original_post_data') OriginalPostData? originalPostData,@JsonKey(readValue: _readRepostedByUsername) String? repostedByUsername,@JsonKey(name: 'reposted_at') String? repostedAt,@JsonKey(name: 'gym') Map<String, dynamic>? repostGym,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'updated_at') String? updatedAt
});


@override $AuthorDataCopyWith<$Res> get authorData;@override $PostTombstoneCopyWith<$Res>? get tombstone;@override $PollCopyWith<$Res>? get poll;@override $OriginalPostDataCopyWith<$Res>? get originalPostData;

}
/// @nodoc
class __$PostCopyWithImpl<$Res>
    implements _$PostCopyWith<$Res> {
  __$PostCopyWithImpl(this._self, this._then);

  final _Post _self;
  final $Res Function(_Post) _then;

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? authorData = null,Object? postType = null,Object? body = null,Object? isAnonymous = null,Object? mediaUrls = null,Object? media = null,Object? commentsDisabled = null,Object? tags = null,Object? workoutLogData = freezed,Object? locationLabel = null,Object? viewCount = null,Object? reactionCounts = null,Object? userReaction = freezed,Object? commentCount = null,Object? repostCount = null,Object? saveCount = null,Object? shareCount = null,Object? isRepost = null,Object? isRepostedByMe = null,Object? originalPostId = freezed,Object? quoteBody = null,Object? reposters = null,Object? isSaved = null,Object? isLive = null,Object? isPinned = null,Object? visibility = null,Object? contentRating = null,Object? moderationStatus = null,Object? tombstone = freezed,Object? aiAnalysis = freezed,Object? gymTagId = freezed,Object? gymTagName = freezed,Object? poll = freezed,Object? originalPostData = freezed,Object? repostedByUsername = freezed,Object? repostedAt = freezed,Object? repostGym = freezed,Object? createdAt = null,Object? updatedAt = freezed,}) {
  return _then(_Post(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as AuthorData,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,mediaUrls: null == mediaUrls ? _self._mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,media: null == media ? _self._media : media // ignore: cast_nullable_to_non_nullable
as List<PostMedia>,commentsDisabled: null == commentsDisabled ? _self.commentsDisabled : commentsDisabled // ignore: cast_nullable_to_non_nullable
as bool,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,workoutLogData: freezed == workoutLogData ? _self._workoutLogData : workoutLogData // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,locationLabel: null == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String,viewCount: null == viewCount ? _self.viewCount : viewCount // ignore: cast_nullable_to_non_nullable
as int,reactionCounts: null == reactionCounts ? _self._reactionCounts : reactionCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,userReaction: freezed == userReaction ? _self.userReaction : userReaction // ignore: cast_nullable_to_non_nullable
as String?,commentCount: null == commentCount ? _self.commentCount : commentCount // ignore: cast_nullable_to_non_nullable
as int,repostCount: null == repostCount ? _self.repostCount : repostCount // ignore: cast_nullable_to_non_nullable
as int,saveCount: null == saveCount ? _self.saveCount : saveCount // ignore: cast_nullable_to_non_nullable
as int,shareCount: null == shareCount ? _self.shareCount : shareCount // ignore: cast_nullable_to_non_nullable
as int,isRepost: null == isRepost ? _self.isRepost : isRepost // ignore: cast_nullable_to_non_nullable
as bool,isRepostedByMe: null == isRepostedByMe ? _self.isRepostedByMe : isRepostedByMe // ignore: cast_nullable_to_non_nullable
as bool,originalPostId: freezed == originalPostId ? _self.originalPostId : originalPostId // ignore: cast_nullable_to_non_nullable
as String?,quoteBody: null == quoteBody ? _self.quoteBody : quoteBody // ignore: cast_nullable_to_non_nullable
as String,reposters: null == reposters ? _self._reposters : reposters // ignore: cast_nullable_to_non_nullable
as List<ReposterData>,isSaved: null == isSaved ? _self.isSaved : isSaved // ignore: cast_nullable_to_non_nullable
as bool,isLive: null == isLive ? _self.isLive : isLive // ignore: cast_nullable_to_non_nullable
as bool,isPinned: null == isPinned ? _self.isPinned : isPinned // ignore: cast_nullable_to_non_nullable
as bool,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,moderationStatus: null == moderationStatus ? _self.moderationStatus : moderationStatus // ignore: cast_nullable_to_non_nullable
as String,tombstone: freezed == tombstone ? _self.tombstone : tombstone // ignore: cast_nullable_to_non_nullable
as PostTombstone?,aiAnalysis: freezed == aiAnalysis ? _self._aiAnalysis : aiAnalysis // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,gymTagId: freezed == gymTagId ? _self.gymTagId : gymTagId // ignore: cast_nullable_to_non_nullable
as String?,gymTagName: freezed == gymTagName ? _self.gymTagName : gymTagName // ignore: cast_nullable_to_non_nullable
as String?,poll: freezed == poll ? _self.poll : poll // ignore: cast_nullable_to_non_nullable
as Poll?,originalPostData: freezed == originalPostData ? _self.originalPostData : originalPostData // ignore: cast_nullable_to_non_nullable
as OriginalPostData?,repostedByUsername: freezed == repostedByUsername ? _self.repostedByUsername : repostedByUsername // ignore: cast_nullable_to_non_nullable
as String?,repostedAt: freezed == repostedAt ? _self.repostedAt : repostedAt // ignore: cast_nullable_to_non_nullable
as String?,repostGym: freezed == repostGym ? _self._repostGym : repostGym // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<$Res> get authorData {
  
  return $AuthorDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PostTombstoneCopyWith<$Res>? get tombstone {
    if (_self.tombstone == null) {
    return null;
  }

  return $PostTombstoneCopyWith<$Res>(_self.tombstone!, (value) {
    return _then(_self.copyWith(tombstone: value));
  });
}/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PollCopyWith<$Res>? get poll {
    if (_self.poll == null) {
    return null;
  }

  return $PollCopyWith<$Res>(_self.poll!, (value) {
    return _then(_self.copyWith(poll: value));
  });
}/// Create a copy of Post
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OriginalPostDataCopyWith<$Res>? get originalPostData {
    if (_self.originalPostData == null) {
    return null;
  }

  return $OriginalPostDataCopyWith<$Res>(_self.originalPostData!, (value) {
    return _then(_self.copyWith(originalPostData: value));
  });
}
}


/// @nodoc
mixin _$Comment {

 String get id;@JsonKey(name: 'post_id') String get postId;@JsonKey(name: 'author_data') AuthorData get authorData; String get body;@JsonKey(name: 'media_type') String get mediaType;@JsonKey(name: 'media_url') String? get mediaUrl;@JsonKey(name: 'sticker_pack') String? get stickerPack;@JsonKey(name: 'parent_id') String? get parentId;@JsonKey(name: 'is_anonymous') bool get isAnonymous;@JsonKey(name: 'reply_count') int get replyCount;@JsonKey(name: 'reaction_counts') Map<String, int> get reactionCounts;@JsonKey(name: 'user_reaction') String? get userReaction;@JsonKey(name: 'created_at') String get createdAt;@JsonKey(name: 'updated_at') String? get updatedAt;
/// Create a copy of Comment
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommentCopyWith<Comment> get copyWith => _$CommentCopyWithImpl<Comment>(this as Comment, _$identity);

  /// Serializes this Comment to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Comment&&(identical(other.id, id) || other.id == id)&&(identical(other.postId, postId) || other.postId == postId)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.stickerPack, stickerPack) || other.stickerPack == stickerPack)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&(identical(other.replyCount, replyCount) || other.replyCount == replyCount)&&const DeepCollectionEquality().equals(other.reactionCounts, reactionCounts)&&(identical(other.userReaction, userReaction) || other.userReaction == userReaction)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,postId,authorData,body,mediaType,mediaUrl,stickerPack,parentId,isAnonymous,replyCount,const DeepCollectionEquality().hash(reactionCounts),userReaction,createdAt,updatedAt);

@override
String toString() {
  return 'Comment(id: $id, postId: $postId, authorData: $authorData, body: $body, mediaType: $mediaType, mediaUrl: $mediaUrl, stickerPack: $stickerPack, parentId: $parentId, isAnonymous: $isAnonymous, replyCount: $replyCount, reactionCounts: $reactionCounts, userReaction: $userReaction, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class $CommentCopyWith<$Res>  {
  factory $CommentCopyWith(Comment value, $Res Function(Comment) _then) = _$CommentCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'post_id') String postId,@JsonKey(name: 'author_data') AuthorData authorData, String body,@JsonKey(name: 'media_type') String mediaType,@JsonKey(name: 'media_url') String? mediaUrl,@JsonKey(name: 'sticker_pack') String? stickerPack,@JsonKey(name: 'parent_id') String? parentId,@JsonKey(name: 'is_anonymous') bool isAnonymous,@JsonKey(name: 'reply_count') int replyCount,@JsonKey(name: 'reaction_counts') Map<String, int> reactionCounts,@JsonKey(name: 'user_reaction') String? userReaction,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'updated_at') String? updatedAt
});


$AuthorDataCopyWith<$Res> get authorData;

}
/// @nodoc
class _$CommentCopyWithImpl<$Res>
    implements $CommentCopyWith<$Res> {
  _$CommentCopyWithImpl(this._self, this._then);

  final Comment _self;
  final $Res Function(Comment) _then;

/// Create a copy of Comment
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? postId = null,Object? authorData = null,Object? body = null,Object? mediaType = null,Object? mediaUrl = freezed,Object? stickerPack = freezed,Object? parentId = freezed,Object? isAnonymous = null,Object? replyCount = null,Object? reactionCounts = null,Object? userReaction = freezed,Object? createdAt = null,Object? updatedAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,postId: null == postId ? _self.postId : postId // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as AuthorData,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: freezed == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String?,stickerPack: freezed == stickerPack ? _self.stickerPack : stickerPack // ignore: cast_nullable_to_non_nullable
as String?,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,replyCount: null == replyCount ? _self.replyCount : replyCount // ignore: cast_nullable_to_non_nullable
as int,reactionCounts: null == reactionCounts ? _self.reactionCounts : reactionCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,userReaction: freezed == userReaction ? _self.userReaction : userReaction // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of Comment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<$Res> get authorData {
  
  return $AuthorDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}
}


/// Adds pattern-matching-related methods to [Comment].
extension CommentPatterns on Comment {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Comment value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Comment() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Comment value)  $default,){
final _that = this;
switch (_that) {
case _Comment():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Comment value)?  $default,){
final _that = this;
switch (_that) {
case _Comment() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'post_id')  String postId, @JsonKey(name: 'author_data')  AuthorData authorData,  String body, @JsonKey(name: 'media_type')  String mediaType, @JsonKey(name: 'media_url')  String? mediaUrl, @JsonKey(name: 'sticker_pack')  String? stickerPack, @JsonKey(name: 'parent_id')  String? parentId, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'reply_count')  int replyCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'updated_at')  String? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Comment() when $default != null:
return $default(_that.id,_that.postId,_that.authorData,_that.body,_that.mediaType,_that.mediaUrl,_that.stickerPack,_that.parentId,_that.isAnonymous,_that.replyCount,_that.reactionCounts,_that.userReaction,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'post_id')  String postId, @JsonKey(name: 'author_data')  AuthorData authorData,  String body, @JsonKey(name: 'media_type')  String mediaType, @JsonKey(name: 'media_url')  String? mediaUrl, @JsonKey(name: 'sticker_pack')  String? stickerPack, @JsonKey(name: 'parent_id')  String? parentId, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'reply_count')  int replyCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'updated_at')  String? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _Comment():
return $default(_that.id,_that.postId,_that.authorData,_that.body,_that.mediaType,_that.mediaUrl,_that.stickerPack,_that.parentId,_that.isAnonymous,_that.replyCount,_that.reactionCounts,_that.userReaction,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'post_id')  String postId, @JsonKey(name: 'author_data')  AuthorData authorData,  String body, @JsonKey(name: 'media_type')  String mediaType, @JsonKey(name: 'media_url')  String? mediaUrl, @JsonKey(name: 'sticker_pack')  String? stickerPack, @JsonKey(name: 'parent_id')  String? parentId, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'reply_count')  int replyCount, @JsonKey(name: 'reaction_counts')  Map<String, int> reactionCounts, @JsonKey(name: 'user_reaction')  String? userReaction, @JsonKey(name: 'created_at')  String createdAt, @JsonKey(name: 'updated_at')  String? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _Comment() when $default != null:
return $default(_that.id,_that.postId,_that.authorData,_that.body,_that.mediaType,_that.mediaUrl,_that.stickerPack,_that.parentId,_that.isAnonymous,_that.replyCount,_that.reactionCounts,_that.userReaction,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Comment implements Comment {
  const _Comment({required this.id, @JsonKey(name: 'post_id') required this.postId, @JsonKey(name: 'author_data') required this.authorData, required this.body, @JsonKey(name: 'media_type') this.mediaType = 'text', @JsonKey(name: 'media_url') this.mediaUrl, @JsonKey(name: 'sticker_pack') this.stickerPack, @JsonKey(name: 'parent_id') this.parentId, @JsonKey(name: 'is_anonymous') this.isAnonymous = false, @JsonKey(name: 'reply_count') this.replyCount = 0, @JsonKey(name: 'reaction_counts') final  Map<String, int> reactionCounts = const <String, int>{}, @JsonKey(name: 'user_reaction') this.userReaction, @JsonKey(name: 'created_at') required this.createdAt, @JsonKey(name: 'updated_at') this.updatedAt}): _reactionCounts = reactionCounts;
  factory _Comment.fromJson(Map<String, dynamic> json) => _$CommentFromJson(json);

@override final  String id;
@override@JsonKey(name: 'post_id') final  String postId;
@override@JsonKey(name: 'author_data') final  AuthorData authorData;
@override final  String body;
@override@JsonKey(name: 'media_type') final  String mediaType;
@override@JsonKey(name: 'media_url') final  String? mediaUrl;
@override@JsonKey(name: 'sticker_pack') final  String? stickerPack;
@override@JsonKey(name: 'parent_id') final  String? parentId;
@override@JsonKey(name: 'is_anonymous') final  bool isAnonymous;
@override@JsonKey(name: 'reply_count') final  int replyCount;
 final  Map<String, int> _reactionCounts;
@override@JsonKey(name: 'reaction_counts') Map<String, int> get reactionCounts {
  if (_reactionCounts is EqualUnmodifiableMapView) return _reactionCounts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_reactionCounts);
}

@override@JsonKey(name: 'user_reaction') final  String? userReaction;
@override@JsonKey(name: 'created_at') final  String createdAt;
@override@JsonKey(name: 'updated_at') final  String? updatedAt;

/// Create a copy of Comment
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommentCopyWith<_Comment> get copyWith => __$CommentCopyWithImpl<_Comment>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Comment&&(identical(other.id, id) || other.id == id)&&(identical(other.postId, postId) || other.postId == postId)&&(identical(other.authorData, authorData) || other.authorData == authorData)&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.stickerPack, stickerPack) || other.stickerPack == stickerPack)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&(identical(other.replyCount, replyCount) || other.replyCount == replyCount)&&const DeepCollectionEquality().equals(other._reactionCounts, _reactionCounts)&&(identical(other.userReaction, userReaction) || other.userReaction == userReaction)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,postId,authorData,body,mediaType,mediaUrl,stickerPack,parentId,isAnonymous,replyCount,const DeepCollectionEquality().hash(_reactionCounts),userReaction,createdAt,updatedAt);

@override
String toString() {
  return 'Comment(id: $id, postId: $postId, authorData: $authorData, body: $body, mediaType: $mediaType, mediaUrl: $mediaUrl, stickerPack: $stickerPack, parentId: $parentId, isAnonymous: $isAnonymous, replyCount: $replyCount, reactionCounts: $reactionCounts, userReaction: $userReaction, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$CommentCopyWith<$Res> implements $CommentCopyWith<$Res> {
  factory _$CommentCopyWith(_Comment value, $Res Function(_Comment) _then) = __$CommentCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'post_id') String postId,@JsonKey(name: 'author_data') AuthorData authorData, String body,@JsonKey(name: 'media_type') String mediaType,@JsonKey(name: 'media_url') String? mediaUrl,@JsonKey(name: 'sticker_pack') String? stickerPack,@JsonKey(name: 'parent_id') String? parentId,@JsonKey(name: 'is_anonymous') bool isAnonymous,@JsonKey(name: 'reply_count') int replyCount,@JsonKey(name: 'reaction_counts') Map<String, int> reactionCounts,@JsonKey(name: 'user_reaction') String? userReaction,@JsonKey(name: 'created_at') String createdAt,@JsonKey(name: 'updated_at') String? updatedAt
});


@override $AuthorDataCopyWith<$Res> get authorData;

}
/// @nodoc
class __$CommentCopyWithImpl<$Res>
    implements _$CommentCopyWith<$Res> {
  __$CommentCopyWithImpl(this._self, this._then);

  final _Comment _self;
  final $Res Function(_Comment) _then;

/// Create a copy of Comment
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? postId = null,Object? authorData = null,Object? body = null,Object? mediaType = null,Object? mediaUrl = freezed,Object? stickerPack = freezed,Object? parentId = freezed,Object? isAnonymous = null,Object? replyCount = null,Object? reactionCounts = null,Object? userReaction = freezed,Object? createdAt = null,Object? updatedAt = freezed,}) {
  return _then(_Comment(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,postId: null == postId ? _self.postId : postId // ignore: cast_nullable_to_non_nullable
as String,authorData: null == authorData ? _self.authorData : authorData // ignore: cast_nullable_to_non_nullable
as AuthorData,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: freezed == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String?,stickerPack: freezed == stickerPack ? _self.stickerPack : stickerPack // ignore: cast_nullable_to_non_nullable
as String?,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,replyCount: null == replyCount ? _self.replyCount : replyCount // ignore: cast_nullable_to_non_nullable
as int,reactionCounts: null == reactionCounts ? _self._reactionCounts : reactionCounts // ignore: cast_nullable_to_non_nullable
as Map<String, int>,userReaction: freezed == userReaction ? _self.userReaction : userReaction // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of Comment
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$AuthorDataCopyWith<$Res> get authorData {
  
  return $AuthorDataCopyWith<$Res>(_self.authorData, (value) {
    return _then(_self.copyWith(authorData: value));
  });
}
}


/// @nodoc
mixin _$FeedFilter {

 String get tab; String? get cursor;
/// Create a copy of FeedFilter
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FeedFilterCopyWith<FeedFilter> get copyWith => _$FeedFilterCopyWithImpl<FeedFilter>(this as FeedFilter, _$identity);

  /// Serializes this FeedFilter to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FeedFilter&&(identical(other.tab, tab) || other.tab == tab)&&(identical(other.cursor, cursor) || other.cursor == cursor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,tab,cursor);

@override
String toString() {
  return 'FeedFilter(tab: $tab, cursor: $cursor)';
}


}

/// @nodoc
abstract mixin class $FeedFilterCopyWith<$Res>  {
  factory $FeedFilterCopyWith(FeedFilter value, $Res Function(FeedFilter) _then) = _$FeedFilterCopyWithImpl;
@useResult
$Res call({
 String tab, String? cursor
});




}
/// @nodoc
class _$FeedFilterCopyWithImpl<$Res>
    implements $FeedFilterCopyWith<$Res> {
  _$FeedFilterCopyWithImpl(this._self, this._then);

  final FeedFilter _self;
  final $Res Function(FeedFilter) _then;

/// Create a copy of FeedFilter
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? tab = null,Object? cursor = freezed,}) {
  return _then(_self.copyWith(
tab: null == tab ? _self.tab : tab // ignore: cast_nullable_to_non_nullable
as String,cursor: freezed == cursor ? _self.cursor : cursor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [FeedFilter].
extension FeedFilterPatterns on FeedFilter {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FeedFilter value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FeedFilter() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FeedFilter value)  $default,){
final _that = this;
switch (_that) {
case _FeedFilter():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FeedFilter value)?  $default,){
final _that = this;
switch (_that) {
case _FeedFilter() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String tab,  String? cursor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FeedFilter() when $default != null:
return $default(_that.tab,_that.cursor);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String tab,  String? cursor)  $default,) {final _that = this;
switch (_that) {
case _FeedFilter():
return $default(_that.tab,_that.cursor);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String tab,  String? cursor)?  $default,) {final _that = this;
switch (_that) {
case _FeedFilter() when $default != null:
return $default(_that.tab,_that.cursor);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FeedFilter implements FeedFilter {
  const _FeedFilter({this.tab = 'for_you', this.cursor});
  factory _FeedFilter.fromJson(Map<String, dynamic> json) => _$FeedFilterFromJson(json);

@override@JsonKey() final  String tab;
@override final  String? cursor;

/// Create a copy of FeedFilter
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FeedFilterCopyWith<_FeedFilter> get copyWith => __$FeedFilterCopyWithImpl<_FeedFilter>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FeedFilterToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FeedFilter&&(identical(other.tab, tab) || other.tab == tab)&&(identical(other.cursor, cursor) || other.cursor == cursor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,tab,cursor);

@override
String toString() {
  return 'FeedFilter(tab: $tab, cursor: $cursor)';
}


}

/// @nodoc
abstract mixin class _$FeedFilterCopyWith<$Res> implements $FeedFilterCopyWith<$Res> {
  factory _$FeedFilterCopyWith(_FeedFilter value, $Res Function(_FeedFilter) _then) = __$FeedFilterCopyWithImpl;
@override @useResult
$Res call({
 String tab, String? cursor
});




}
/// @nodoc
class __$FeedFilterCopyWithImpl<$Res>
    implements _$FeedFilterCopyWith<$Res> {
  __$FeedFilterCopyWithImpl(this._self, this._then);

  final _FeedFilter _self;
  final $Res Function(_FeedFilter) _then;

/// Create a copy of FeedFilter
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? tab = null,Object? cursor = freezed,}) {
  return _then(_FeedFilter(
tab: null == tab ? _self.tab : tab // ignore: cast_nullable_to_non_nullable
as String,cursor: freezed == cursor ? _self.cursor : cursor // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$CreatePostPayload {

@JsonKey(name: 'post_type') String get postType; String? get body; String get visibility;@JsonKey(name: 'content_rating') String get contentRating;@JsonKey(name: 'gym_tag') String? get gymTag;@JsonKey(name: 'location_label') String? get locationLabel;@JsonKey(name: 'media_urls') List<String> get mediaUrls; List<String> get tags;@JsonKey(name: 'is_anonymous') bool get isAnonymous;@JsonKey(name: 'poll_question') String? get pollQuestion;@JsonKey(name: 'poll_options') List<String> get pollOptions;@JsonKey(name: 'poll_closes_at') String? get pollClosesAt;@JsonKey(name: 'poll_allow_multiple') bool get pollAllowMultiple;@JsonKey(name: 'mentioned_users') List<String> get mentionedUsers;
/// Create a copy of CreatePostPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CreatePostPayloadCopyWith<CreatePostPayload> get copyWith => _$CreatePostPayloadCopyWithImpl<CreatePostPayload>(this as CreatePostPayload, _$identity);

  /// Serializes this CreatePostPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreatePostPayload&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.body, body) || other.body == body)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.gymTag, gymTag) || other.gymTag == gymTag)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&const DeepCollectionEquality().equals(other.mediaUrls, mediaUrls)&&const DeepCollectionEquality().equals(other.tags, tags)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&(identical(other.pollQuestion, pollQuestion) || other.pollQuestion == pollQuestion)&&const DeepCollectionEquality().equals(other.pollOptions, pollOptions)&&(identical(other.pollClosesAt, pollClosesAt) || other.pollClosesAt == pollClosesAt)&&(identical(other.pollAllowMultiple, pollAllowMultiple) || other.pollAllowMultiple == pollAllowMultiple)&&const DeepCollectionEquality().equals(other.mentionedUsers, mentionedUsers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,postType,body,visibility,contentRating,gymTag,locationLabel,const DeepCollectionEquality().hash(mediaUrls),const DeepCollectionEquality().hash(tags),isAnonymous,pollQuestion,const DeepCollectionEquality().hash(pollOptions),pollClosesAt,pollAllowMultiple,const DeepCollectionEquality().hash(mentionedUsers));

@override
String toString() {
  return 'CreatePostPayload(postType: $postType, body: $body, visibility: $visibility, contentRating: $contentRating, gymTag: $gymTag, locationLabel: $locationLabel, mediaUrls: $mediaUrls, tags: $tags, isAnonymous: $isAnonymous, pollQuestion: $pollQuestion, pollOptions: $pollOptions, pollClosesAt: $pollClosesAt, pollAllowMultiple: $pollAllowMultiple, mentionedUsers: $mentionedUsers)';
}


}

/// @nodoc
abstract mixin class $CreatePostPayloadCopyWith<$Res>  {
  factory $CreatePostPayloadCopyWith(CreatePostPayload value, $Res Function(CreatePostPayload) _then) = _$CreatePostPayloadCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'post_type') String postType, String? body, String visibility,@JsonKey(name: 'content_rating') String contentRating,@JsonKey(name: 'gym_tag') String? gymTag,@JsonKey(name: 'location_label') String? locationLabel,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<String> tags,@JsonKey(name: 'is_anonymous') bool isAnonymous,@JsonKey(name: 'poll_question') String? pollQuestion,@JsonKey(name: 'poll_options') List<String> pollOptions,@JsonKey(name: 'poll_closes_at') String? pollClosesAt,@JsonKey(name: 'poll_allow_multiple') bool pollAllowMultiple,@JsonKey(name: 'mentioned_users') List<String> mentionedUsers
});




}
/// @nodoc
class _$CreatePostPayloadCopyWithImpl<$Res>
    implements $CreatePostPayloadCopyWith<$Res> {
  _$CreatePostPayloadCopyWithImpl(this._self, this._then);

  final CreatePostPayload _self;
  final $Res Function(CreatePostPayload) _then;

/// Create a copy of CreatePostPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? postType = null,Object? body = freezed,Object? visibility = null,Object? contentRating = null,Object? gymTag = freezed,Object? locationLabel = freezed,Object? mediaUrls = null,Object? tags = null,Object? isAnonymous = null,Object? pollQuestion = freezed,Object? pollOptions = null,Object? pollClosesAt = freezed,Object? pollAllowMultiple = null,Object? mentionedUsers = null,}) {
  return _then(_self.copyWith(
postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,gymTag: freezed == gymTag ? _self.gymTag : gymTag // ignore: cast_nullable_to_non_nullable
as String?,locationLabel: freezed == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String?,mediaUrls: null == mediaUrls ? _self.mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,pollQuestion: freezed == pollQuestion ? _self.pollQuestion : pollQuestion // ignore: cast_nullable_to_non_nullable
as String?,pollOptions: null == pollOptions ? _self.pollOptions : pollOptions // ignore: cast_nullable_to_non_nullable
as List<String>,pollClosesAt: freezed == pollClosesAt ? _self.pollClosesAt : pollClosesAt // ignore: cast_nullable_to_non_nullable
as String?,pollAllowMultiple: null == pollAllowMultiple ? _self.pollAllowMultiple : pollAllowMultiple // ignore: cast_nullable_to_non_nullable
as bool,mentionedUsers: null == mentionedUsers ? _self.mentionedUsers : mentionedUsers // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [CreatePostPayload].
extension CreatePostPayloadPatterns on CreatePostPayload {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CreatePostPayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CreatePostPayload() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CreatePostPayload value)  $default,){
final _that = this;
switch (_that) {
case _CreatePostPayload():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CreatePostPayload value)?  $default,){
final _that = this;
switch (_that) {
case _CreatePostPayload() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'post_type')  String postType,  String? body,  String visibility, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'gym_tag')  String? gymTag, @JsonKey(name: 'location_label')  String? locationLabel, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<String> tags, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'poll_question')  String? pollQuestion, @JsonKey(name: 'poll_options')  List<String> pollOptions, @JsonKey(name: 'poll_closes_at')  String? pollClosesAt, @JsonKey(name: 'poll_allow_multiple')  bool pollAllowMultiple, @JsonKey(name: 'mentioned_users')  List<String> mentionedUsers)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CreatePostPayload() when $default != null:
return $default(_that.postType,_that.body,_that.visibility,_that.contentRating,_that.gymTag,_that.locationLabel,_that.mediaUrls,_that.tags,_that.isAnonymous,_that.pollQuestion,_that.pollOptions,_that.pollClosesAt,_that.pollAllowMultiple,_that.mentionedUsers);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'post_type')  String postType,  String? body,  String visibility, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'gym_tag')  String? gymTag, @JsonKey(name: 'location_label')  String? locationLabel, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<String> tags, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'poll_question')  String? pollQuestion, @JsonKey(name: 'poll_options')  List<String> pollOptions, @JsonKey(name: 'poll_closes_at')  String? pollClosesAt, @JsonKey(name: 'poll_allow_multiple')  bool pollAllowMultiple, @JsonKey(name: 'mentioned_users')  List<String> mentionedUsers)  $default,) {final _that = this;
switch (_that) {
case _CreatePostPayload():
return $default(_that.postType,_that.body,_that.visibility,_that.contentRating,_that.gymTag,_that.locationLabel,_that.mediaUrls,_that.tags,_that.isAnonymous,_that.pollQuestion,_that.pollOptions,_that.pollClosesAt,_that.pollAllowMultiple,_that.mentionedUsers);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'post_type')  String postType,  String? body,  String visibility, @JsonKey(name: 'content_rating')  String contentRating, @JsonKey(name: 'gym_tag')  String? gymTag, @JsonKey(name: 'location_label')  String? locationLabel, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<String> tags, @JsonKey(name: 'is_anonymous')  bool isAnonymous, @JsonKey(name: 'poll_question')  String? pollQuestion, @JsonKey(name: 'poll_options')  List<String> pollOptions, @JsonKey(name: 'poll_closes_at')  String? pollClosesAt, @JsonKey(name: 'poll_allow_multiple')  bool pollAllowMultiple, @JsonKey(name: 'mentioned_users')  List<String> mentionedUsers)?  $default,) {final _that = this;
switch (_that) {
case _CreatePostPayload() when $default != null:
return $default(_that.postType,_that.body,_that.visibility,_that.contentRating,_that.gymTag,_that.locationLabel,_that.mediaUrls,_that.tags,_that.isAnonymous,_that.pollQuestion,_that.pollOptions,_that.pollClosesAt,_that.pollAllowMultiple,_that.mentionedUsers);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CreatePostPayload implements CreatePostPayload {
  const _CreatePostPayload({@JsonKey(name: 'post_type') required this.postType, this.body, this.visibility = 'public', @JsonKey(name: 'content_rating') this.contentRating = 'general', @JsonKey(name: 'gym_tag') this.gymTag, @JsonKey(name: 'location_label') this.locationLabel, @JsonKey(name: 'media_urls') final  List<String> mediaUrls = const <String>[], final  List<String> tags = const <String>[], @JsonKey(name: 'is_anonymous') this.isAnonymous = false, @JsonKey(name: 'poll_question') this.pollQuestion, @JsonKey(name: 'poll_options') final  List<String> pollOptions = const <String>[], @JsonKey(name: 'poll_closes_at') this.pollClosesAt, @JsonKey(name: 'poll_allow_multiple') this.pollAllowMultiple = false, @JsonKey(name: 'mentioned_users') final  List<String> mentionedUsers = const <String>[]}): _mediaUrls = mediaUrls,_tags = tags,_pollOptions = pollOptions,_mentionedUsers = mentionedUsers;
  factory _CreatePostPayload.fromJson(Map<String, dynamic> json) => _$CreatePostPayloadFromJson(json);

@override@JsonKey(name: 'post_type') final  String postType;
@override final  String? body;
@override@JsonKey() final  String visibility;
@override@JsonKey(name: 'content_rating') final  String contentRating;
@override@JsonKey(name: 'gym_tag') final  String? gymTag;
@override@JsonKey(name: 'location_label') final  String? locationLabel;
 final  List<String> _mediaUrls;
@override@JsonKey(name: 'media_urls') List<String> get mediaUrls {
  if (_mediaUrls is EqualUnmodifiableListView) return _mediaUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mediaUrls);
}

 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey(name: 'is_anonymous') final  bool isAnonymous;
@override@JsonKey(name: 'poll_question') final  String? pollQuestion;
 final  List<String> _pollOptions;
@override@JsonKey(name: 'poll_options') List<String> get pollOptions {
  if (_pollOptions is EqualUnmodifiableListView) return _pollOptions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_pollOptions);
}

@override@JsonKey(name: 'poll_closes_at') final  String? pollClosesAt;
@override@JsonKey(name: 'poll_allow_multiple') final  bool pollAllowMultiple;
 final  List<String> _mentionedUsers;
@override@JsonKey(name: 'mentioned_users') List<String> get mentionedUsers {
  if (_mentionedUsers is EqualUnmodifiableListView) return _mentionedUsers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mentionedUsers);
}


/// Create a copy of CreatePostPayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CreatePostPayloadCopyWith<_CreatePostPayload> get copyWith => __$CreatePostPayloadCopyWithImpl<_CreatePostPayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CreatePostPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreatePostPayload&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.body, body) || other.body == body)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.contentRating, contentRating) || other.contentRating == contentRating)&&(identical(other.gymTag, gymTag) || other.gymTag == gymTag)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&const DeepCollectionEquality().equals(other._mediaUrls, _mediaUrls)&&const DeepCollectionEquality().equals(other._tags, _tags)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous)&&(identical(other.pollQuestion, pollQuestion) || other.pollQuestion == pollQuestion)&&const DeepCollectionEquality().equals(other._pollOptions, _pollOptions)&&(identical(other.pollClosesAt, pollClosesAt) || other.pollClosesAt == pollClosesAt)&&(identical(other.pollAllowMultiple, pollAllowMultiple) || other.pollAllowMultiple == pollAllowMultiple)&&const DeepCollectionEquality().equals(other._mentionedUsers, _mentionedUsers));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,postType,body,visibility,contentRating,gymTag,locationLabel,const DeepCollectionEquality().hash(_mediaUrls),const DeepCollectionEquality().hash(_tags),isAnonymous,pollQuestion,const DeepCollectionEquality().hash(_pollOptions),pollClosesAt,pollAllowMultiple,const DeepCollectionEquality().hash(_mentionedUsers));

@override
String toString() {
  return 'CreatePostPayload(postType: $postType, body: $body, visibility: $visibility, contentRating: $contentRating, gymTag: $gymTag, locationLabel: $locationLabel, mediaUrls: $mediaUrls, tags: $tags, isAnonymous: $isAnonymous, pollQuestion: $pollQuestion, pollOptions: $pollOptions, pollClosesAt: $pollClosesAt, pollAllowMultiple: $pollAllowMultiple, mentionedUsers: $mentionedUsers)';
}


}

/// @nodoc
abstract mixin class _$CreatePostPayloadCopyWith<$Res> implements $CreatePostPayloadCopyWith<$Res> {
  factory _$CreatePostPayloadCopyWith(_CreatePostPayload value, $Res Function(_CreatePostPayload) _then) = __$CreatePostPayloadCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'post_type') String postType, String? body, String visibility,@JsonKey(name: 'content_rating') String contentRating,@JsonKey(name: 'gym_tag') String? gymTag,@JsonKey(name: 'location_label') String? locationLabel,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<String> tags,@JsonKey(name: 'is_anonymous') bool isAnonymous,@JsonKey(name: 'poll_question') String? pollQuestion,@JsonKey(name: 'poll_options') List<String> pollOptions,@JsonKey(name: 'poll_closes_at') String? pollClosesAt,@JsonKey(name: 'poll_allow_multiple') bool pollAllowMultiple,@JsonKey(name: 'mentioned_users') List<String> mentionedUsers
});




}
/// @nodoc
class __$CreatePostPayloadCopyWithImpl<$Res>
    implements _$CreatePostPayloadCopyWith<$Res> {
  __$CreatePostPayloadCopyWithImpl(this._self, this._then);

  final _CreatePostPayload _self;
  final $Res Function(_CreatePostPayload) _then;

/// Create a copy of CreatePostPayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? postType = null,Object? body = freezed,Object? visibility = null,Object? contentRating = null,Object? gymTag = freezed,Object? locationLabel = freezed,Object? mediaUrls = null,Object? tags = null,Object? isAnonymous = null,Object? pollQuestion = freezed,Object? pollOptions = null,Object? pollClosesAt = freezed,Object? pollAllowMultiple = null,Object? mentionedUsers = null,}) {
  return _then(_CreatePostPayload(
postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,contentRating: null == contentRating ? _self.contentRating : contentRating // ignore: cast_nullable_to_non_nullable
as String,gymTag: freezed == gymTag ? _self.gymTag : gymTag // ignore: cast_nullable_to_non_nullable
as String?,locationLabel: freezed == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String?,mediaUrls: null == mediaUrls ? _self._mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,pollQuestion: freezed == pollQuestion ? _self.pollQuestion : pollQuestion // ignore: cast_nullable_to_non_nullable
as String?,pollOptions: null == pollOptions ? _self._pollOptions : pollOptions // ignore: cast_nullable_to_non_nullable
as List<String>,pollClosesAt: freezed == pollClosesAt ? _self.pollClosesAt : pollClosesAt // ignore: cast_nullable_to_non_nullable
as String?,pollAllowMultiple: null == pollAllowMultiple ? _self.pollAllowMultiple : pollAllowMultiple // ignore: cast_nullable_to_non_nullable
as bool,mentionedUsers: null == mentionedUsers ? _self._mentionedUsers : mentionedUsers // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$ReactionInput {

@JsonKey(name: 'reaction_type') String get reactionType;
/// Create a copy of ReactionInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReactionInputCopyWith<ReactionInput> get copyWith => _$ReactionInputCopyWithImpl<ReactionInput>(this as ReactionInput, _$identity);

  /// Serializes this ReactionInput to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReactionInput&&(identical(other.reactionType, reactionType) || other.reactionType == reactionType));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,reactionType);

@override
String toString() {
  return 'ReactionInput(reactionType: $reactionType)';
}


}

/// @nodoc
abstract mixin class $ReactionInputCopyWith<$Res>  {
  factory $ReactionInputCopyWith(ReactionInput value, $Res Function(ReactionInput) _then) = _$ReactionInputCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'reaction_type') String reactionType
});




}
/// @nodoc
class _$ReactionInputCopyWithImpl<$Res>
    implements $ReactionInputCopyWith<$Res> {
  _$ReactionInputCopyWithImpl(this._self, this._then);

  final ReactionInput _self;
  final $Res Function(ReactionInput) _then;

/// Create a copy of ReactionInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? reactionType = null,}) {
  return _then(_self.copyWith(
reactionType: null == reactionType ? _self.reactionType : reactionType // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ReactionInput].
extension ReactionInputPatterns on ReactionInput {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReactionInput value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReactionInput() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReactionInput value)  $default,){
final _that = this;
switch (_that) {
case _ReactionInput():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReactionInput value)?  $default,){
final _that = this;
switch (_that) {
case _ReactionInput() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'reaction_type')  String reactionType)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReactionInput() when $default != null:
return $default(_that.reactionType);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'reaction_type')  String reactionType)  $default,) {final _that = this;
switch (_that) {
case _ReactionInput():
return $default(_that.reactionType);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'reaction_type')  String reactionType)?  $default,) {final _that = this;
switch (_that) {
case _ReactionInput() when $default != null:
return $default(_that.reactionType);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReactionInput implements ReactionInput {
  const _ReactionInput({@JsonKey(name: 'reaction_type') required this.reactionType});
  factory _ReactionInput.fromJson(Map<String, dynamic> json) => _$ReactionInputFromJson(json);

@override@JsonKey(name: 'reaction_type') final  String reactionType;

/// Create a copy of ReactionInput
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReactionInputCopyWith<_ReactionInput> get copyWith => __$ReactionInputCopyWithImpl<_ReactionInput>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReactionInputToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReactionInput&&(identical(other.reactionType, reactionType) || other.reactionType == reactionType));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,reactionType);

@override
String toString() {
  return 'ReactionInput(reactionType: $reactionType)';
}


}

/// @nodoc
abstract mixin class _$ReactionInputCopyWith<$Res> implements $ReactionInputCopyWith<$Res> {
  factory _$ReactionInputCopyWith(_ReactionInput value, $Res Function(_ReactionInput) _then) = __$ReactionInputCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'reaction_type') String reactionType
});




}
/// @nodoc
class __$ReactionInputCopyWithImpl<$Res>
    implements _$ReactionInputCopyWith<$Res> {
  __$ReactionInputCopyWithImpl(this._self, this._then);

  final _ReactionInput _self;
  final $Res Function(_ReactionInput) _then;

/// Create a copy of ReactionInput
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? reactionType = null,}) {
  return _then(_ReactionInput(
reactionType: null == reactionType ? _self.reactionType : reactionType // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$CommentCreateInput {

 String? get body;@JsonKey(name: 'media_type') String get mediaType;@JsonKey(name: 'media_url') String? get mediaUrl;@JsonKey(name: 'sticker_pack') String? get stickerPack;@JsonKey(name: 'parent_id') String? get parentId;@JsonKey(name: 'is_anonymous') bool get isAnonymous;
/// Create a copy of CommentCreateInput
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommentCreateInputCopyWith<CommentCreateInput> get copyWith => _$CommentCreateInputCopyWithImpl<CommentCreateInput>(this as CommentCreateInput, _$identity);

  /// Serializes this CommentCreateInput to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CommentCreateInput&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.stickerPack, stickerPack) || other.stickerPack == stickerPack)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,body,mediaType,mediaUrl,stickerPack,parentId,isAnonymous);

@override
String toString() {
  return 'CommentCreateInput(body: $body, mediaType: $mediaType, mediaUrl: $mediaUrl, stickerPack: $stickerPack, parentId: $parentId, isAnonymous: $isAnonymous)';
}


}

/// @nodoc
abstract mixin class $CommentCreateInputCopyWith<$Res>  {
  factory $CommentCreateInputCopyWith(CommentCreateInput value, $Res Function(CommentCreateInput) _then) = _$CommentCreateInputCopyWithImpl;
@useResult
$Res call({
 String? body,@JsonKey(name: 'media_type') String mediaType,@JsonKey(name: 'media_url') String? mediaUrl,@JsonKey(name: 'sticker_pack') String? stickerPack,@JsonKey(name: 'parent_id') String? parentId,@JsonKey(name: 'is_anonymous') bool isAnonymous
});




}
/// @nodoc
class _$CommentCreateInputCopyWithImpl<$Res>
    implements $CommentCreateInputCopyWith<$Res> {
  _$CommentCreateInputCopyWithImpl(this._self, this._then);

  final CommentCreateInput _self;
  final $Res Function(CommentCreateInput) _then;

/// Create a copy of CommentCreateInput
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? body = freezed,Object? mediaType = null,Object? mediaUrl = freezed,Object? stickerPack = freezed,Object? parentId = freezed,Object? isAnonymous = null,}) {
  return _then(_self.copyWith(
body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: freezed == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String?,stickerPack: freezed == stickerPack ? _self.stickerPack : stickerPack // ignore: cast_nullable_to_non_nullable
as String?,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [CommentCreateInput].
extension CommentCreateInputPatterns on CommentCreateInput {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CommentCreateInput value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CommentCreateInput() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CommentCreateInput value)  $default,){
final _that = this;
switch (_that) {
case _CommentCreateInput():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CommentCreateInput value)?  $default,){
final _that = this;
switch (_that) {
case _CommentCreateInput() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? body, @JsonKey(name: 'media_type')  String mediaType, @JsonKey(name: 'media_url')  String? mediaUrl, @JsonKey(name: 'sticker_pack')  String? stickerPack, @JsonKey(name: 'parent_id')  String? parentId, @JsonKey(name: 'is_anonymous')  bool isAnonymous)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CommentCreateInput() when $default != null:
return $default(_that.body,_that.mediaType,_that.mediaUrl,_that.stickerPack,_that.parentId,_that.isAnonymous);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? body, @JsonKey(name: 'media_type')  String mediaType, @JsonKey(name: 'media_url')  String? mediaUrl, @JsonKey(name: 'sticker_pack')  String? stickerPack, @JsonKey(name: 'parent_id')  String? parentId, @JsonKey(name: 'is_anonymous')  bool isAnonymous)  $default,) {final _that = this;
switch (_that) {
case _CommentCreateInput():
return $default(_that.body,_that.mediaType,_that.mediaUrl,_that.stickerPack,_that.parentId,_that.isAnonymous);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? body, @JsonKey(name: 'media_type')  String mediaType, @JsonKey(name: 'media_url')  String? mediaUrl, @JsonKey(name: 'sticker_pack')  String? stickerPack, @JsonKey(name: 'parent_id')  String? parentId, @JsonKey(name: 'is_anonymous')  bool isAnonymous)?  $default,) {final _that = this;
switch (_that) {
case _CommentCreateInput() when $default != null:
return $default(_that.body,_that.mediaType,_that.mediaUrl,_that.stickerPack,_that.parentId,_that.isAnonymous);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CommentCreateInput implements CommentCreateInput {
  const _CommentCreateInput({this.body, @JsonKey(name: 'media_type') this.mediaType = 'text', @JsonKey(name: 'media_url') this.mediaUrl, @JsonKey(name: 'sticker_pack') this.stickerPack, @JsonKey(name: 'parent_id') this.parentId, @JsonKey(name: 'is_anonymous') this.isAnonymous = false});
  factory _CommentCreateInput.fromJson(Map<String, dynamic> json) => _$CommentCreateInputFromJson(json);

@override final  String? body;
@override@JsonKey(name: 'media_type') final  String mediaType;
@override@JsonKey(name: 'media_url') final  String? mediaUrl;
@override@JsonKey(name: 'sticker_pack') final  String? stickerPack;
@override@JsonKey(name: 'parent_id') final  String? parentId;
@override@JsonKey(name: 'is_anonymous') final  bool isAnonymous;

/// Create a copy of CommentCreateInput
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommentCreateInputCopyWith<_CommentCreateInput> get copyWith => __$CommentCreateInputCopyWithImpl<_CommentCreateInput>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CommentCreateInputToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CommentCreateInput&&(identical(other.body, body) || other.body == body)&&(identical(other.mediaType, mediaType) || other.mediaType == mediaType)&&(identical(other.mediaUrl, mediaUrl) || other.mediaUrl == mediaUrl)&&(identical(other.stickerPack, stickerPack) || other.stickerPack == stickerPack)&&(identical(other.parentId, parentId) || other.parentId == parentId)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,body,mediaType,mediaUrl,stickerPack,parentId,isAnonymous);

@override
String toString() {
  return 'CommentCreateInput(body: $body, mediaType: $mediaType, mediaUrl: $mediaUrl, stickerPack: $stickerPack, parentId: $parentId, isAnonymous: $isAnonymous)';
}


}

/// @nodoc
abstract mixin class _$CommentCreateInputCopyWith<$Res> implements $CommentCreateInputCopyWith<$Res> {
  factory _$CommentCreateInputCopyWith(_CommentCreateInput value, $Res Function(_CommentCreateInput) _then) = __$CommentCreateInputCopyWithImpl;
@override @useResult
$Res call({
 String? body,@JsonKey(name: 'media_type') String mediaType,@JsonKey(name: 'media_url') String? mediaUrl,@JsonKey(name: 'sticker_pack') String? stickerPack,@JsonKey(name: 'parent_id') String? parentId,@JsonKey(name: 'is_anonymous') bool isAnonymous
});




}
/// @nodoc
class __$CommentCreateInputCopyWithImpl<$Res>
    implements _$CommentCreateInputCopyWith<$Res> {
  __$CommentCreateInputCopyWithImpl(this._self, this._then);

  final _CommentCreateInput _self;
  final $Res Function(_CommentCreateInput) _then;

/// Create a copy of CommentCreateInput
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? body = freezed,Object? mediaType = null,Object? mediaUrl = freezed,Object? stickerPack = freezed,Object? parentId = freezed,Object? isAnonymous = null,}) {
  return _then(_CommentCreateInput(
body: freezed == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String?,mediaType: null == mediaType ? _self.mediaType : mediaType // ignore: cast_nullable_to_non_nullable
as String,mediaUrl: freezed == mediaUrl ? _self.mediaUrl : mediaUrl // ignore: cast_nullable_to_non_nullable
as String?,stickerPack: freezed == stickerPack ? _self.stickerPack : stickerPack // ignore: cast_nullable_to_non_nullable
as String?,parentId: freezed == parentId ? _self.parentId : parentId // ignore: cast_nullable_to_non_nullable
as String?,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$RepostPayload {

@JsonKey(name: 'quote_body') String get quoteBody;
/// Create a copy of RepostPayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$RepostPayloadCopyWith<RepostPayload> get copyWith => _$RepostPayloadCopyWithImpl<RepostPayload>(this as RepostPayload, _$identity);

  /// Serializes this RepostPayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is RepostPayload&&(identical(other.quoteBody, quoteBody) || other.quoteBody == quoteBody));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,quoteBody);

@override
String toString() {
  return 'RepostPayload(quoteBody: $quoteBody)';
}


}

/// @nodoc
abstract mixin class $RepostPayloadCopyWith<$Res>  {
  factory $RepostPayloadCopyWith(RepostPayload value, $Res Function(RepostPayload) _then) = _$RepostPayloadCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'quote_body') String quoteBody
});




}
/// @nodoc
class _$RepostPayloadCopyWithImpl<$Res>
    implements $RepostPayloadCopyWith<$Res> {
  _$RepostPayloadCopyWithImpl(this._self, this._then);

  final RepostPayload _self;
  final $Res Function(RepostPayload) _then;

/// Create a copy of RepostPayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? quoteBody = null,}) {
  return _then(_self.copyWith(
quoteBody: null == quoteBody ? _self.quoteBody : quoteBody // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [RepostPayload].
extension RepostPayloadPatterns on RepostPayload {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _RepostPayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _RepostPayload() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _RepostPayload value)  $default,){
final _that = this;
switch (_that) {
case _RepostPayload():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _RepostPayload value)?  $default,){
final _that = this;
switch (_that) {
case _RepostPayload() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'quote_body')  String quoteBody)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _RepostPayload() when $default != null:
return $default(_that.quoteBody);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'quote_body')  String quoteBody)  $default,) {final _that = this;
switch (_that) {
case _RepostPayload():
return $default(_that.quoteBody);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'quote_body')  String quoteBody)?  $default,) {final _that = this;
switch (_that) {
case _RepostPayload() when $default != null:
return $default(_that.quoteBody);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _RepostPayload implements RepostPayload {
  const _RepostPayload({@JsonKey(name: 'quote_body') this.quoteBody = ''});
  factory _RepostPayload.fromJson(Map<String, dynamic> json) => _$RepostPayloadFromJson(json);

@override@JsonKey(name: 'quote_body') final  String quoteBody;

/// Create a copy of RepostPayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$RepostPayloadCopyWith<_RepostPayload> get copyWith => __$RepostPayloadCopyWithImpl<_RepostPayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$RepostPayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _RepostPayload&&(identical(other.quoteBody, quoteBody) || other.quoteBody == quoteBody));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,quoteBody);

@override
String toString() {
  return 'RepostPayload(quoteBody: $quoteBody)';
}


}

/// @nodoc
abstract mixin class _$RepostPayloadCopyWith<$Res> implements $RepostPayloadCopyWith<$Res> {
  factory _$RepostPayloadCopyWith(_RepostPayload value, $Res Function(_RepostPayload) _then) = __$RepostPayloadCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'quote_body') String quoteBody
});




}
/// @nodoc
class __$RepostPayloadCopyWithImpl<$Res>
    implements _$RepostPayloadCopyWith<$Res> {
  __$RepostPayloadCopyWithImpl(this._self, this._then);

  final _RepostPayload _self;
  final $Res Function(_RepostPayload) _then;

/// Create a copy of RepostPayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? quoteBody = null,}) {
  return _then(_RepostPayload(
quoteBody: null == quoteBody ? _self.quoteBody : quoteBody // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$SavePayload {

 String? get collection;
/// Create a copy of SavePayload
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SavePayloadCopyWith<SavePayload> get copyWith => _$SavePayloadCopyWithImpl<SavePayload>(this as SavePayload, _$identity);

  /// Serializes this SavePayload to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SavePayload&&(identical(other.collection, collection) || other.collection == collection));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,collection);

@override
String toString() {
  return 'SavePayload(collection: $collection)';
}


}

/// @nodoc
abstract mixin class $SavePayloadCopyWith<$Res>  {
  factory $SavePayloadCopyWith(SavePayload value, $Res Function(SavePayload) _then) = _$SavePayloadCopyWithImpl;
@useResult
$Res call({
 String? collection
});




}
/// @nodoc
class _$SavePayloadCopyWithImpl<$Res>
    implements $SavePayloadCopyWith<$Res> {
  _$SavePayloadCopyWithImpl(this._self, this._then);

  final SavePayload _self;
  final $Res Function(SavePayload) _then;

/// Create a copy of SavePayload
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? collection = freezed,}) {
  return _then(_self.copyWith(
collection: freezed == collection ? _self.collection : collection // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [SavePayload].
extension SavePayloadPatterns on SavePayload {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SavePayload value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SavePayload() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SavePayload value)  $default,){
final _that = this;
switch (_that) {
case _SavePayload():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SavePayload value)?  $default,){
final _that = this;
switch (_that) {
case _SavePayload() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? collection)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SavePayload() when $default != null:
return $default(_that.collection);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? collection)  $default,) {final _that = this;
switch (_that) {
case _SavePayload():
return $default(_that.collection);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? collection)?  $default,) {final _that = this;
switch (_that) {
case _SavePayload() when $default != null:
return $default(_that.collection);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SavePayload implements SavePayload {
  const _SavePayload({this.collection});
  factory _SavePayload.fromJson(Map<String, dynamic> json) => _$SavePayloadFromJson(json);

@override final  String? collection;

/// Create a copy of SavePayload
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SavePayloadCopyWith<_SavePayload> get copyWith => __$SavePayloadCopyWithImpl<_SavePayload>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SavePayloadToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SavePayload&&(identical(other.collection, collection) || other.collection == collection));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,collection);

@override
String toString() {
  return 'SavePayload(collection: $collection)';
}


}

/// @nodoc
abstract mixin class _$SavePayloadCopyWith<$Res> implements $SavePayloadCopyWith<$Res> {
  factory _$SavePayloadCopyWith(_SavePayload value, $Res Function(_SavePayload) _then) = __$SavePayloadCopyWithImpl;
@override @useResult
$Res call({
 String? collection
});




}
/// @nodoc
class __$SavePayloadCopyWithImpl<$Res>
    implements _$SavePayloadCopyWith<$Res> {
  __$SavePayloadCopyWithImpl(this._self, this._then);

  final _SavePayload _self;
  final $Res Function(_SavePayload) _then;

/// Create a copy of SavePayload
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? collection = freezed,}) {
  return _then(_SavePayload(
collection: freezed == collection ? _self.collection : collection // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$Draft {

 String? get id;@JsonKey(name: 'post_type') String get postType; String get body; String get visibility;@JsonKey(name: 'gym_tag') String? get gymTag;@JsonKey(name: 'location_label') String get locationLabel;@JsonKey(name: 'location_lat') double? get locationLat;@JsonKey(name: 'location_lng') double? get locationLng;@JsonKey(name: 'media_urls') List<String> get mediaUrls; List<String> get tags;@JsonKey(name: 'poll_question') String get pollQuestion;@JsonKey(name: 'poll_options') List<String> get pollOptions;@JsonKey(name: 'poll_allow_multiple') bool get pollAllowMultiple;@JsonKey(name: 'poll_min_selections') int get pollMinSelections;@JsonKey(name: 'poll_max_selections') int get pollMaxSelections;@JsonKey(name: 'mentioned_user_ids') List<String> get mentionedUserIds;@JsonKey(name: 'is_anonymous') bool get isAnonymous;
/// Create a copy of Draft
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DraftCopyWith<Draft> get copyWith => _$DraftCopyWithImpl<Draft>(this as Draft, _$identity);

  /// Serializes this Draft to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Draft&&(identical(other.id, id) || other.id == id)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.body, body) || other.body == body)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.gymTag, gymTag) || other.gymTag == gymTag)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&(identical(other.locationLat, locationLat) || other.locationLat == locationLat)&&(identical(other.locationLng, locationLng) || other.locationLng == locationLng)&&const DeepCollectionEquality().equals(other.mediaUrls, mediaUrls)&&const DeepCollectionEquality().equals(other.tags, tags)&&(identical(other.pollQuestion, pollQuestion) || other.pollQuestion == pollQuestion)&&const DeepCollectionEquality().equals(other.pollOptions, pollOptions)&&(identical(other.pollAllowMultiple, pollAllowMultiple) || other.pollAllowMultiple == pollAllowMultiple)&&(identical(other.pollMinSelections, pollMinSelections) || other.pollMinSelections == pollMinSelections)&&(identical(other.pollMaxSelections, pollMaxSelections) || other.pollMaxSelections == pollMaxSelections)&&const DeepCollectionEquality().equals(other.mentionedUserIds, mentionedUserIds)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,postType,body,visibility,gymTag,locationLabel,locationLat,locationLng,const DeepCollectionEquality().hash(mediaUrls),const DeepCollectionEquality().hash(tags),pollQuestion,const DeepCollectionEquality().hash(pollOptions),pollAllowMultiple,pollMinSelections,pollMaxSelections,const DeepCollectionEquality().hash(mentionedUserIds),isAnonymous);

@override
String toString() {
  return 'Draft(id: $id, postType: $postType, body: $body, visibility: $visibility, gymTag: $gymTag, locationLabel: $locationLabel, locationLat: $locationLat, locationLng: $locationLng, mediaUrls: $mediaUrls, tags: $tags, pollQuestion: $pollQuestion, pollOptions: $pollOptions, pollAllowMultiple: $pollAllowMultiple, pollMinSelections: $pollMinSelections, pollMaxSelections: $pollMaxSelections, mentionedUserIds: $mentionedUserIds, isAnonymous: $isAnonymous)';
}


}

/// @nodoc
abstract mixin class $DraftCopyWith<$Res>  {
  factory $DraftCopyWith(Draft value, $Res Function(Draft) _then) = _$DraftCopyWithImpl;
@useResult
$Res call({
 String? id,@JsonKey(name: 'post_type') String postType, String body, String visibility,@JsonKey(name: 'gym_tag') String? gymTag,@JsonKey(name: 'location_label') String locationLabel,@JsonKey(name: 'location_lat') double? locationLat,@JsonKey(name: 'location_lng') double? locationLng,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<String> tags,@JsonKey(name: 'poll_question') String pollQuestion,@JsonKey(name: 'poll_options') List<String> pollOptions,@JsonKey(name: 'poll_allow_multiple') bool pollAllowMultiple,@JsonKey(name: 'poll_min_selections') int pollMinSelections,@JsonKey(name: 'poll_max_selections') int pollMaxSelections,@JsonKey(name: 'mentioned_user_ids') List<String> mentionedUserIds,@JsonKey(name: 'is_anonymous') bool isAnonymous
});




}
/// @nodoc
class _$DraftCopyWithImpl<$Res>
    implements $DraftCopyWith<$Res> {
  _$DraftCopyWithImpl(this._self, this._then);

  final Draft _self;
  final $Res Function(Draft) _then;

/// Create a copy of Draft
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? postType = null,Object? body = null,Object? visibility = null,Object? gymTag = freezed,Object? locationLabel = null,Object? locationLat = freezed,Object? locationLng = freezed,Object? mediaUrls = null,Object? tags = null,Object? pollQuestion = null,Object? pollOptions = null,Object? pollAllowMultiple = null,Object? pollMinSelections = null,Object? pollMaxSelections = null,Object? mentionedUserIds = null,Object? isAnonymous = null,}) {
  return _then(_self.copyWith(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,gymTag: freezed == gymTag ? _self.gymTag : gymTag // ignore: cast_nullable_to_non_nullable
as String?,locationLabel: null == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String,locationLat: freezed == locationLat ? _self.locationLat : locationLat // ignore: cast_nullable_to_non_nullable
as double?,locationLng: freezed == locationLng ? _self.locationLng : locationLng // ignore: cast_nullable_to_non_nullable
as double?,mediaUrls: null == mediaUrls ? _self.mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,pollQuestion: null == pollQuestion ? _self.pollQuestion : pollQuestion // ignore: cast_nullable_to_non_nullable
as String,pollOptions: null == pollOptions ? _self.pollOptions : pollOptions // ignore: cast_nullable_to_non_nullable
as List<String>,pollAllowMultiple: null == pollAllowMultiple ? _self.pollAllowMultiple : pollAllowMultiple // ignore: cast_nullable_to_non_nullable
as bool,pollMinSelections: null == pollMinSelections ? _self.pollMinSelections : pollMinSelections // ignore: cast_nullable_to_non_nullable
as int,pollMaxSelections: null == pollMaxSelections ? _self.pollMaxSelections : pollMaxSelections // ignore: cast_nullable_to_non_nullable
as int,mentionedUserIds: null == mentionedUserIds ? _self.mentionedUserIds : mentionedUserIds // ignore: cast_nullable_to_non_nullable
as List<String>,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Draft].
extension DraftPatterns on Draft {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Draft value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Draft() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Draft value)  $default,){
final _that = this;
switch (_that) {
case _Draft():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Draft value)?  $default,){
final _that = this;
switch (_that) {
case _Draft() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id, @JsonKey(name: 'post_type')  String postType,  String body,  String visibility, @JsonKey(name: 'gym_tag')  String? gymTag, @JsonKey(name: 'location_label')  String locationLabel, @JsonKey(name: 'location_lat')  double? locationLat, @JsonKey(name: 'location_lng')  double? locationLng, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<String> tags, @JsonKey(name: 'poll_question')  String pollQuestion, @JsonKey(name: 'poll_options')  List<String> pollOptions, @JsonKey(name: 'poll_allow_multiple')  bool pollAllowMultiple, @JsonKey(name: 'poll_min_selections')  int pollMinSelections, @JsonKey(name: 'poll_max_selections')  int pollMaxSelections, @JsonKey(name: 'mentioned_user_ids')  List<String> mentionedUserIds, @JsonKey(name: 'is_anonymous')  bool isAnonymous)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Draft() when $default != null:
return $default(_that.id,_that.postType,_that.body,_that.visibility,_that.gymTag,_that.locationLabel,_that.locationLat,_that.locationLng,_that.mediaUrls,_that.tags,_that.pollQuestion,_that.pollOptions,_that.pollAllowMultiple,_that.pollMinSelections,_that.pollMaxSelections,_that.mentionedUserIds,_that.isAnonymous);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id, @JsonKey(name: 'post_type')  String postType,  String body,  String visibility, @JsonKey(name: 'gym_tag')  String? gymTag, @JsonKey(name: 'location_label')  String locationLabel, @JsonKey(name: 'location_lat')  double? locationLat, @JsonKey(name: 'location_lng')  double? locationLng, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<String> tags, @JsonKey(name: 'poll_question')  String pollQuestion, @JsonKey(name: 'poll_options')  List<String> pollOptions, @JsonKey(name: 'poll_allow_multiple')  bool pollAllowMultiple, @JsonKey(name: 'poll_min_selections')  int pollMinSelections, @JsonKey(name: 'poll_max_selections')  int pollMaxSelections, @JsonKey(name: 'mentioned_user_ids')  List<String> mentionedUserIds, @JsonKey(name: 'is_anonymous')  bool isAnonymous)  $default,) {final _that = this;
switch (_that) {
case _Draft():
return $default(_that.id,_that.postType,_that.body,_that.visibility,_that.gymTag,_that.locationLabel,_that.locationLat,_that.locationLng,_that.mediaUrls,_that.tags,_that.pollQuestion,_that.pollOptions,_that.pollAllowMultiple,_that.pollMinSelections,_that.pollMaxSelections,_that.mentionedUserIds,_that.isAnonymous);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id, @JsonKey(name: 'post_type')  String postType,  String body,  String visibility, @JsonKey(name: 'gym_tag')  String? gymTag, @JsonKey(name: 'location_label')  String locationLabel, @JsonKey(name: 'location_lat')  double? locationLat, @JsonKey(name: 'location_lng')  double? locationLng, @JsonKey(name: 'media_urls')  List<String> mediaUrls,  List<String> tags, @JsonKey(name: 'poll_question')  String pollQuestion, @JsonKey(name: 'poll_options')  List<String> pollOptions, @JsonKey(name: 'poll_allow_multiple')  bool pollAllowMultiple, @JsonKey(name: 'poll_min_selections')  int pollMinSelections, @JsonKey(name: 'poll_max_selections')  int pollMaxSelections, @JsonKey(name: 'mentioned_user_ids')  List<String> mentionedUserIds, @JsonKey(name: 'is_anonymous')  bool isAnonymous)?  $default,) {final _that = this;
switch (_that) {
case _Draft() when $default != null:
return $default(_that.id,_that.postType,_that.body,_that.visibility,_that.gymTag,_that.locationLabel,_that.locationLat,_that.locationLng,_that.mediaUrls,_that.tags,_that.pollQuestion,_that.pollOptions,_that.pollAllowMultiple,_that.pollMinSelections,_that.pollMaxSelections,_that.mentionedUserIds,_that.isAnonymous);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Draft implements Draft {
  const _Draft({this.id, @JsonKey(name: 'post_type') this.postType = 'text', this.body = '', this.visibility = 'public', @JsonKey(name: 'gym_tag') this.gymTag, @JsonKey(name: 'location_label') this.locationLabel = '', @JsonKey(name: 'location_lat') this.locationLat, @JsonKey(name: 'location_lng') this.locationLng, @JsonKey(name: 'media_urls') final  List<String> mediaUrls = const <String>[], final  List<String> tags = const <String>[], @JsonKey(name: 'poll_question') this.pollQuestion = '', @JsonKey(name: 'poll_options') final  List<String> pollOptions = const <String>[], @JsonKey(name: 'poll_allow_multiple') this.pollAllowMultiple = false, @JsonKey(name: 'poll_min_selections') this.pollMinSelections = 1, @JsonKey(name: 'poll_max_selections') this.pollMaxSelections = 1, @JsonKey(name: 'mentioned_user_ids') final  List<String> mentionedUserIds = const <String>[], @JsonKey(name: 'is_anonymous') this.isAnonymous = false}): _mediaUrls = mediaUrls,_tags = tags,_pollOptions = pollOptions,_mentionedUserIds = mentionedUserIds;
  factory _Draft.fromJson(Map<String, dynamic> json) => _$DraftFromJson(json);

@override final  String? id;
@override@JsonKey(name: 'post_type') final  String postType;
@override@JsonKey() final  String body;
@override@JsonKey() final  String visibility;
@override@JsonKey(name: 'gym_tag') final  String? gymTag;
@override@JsonKey(name: 'location_label') final  String locationLabel;
@override@JsonKey(name: 'location_lat') final  double? locationLat;
@override@JsonKey(name: 'location_lng') final  double? locationLng;
 final  List<String> _mediaUrls;
@override@JsonKey(name: 'media_urls') List<String> get mediaUrls {
  if (_mediaUrls is EqualUnmodifiableListView) return _mediaUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mediaUrls);
}

 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey(name: 'poll_question') final  String pollQuestion;
 final  List<String> _pollOptions;
@override@JsonKey(name: 'poll_options') List<String> get pollOptions {
  if (_pollOptions is EqualUnmodifiableListView) return _pollOptions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_pollOptions);
}

@override@JsonKey(name: 'poll_allow_multiple') final  bool pollAllowMultiple;
@override@JsonKey(name: 'poll_min_selections') final  int pollMinSelections;
@override@JsonKey(name: 'poll_max_selections') final  int pollMaxSelections;
 final  List<String> _mentionedUserIds;
@override@JsonKey(name: 'mentioned_user_ids') List<String> get mentionedUserIds {
  if (_mentionedUserIds is EqualUnmodifiableListView) return _mentionedUserIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_mentionedUserIds);
}

@override@JsonKey(name: 'is_anonymous') final  bool isAnonymous;

/// Create a copy of Draft
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DraftCopyWith<_Draft> get copyWith => __$DraftCopyWithImpl<_Draft>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DraftToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Draft&&(identical(other.id, id) || other.id == id)&&(identical(other.postType, postType) || other.postType == postType)&&(identical(other.body, body) || other.body == body)&&(identical(other.visibility, visibility) || other.visibility == visibility)&&(identical(other.gymTag, gymTag) || other.gymTag == gymTag)&&(identical(other.locationLabel, locationLabel) || other.locationLabel == locationLabel)&&(identical(other.locationLat, locationLat) || other.locationLat == locationLat)&&(identical(other.locationLng, locationLng) || other.locationLng == locationLng)&&const DeepCollectionEquality().equals(other._mediaUrls, _mediaUrls)&&const DeepCollectionEquality().equals(other._tags, _tags)&&(identical(other.pollQuestion, pollQuestion) || other.pollQuestion == pollQuestion)&&const DeepCollectionEquality().equals(other._pollOptions, _pollOptions)&&(identical(other.pollAllowMultiple, pollAllowMultiple) || other.pollAllowMultiple == pollAllowMultiple)&&(identical(other.pollMinSelections, pollMinSelections) || other.pollMinSelections == pollMinSelections)&&(identical(other.pollMaxSelections, pollMaxSelections) || other.pollMaxSelections == pollMaxSelections)&&const DeepCollectionEquality().equals(other._mentionedUserIds, _mentionedUserIds)&&(identical(other.isAnonymous, isAnonymous) || other.isAnonymous == isAnonymous));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,postType,body,visibility,gymTag,locationLabel,locationLat,locationLng,const DeepCollectionEquality().hash(_mediaUrls),const DeepCollectionEquality().hash(_tags),pollQuestion,const DeepCollectionEquality().hash(_pollOptions),pollAllowMultiple,pollMinSelections,pollMaxSelections,const DeepCollectionEquality().hash(_mentionedUserIds),isAnonymous);

@override
String toString() {
  return 'Draft(id: $id, postType: $postType, body: $body, visibility: $visibility, gymTag: $gymTag, locationLabel: $locationLabel, locationLat: $locationLat, locationLng: $locationLng, mediaUrls: $mediaUrls, tags: $tags, pollQuestion: $pollQuestion, pollOptions: $pollOptions, pollAllowMultiple: $pollAllowMultiple, pollMinSelections: $pollMinSelections, pollMaxSelections: $pollMaxSelections, mentionedUserIds: $mentionedUserIds, isAnonymous: $isAnonymous)';
}


}

/// @nodoc
abstract mixin class _$DraftCopyWith<$Res> implements $DraftCopyWith<$Res> {
  factory _$DraftCopyWith(_Draft value, $Res Function(_Draft) _then) = __$DraftCopyWithImpl;
@override @useResult
$Res call({
 String? id,@JsonKey(name: 'post_type') String postType, String body, String visibility,@JsonKey(name: 'gym_tag') String? gymTag,@JsonKey(name: 'location_label') String locationLabel,@JsonKey(name: 'location_lat') double? locationLat,@JsonKey(name: 'location_lng') double? locationLng,@JsonKey(name: 'media_urls') List<String> mediaUrls, List<String> tags,@JsonKey(name: 'poll_question') String pollQuestion,@JsonKey(name: 'poll_options') List<String> pollOptions,@JsonKey(name: 'poll_allow_multiple') bool pollAllowMultiple,@JsonKey(name: 'poll_min_selections') int pollMinSelections,@JsonKey(name: 'poll_max_selections') int pollMaxSelections,@JsonKey(name: 'mentioned_user_ids') List<String> mentionedUserIds,@JsonKey(name: 'is_anonymous') bool isAnonymous
});




}
/// @nodoc
class __$DraftCopyWithImpl<$Res>
    implements _$DraftCopyWith<$Res> {
  __$DraftCopyWithImpl(this._self, this._then);

  final _Draft _self;
  final $Res Function(_Draft) _then;

/// Create a copy of Draft
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? postType = null,Object? body = null,Object? visibility = null,Object? gymTag = freezed,Object? locationLabel = null,Object? locationLat = freezed,Object? locationLng = freezed,Object? mediaUrls = null,Object? tags = null,Object? pollQuestion = null,Object? pollOptions = null,Object? pollAllowMultiple = null,Object? pollMinSelections = null,Object? pollMaxSelections = null,Object? mentionedUserIds = null,Object? isAnonymous = null,}) {
  return _then(_Draft(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,postType: null == postType ? _self.postType : postType // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,visibility: null == visibility ? _self.visibility : visibility // ignore: cast_nullable_to_non_nullable
as String,gymTag: freezed == gymTag ? _self.gymTag : gymTag // ignore: cast_nullable_to_non_nullable
as String?,locationLabel: null == locationLabel ? _self.locationLabel : locationLabel // ignore: cast_nullable_to_non_nullable
as String,locationLat: freezed == locationLat ? _self.locationLat : locationLat // ignore: cast_nullable_to_non_nullable
as double?,locationLng: freezed == locationLng ? _self.locationLng : locationLng // ignore: cast_nullable_to_non_nullable
as double?,mediaUrls: null == mediaUrls ? _self._mediaUrls : mediaUrls // ignore: cast_nullable_to_non_nullable
as List<String>,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,pollQuestion: null == pollQuestion ? _self.pollQuestion : pollQuestion // ignore: cast_nullable_to_non_nullable
as String,pollOptions: null == pollOptions ? _self._pollOptions : pollOptions // ignore: cast_nullable_to_non_nullable
as List<String>,pollAllowMultiple: null == pollAllowMultiple ? _self.pollAllowMultiple : pollAllowMultiple // ignore: cast_nullable_to_non_nullable
as bool,pollMinSelections: null == pollMinSelections ? _self.pollMinSelections : pollMinSelections // ignore: cast_nullable_to_non_nullable
as int,pollMaxSelections: null == pollMaxSelections ? _self.pollMaxSelections : pollMaxSelections // ignore: cast_nullable_to_non_nullable
as int,mentionedUserIds: null == mentionedUserIds ? _self._mentionedUserIds : mentionedUserIds // ignore: cast_nullable_to_non_nullable
as List<String>,isAnonymous: null == isAnonymous ? _self.isAnonymous : isAnonymous // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$PostTombstone {

@JsonKey(name: 'taken_down') bool get takenDown;@JsonKey(name: 'reason') String get reason;@JsonKey(name: 'note') String get note;@JsonKey(name: 'taken_down_at') DateTime? get takenDownAt;@JsonKey(name: 'purge_after') DateTime? get purgeAfter;@JsonKey(name: 'appeal_window_days') int? get appealWindowDays;
/// Create a copy of PostTombstone
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PostTombstoneCopyWith<PostTombstone> get copyWith => _$PostTombstoneCopyWithImpl<PostTombstone>(this as PostTombstone, _$identity);

  /// Serializes this PostTombstone to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PostTombstone&&(identical(other.takenDown, takenDown) || other.takenDown == takenDown)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.note, note) || other.note == note)&&(identical(other.takenDownAt, takenDownAt) || other.takenDownAt == takenDownAt)&&(identical(other.purgeAfter, purgeAfter) || other.purgeAfter == purgeAfter)&&(identical(other.appealWindowDays, appealWindowDays) || other.appealWindowDays == appealWindowDays));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,takenDown,reason,note,takenDownAt,purgeAfter,appealWindowDays);

@override
String toString() {
  return 'PostTombstone(takenDown: $takenDown, reason: $reason, note: $note, takenDownAt: $takenDownAt, purgeAfter: $purgeAfter, appealWindowDays: $appealWindowDays)';
}


}

/// @nodoc
abstract mixin class $PostTombstoneCopyWith<$Res>  {
  factory $PostTombstoneCopyWith(PostTombstone value, $Res Function(PostTombstone) _then) = _$PostTombstoneCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'taken_down') bool takenDown,@JsonKey(name: 'reason') String reason,@JsonKey(name: 'note') String note,@JsonKey(name: 'taken_down_at') DateTime? takenDownAt,@JsonKey(name: 'purge_after') DateTime? purgeAfter,@JsonKey(name: 'appeal_window_days') int? appealWindowDays
});




}
/// @nodoc
class _$PostTombstoneCopyWithImpl<$Res>
    implements $PostTombstoneCopyWith<$Res> {
  _$PostTombstoneCopyWithImpl(this._self, this._then);

  final PostTombstone _self;
  final $Res Function(PostTombstone) _then;

/// Create a copy of PostTombstone
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? takenDown = null,Object? reason = null,Object? note = null,Object? takenDownAt = freezed,Object? purgeAfter = freezed,Object? appealWindowDays = freezed,}) {
  return _then(_self.copyWith(
takenDown: null == takenDown ? _self.takenDown : takenDown // ignore: cast_nullable_to_non_nullable
as bool,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,takenDownAt: freezed == takenDownAt ? _self.takenDownAt : takenDownAt // ignore: cast_nullable_to_non_nullable
as DateTime?,purgeAfter: freezed == purgeAfter ? _self.purgeAfter : purgeAfter // ignore: cast_nullable_to_non_nullable
as DateTime?,appealWindowDays: freezed == appealWindowDays ? _self.appealWindowDays : appealWindowDays // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [PostTombstone].
extension PostTombstonePatterns on PostTombstone {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PostTombstone value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PostTombstone() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PostTombstone value)  $default,){
final _that = this;
switch (_that) {
case _PostTombstone():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PostTombstone value)?  $default,){
final _that = this;
switch (_that) {
case _PostTombstone() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'taken_down')  bool takenDown, @JsonKey(name: 'reason')  String reason, @JsonKey(name: 'note')  String note, @JsonKey(name: 'taken_down_at')  DateTime? takenDownAt, @JsonKey(name: 'purge_after')  DateTime? purgeAfter, @JsonKey(name: 'appeal_window_days')  int? appealWindowDays)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PostTombstone() when $default != null:
return $default(_that.takenDown,_that.reason,_that.note,_that.takenDownAt,_that.purgeAfter,_that.appealWindowDays);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'taken_down')  bool takenDown, @JsonKey(name: 'reason')  String reason, @JsonKey(name: 'note')  String note, @JsonKey(name: 'taken_down_at')  DateTime? takenDownAt, @JsonKey(name: 'purge_after')  DateTime? purgeAfter, @JsonKey(name: 'appeal_window_days')  int? appealWindowDays)  $default,) {final _that = this;
switch (_that) {
case _PostTombstone():
return $default(_that.takenDown,_that.reason,_that.note,_that.takenDownAt,_that.purgeAfter,_that.appealWindowDays);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'taken_down')  bool takenDown, @JsonKey(name: 'reason')  String reason, @JsonKey(name: 'note')  String note, @JsonKey(name: 'taken_down_at')  DateTime? takenDownAt, @JsonKey(name: 'purge_after')  DateTime? purgeAfter, @JsonKey(name: 'appeal_window_days')  int? appealWindowDays)?  $default,) {final _that = this;
switch (_that) {
case _PostTombstone() when $default != null:
return $default(_that.takenDown,_that.reason,_that.note,_that.takenDownAt,_that.purgeAfter,_that.appealWindowDays);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PostTombstone implements PostTombstone {
  const _PostTombstone({@JsonKey(name: 'taken_down') this.takenDown = true, @JsonKey(name: 'reason') this.reason = '', @JsonKey(name: 'note') this.note = '', @JsonKey(name: 'taken_down_at') this.takenDownAt, @JsonKey(name: 'purge_after') this.purgeAfter, @JsonKey(name: 'appeal_window_days') this.appealWindowDays});
  factory _PostTombstone.fromJson(Map<String, dynamic> json) => _$PostTombstoneFromJson(json);

@override@JsonKey(name: 'taken_down') final  bool takenDown;
@override@JsonKey(name: 'reason') final  String reason;
@override@JsonKey(name: 'note') final  String note;
@override@JsonKey(name: 'taken_down_at') final  DateTime? takenDownAt;
@override@JsonKey(name: 'purge_after') final  DateTime? purgeAfter;
@override@JsonKey(name: 'appeal_window_days') final  int? appealWindowDays;

/// Create a copy of PostTombstone
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PostTombstoneCopyWith<_PostTombstone> get copyWith => __$PostTombstoneCopyWithImpl<_PostTombstone>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PostTombstoneToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PostTombstone&&(identical(other.takenDown, takenDown) || other.takenDown == takenDown)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.note, note) || other.note == note)&&(identical(other.takenDownAt, takenDownAt) || other.takenDownAt == takenDownAt)&&(identical(other.purgeAfter, purgeAfter) || other.purgeAfter == purgeAfter)&&(identical(other.appealWindowDays, appealWindowDays) || other.appealWindowDays == appealWindowDays));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,takenDown,reason,note,takenDownAt,purgeAfter,appealWindowDays);

@override
String toString() {
  return 'PostTombstone(takenDown: $takenDown, reason: $reason, note: $note, takenDownAt: $takenDownAt, purgeAfter: $purgeAfter, appealWindowDays: $appealWindowDays)';
}


}

/// @nodoc
abstract mixin class _$PostTombstoneCopyWith<$Res> implements $PostTombstoneCopyWith<$Res> {
  factory _$PostTombstoneCopyWith(_PostTombstone value, $Res Function(_PostTombstone) _then) = __$PostTombstoneCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'taken_down') bool takenDown,@JsonKey(name: 'reason') String reason,@JsonKey(name: 'note') String note,@JsonKey(name: 'taken_down_at') DateTime? takenDownAt,@JsonKey(name: 'purge_after') DateTime? purgeAfter,@JsonKey(name: 'appeal_window_days') int? appealWindowDays
});




}
/// @nodoc
class __$PostTombstoneCopyWithImpl<$Res>
    implements _$PostTombstoneCopyWith<$Res> {
  __$PostTombstoneCopyWithImpl(this._self, this._then);

  final _PostTombstone _self;
  final $Res Function(_PostTombstone) _then;

/// Create a copy of PostTombstone
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? takenDown = null,Object? reason = null,Object? note = null,Object? takenDownAt = freezed,Object? purgeAfter = freezed,Object? appealWindowDays = freezed,}) {
  return _then(_PostTombstone(
takenDown: null == takenDown ? _self.takenDown : takenDown // ignore: cast_nullable_to_non_nullable
as bool,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,note: null == note ? _self.note : note // ignore: cast_nullable_to_non_nullable
as String,takenDownAt: freezed == takenDownAt ? _self.takenDownAt : takenDownAt // ignore: cast_nullable_to_non_nullable
as DateTime?,purgeAfter: freezed == purgeAfter ? _self.purgeAfter : purgeAfter // ignore: cast_nullable_to_non_nullable
as DateTime?,appealWindowDays: freezed == appealWindowDays ? _self.appealWindowDays : appealWindowDays // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
