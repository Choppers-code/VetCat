// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'mascota_portal_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MascotaPortalResponse {

 int get id; String get nombre; Especie get especie; String? get raza; DateTime? get fechaNacimiento; num? get pesoKg;
/// Create a copy of MascotaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MascotaPortalResponseCopyWith<MascotaPortalResponse> get copyWith => _$MascotaPortalResponseCopyWithImpl<MascotaPortalResponse>(this as MascotaPortalResponse, _$identity);

  /// Serializes this MascotaPortalResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MascotaPortalResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MascotaPortalResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.nombre, _this.nombre) || other.nombre == _this.nombre)&&(identical(other.especie, _this.especie) || other.especie == _this.especie)&&(identical(other.raza, _this.raza) || other.raza == _this.raza)&&(identical(other.fechaNacimiento, _this.fechaNacimiento) || other.fechaNacimiento == _this.fechaNacimiento)&&(identical(other.pesoKg, _this.pesoKg) || other.pesoKg == _this.pesoKg));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MascotaPortalResponse;
  return Object.hash(runtimeType,_this.id,_this.nombre,_this.especie,_this.raza,_this.fechaNacimiento,_this.pesoKg);
}

@override
String toString() {
  final _this = this as MascotaPortalResponse;
  return 'MascotaPortalResponse(id: ${_this.id}, nombre: ${_this.nombre}, especie: ${_this.especie}, raza: ${_this.raza}, fechaNacimiento: ${_this.fechaNacimiento}, pesoKg: ${_this.pesoKg})';
}


}

/// @nodoc
abstract mixin class $MascotaPortalResponseCopyWith<$Res>  {
  factory $MascotaPortalResponseCopyWith(MascotaPortalResponse value, $Res Function(MascotaPortalResponse) _then) = _$MascotaPortalResponseCopyWithImpl;
@useResult
$Res call({
 int id, String nombre, Especie especie, String? raza, DateTime? fechaNacimiento, num? pesoKg
});




}
/// @nodoc
class _$MascotaPortalResponseCopyWithImpl<$Res>
    implements $MascotaPortalResponseCopyWith<$Res> {
  _$MascotaPortalResponseCopyWithImpl(this._self, this._then);

  final MascotaPortalResponse _self;
  final $Res Function(MascotaPortalResponse) _then;

/// Create a copy of MascotaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? nombre = null,Object? especie = null,Object? raza = freezed,Object? fechaNacimiento = freezed,Object? pesoKg = freezed,}) {
  return _then(MascotaPortalResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,nombre: null == nombre ? _self.nombre : nombre // ignore: cast_nullable_to_non_nullable
as String,especie: null == especie ? _self.especie : especie // ignore: cast_nullable_to_non_nullable
as Especie,raza: freezed == raza ? _self.raza : raza // ignore: cast_nullable_to_non_nullable
as String?,fechaNacimiento: freezed == fechaNacimiento ? _self.fechaNacimiento : fechaNacimiento // ignore: cast_nullable_to_non_nullable
as DateTime?,pesoKg: freezed == pesoKg ? _self.pesoKg : pesoKg // ignore: cast_nullable_to_non_nullable
as num?,
  ));
}

}


/// Adds pattern-matching-related methods to [MascotaPortalResponse].
extension MascotaPortalResponsePatterns on MascotaPortalResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MascotaPortalResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MascotaPortalResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MascotaPortalResponse value)  $default,){
final _that = this;
switch (_that) {
case _MascotaPortalResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MascotaPortalResponse value)?  $default,){
final _that = this;
switch (_that) {
case _MascotaPortalResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String nombre,  Especie especie,  String? raza,  DateTime? fechaNacimiento,  num? pesoKg)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MascotaPortalResponse() when $default != null:
return $default(_that.id,_that.nombre,_that.especie,_that.raza,_that.fechaNacimiento,_that.pesoKg);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String nombre,  Especie especie,  String? raza,  DateTime? fechaNacimiento,  num? pesoKg)  $default,) {final _that = this;
switch (_that) {
case _MascotaPortalResponse():
return $default(_that.id,_that.nombre,_that.especie,_that.raza,_that.fechaNacimiento,_that.pesoKg);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String nombre,  Especie especie,  String? raza,  DateTime? fechaNacimiento,  num? pesoKg)?  $default,) {final _that = this;
switch (_that) {
case _MascotaPortalResponse() when $default != null:
return $default(_that.id,_that.nombre,_that.especie,_that.raza,_that.fechaNacimiento,_that.pesoKg);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MascotaPortalResponse implements MascotaPortalResponse {
  const _MascotaPortalResponse({required this.id, required this.nombre, required this.especie, this.raza, this.fechaNacimiento, this.pesoKg});
  factory _MascotaPortalResponse.fromJson(Map<String, dynamic> json) => _$MascotaPortalResponseFromJson(json);

@override final  int id;
@override final  String nombre;
@override final  Especie especie;
@override final  String? raza;
@override final  DateTime? fechaNacimiento;
@override final  num? pesoKg;

/// Create a copy of MascotaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MascotaPortalResponseCopyWith<_MascotaPortalResponse> get copyWith => __$MascotaPortalResponseCopyWithImpl<_MascotaPortalResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MascotaPortalResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MascotaPortalResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.nombre, nombre) || other.nombre == nombre)&&(identical(other.especie, especie) || other.especie == especie)&&(identical(other.raza, raza) || other.raza == raza)&&(identical(other.fechaNacimiento, fechaNacimiento) || other.fechaNacimiento == fechaNacimiento)&&(identical(other.pesoKg, pesoKg) || other.pesoKg == pesoKg));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,nombre,especie,raza,fechaNacimiento,pesoKg);
}

@override
String toString() {
    return 'MascotaPortalResponse(id: $id, nombre: $nombre, especie: $especie, raza: $raza, fechaNacimiento: $fechaNacimiento, pesoKg: $pesoKg)';
}


}

/// @nodoc
abstract mixin class _$MascotaPortalResponseCopyWith<$Res> implements $MascotaPortalResponseCopyWith<$Res> {
  factory _$MascotaPortalResponseCopyWith(_MascotaPortalResponse value, $Res Function(_MascotaPortalResponse) _then) = __$MascotaPortalResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, String nombre, Especie especie, String? raza, DateTime? fechaNacimiento, num? pesoKg
});




}
/// @nodoc
class __$MascotaPortalResponseCopyWithImpl<$Res>
    implements _$MascotaPortalResponseCopyWith<$Res> {
  __$MascotaPortalResponseCopyWithImpl(this._self, this._then);

  final _MascotaPortalResponse _self;
  final $Res Function(_MascotaPortalResponse) _then;

/// Create a copy of MascotaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? nombre = null,Object? especie = null,Object? raza = freezed,Object? fechaNacimiento = freezed,Object? pesoKg = freezed,}) {
  return _then(_MascotaPortalResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,nombre: null == nombre ? _self.nombre : nombre // ignore: cast_nullable_to_non_nullable
as String,especie: null == especie ? _self.especie : especie // ignore: cast_nullable_to_non_nullable
as Especie,raza: freezed == raza ? _self.raza : raza // ignore: cast_nullable_to_non_nullable
as String?,fechaNacimiento: freezed == fechaNacimiento ? _self.fechaNacimiento : fechaNacimiento // ignore: cast_nullable_to_non_nullable
as DateTime?,pesoKg: freezed == pesoKg ? _self.pesoKg : pesoKg // ignore: cast_nullable_to_non_nullable
as num?,
  ));
}


}

// dart format on
