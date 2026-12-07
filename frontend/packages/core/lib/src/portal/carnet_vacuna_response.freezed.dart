// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'carnet_vacuna_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CarnetVacunaResponse {

 int get vacunaId; String get vacunaNombre; DateTime get fechaAplicacion; DateTime get proximaDosis; bool get vencida;
/// Create a copy of CarnetVacunaResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CarnetVacunaResponseCopyWith<CarnetVacunaResponse> get copyWith => _$CarnetVacunaResponseCopyWithImpl<CarnetVacunaResponse>(this as CarnetVacunaResponse, _$identity);

  /// Serializes this CarnetVacunaResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CarnetVacunaResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CarnetVacunaResponse&&(identical(other.vacunaId, _this.vacunaId) || other.vacunaId == _this.vacunaId)&&(identical(other.vacunaNombre, _this.vacunaNombre) || other.vacunaNombre == _this.vacunaNombre)&&(identical(other.fechaAplicacion, _this.fechaAplicacion) || other.fechaAplicacion == _this.fechaAplicacion)&&(identical(other.proximaDosis, _this.proximaDosis) || other.proximaDosis == _this.proximaDosis)&&(identical(other.vencida, _this.vencida) || other.vencida == _this.vencida));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CarnetVacunaResponse;
  return Object.hash(runtimeType,_this.vacunaId,_this.vacunaNombre,_this.fechaAplicacion,_this.proximaDosis,_this.vencida);
}

@override
String toString() {
  final _this = this as CarnetVacunaResponse;
  return 'CarnetVacunaResponse(vacunaId: ${_this.vacunaId}, vacunaNombre: ${_this.vacunaNombre}, fechaAplicacion: ${_this.fechaAplicacion}, proximaDosis: ${_this.proximaDosis}, vencida: ${_this.vencida})';
}


}

/// @nodoc
abstract mixin class $CarnetVacunaResponseCopyWith<$Res>  {
  factory $CarnetVacunaResponseCopyWith(CarnetVacunaResponse value, $Res Function(CarnetVacunaResponse) _then) = _$CarnetVacunaResponseCopyWithImpl;
@useResult
$Res call({
 int vacunaId, String vacunaNombre, DateTime fechaAplicacion, DateTime proximaDosis, bool vencida
});




}
/// @nodoc
class _$CarnetVacunaResponseCopyWithImpl<$Res>
    implements $CarnetVacunaResponseCopyWith<$Res> {
  _$CarnetVacunaResponseCopyWithImpl(this._self, this._then);

  final CarnetVacunaResponse _self;
  final $Res Function(CarnetVacunaResponse) _then;

/// Create a copy of CarnetVacunaResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? vacunaId = null,Object? vacunaNombre = null,Object? fechaAplicacion = null,Object? proximaDosis = null,Object? vencida = null,}) {
  return _then(CarnetVacunaResponse(
vacunaId: null == vacunaId ? _self.vacunaId : vacunaId // ignore: cast_nullable_to_non_nullable
as int,vacunaNombre: null == vacunaNombre ? _self.vacunaNombre : vacunaNombre // ignore: cast_nullable_to_non_nullable
as String,fechaAplicacion: null == fechaAplicacion ? _self.fechaAplicacion : fechaAplicacion // ignore: cast_nullable_to_non_nullable
as DateTime,proximaDosis: null == proximaDosis ? _self.proximaDosis : proximaDosis // ignore: cast_nullable_to_non_nullable
as DateTime,vencida: null == vencida ? _self.vencida : vencida // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [CarnetVacunaResponse].
extension CarnetVacunaResponsePatterns on CarnetVacunaResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CarnetVacunaResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CarnetVacunaResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CarnetVacunaResponse value)  $default,){
final _that = this;
switch (_that) {
case _CarnetVacunaResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CarnetVacunaResponse value)?  $default,){
final _that = this;
switch (_that) {
case _CarnetVacunaResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int vacunaId,  String vacunaNombre,  DateTime fechaAplicacion,  DateTime proximaDosis,  bool vencida)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CarnetVacunaResponse() when $default != null:
return $default(_that.vacunaId,_that.vacunaNombre,_that.fechaAplicacion,_that.proximaDosis,_that.vencida);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int vacunaId,  String vacunaNombre,  DateTime fechaAplicacion,  DateTime proximaDosis,  bool vencida)  $default,) {final _that = this;
switch (_that) {
case _CarnetVacunaResponse():
return $default(_that.vacunaId,_that.vacunaNombre,_that.fechaAplicacion,_that.proximaDosis,_that.vencida);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int vacunaId,  String vacunaNombre,  DateTime fechaAplicacion,  DateTime proximaDosis,  bool vencida)?  $default,) {final _that = this;
switch (_that) {
case _CarnetVacunaResponse() when $default != null:
return $default(_that.vacunaId,_that.vacunaNombre,_that.fechaAplicacion,_that.proximaDosis,_that.vencida);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CarnetVacunaResponse implements CarnetVacunaResponse {
  const _CarnetVacunaResponse({required this.vacunaId, required this.vacunaNombre, required this.fechaAplicacion, required this.proximaDosis, required this.vencida});
  factory _CarnetVacunaResponse.fromJson(Map<String, dynamic> json) => _$CarnetVacunaResponseFromJson(json);

@override final  int vacunaId;
@override final  String vacunaNombre;
@override final  DateTime fechaAplicacion;
@override final  DateTime proximaDosis;
@override final  bool vencida;

/// Create a copy of CarnetVacunaResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CarnetVacunaResponseCopyWith<_CarnetVacunaResponse> get copyWith => __$CarnetVacunaResponseCopyWithImpl<_CarnetVacunaResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CarnetVacunaResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CarnetVacunaResponse&&(identical(other.vacunaId, vacunaId) || other.vacunaId == vacunaId)&&(identical(other.vacunaNombre, vacunaNombre) || other.vacunaNombre == vacunaNombre)&&(identical(other.fechaAplicacion, fechaAplicacion) || other.fechaAplicacion == fechaAplicacion)&&(identical(other.proximaDosis, proximaDosis) || other.proximaDosis == proximaDosis)&&(identical(other.vencida, vencida) || other.vencida == vencida));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,vacunaId,vacunaNombre,fechaAplicacion,proximaDosis,vencida);
}

@override
String toString() {
    return 'CarnetVacunaResponse(vacunaId: $vacunaId, vacunaNombre: $vacunaNombre, fechaAplicacion: $fechaAplicacion, proximaDosis: $proximaDosis, vencida: $vencida)';
}


}

/// @nodoc
abstract mixin class _$CarnetVacunaResponseCopyWith<$Res> implements $CarnetVacunaResponseCopyWith<$Res> {
  factory _$CarnetVacunaResponseCopyWith(_CarnetVacunaResponse value, $Res Function(_CarnetVacunaResponse) _then) = __$CarnetVacunaResponseCopyWithImpl;
@override @useResult
$Res call({
 int vacunaId, String vacunaNombre, DateTime fechaAplicacion, DateTime proximaDosis, bool vencida
});




}
/// @nodoc
class __$CarnetVacunaResponseCopyWithImpl<$Res>
    implements _$CarnetVacunaResponseCopyWith<$Res> {
  __$CarnetVacunaResponseCopyWithImpl(this._self, this._then);

  final _CarnetVacunaResponse _self;
  final $Res Function(_CarnetVacunaResponse) _then;

/// Create a copy of CarnetVacunaResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? vacunaId = null,Object? vacunaNombre = null,Object? fechaAplicacion = null,Object? proximaDosis = null,Object? vencida = null,}) {
  return _then(_CarnetVacunaResponse(
vacunaId: null == vacunaId ? _self.vacunaId : vacunaId // ignore: cast_nullable_to_non_nullable
as int,vacunaNombre: null == vacunaNombre ? _self.vacunaNombre : vacunaNombre // ignore: cast_nullable_to_non_nullable
as String,fechaAplicacion: null == fechaAplicacion ? _self.fechaAplicacion : fechaAplicacion // ignore: cast_nullable_to_non_nullable
as DateTime,proximaDosis: null == proximaDosis ? _self.proximaDosis : proximaDosis // ignore: cast_nullable_to_non_nullable
as DateTime,vencida: null == vencida ? _self.vencida : vencida // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
