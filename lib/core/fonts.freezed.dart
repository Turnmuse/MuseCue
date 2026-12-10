// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'fonts.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MuseCueFontsVariant {

 int get weight; FontStyle get fontStyle; Future<ByteData> Function() get load; String? get originalFileName; bool get isVariable; (int, int,)? get weightRange;
/// Create a copy of MuseCueFontsVariant
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MuseCueFontsVariantCopyWith<MuseCueFontsVariant> get copyWith => _$MuseCueFontsVariantCopyWithImpl<MuseCueFontsVariant>(this as MuseCueFontsVariant, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MuseCueFontsVariant;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MuseCueFontsVariant&&(identical(other.weight, _this.weight) || other.weight == _this.weight)&&(identical(other.fontStyle, _this.fontStyle) || other.fontStyle == _this.fontStyle)&&(identical(other.load, _this.load) || other.load == _this.load)&&(identical(other.originalFileName, _this.originalFileName) || other.originalFileName == _this.originalFileName)&&(identical(other.isVariable, _this.isVariable) || other.isVariable == _this.isVariable)&&(identical(other.weightRange, _this.weightRange) || other.weightRange == _this.weightRange));
}


@override
int get hashCode {
  final _this = this as MuseCueFontsVariant;
  return Object.hash(runtimeType,_this.weight,_this.fontStyle,_this.load,_this.originalFileName,_this.isVariable,_this.weightRange);
}

@override
String toString() {
  final _this = this as MuseCueFontsVariant;
  return 'MuseCueFontsVariant(weight: ${_this.weight}, fontStyle: ${_this.fontStyle}, load: ${_this.load}, originalFileName: ${_this.originalFileName}, isVariable: ${_this.isVariable}, weightRange: ${_this.weightRange})';
}


}

/// @nodoc
abstract mixin class $MuseCueFontsVariantCopyWith<$Res>  {
  factory $MuseCueFontsVariantCopyWith(MuseCueFontsVariant value, $Res Function(MuseCueFontsVariant) _then) = _$MuseCueFontsVariantCopyWithImpl;
@useResult
$Res call({
 int weight, FontStyle fontStyle, Future<ByteData> Function() load, String? originalFileName, bool isVariable, (int, int,)? weightRange
});




}
/// @nodoc
class _$MuseCueFontsVariantCopyWithImpl<$Res>
    implements $MuseCueFontsVariantCopyWith<$Res> {
  _$MuseCueFontsVariantCopyWithImpl(this._self, this._then);

  final MuseCueFontsVariant _self;
  final $Res Function(MuseCueFontsVariant) _then;

/// Create a copy of MuseCueFontsVariant
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? weight = null,Object? fontStyle = null,Object? load = null,Object? originalFileName = freezed,Object? isVariable = null,Object? weightRange = freezed,}) {
  return _then(MuseCueFontsVariant(
weight: null == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as int,fontStyle: null == fontStyle ? _self.fontStyle : fontStyle // ignore: cast_nullable_to_non_nullable
as FontStyle,load: null == load ? _self.load : load // ignore: cast_nullable_to_non_nullable
as Future<ByteData> Function(),originalFileName: freezed == originalFileName ? _self.originalFileName : originalFileName // ignore: cast_nullable_to_non_nullable
as String?,isVariable: null == isVariable ? _self.isVariable : isVariable // ignore: cast_nullable_to_non_nullable
as bool,weightRange: freezed == weightRange ? _self.weightRange : weightRange // ignore: cast_nullable_to_non_nullable
as (int, int,)?,
  ));
}

}


/// Adds pattern-matching-related methods to [MuseCueFontsVariant].
extension MuseCueFontsVariantPatterns on MuseCueFontsVariant {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MuseCueFontsVariant value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MuseCueFontsVariant() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MuseCueFontsVariant value)  $default,){
final _that = this;
switch (_that) {
case _MuseCueFontsVariant():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MuseCueFontsVariant value)?  $default,){
final _that = this;
switch (_that) {
case _MuseCueFontsVariant() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int weight,  FontStyle fontStyle,  Future<ByteData> Function() load,  String? originalFileName,  bool isVariable,  (int, int,)? weightRange)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MuseCueFontsVariant() when $default != null:
return $default(_that.weight,_that.fontStyle,_that.load,_that.originalFileName,_that.isVariable,_that.weightRange);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int weight,  FontStyle fontStyle,  Future<ByteData> Function() load,  String? originalFileName,  bool isVariable,  (int, int,)? weightRange)  $default,) {final _that = this;
switch (_that) {
case _MuseCueFontsVariant():
return $default(_that.weight,_that.fontStyle,_that.load,_that.originalFileName,_that.isVariable,_that.weightRange);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int weight,  FontStyle fontStyle,  Future<ByteData> Function() load,  String? originalFileName,  bool isVariable,  (int, int,)? weightRange)?  $default,) {final _that = this;
switch (_that) {
case _MuseCueFontsVariant() when $default != null:
return $default(_that.weight,_that.fontStyle,_that.load,_that.originalFileName,_that.isVariable,_that.weightRange);case _:
  return null;

}
}

}

/// @nodoc


class _MuseCueFontsVariant implements MuseCueFontsVariant {
   _MuseCueFontsVariant({required this.weight, required this.fontStyle, required this.load, this.originalFileName, this.isVariable = false, this.weightRange = null});
  

@override final  int weight;
@override final  FontStyle fontStyle;
@override final  Future<ByteData> Function() load;
@override final  String? originalFileName;
@override@JsonKey() final  bool isVariable;
@override@JsonKey() final  (int, int,)? weightRange;

/// Create a copy of MuseCueFontsVariant
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MuseCueFontsVariantCopyWith<_MuseCueFontsVariant> get copyWith => __$MuseCueFontsVariantCopyWithImpl<_MuseCueFontsVariant>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MuseCueFontsVariant&&(identical(other.weight, weight) || other.weight == weight)&&(identical(other.fontStyle, fontStyle) || other.fontStyle == fontStyle)&&(identical(other.load, load) || other.load == load)&&(identical(other.originalFileName, originalFileName) || other.originalFileName == originalFileName)&&(identical(other.isVariable, isVariable) || other.isVariable == isVariable)&&(identical(other.weightRange, weightRange) || other.weightRange == weightRange));
}


@override
int get hashCode {
    return Object.hash(runtimeType,weight,fontStyle,load,originalFileName,isVariable,weightRange);
}

@override
String toString() {
    return 'MuseCueFontsVariant(weight: $weight, fontStyle: $fontStyle, load: $load, originalFileName: $originalFileName, isVariable: $isVariable, weightRange: $weightRange)';
}


}

/// @nodoc
abstract mixin class _$MuseCueFontsVariantCopyWith<$Res> implements $MuseCueFontsVariantCopyWith<$Res> {
  factory _$MuseCueFontsVariantCopyWith(_MuseCueFontsVariant value, $Res Function(_MuseCueFontsVariant) _then) = __$MuseCueFontsVariantCopyWithImpl;
@override @useResult
$Res call({
 int weight, FontStyle fontStyle, Future<ByteData> Function() load, String? originalFileName, bool isVariable, (int, int,)? weightRange
});




}
/// @nodoc
class __$MuseCueFontsVariantCopyWithImpl<$Res>
    implements _$MuseCueFontsVariantCopyWith<$Res> {
  __$MuseCueFontsVariantCopyWithImpl(this._self, this._then);

  final _MuseCueFontsVariant _self;
  final $Res Function(_MuseCueFontsVariant) _then;

/// Create a copy of MuseCueFontsVariant
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? weight = null,Object? fontStyle = null,Object? load = null,Object? originalFileName = freezed,Object? isVariable = null,Object? weightRange = freezed,}) {
  return _then(_MuseCueFontsVariant(
weight: null == weight ? _self.weight : weight // ignore: cast_nullable_to_non_nullable
as int,fontStyle: null == fontStyle ? _self.fontStyle : fontStyle // ignore: cast_nullable_to_non_nullable
as FontStyle,load: null == load ? _self.load : load // ignore: cast_nullable_to_non_nullable
as Future<ByteData> Function(),originalFileName: freezed == originalFileName ? _self.originalFileName : originalFileName // ignore: cast_nullable_to_non_nullable
as String?,isVariable: null == isVariable ? _self.isVariable : isVariable // ignore: cast_nullable_to_non_nullable
as bool,weightRange: freezed == weightRange ? _self.weightRange : weightRange // ignore: cast_nullable_to_non_nullable
as (int, int,)?,
  ));
}


}

/// @nodoc
mixin _$MuseCueFontsFile {

 String get name; List<MuseCueFontsVariant> get variants; bool get isBuiltIn;
/// Create a copy of MuseCueFontsFile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MuseCueFontsFileCopyWith<MuseCueFontsFile> get copyWith => _$MuseCueFontsFileCopyWithImpl<MuseCueFontsFile>(this as MuseCueFontsFile, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MuseCueFontsFile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MuseCueFontsFile&&(identical(other.name, _this.name) || other.name == _this.name)&&const DeepCollectionEquality().equals(other.variants, _this.variants)&&(identical(other.isBuiltIn, _this.isBuiltIn) || other.isBuiltIn == _this.isBuiltIn));
}


@override
int get hashCode {
  final _this = this as MuseCueFontsFile;
  return Object.hash(runtimeType,_this.name,const DeepCollectionEquality().hash(_this.variants),_this.isBuiltIn);
}

@override
String toString() {
  final _this = this as MuseCueFontsFile;
  return 'MuseCueFontsFile(name: ${_this.name}, variants: ${_this.variants}, isBuiltIn: ${_this.isBuiltIn})';
}


}

/// @nodoc
abstract mixin class $MuseCueFontsFileCopyWith<$Res>  {
  factory $MuseCueFontsFileCopyWith(MuseCueFontsFile value, $Res Function(MuseCueFontsFile) _then) = _$MuseCueFontsFileCopyWithImpl;
@useResult
$Res call({
 String name, List<MuseCueFontsVariant> variants, bool isBuiltIn
});




}
/// @nodoc
class _$MuseCueFontsFileCopyWithImpl<$Res>
    implements $MuseCueFontsFileCopyWith<$Res> {
  _$MuseCueFontsFileCopyWithImpl(this._self, this._then);

  final MuseCueFontsFile _self;
  final $Res Function(MuseCueFontsFile) _then;

/// Create a copy of MuseCueFontsFile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? variants = null,Object? isBuiltIn = null,}) {
  return _then(MuseCueFontsFile(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,variants: null == variants ? _self.variants : variants // ignore: cast_nullable_to_non_nullable
as List<MuseCueFontsVariant>,isBuiltIn: null == isBuiltIn ? _self.isBuiltIn : isBuiltIn // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [MuseCueFontsFile].
extension MuseCueFontsFilePatterns on MuseCueFontsFile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MuseCueFontsFile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MuseCueFontsFile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MuseCueFontsFile value)  $default,){
final _that = this;
switch (_that) {
case _MuseCueFontsFile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MuseCueFontsFile value)?  $default,){
final _that = this;
switch (_that) {
case _MuseCueFontsFile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  List<MuseCueFontsVariant> variants,  bool isBuiltIn)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MuseCueFontsFile() when $default != null:
return $default(_that.name,_that.variants,_that.isBuiltIn);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  List<MuseCueFontsVariant> variants,  bool isBuiltIn)  $default,) {final _that = this;
switch (_that) {
case _MuseCueFontsFile():
return $default(_that.name,_that.variants,_that.isBuiltIn);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  List<MuseCueFontsVariant> variants,  bool isBuiltIn)?  $default,) {final _that = this;
switch (_that) {
case _MuseCueFontsFile() when $default != null:
return $default(_that.name,_that.variants,_that.isBuiltIn);case _:
  return null;

}
}

}

/// @nodoc


class _MuseCueFontsFile implements MuseCueFontsFile {
   _MuseCueFontsFile({required this.name, required  List<MuseCueFontsVariant> variants, this.isBuiltIn = false}): _variants = variants;
  

@override final  String name;
 final  List<MuseCueFontsVariant> _variants;
@override List<MuseCueFontsVariant> get variants {
  if (_variants is EqualUnmodifiableListView) return _variants;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_variants);
}

@override@JsonKey() final  bool isBuiltIn;

/// Create a copy of MuseCueFontsFile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MuseCueFontsFileCopyWith<_MuseCueFontsFile> get copyWith => __$MuseCueFontsFileCopyWithImpl<_MuseCueFontsFile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MuseCueFontsFile&&(identical(other.name, name) || other.name == name)&&const DeepCollectionEquality().equals(other.variants, _variants)&&(identical(other.isBuiltIn, isBuiltIn) || other.isBuiltIn == isBuiltIn));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,const DeepCollectionEquality().hash(_variants),isBuiltIn);
}

@override
String toString() {
    return 'MuseCueFontsFile(name: $name, variants: $variants, isBuiltIn: $isBuiltIn)';
}


}

/// @nodoc
abstract mixin class _$MuseCueFontsFileCopyWith<$Res> implements $MuseCueFontsFileCopyWith<$Res> {
  factory _$MuseCueFontsFileCopyWith(_MuseCueFontsFile value, $Res Function(_MuseCueFontsFile) _then) = __$MuseCueFontsFileCopyWithImpl;
@override @useResult
$Res call({
 String name, List<MuseCueFontsVariant> variants, bool isBuiltIn
});




}
/// @nodoc
class __$MuseCueFontsFileCopyWithImpl<$Res>
    implements _$MuseCueFontsFileCopyWith<$Res> {
  __$MuseCueFontsFileCopyWithImpl(this._self, this._then);

  final _MuseCueFontsFile _self;
  final $Res Function(_MuseCueFontsFile) _then;

/// Create a copy of MuseCueFontsFile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? variants = null,Object? isBuiltIn = null,}) {
  return _then(_MuseCueFontsFile(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,variants: null == variants ? _self._variants : variants // ignore: cast_nullable_to_non_nullable
as List<MuseCueFontsVariant>,isBuiltIn: null == isBuiltIn ? _self.isBuiltIn : isBuiltIn // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
