// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'cita_portal_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CitaPortalResponse {

 int get id; int get mascotaId; String get mascotaNombre;@InstanteLocal() DateTime get inicio;@InstanteLocal() DateTime get fin; EstadoDeCita get estado;/// `CONSULTORIO` o `DOMICILIO`; el contrato lo declara como texto libre.
 String? get tipo; String? get motivo;
/// Create a copy of CitaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CitaPortalResponseCopyWith<CitaPortalResponse> get copyWith => _$CitaPortalResponseCopyWithImpl<CitaPortalResponse>(this as CitaPortalResponse, _$identity);

  /// Serializes this CitaPortalResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CitaPortalResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CitaPortalResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.mascotaId, _this.mascotaId) || other.mascotaId == _this.mascotaId)&&(identical(other.mascotaNombre, _this.mascotaNombre) || other.mascotaNombre == _this.mascotaNombre)&&(identical(other.inicio, _this.inicio) || other.inicio == _this.inicio)&&(identical(other.fin, _this.fin) || other.fin == _this.fin)&&(identical(other.estado, _this.estado) || other.estado == _this.estado)&&(identical(other.tipo, _this.tipo) || other.tipo == _this.tipo)&&(identical(other.motivo, _this.motivo) || other.motivo == _this.motivo));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CitaPortalResponse;
  return Object.hash(runtimeType,_this.id,_this.mascotaId,_this.mascotaNombre,_this.inicio,_this.fin,_this.estado,_this.tipo,_this.motivo);
}

@override
String toString() {
  final _this = this as CitaPortalResponse;
  return 'CitaPortalResponse(id: ${_this.id}, mascotaId: ${_this.mascotaId}, mascotaNombre: ${_this.mascotaNombre}, inicio: ${_this.inicio}, fin: ${_this.fin}, estado: ${_this.estado}, tipo: ${_this.tipo}, motivo: ${_this.motivo})';
}


}

/// @nodoc
abstract mixin class $CitaPortalResponseCopyWith<$Res>  {
  factory $CitaPortalResponseCopyWith(CitaPortalResponse value, $Res Function(CitaPortalResponse) _then) = _$CitaPortalResponseCopyWithImpl;
@useResult
$Res call({
 int id, int mascotaId, String mascotaNombre,@InstanteLocal() DateTime inicio,@InstanteLocal() DateTime fin, EstadoDeCita estado, String? tipo, String? motivo
});




}
/// @nodoc
class _$CitaPortalResponseCopyWithImpl<$Res>
    implements $CitaPortalResponseCopyWith<$Res> {
  _$CitaPortalResponseCopyWithImpl(this._self, this._then);

  final CitaPortalResponse _self;
  final $Res Function(CitaPortalResponse) _then;

/// Create a copy of CitaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? mascotaId = null,Object? mascotaNombre = null,Object? inicio = null,Object? fin = null,Object? estado = null,Object? tipo = freezed,Object? motivo = freezed,}) {
  return _then(CitaPortalResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,mascotaId: null == mascotaId ? _self.mascotaId : mascotaId // ignore: cast_nullable_to_non_nullable
as int,mascotaNombre: null == mascotaNombre ? _self.mascotaNombre : mascotaNombre // ignore: cast_nullable_to_non_nullable
as String,inicio: null == inicio ? _self.inicio : inicio // ignore: cast_nullable_to_non_nullable
as DateTime,fin: null == fin ? _self.fin : fin // ignore: cast_nullable_to_non_nullable
as DateTime,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeCita,tipo: freezed == tipo ? _self.tipo : tipo // ignore: cast_nullable_to_non_nullable
as String?,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CitaPortalResponse].
extension CitaPortalResponsePatterns on CitaPortalResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CitaPortalResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CitaPortalResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CitaPortalResponse value)  $default,){
final _that = this;
switch (_that) {
case _CitaPortalResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CitaPortalResponse value)?  $default,){
final _that = this;
switch (_that) {
case _CitaPortalResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int mascotaId,  String mascotaNombre, @InstanteLocal()  DateTime inicio, @InstanteLocal()  DateTime fin,  EstadoDeCita estado,  String? tipo,  String? motivo)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CitaPortalResponse() when $default != null:
return $default(_that.id,_that.mascotaId,_that.mascotaNombre,_that.inicio,_that.fin,_that.estado,_that.tipo,_that.motivo);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int mascotaId,  String mascotaNombre, @InstanteLocal()  DateTime inicio, @InstanteLocal()  DateTime fin,  EstadoDeCita estado,  String? tipo,  String? motivo)  $default,) {final _that = this;
switch (_that) {
case _CitaPortalResponse():
return $default(_that.id,_that.mascotaId,_that.mascotaNombre,_that.inicio,_that.fin,_that.estado,_that.tipo,_that.motivo);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int mascotaId,  String mascotaNombre, @InstanteLocal()  DateTime inicio, @InstanteLocal()  DateTime fin,  EstadoDeCita estado,  String? tipo,  String? motivo)?  $default,) {final _that = this;
switch (_that) {
case _CitaPortalResponse() when $default != null:
return $default(_that.id,_that.mascotaId,_that.mascotaNombre,_that.inicio,_that.fin,_that.estado,_that.tipo,_that.motivo);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CitaPortalResponse implements CitaPortalResponse {
  const _CitaPortalResponse({required this.id, required this.mascotaId, required this.mascotaNombre, @InstanteLocal() required this.inicio, @InstanteLocal() required this.fin, required this.estado, this.tipo, this.motivo});
  factory _CitaPortalResponse.fromJson(Map<String, dynamic> json) => _$CitaPortalResponseFromJson(json);

@override final  int id;
@override final  int mascotaId;
@override final  String mascotaNombre;
@override@InstanteLocal() final  DateTime inicio;
@override@InstanteLocal() final  DateTime fin;
@override final  EstadoDeCita estado;
/// `CONSULTORIO` o `DOMICILIO`; el contrato lo declara como texto libre.
@override final  String? tipo;
@override final  String? motivo;

/// Create a copy of CitaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CitaPortalResponseCopyWith<_CitaPortalResponse> get copyWith => __$CitaPortalResponseCopyWithImpl<_CitaPortalResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CitaPortalResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CitaPortalResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.mascotaId, mascotaId) || other.mascotaId == mascotaId)&&(identical(other.mascotaNombre, mascotaNombre) || other.mascotaNombre == mascotaNombre)&&(identical(other.inicio, inicio) || other.inicio == inicio)&&(identical(other.fin, fin) || other.fin == fin)&&(identical(other.estado, estado) || other.estado == estado)&&(identical(other.tipo, tipo) || other.tipo == tipo)&&(identical(other.motivo, motivo) || other.motivo == motivo));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,mascotaId,mascotaNombre,inicio,fin,estado,tipo,motivo);
}

@override
String toString() {
    return 'CitaPortalResponse(id: $id, mascotaId: $mascotaId, mascotaNombre: $mascotaNombre, inicio: $inicio, fin: $fin, estado: $estado, tipo: $tipo, motivo: $motivo)';
}


}

/// @nodoc
abstract mixin class _$CitaPortalResponseCopyWith<$Res> implements $CitaPortalResponseCopyWith<$Res> {
  factory _$CitaPortalResponseCopyWith(_CitaPortalResponse value, $Res Function(_CitaPortalResponse) _then) = __$CitaPortalResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, int mascotaId, String mascotaNombre,@InstanteLocal() DateTime inicio,@InstanteLocal() DateTime fin, EstadoDeCita estado, String? tipo, String? motivo
});




}
/// @nodoc
class __$CitaPortalResponseCopyWithImpl<$Res>
    implements _$CitaPortalResponseCopyWith<$Res> {
  __$CitaPortalResponseCopyWithImpl(this._self, this._then);

  final _CitaPortalResponse _self;
  final $Res Function(_CitaPortalResponse) _then;

/// Create a copy of CitaPortalResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? mascotaId = null,Object? mascotaNombre = null,Object? inicio = null,Object? fin = null,Object? estado = null,Object? tipo = freezed,Object? motivo = freezed,}) {
  return _then(_CitaPortalResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,mascotaId: null == mascotaId ? _self.mascotaId : mascotaId // ignore: cast_nullable_to_non_nullable
as int,mascotaNombre: null == mascotaNombre ? _self.mascotaNombre : mascotaNombre // ignore: cast_nullable_to_non_nullable
as String,inicio: null == inicio ? _self.inicio : inicio // ignore: cast_nullable_to_non_nullable
as DateTime,fin: null == fin ? _self.fin : fin // ignore: cast_nullable_to_non_nullable
as DateTime,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeCita,tipo: freezed == tipo ? _self.tipo : tipo // ignore: cast_nullable_to_non_nullable
as String?,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
